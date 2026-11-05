[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$Destination,
    [Parameter(Mandatory=$true)][string]$BadgeRoot,
    [Parameter(Mandatory=$true)][string]$WebView2Package,
    [Parameter(Mandatory=$true)][string]$Dsh86Source
)
$ErrorActionPreference = 'Stop'
if (![Environment]::Is64BitOperatingSystem -or ![Environment]::Is64BitProcess) { throw 'Use 64-bit Windows PowerShell.' }
$destinationPath = [IO.Path]::GetFullPath($Destination)
if (Test-Path -LiteralPath $destinationPath) { throw "Destination already exists: $destinationPath" }
if (!(Test-Path -LiteralPath (Split-Path -Parent $destinationPath) -PathType Container)) { throw 'The destination parent directory must already exist.' }
if ($env:CODEX_ANIMATION_ROOT -and [IO.Path]::GetFullPath($env:CODEX_ANIMATION_ROOT) -ine $destinationPath) { throw 'CODEX_ANIMATION_ROOT points to another installation. Clear it before installing.' }
$badge = (Resolve-Path -LiteralPath $BadgeRoot).Path
foreach ($name in @('agent.cjs','bridge.cjs','manage-windows.ps1','config.json')) {
    if (!(Test-Path -LiteralPath (Join-Path $badge $name) -PathType Leaf)) { throw "BadgeRoot is missing $name." }
}
if ([IO.Path]::GetFileName($badge) -ine 'CodexUsageBadge') { throw 'BadgeRoot must be named CodexUsageBadge.' }
$package = (Resolve-Path -LiteralPath $WebView2Package).Path
if (!(Test-Path -LiteralPath $package -PathType Leaf)) { throw 'WebView2Package must be the official Microsoft.Web.WebView2 NuGet package.' }
$upstream86 = (Resolve-Path -LiteralPath $Dsh86Source).Path
foreach ($required in @('lib\splash.js','lib\splash.css','assets')) {
    if (!(Test-Path -LiteralPath (Join-Path $upstream86 $required))) { throw "Dsh86Source is missing $required." }
}
$app = Get-AppxPackage -Name 'OpenAI.Codex' | Select-Object -First 1
if (!$app -or !$app.InstallLocation) { throw 'Install the Codex Windows app before installing this collection.' }
$compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (!(Test-Path -LiteralPath $compiler -PathType Leaf)) { throw '.NET Framework 4.8 compiler is required.' }
$runtimeRoots = @((Join-Path ${env:ProgramFiles(x86)} 'Microsoft\EdgeWebView\Application'), (Join-Path $env:ProgramFiles 'Microsoft\EdgeWebView\Application'), (Join-Path $env:LOCALAPPDATA 'Microsoft\EdgeWebView\Application'))
$runtimeFound = $false
foreach ($runtimeRoot in $runtimeRoots) {
    if (Test-Path -LiteralPath $runtimeRoot -PathType Container) {
        if (Get-ChildItem -LiteralPath $runtimeRoot -Directory | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'msedgewebview2.exe') -PathType Leaf }) { $runtimeFound = $true; break }
    }
}
if (!$runtimeFound) { throw 'Install Microsoft Edge WebView2 Runtime before installing this collection.' }
$startupKey = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Software\Microsoft\Windows\CurrentVersion\Run',$false)
if (!$startupKey) { throw 'Cannot open the current user startup registry key.' }
try { $watcher = $startupKey.GetValue('DragonCodexBootWatcher',$null) } finally { $startupKey.Dispose() }
if ($watcher) { throw 'An existing animation watcher is configured. Remove or migrate that installation before installing a second one.' }
if (@(Get-CimInstance Win32_Process -Filter "Name='DragonCodexBoot.exe'" | Where-Object { $_.CommandLine -match '(?:^|\s)--watch(?:\s|$)' }).Count) { throw 'An existing animation watcher is running. Stop it before installing a second one.' }
$sizes = @(16,20,24,30,32,36,40,44,48,60,64,72,80,96,256)
$assets = Join-Path $app.InstallLocation 'Assets'
$frames = @()
foreach ($size in $sizes) {
    $source = Join-Path $assets ("Square44x44Logo.targetsize-${size}_altform-lightunplated.png")
    if (!(Test-Path -LiteralPath $source -PathType Leaf)) { throw "Missing official transparent Codex icon size $size." }
    $frames += ,[IO.File]::ReadAllBytes($source)
}
$whiteLogo = Join-Path $assets 'Square44x44Logo.targetsize-256_altform-unplated.png'
if (!(Test-Path -LiteralPath $whiteLogo -PathType Leaf)) { throw 'Missing official light Codex icon.' }
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [IO.Compression.ZipFile]::OpenRead($package)
$sdkFiles = @('lib/net462/Microsoft.Web.WebView2.Core.dll','lib/net462/Microsoft.Web.WebView2.WinForms.dll','runtimes/win-x64/native/WebView2Loader.dll')
try {
    foreach ($name in $sdkFiles) { if (!$zip.GetEntry($name)) { throw "The WebView2 SDK package is missing $name." } }
    $repo = $PSScriptRoot
    foreach ($name in @('dragon-codex-boot','codex-dragon-boot','dsh-boot-suite','dsh-startup-screen','dsh-86-short','dsh-86-long')) {
        if (!(Test-Path -LiteralPath (Join-Path $repo "animations\$name\launcher.json") -PathType Leaf)) { throw "Missing animation source: $name" }
    }
    foreach ($name in @('Switch-Animation.ps1','Install-Manager.ps1','animation-manager.cjs','Activate-Codex.ps1')) {
        if (!(Test-Path -LiteralPath (Join-Path $repo "manager\$name") -PathType Leaf)) { throw "Missing manager source: $name" }
    }
    New-Item -ItemType Directory -Path $destinationPath | Out-Null
    foreach ($name in @('dragon-codex-boot','codex-dragon-boot','dsh-boot-suite','dsh-startup-screen','dsh-86-short','dsh-86-long')) {
        Copy-Item -LiteralPath (Join-Path $repo "animations\$name") -Destination (Join-Path $destinationPath $name) -Recurse
    }
    Copy-Item -LiteralPath (Join-Path $repo 'manager\Switch-Animation.ps1') -Destination $destinationPath
    Copy-Item -LiteralPath (Join-Path $repo 'manager\Activate-Codex.ps1') -Destination $destinationPath
    $activation = Join-Path $destinationPath 'Activate-Codex.ps1'
    [IO.File]::WriteAllText((Join-Path $destinationPath 'activation-config.json'), (@{badgeRoot=$badge} | ConvertTo-Json), [Text.UTF8Encoding]::new($false))
    foreach ($name in @('dragon-codex-boot','codex-dragon-boot','dsh-boot-suite','dsh-startup-screen','dsh-86-short','dsh-86-long')) {
        $configPath = Join-Path $destinationPath "$name\launcher.json"
        $config = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
        $config.ClientLauncherScript = $activation
        [IO.File]::WriteAllText($configPath, ($config | ConvertTo-Json -Depth 12), [Text.UTF8Encoding]::new($false))
    }
    foreach ($name in @('dsh-boot-suite','dsh-startup-screen','dsh-86-short','dsh-86-long')) {
        $hostRoot = Join-Path $destinationPath "$name\codex"
        $iconRoot = Join-Path $hostRoot 'assets'
        New-Item -ItemType Directory -Path $iconRoot -Force | Out-Null
        [IO.File]::WriteAllBytes((Join-Path $iconRoot 'logo.png'), $frames[-1])
        Copy-Item -LiteralPath $whiteLogo -Destination (Join-Path $iconRoot 'logo-white.png')
        $writer = [IO.BinaryWriter]::new([IO.File]::Create((Join-Path $iconRoot 'codex.ico')))
        try {
            $writer.Write([uint16]0); $writer.Write([uint16]1); $writer.Write([uint16]$sizes.Count)
            $offset = 6 + 16 * $sizes.Count
            for ($i=0; $i -lt $sizes.Count; $i++) {
                $dimension = if ($sizes[$i] -eq 256) { 0 } else { $sizes[$i] }
                $writer.Write([byte]$dimension); $writer.Write([byte]$dimension); $writer.Write([byte]0); $writer.Write([byte]0)
                $writer.Write([uint16]1); $writer.Write([uint16]32); $writer.Write([uint32]$frames[$i].Length); $writer.Write([uint32]$offset)
                $offset += $frames[$i].Length
            }
            foreach ($frame in $frames) { $writer.Write([byte[]]$frame) }
        } finally { $writer.Dispose() }
        foreach ($nameInPackage in $sdkFiles) {
            $entry = $zip.GetEntry($nameInPackage)
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, (Join-Path $hostRoot ([IO.Path]::GetFileName($nameInPackage))))
        }
        if ($name -in @('dsh-86-short','dsh-86-long')) {
            $variantRoot = Join-Path $destinationPath $name
            New-Item -ItemType Directory -Path (Join-Path $variantRoot 'lib') -Force | Out-Null
            Copy-Item -LiteralPath (Join-Path $upstream86 'lib\splash.css') -Destination (Join-Path $variantRoot 'lib\splash.css')
            Copy-Item -LiteralPath (Join-Path $upstream86 'lib\splash.js') -Destination (Join-Path $hostRoot 'splash-codex.js')
            Copy-Item -LiteralPath (Join-Path $upstream86 'assets') -Destination (Join-Path $variantRoot 'assets') -Recurse
        }
        & (Join-Path $hostRoot 'Build-Codex.ps1')
    }
} finally { $zip.Dispose() }
$icon = Join-Path $destinationPath 'dsh-startup-screen\codex\assets\codex.ico'
& (Join-Path $destinationPath 'codex-dragon-boot\scripts\build.ps1') -IconPath $icon
$shared = Join-Path $destinationPath 'codex-dragon-boot\build\DragonCodexBoot\DragonCodexBoot.exe'
foreach ($name in @('DragonCodexBoot.exe','dragon-codex-boot\DragonCodexBoot.exe','codex-dragon-boot\DragonCodexBoot.exe')) {
    Copy-Item -LiteralPath $shared -Destination (Join-Path $destinationPath $name)
}
$selected = Get-Content -LiteralPath (Join-Path $destinationPath 'dsh-startup-screen\launcher.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$selected.ExternalAnimationLauncher = Join-Path $destinationPath 'dsh-startup-screen\codex\CodexBootSuite.exe'
[IO.File]::WriteAllText((Join-Path $destinationPath 'launcher.json'), ($selected | ConvertTo-Json -Depth 12), [Text.UTF8Encoding]::new($false))
& (Join-Path $repo 'manager\Install-Manager.ps1') -BadgeRoot $badge -AnimationRoot $destinationPath
& (Join-Path $destinationPath 'Switch-Animation.ps1') -Variant 'dsh-startup-screen'
Write-Output "Installed to $destinationPath. Restart the badge worker to load the animation menu."
Write-Output 'The two dragon animations require separately licensed media/startup.mp4 files.'
