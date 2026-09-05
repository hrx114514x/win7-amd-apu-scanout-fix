[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string] $BaseInstaller,
    [Parameter(Mandatory = $true)][string] $SignedDriver,
    [ValidatePattern('^\d+\.\d+\.\d+$')][string] $Version = '1.0.0',
    [switch] $UseProvidedSignedDriver
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
$buildRoot = Join-Path $repo ('build\normal-installer-v' + $Version + '-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
$stage = Join-Path $buildRoot 'stage'
$tools = Join-Path $repo 'build\packaging-tools'
$sdkArchive = Join-Path $tools 'lzma2602.7z'
$sdkRoot = Join-Path $tools 'lzma2602'
$sfx = Join-Path $sdkRoot 'bin\7zS2.sfx'
$archive = Join-Path $buildRoot 'payload.7z'
$config = Join-Path $buildRoot 'sfx-config.txt'
$dist = Join-Path $repo 'dist'
$output = Join-Path $dist "Win7-AMD-APU-Fix-v$Version.exe"
$expectedBase = 'B7CE623131817904341FFC86F13265DFD0B98165062F19452F95812F5F1EBFB6'
$expectedSigned = '76A43F0416918EE1C57A9A34EDD5FE527FE8C746B108D2E264259A7D91FCFC36'
$sevenZip = 'C:\Program Files\7-Zip\7z.exe'

if ((Get-FileHash -LiteralPath $BaseInstaller -Algorithm SHA256).Hash -ne $expectedBase) {
    throw 'Unexpected Radeon iCafe base installer.'
}
if (-not (Test-Path -LiteralPath $SignedDriver -PathType Leaf)) {
    throw 'Signed driver payload is missing.'
}
# Explicit release-owner override: package the supplied signed SYS unchanged.
# This switch does not verify its signature or change the bundled base installer.
if (-not $UseProvidedSignedDriver -and (Get-FileHash -LiteralPath $SignedDriver -Algorithm SHA256).Hash -ne $expectedSigned) {
    throw 'Unexpected signed amdkmdag.sys.'
}
if (-not (Test-Path -LiteralPath $sevenZip)) {
    throw '7-Zip is required to build the release installer.'
}

New-Item -ItemType Directory -Path $buildRoot,$stage,$tools,$dist -Force | Out-Null

if (-not (Test-Path -LiteralPath $sfx)) {
    Invoke-WebRequest -UseBasicParsing 'https://www.7-zip.org/a/lzma2602.7z' -OutFile $sdkArchive
    & $sevenZip x -y "-o$sdkRoot" $sdkArchive | Out-Null
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $sfx)) {
        throw 'Unable to prepare the official 7-Zip SFX module.'
    }
}

$files = @(
    @{ Source = $BaseInstaller; Name = 'Radeon-iCafe-21.11.1-Win7-64Bit-APU.exe' },
    @{ Source = $SignedDriver; Name = 'amdkmdag.sys' },
    @{ Source = (Join-Path $repo 'installer\install.cmd'); Name = 'install.cmd' },
    @{ Source = (Join-Path $repo 'installer\install-elevated.cmd'); Name = 'install-elevated.cmd' },
    @{ Source = (Join-Path $repo 'installer\schedule-replace.ps1'); Name = 'schedule-replace.ps1' },
    @{ Source = 'C:\Program Files\7-Zip\7z.exe'; Name = '7z.exe' },
    @{ Source = 'C:\Program Files\7-Zip\7z.dll'; Name = '7z.dll' }
)
foreach ($file in $files) {
    Copy-Item -LiteralPath $file.Source -Destination (Join-Path $stage $file.Name) -Force
}

if (Test-Path -LiteralPath $archive) {
    Remove-Item -LiteralPath $archive -Force
}
& $sevenZip a -t7z -mx=1 -m0=LZMA2:d=4m -mmt=on $archive (Join-Path $stage '*') | Out-Null
if ($LASTEXITCODE -ne 0) {
    throw 'Unable to create the installer payload.'
}

$sfxConfig = @'
;!@Install@!UTF-8!
Title="Win7 AMD APU Display Driver"
GUIMode="1"
RunProgram="install.cmd"
;!@InstallEnd@!
'@
[IO.File]::WriteAllText($config, $sfxConfig, (New-Object Text.UTF8Encoding($false)))

if (Test-Path -LiteralPath $output) {
    throw 'Output already exists. Preserve it and choose a new release version.'
}
$destination = [IO.File]::Open($output, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write)
try {
    foreach ($part in @($sfx, $config, $archive)) {
        $source = [IO.File]::OpenRead($part)
        try {
            $source.CopyTo($destination)
        }
        finally {
            $source.Close()
        }
    }
}
finally {
    $destination.Close()
}

Get-Item -LiteralPath $output | Select-Object FullName,Length
Get-FileHash -LiteralPath $output -Algorithm SHA256
