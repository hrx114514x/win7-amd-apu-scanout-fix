[CmdletBinding()]
param(
    [string] $WslDistro = 'Ubuntu-24.04'
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
$build = Join-Path $repo 'build'
$dist = Join-Path $repo 'dist'
$spec = Join-Path $build 'packaging'
$work = Join-Path $build 'pyinstaller'
New-Item -ItemType Directory -Path $build,$dist,$spec,$work -Force | Out-Null

$fullRepo = [IO.Path]::GetFullPath($repo)
if ($fullRepo -notmatch '^([A-Za-z]):\\(.*)$') {
    throw 'The repository must be on a Windows drive that is mounted by WSL.'
}
$linuxRepo = "/mnt/$($Matches[1].ToLower())/$($Matches[2].Replace('\', '/'))"
$command = @"
set -e
cd '$linuxRepo'
as --64 --defsym MIN_ALLOCATION_SIZE=0x400000 --defsym MAX_ALLOCATION_SIZE=0x2000000 --defsym LOCAL_SEGMENT_ID=1 --defsym LOCAL_SEGMENT_MASK=0x1 --defsym SOURCE_SEGMENT_MASK=0x4 src/aero_local_segment_hooks.S -o build/aero_local_segment_hooks.o
ld -Ttext=0 -e 0 --oformat=binary -o build/aero_local_segment_hooks.bin build/aero_local_segment_hooks.o
"@
wsl.exe -d $WslDistro -- bash -lc $command
if ($LASTEXITCODE -ne 0) { throw 'Hook build failed.' }

$hook = Join-Path $build 'aero_local_segment_hooks.bin'
if ((Get-Item -LiteralPath $hook).Length -ne 0x2000) {
    throw 'Hook blob has an unexpected size.'
}

python.exe -m PyInstaller `
    --noconfirm `
    --clean `
    --onefile `
    --noconsole `
    --name Win7-AMD-APU-Patch-Builder `
    --paths (Join-Path $repo 'src') `
    --add-data "$hook;." `
    --specpath $spec `
    --workpath $work `
    --distpath $dist `
    (Join-Path $repo 'src\gui_patcher.py')
if ($LASTEXITCODE -ne 0) { throw 'Portable GUI build failed.' }

$output = Join-Path $dist 'Win7-AMD-APU-Patch-Builder.exe'
Get-FileHash -LiteralPath $output -Algorithm SHA256
