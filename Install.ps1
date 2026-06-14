$ErrorActionPreference = "Stop"

$installDirectory = Join-Path $env:LOCALAPPDATA "TaskbarTransparencyGuard"
$sourceGuard = Join-Path $PSScriptRoot "TaskbarTransparencyGuard.ps1"
$installedGuard = Join-Path $installDirectory "TaskbarTransparencyGuard.ps1"
$pidPath = Join-Path $installDirectory "guard.pid"
$startupDirectory = [Environment]::GetFolderPath("Startup")
$shortcutPath = Join-Path $startupDirectory "Taskbar Transparency Guard.lnk"

New-Item -ItemType Directory -Force -Path $installDirectory | Out-Null
Copy-Item -LiteralPath $sourceGuard -Destination $installedGuard -Force

$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut($shortcutPath)
$shortcut.TargetPath = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$shortcut.Arguments = "-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$installedGuard`""
$shortcut.WorkingDirectory = $installDirectory
$shortcut.WindowStyle = 7
$shortcut.Description = "Keeps the Windows taskbar accent color disabled."
$shortcut.Save()

if (Test-Path -LiteralPath $pidPath) {
    $oldPid = Get-Content -LiteralPath $pidPath -ErrorAction SilentlyContinue
    if ($oldPid -match "^\d+$") {
        Stop-Process -Id ([int]$oldPid) -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 500
    }
}

Start-Process `
    -FilePath "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" `
    -ArgumentList "-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$installedGuard`"" `
    -WindowStyle Hidden

Start-Sleep -Seconds 2

$running = $false
if (Test-Path -LiteralPath $pidPath) {
    $newPid = Get-Content -LiteralPath $pidPath -ErrorAction SilentlyContinue
    if ($newPid -match "^\d+$") {
        $running = [bool](Get-Process -Id ([int]$newPid) -ErrorAction SilentlyContinue)
    }
}

if (-not $running) {
    throw "Taskbar Transparency Guard did not remain running. Run TaskbarTransparencyGuard.ps1 -Foreground to inspect the error."
}

Write-Host "Taskbar Transparency Guard installed and started."
Write-Host "Installed file: $installedGuard"
Write-Host "Startup shortcut: $shortcutPath"
