param(
    [switch]$Foreground
)

$ErrorActionPreference = "Stop"

$logDirectory = Join-Path $env:LOCALAPPDATA "TaskbarTransparencyGuard"
$logPath = Join-Path $logDirectory "guard.log"
$lockPath = Join-Path $logDirectory "guard.lock"
$pidPath = Join-Path $logDirectory "guard.pid"
New-Item -ItemType Directory -Force -Path $logDirectory | Out-Null

try {
    $lockStream = [System.IO.File]::Open(
        $lockPath,
        [System.IO.FileMode]::OpenOrCreate,
        [System.IO.FileAccess]::ReadWrite,
        [System.IO.FileShare]::None)
} catch [System.IO.IOException] {
    exit 0
}

Set-Content -LiteralPath $pidPath -Value $PID -Encoding ASCII

function Write-GuardLog {
    param([string]$Message)

    $line = "{0:yyyy-MM-dd HH:mm:ss.fff} {1}" -f (Get-Date), $Message
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
    if ($Foreground) {
        Write-Host $line
    }
}

$source = @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using Microsoft.Win32;
using Microsoft.Win32.SafeHandles;

public sealed class TaskbarAccentGuard : IDisposable
{
    private const int KEY_QUERY_VALUE = 0x0001;
    private const int KEY_SET_VALUE = 0x0002;
    private const int KEY_NOTIFY = 0x0010;
    private const int REG_NOTIFY_CHANGE_LAST_SET = 0x00000004;
    private const uint WM_SETTINGCHANGE = 0x001A;
    private const uint SMTO_ABORTIFHUNG = 0x0002;
    private static readonly IntPtr HWND_BROADCAST = new IntPtr(0xffff);

    private readonly RegistryKey key;

    [DllImport("advapi32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern int RegOpenKeyEx(
        UIntPtr hKey,
        string subKey,
        int options,
        int desiredAccess,
        out IntPtr result);

    [DllImport("advapi32.dll", SetLastError = true)]
    private static extern int RegNotifyChangeKeyValue(
        SafeRegistryHandle key,
        bool watchSubtree,
        int notifyFilter,
        IntPtr eventHandle,
        bool asynchronous);

    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern IntPtr SendMessageTimeout(
        IntPtr window,
        uint message,
        UIntPtr wParam,
        string lParam,
        uint flags,
        uint timeout,
        out UIntPtr result);

    public TaskbarAccentGuard()
    {
        IntPtr handle;
        int result = RegOpenKeyEx(
            new UIntPtr(0x80000001u),
            @"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize",
            0,
            KEY_QUERY_VALUE | KEY_SET_VALUE | KEY_NOTIFY,
            out handle);

        if (result != 0)
        {
            throw new Win32Exception(result);
        }

        key = RegistryKey.FromHandle(new SafeRegistryHandle(handle, true), RegistryView.Default);
    }

    public bool Enforce()
    {
        object raw = key.GetValue("ColorPrevalence", 0);
        int current = Convert.ToInt32(raw);
        if (current == 0)
        {
            return false;
        }

        key.SetValue("ColorPrevalence", 0, RegistryValueKind.DWord);
        key.Flush();

        UIntPtr ignored;
        SendMessageTimeout(
            HWND_BROADCAST,
            WM_SETTINGCHANGE,
            UIntPtr.Zero,
            "ImmersiveColorSet",
            SMTO_ABORTIFHUNG,
            1000,
            out ignored);

        return true;
    }

    public void WaitForChange()
    {
        int result = RegNotifyChangeKeyValue(
            key.Handle,
            false,
            REG_NOTIFY_CHANGE_LAST_SET,
            IntPtr.Zero,
            false);

        if (result != 0)
        {
            throw new Win32Exception(result);
        }
    }

    public void Dispose()
    {
        key.Dispose();
    }
}
'@

try {
    Add-Type -TypeDefinition $source -Language CSharp
} catch {
    Write-GuardLog "Failed to load native watcher: $($_.Exception.Message)"
    exit 1
}

Write-GuardLog "Guard started. PID=$PID"

while ($true) {
    try {
        $guard = New-Object TaskbarAccentGuard
        try {
            if ($guard.Enforce()) {
                Write-GuardLog "ColorPrevalence corrected to 0."
            }

            while ($true) {
                $guard.WaitForChange()
                if ($guard.Enforce()) {
                    Write-GuardLog "ColorPrevalence corrected to 0 after registry change."
                }
            }
        } finally {
            $guard.Dispose()
        }
    } catch {
        Write-GuardLog "Watcher error; reconnecting in 2 seconds: $($_.Exception.Message)"
        Start-Sleep -Seconds 2
    }
}
