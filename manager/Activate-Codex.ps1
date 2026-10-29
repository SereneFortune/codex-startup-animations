[CmdletBinding()]
param([switch]$Restart, [switch]$SkipAnimation)
$ErrorActionPreference = 'Stop'
try {
    $configPath = Join-Path $PSScriptRoot 'activation-config.json'
    if (!(Test-Path -LiteralPath $configPath -PathType Leaf)) { throw 'Missing activation-config.json; reinstall the animation launcher.' }
    $settings = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ([string]::IsNullOrWhiteSpace($settings.badgeRoot)) { throw 'Badge installation directory is not configured.' }
    $badge = (Resolve-Path -LiteralPath $settings.badgeRoot).Path
    $manager = Join-Path $badge 'manage-windows.ps1'
    $bridge = Join-Path $badge 'bridge.cjs'
    if (!(Test-Path -LiteralPath $manager -PathType Leaf) -or !(Test-Path -LiteralPath $bridge -PathType Leaf)) { throw 'The configured Codex Usage Badge installation is incomplete.' }
    $env:LOCALAPPDATA = Split-Path -Parent $badge
    . $manager -Action Functions
    Initialize-Context
    if ($script:InstallRoot -ine $badge) { throw 'The badge directory must be named CodexUsageBadge.' }
    foreach ($function in @('Resolve-Configuration','Read-Json','Start-Worker','Get-DebugPages','Invoke-Hidden')) {
        if (!(Get-Command -Name $function -CommandType Function -ErrorAction SilentlyContinue)) { throw "Unsupported badge installation: $function is unavailable." }
    }
    $config = Resolve-Configuration (Read-Json $script:ConfigPath) $null
    if ($config.Port -ne 39222) { throw 'This launcher requires the badge debugging port 39222.' }
    Start-Worker
    if (@(Get-DebugPages).Count -eq 0) {
        $name = [IO.Path]::GetFileName($config.AppExe)
        $running = @(Get-CimInstance Win32_Process | Where-Object { ($_.ExecutablePath -ieq $config.AppExe -or (!$_.ExecutablePath -and $_.Name -ieq $name)) -and $_.CommandLine -notmatch ' --type=' })
        if ($running.Count) {
            Start-Sleep -Seconds 4
            if (@(Get-DebugPages).Count -eq 0) { throw 'Codex is already running without the badge debugging connection. Exit Codex completely and start it again; no process was terminated.' }
        }
        if (@(Get-DebugPages).Count -eq 0) {
        $package = Get-AppxPackage | Where-Object { $_.InstallLocation -and $config.AppExe.StartsWith($_.InstallLocation + '\', [StringComparison]::OrdinalIgnoreCase) } | Select-Object -First 1
        $flags = '--remote-debugging-address=127.0.0.1 --remote-debugging-port=39222'
        if ($package) {
            $manifest = Get-AppxPackageManifest -Package $package.PackageFullName
            $application = $manifest.Package.Applications.Application | Where-Object { [IO.Path]::GetFullPath((Join-Path $package.InstallLocation $_.Executable)) -ieq $config.AppExe } | Select-Object -First 1
            if (!$application) { throw 'Cannot resolve the installed Codex app identity.' }
            Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace CodexAnimation {
    [ComImport, Guid("45BA127D-10A8-46EA-8AB7-56EA9078943C")] class ActivationManager {}
    [ComImport, Guid("2E941141-7F97-4756-BA1D-9DECDE894A3D"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IActivationManager {
        [PreserveSig] int ActivateApplication([MarshalAs(UnmanagedType.LPWStr)] string id, [MarshalAs(UnmanagedType.LPWStr)] string args, uint options, out uint pid);
    }
    public static class Activation {
        public static void Start(string id, string args) {
            object manager = new ActivationManager();
            try { uint pid; int result = ((IActivationManager)manager).ActivateApplication(id, args, 2, out pid); if (result < 0) Marshal.ThrowExceptionForHR(result); }
            finally { Marshal.ReleaseComObject(manager); }
        }
    }
}
'@
            [CodexAnimation.Activation]::Start(($package.PackageFamilyName + '!' + $application.Id), $flags)
        } else {
            Start-Process -FilePath $config.AppExe -ArgumentList $flags | Out-Null
        }
        }
    }
    $deadline = [DateTime]::UtcNow.AddSeconds(70)
    do {
        Start-Sleep -Seconds 2
        try {
            $status = (Invoke-Hidden $config.NodeExe @($bridge, 'status')) | ConvertFrom-Json
            $ready = @($status.windows | ForEach-Object { $_ | ConvertFrom-Json } | Where-Object { $_.quota -and $_.folderColors -and $_.threadTokens }).Count -gt 0
            if ($ready) { Write-Output 'Codex and badge components are ready.'; exit 0 }
        } catch { $lastError = $_.Exception.Message }
    } while ([DateTime]::UtcNow -lt $deadline)
    throw "Badge components did not load before timeout. $lastError"
} catch {
    Write-Error $_.Exception.Message
    exit 1
}
