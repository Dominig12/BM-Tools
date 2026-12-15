$ErrorActionPreference='Stop'
$tokens=$null; $errors=$null
$path=Join-Path (Split-Path -Parent $PSScriptRoot) 'BM-Tools.ps1'
$ast=[System.Management.Automation.Language.Parser]::ParseFile($path,[ref]$tokens,[ref]$errors)
if ($errors.Count) { throw ($errors | Out-String) }
$fn=$ast.Find({param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Request-InterfaceAccess'},$true)
if (!$fn) { throw 'Missing access prompt function.' }
. ([scriptblock]::Create($fn.Extent.Text))
function Read-Host {
    param([string]$Prompt)
    if ($script:answers.Count -eq 0) { throw "Unexpected prompt: $Prompt" }
    return $script:answers.Dequeue()
}
function Invoke-Selection([string[]]$Values,[bool]$Actions=$false) {
    $script:answers=New-Object 'System.Collections.Generic.Queue[string]'
    foreach ($value in $Values) { $script:answers.Enqueue($value) }
    $result=Request-InterfaceAccess $Actions
    if ($script:answers.Count) { throw 'Unconsumed mock answers.' }
    return $result
}
$r=Invoke-Selection -Values @('1, 2,1','y','')
if ($r.Interfaces -ne 'Gps,Telesci' -or $r.EnableActions) { throw 'Read-only selection failed.' }
$r=Invoke-Selection -Values @('9','1','n','2','yes','yes')
if ($r.Interfaces -ne 'Telesci' -or !$r.EnableActions) { throw 'Retry/confirm failed.' }
$r=Invoke-Selection -Values @('')
if ($null -ne $r) { throw 'Cancel failed.' }
$r=Invoke-Selection -Values @('1','n','')
if ($null -ne $r) { throw 'Declined authorization must not grant access.' }
$r=Invoke-Selection -Values @('1','y') -Actions $true
if (!$r.EnableActions) { throw 'Explicit action switch was lost.' }
Write-Host 'Permission prompt tests passed.'
