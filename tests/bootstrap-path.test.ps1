$ErrorActionPreference='Stop'
$root=Join-Path ([IO.Path]::GetTempPath()) ('BM Tools test '+[Guid]::NewGuid().ToString('N'))
$scriptDir=Join-Path $root 'bootstrap with spaces'
$other=Join-Path $root 'other working directory'
New-Item -ItemType Directory -Path $scriptDir,$other | Out-Null
try {
    $source=Join-Path (Split-Path -Parent $PSScriptRoot) 'BM-Tools.ps1'
    $script=Join-Path $scriptDir 'BM-Tools.ps1'
    Copy-Item -LiteralPath $source -Destination $script
    Push-Location $other
    try {
        $expected=Join-Path $scriptDir 'InterceptorTGUI'
        $explicit=Join-Path $root 'custom root'
        foreach ($engine in @('powershell.exe','pwsh.exe')) {
            $actual=& $engine -NoProfile -ExecutionPolicy Bypass -File $script -Mode ResolveRoot
            if ($LASTEXITCODE -ne 0 -or $actual -cne $expected) {
                throw "$engine default root mismatch: expected '$expected', got '$actual'"
            }
            $actual=& $engine -NoProfile -ExecutionPolicy Bypass -File $script -Mode ResolveRoot -Root $explicit
            if ($LASTEXITCODE -ne 0 -or $actual -cne $explicit) {
                throw "$engine explicit root mismatch: expected '$explicit', got '$actual'"
            }
        }
        if (Test-Path -LiteralPath $expected) { throw 'ResolveRoot must not create directories.' }
    } finally { Pop-Location }
} finally { Remove-Item -LiteralPath $root -Recurse -Force }
Write-Host 'Bootstrap path smoke test passed on Windows PowerShell 5.1 and PowerShell 7.'
