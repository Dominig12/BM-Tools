$ErrorActionPreference='Stop'
$tokens=$null; $errors=$null
$path=Join-Path (Split-Path -Parent $PSScriptRoot) 'BM-Tools.ps1'
$ast=[System.Management.Automation.Language.Parser]::ParseFile($path,[ref]$tokens,[ref]$errors)
if ($errors.Count) { throw ($errors | Out-String) }
foreach ($name in @('Invoke-WithRetry','Receive-File','Receive-Installer')) {
    $fn=$ast.Find({param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name},$true)
    if (!$fn) { throw "Missing $name" }
    . ([scriptblock]::Create($fn.Extent.Text))
}
function Start-Sleep { param([int]$Seconds) }
$script:calls=0
$result=Invoke-WithRetry { $script:calls++; if ($script:calls -lt 3) { throw 'timeout' }; 'ok' } 'test'
if ($result -ne 'ok' -or $script:calls -ne 3) { throw 'Retry failed' }
$script:apiCalls=0
$script:rawCalls=0
$script:failApi=$false
$script:payload=[Text.Encoding]::UTF8.GetBytes('Write-Host "fixture"')
$prefix=[Text.Encoding]::ASCII.GetBytes("blob $($script:payload.Length)"+[char]0)
$sha=[Security.Cryptography.SHA1]::Create()
try { $script:blob=[BitConverter]::ToString($sha.ComputeHash([byte[]]($prefix+$script:payload))).Replace('-','').ToLowerInvariant() }
finally { $sha.Dispose() }
function Invoke-RestMethod {
    param($Uri,$Headers,$TimeoutSec,$ErrorAction)
    $script:apiCalls++
    if ($script:failApi) { throw 'API timeout' }
    [pscustomobject]@{encoding='base64';path='tools/install.ps1';content=[Convert]::ToBase64String($script:payload);sha=$script:blob;size=$script:payload.Length}
}
function Invoke-WebRequest {
    param([switch]$UseBasicParsing,$Uri,$OutFile,$TimeoutSec,$ErrorAction)
    $script:rawCalls++
    [IO.File]::WriteAllBytes($OutFile,$script:payload)
}
$tmp=Join-Path ([IO.Path]::GetTempPath()) ('bm-download-'+[Guid]::NewGuid().ToString('N')+'.ps1')
try {
    Receive-Installer 'Dominig12/InterceptorTGUI' 'v1.0.18' $tmp
    if ($script:apiCalls -ne 1 -or $script:rawCalls -ne 0 -or [IO.File]::ReadAllText($tmp) -ne 'Write-Host "fixture"') { throw 'API path failed' }
    $script:failApi=$true
    Receive-Installer 'Dominig12/InterceptorTGUI' 'v1.0.18' $tmp
    if ($script:apiCalls -ne 4 -or $script:rawCalls -ne 1) { throw 'Fallback failed' }
} finally { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }
Write-Host 'Download retry and API fallback tests passed.'
