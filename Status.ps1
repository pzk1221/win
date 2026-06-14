$installDirectory = Join-Path $env:LOCALAPPDATA "TaskbarTransparencyGuard"
$installedGuard = Join-Path $installDirectory "TaskbarTransparencyGuard.ps1"
$pidPath = Join-Path $installDirectory "guard.pid"
$startupDirectory = [Environment]::GetFolderPath("Startup")
$shortcutPath = Join-Path $startupDirectory "Taskbar Transparency Guard.lnk"
$guardPid = $null
$process = $null
if (Test-Path -LiteralPath $pidPath) {
    $rawPid = Get-Content -LiteralPath $pidPath -ErrorAction SilentlyContinue
    if ($rawPid -match "^\d+$") {
        $guardPid = [int]$rawPid
        $process = Get-Process -Id $guardPid -ErrorAction SilentlyContinue
    }
}
$value = (Get-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize").ColorPrevalence

[pscustomobject]@{
    Installed = Test-Path -LiteralPath $installedGuard
    StartupEnabled = Test-Path -LiteralPath $shortcutPath
    Running = [bool]$process
    ProcessId = $guardPid
    ColorPrevalence = $value
    Healthy = ((Test-Path -LiteralPath $installedGuard) -and
        (Test-Path -LiteralPath $shortcutPath) -and
        [bool]$process -and
        $value -eq 0)
} | Format-List
