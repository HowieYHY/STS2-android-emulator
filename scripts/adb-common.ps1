# adb writes progress to stderr; Windows PowerShell 5.1 turns that into an error under "Stop",
# so run it with "Continue" and judge success by the exit code only.
# No named parameters on purpose: PowerShell binds any unambiguous prefix (-a, -al, ...) to a named parameter, which
# would swallow adb's own "-a" (e.g. am start -a ...). Everything arrives in $args untouched.
function Invoke-Adb {
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    try {
        # Device discovery is server-wide and must work before a serial is selected.
        if ($args.Count -eq 1 -and $args[0] -eq "devices") {
            & $Adb devices 2>&1 | ForEach-Object { "$_" }
        } else {
            if ([string]::IsNullOrWhiteSpace($Serial)) { throw "No target device selected. Pass -Serial <serial>." }
            & $Adb -s $Serial @args 2>&1 | ForEach-Object { "$_" }
        }
    } finally { $ErrorActionPreference = $prev }
    if (-not $script:AdbAllowFailure -and $LASTEXITCODE -ne 0) { throw "adb $($args -join ' ') failed (exit $LASTEXITCODE)" }
}

# Same as Invoke-Adb but a non-zero exit is not an error (the caller checks $LASTEXITCODE itself).
function Invoke-AdbAllowFail {
    $script:AdbAllowFailure = $true
    try { Invoke-Adb @args } finally { $script:AdbAllowFailure = $false }
}

function Resolve-AdbSerial {
    param([string]$Serial)
    if (-not [string]::IsNullOrWhiteSpace($Serial)) { return $Serial }
    $devices = @(Invoke-Adb devices | Where-Object { $_ -match '^\S+\t' })
    if ($devices.Count -ne 1 -or $devices[0] -notmatch '\tdevice$') {
        $listed = if ($devices.Count) { $devices -join ', ' } else { '(none)' }
        throw "Expected exactly one attached, ready device. Devices (serial and state): $listed. Pass -Serial <serial> to select a device; it must be online and authorized."
    }
    return ($devices[0] -split '\s+')[0]
}
