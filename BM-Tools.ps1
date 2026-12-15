# Windows PowerShell 5.1 / PowerShell 7. No .NET SDK required.
[CmdletBinding()]
param(
    [ValidateSet('Update','Check','Start','ResolveRoot')][string]$Mode='Update',
    [string]$Root,
    [string]$Interfaces,
    [ValidateRange(1024,65535)][int]$Port=5000,
    [switch]$EnableActions,
    [switch]$ImportLegacyKeys,
    [switch]$Start
)
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
if ($env:OS -ne 'Windows_NT' -or ![Environment]::Is64BitOperatingSystem) { throw 'Windows x64 is required.' }
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
# Resolve the default after parameter binding; Windows PowerShell 5.1 can
# expose an empty PSScriptRoot when evaluating parameter defaults.
if ([string]::IsNullOrWhiteSpace($Root)) {
    $scriptDirectory=$PSScriptRoot
    if ([string]::IsNullOrWhiteSpace($scriptDirectory) -and $PSCommandPath) {
        $scriptDirectory=[IO.Path]::GetDirectoryName($PSCommandPath)
    }
    if ([string]::IsNullOrWhiteSpace($scriptDirectory) -and $MyInvocation.MyCommand.Path) {
        $scriptDirectory=[IO.Path]::GetDirectoryName($MyInvocation.MyCommand.Path)
    }
    if ([string]::IsNullOrWhiteSpace($scriptDirectory)) { throw 'Cannot determine the bootstrap script directory. Specify -Root explicitly.' }
    $Root=Join-Path $scriptDirectory 'InterceptorTGUI'
}
$Root=[IO.Path]::GetFullPath($Root).TrimEnd('\')
if ($Root -eq [IO.Path]::GetPathRoot($Root+'\').TrimEnd('\')) { throw 'Use a dedicated installation directory.' }
function Assert-Regular([string]$path) {
    $p=[IO.Path]::GetFullPath($path)
    while ($p) {
        $item=Get-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue
        if ($item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "Reparse point: $p" }
        $p=Split-Path -Parent $p
    }
}
Assert-Regular $Root
if ($Mode -eq 'ResolveRoot') { Write-Output $Root; return }
$settings=Join-Path $Root 'app/data/settings.json'
$manifest=Join-Path $Root 'app/release-manifest.json'
function Launch {
    if (!(Test-Path -LiteralPath $settings -PathType Leaf)) { throw 'Install InterceptorTGUI first.' }
    $config=Get-Content -LiteralPath $settings -Raw | ConvertFrom-Json
    $url="http://127.0.0.1:$($config.port)/"
    if (!(Get-Process -Name InterceptorTGUI -ErrorAction SilentlyContinue)) {
        Start-Process -FilePath (Join-Path $Root 'Start.cmd') -WorkingDirectory $Root
    }
    for ($i=0;$i -lt 30;$i++) {
        try {
            $r=Invoke-WebRequest -UseBasicParsing -Uri $url -TimeoutSec 2
            if ($r.StatusCode -eq 200 -and $r.Content -match 'Interceptor') { Start-Process $url; return }
        } catch {}
        Start-Sleep -Milliseconds 500
    }
    Write-Warning "Dashboard not ready. Check the host console and open $url manually."
}
if ($Mode -eq 'Start') { Launch; return }
$headers=@{'User-Agent'='BM-Tools-bootstrap';Accept='application/vnd.github+json'}
$repo='Dominig12/InterceptorTGUI'
$release=Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases/latest" -Headers $headers -TimeoutSec 60
if ($release.draft -or $release.prerelease -or $release.tag_name -notmatch '^v(\d+\.\d+\.\d+)$') { throw 'No supported stable InterceptorTGUI release.' }
$version=$Matches[1]
$name="InterceptorTGUI-$version-win-x64.zip"
$names=@($release.assets | ForEach-Object {$_.name})
if ($names -notcontains $name -or $names -notcontains "$name.sha256") { throw 'Release package or checksum missing.' }
$installed=$null
if (Test-Path -LiteralPath $manifest -PathType Leaf) { $installed=(Get-Content -LiteralPath $manifest -Raw | ConvertFrom-Json).version }
Write-Host "InterceptorTGUI: installed=$installed available=$version"
if ($Mode -eq 'Check') {
    if ([version]$version -lt [version]'1.0.18') { Write-Warning 'The Services dashboard requires InterceptorTGUI 1.0.18 or newer.' }
    return
}
if ([version]$version -lt [version]'1.0.18') { throw 'No stable InterceptorTGUI release with the Services dashboard is published yet (requires 1.0.18+).' }
if ($installed -and [version]$installed -ge [version]$version) { Write-Host 'Already current.'; if($Start){Launch}; return }
if (Get-Process -Name InterceptorTGUI,Interceptor.Recorder -ErrorAction SilentlyContinue) { throw 'Stop InterceptorTGUI and close its tray first. Then run Update.cmd.' }
function Request-InterfaceAccess([bool]$ActionsRequested) {
    $choices=@(
        @{Name='Gps';Label='GPS tracking'},
        @{Name='Telesci';Label='Telescience'},
        @{Name='ArcadeTetris';Label='Arcade Tetris'},
        @{Name='NtosTetris';Label='NTOS Tetris'},
        @{Name='ProblemComputer';Label='Problem Computer'},
        @{Name='ChemDispenser';Label='Chemistry dispenser'}
    )
    Write-Host ''
    Write-Host 'Select only interfaces explicitly authorized by the server operator.'
    Write-Host 'Enter numbers separated by commas. Enter alone cancels.'
    for ($i=0;$i -lt $choices.Count;$i++) {
        Write-Host ('  {0}. {1} ({2})' -f ($i+1),$choices[$i].Label,$choices[$i].Name)
    }
    while ($true) {
        $answer=Read-Host 'Select interfaces'
        if ([string]::IsNullOrWhiteSpace($answer)) { return $null }
        $parts=@($answer.Split(',') | ForEach-Object {$_.Trim()})
        if (@($parts | Where-Object { $_ -notmatch '^[1-6]$' }).Count -ne 0) {
            Write-Host 'Invalid selection. Use numbers 1-6 separated by commas.' -ForegroundColor Yellow
            continue
        }
        $names=@($parts | Select-Object -Unique | ForEach-Object {$choices[([int]$_)-1].Name})
        Write-Host ('Selected: '+($names -join ', '))
        $confirm=Read-Host 'Confirm you have permission to access these interfaces? [y/N]'
        if ($confirm -notmatch '^(y|yes)$') {
            Write-Host 'Selection not authorized. Choose again or press Enter to cancel.'
            continue
        }
        $actions=$ActionsRequested
        if (!$actions) {
            $actions=(Read-Host 'Also enable authorized action access (write/control)? [y/N]') -match '^(y|yes)$'
        }
        return [pscustomobject]@{Interfaces=($names -join ',');EnableActions=[bool]$actions}
    }
}

$fresh=!(Test-Path -LiteralPath $settings -PathType Leaf)
if ($fresh) {
    if ($installed -or ((Test-Path -LiteralPath $Root) -and @(Get-ChildItem -LiteralPath $Root -Force).Count)) { throw 'Existing incomplete or unmanaged installation. Use a new dedicated directory or recover the old installation.' }
    if ([string]::IsNullOrWhiteSpace($Interfaces)) {
        $access=Request-InterfaceAccess $EnableActions.IsPresent
        if ($null -eq $access) { Write-Host 'Installation cancelled. No permissions changed.'; return }
        $Interfaces=$access.Interfaces
        $EnableActions=$access.EnableActions
    }
} elseif ($Interfaces -or $EnableActions -or $ImportLegacyKeys) {
    throw 'Existing settings are preserved. Change authorization using the InterceptorTGUI settings UI.'
}
$stage=Join-Path ([IO.Path]::GetTempPath()) ('BM-Tools-'+[Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stage | Out-Null
try {
    $zip=Join-Path $stage $name
    $sum="$zip.sha256"
    $url="https://github.com/$repo/releases/download/$($release.tag_name)/$name"
    Invoke-WebRequest -UseBasicParsing -Uri ($url+'.sha256') -OutFile $sum -TimeoutSec 60
    Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $zip -TimeoutSec 600
    $hash=(Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLowerInvariant()
    $parts=@((Get-Content -LiteralPath $sum -Raw).Trim() -split '\s+')
    if ($parts.Count -ne 2 -or $parts[0] -ne $hash -or $parts[1] -cne $name) { throw 'SHA-256 verification failed.' }
    if ($fresh) {
        $installer=Join-Path $stage 'install.ps1'
        Invoke-WebRequest -UseBasicParsing -Uri "https://raw.githubusercontent.com/$repo/$($release.tag_name)/tools/install.ps1" -OutFile $installer -TimeoutSec 60
        New-Item -ItemType Directory -Path $Root -Force | Out-Null
        Push-Location $Root
        try { & $installer -Interfaces $Interfaces -Port $Port -EnableActions:$EnableActions -ImportLegacyKeys:$ImportLegacyKeys -ArchivePath $zip -ChecksumPath $sum }
        finally { Pop-Location }
    } else {
        & (Join-Path $Root 'app/update.ps1') -ArchivePath $zip -ChecksumPath $sum
    }
} finally { Remove-Item -LiteralPath $stage -Recurse -Force }
Write-Host 'Host ready. Open Services in the dashboard to install or update all tools.'
if ($Start) { Launch }
