param(
    [Parameter(Mandatory = $true)][string] $Source,
    [Parameter(Mandatory = $true)][string] $Destination
)

$ErrorActionPreference = 'Stop'
$sourcePath = [IO.Path]::GetFullPath($Source)
$destinationPath = [IO.Path]::GetFullPath($Destination)
if (-not [IO.File]::Exists($sourcePath)) {
    throw 'Signed driver payload is missing.'
}

$keyPath = 'SYSTEM\CurrentControlSet\Control\Session Manager'
$key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($keyPath, $true)
if ($null -eq $key) {
    throw 'Unable to open Session Manager registry key.'
}

try {
    $valueName = 'PendingFileRenameOperations'
    $existing = $key.GetValue(
        $valueName,
        [string[]]@(),
        [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames
    )
    $sourceNative = '\??\' + $sourcePath
    $destinationNative = '!\??\' + $destinationPath
    $targetNative = '\??\' + $destinationPath
    $result = New-Object 'System.Collections.Generic.List[string]'

    for ($index = 0; $index -lt $existing.Count; $index += 2) {
        $oldSource = [string]$existing[$index]
        $oldDestination = ''
        if (($index + 1) -lt $existing.Count) {
            $oldDestination = [string]$existing[$index + 1]
        }
        if ($oldDestination.TrimStart('!') -ieq $targetNative) {
            continue
        }
        $result.Add($oldSource)
        $result.Add($oldDestination)
    }

    $result.Add($sourceNative)
    $result.Add($destinationNative)
    $key.SetValue(
        $valueName,
        $result.ToArray(),
        [Microsoft.Win32.RegistryValueKind]::MultiString
    )
}
finally {
    $key.Close()
}
