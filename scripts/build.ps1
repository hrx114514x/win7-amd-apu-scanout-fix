[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $SourceDriver,
    [Parameter(Mandatory)] [string] $OutputDriver,
    [UInt64] $MinAllocationSize = 0x400000,
    [UInt64] $MaxAllocationSize = 0x2000000,
    [UInt32] $LocalSegmentId = 1,
    [UInt32] $LocalSegmentMask = 0x1,
    [UInt32] $SourceSegmentMask = 0x4,
    [string] $WslDistro = 'Ubuntu-24.04',
    [switch] $NoPreserveFirmwareEdp
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
$build = Join-Path $repo 'build'
New-Item -ItemType Directory -Path $build -Force | Out-Null

$fullRepo = [IO.Path]::GetFullPath($repo)
if ($fullRepo -notmatch '^([A-Za-z]):\\(.*)$') {
    throw 'The repository must be on a Windows drive that is mounted by WSL.'
}
$linuxRepo = "/mnt/$($Matches[1].ToLower())/$($Matches[2].Replace('\', '/'))"
$asArgs = @(
    "--defsym MIN_ALLOCATION_SIZE=$MinAllocationSize",
    "--defsym MAX_ALLOCATION_SIZE=$MaxAllocationSize",
    "--defsym LOCAL_SEGMENT_ID=$LocalSegmentId",
    "--defsym LOCAL_SEGMENT_MASK=$LocalSegmentMask",
    "--defsym SOURCE_SEGMENT_MASK=$SourceSegmentMask"
) -join ' '
$command = @"
set -e
cd '$linuxRepo'
as --64 $asArgs src/aero_local_segment_hooks.S -o build/aero_local_segment_hooks.o
ld -Ttext=0 -e 0 --oformat=binary -o build/aero_local_segment_hooks.bin build/aero_local_segment_hooks.o
"@
wsl.exe -d $WslDistro -- bash -lc $command
if ($LASTEXITCODE -ne 0) { throw 'Hook build failed.' }
$hookBlob = Join-Path $build 'aero_local_segment_hooks.bin'
if ((Get-Item -LiteralPath $hookBlob).Length -ne 0x2000) {
    throw 'Hook blob has an unexpected size.'
}

$patchArgs = @(
    (Join-Path $repo 'src\patch_driver.py'),
    (Resolve-Path $SourceDriver).Path,
    $hookBlob,
    [IO.Path]::GetFullPath($OutputDriver)
)
if ($NoPreserveFirmwareEdp) { $patchArgs += '--no-preserve-firmware-edp' }
python.exe @patchArgs
if ($LASTEXITCODE -ne 0) { throw 'Driver patch failed.' }

Get-FileHash -LiteralPath ([IO.Path]::GetFullPath($OutputDriver)) -Algorithm SHA256
