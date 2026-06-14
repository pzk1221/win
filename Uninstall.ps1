$ErrorActionPreference = "Stop"

$installDirectory = Join-Path $env:LOCALAPPDATA "TaskbarTransparencyGuard"
$pidPath = Join-Path $installDirectory "guard.pid"
$startupDirectory = [Environment]::GetFolderPath("Startup")
$shortcutPath = Join-Path $startupDirectory "Taskbar Transparency Guard.lnk"

if (Test-Path -LiteralPath $pidPath) {
    $guardPid = Get-Content -LiteralPath $pidPath -ErrorAction SilentlyContinue
    if ($guardPid -match "^\d+$") {
        Stop-Process -Id ([int]$guardPid) -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 500
    }
}

Remove-Item -LiteralPath $shortcutPath -Force -ErrorAction SilentlyContinue
Remove-Item -LiteralPath $installDirectory -Recurse -Force -ErrorAction SilentlyContinue

Write-Host "Taskbar Transparency Guard uninstalled."
