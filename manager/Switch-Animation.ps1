[CmdletBinding()]
param([Parameter(Mandatory=$true)][ValidateSet('dragon-codex-boot','codex-dragon-boot','dsh-boot-suite','dsh-startup-screen','dsh-86-short','dsh-86-long')][string]$Variant)
$ErrorActionPreference='Stop'
$root=[IO.Path]::GetFullPath($PSScriptRoot)
$variantRoot=Join-Path $root $Variant
$activeExe=Join-Path $root 'DragonCodexBoot.exe'
$configPath=Join-Path $root 'launcher.json'
$runKey='HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$runName='DragonCodexBootWatcher'
$cfg=Get-Content -LiteralPath (Join-Path $variantRoot 'launcher.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$external=$cfg.PSObject.Properties['ExternalAnimationLauncher']
if($external -and ![string]::IsNullOrWhiteSpace($external.Value)) {
    $launcher=[IO.Path]::GetFullPath((Join-Path $variantRoot $external.Value))
    if(!$launcher.StartsWith($variantRoot+'\',[StringComparison]::OrdinalIgnoreCase) -or !(Test-Path -LiteralPath $launcher -PathType Leaf)) { throw 'The selected animation launcher is missing or outside its folder.' }
    $cfg.ExternalAnimationLauncher=$launcher
    $video=$null
} else {
    $video=[IO.Path]::GetFullPath((Join-Path $variantRoot $cfg.Video))
    if(!$video.StartsWith($variantRoot+'\',[StringComparison]::OrdinalIgnoreCase) -or !(Test-Path -LiteralPath $video -PathType Leaf)) { throw 'The selected animation video is missing or outside its folder.' }
    if(!(Test-Path -LiteralPath (Join-Path $variantRoot 'DragonCodexBoot.exe') -PathType Leaf)) { throw 'The selected independent launcher is missing.' }
}
if([version](Get-Item -LiteralPath $activeExe).VersionInfo.FileVersion -lt [version]'0.4.4.0') { throw 'The shared launcher must support the startup watcher.' }
$cfg.Video=$video
$cfg.AutoReplaceEntrypoints=$false
$cfg.ScanAllLocalDrives=$false
$updated=$cfg | ConvertTo-Json -Depth 12
$gate=New-Object Threading.Mutex($false,'Local\CodexAnimationSwitch')
$play=New-Object Threading.Mutex($false,'Local\DragonCodexBoot')
$gateHeld=$false
$playHeld=$false
$changed=$false
$stopped=$false
$previousWatcher=$false
$previousConfig=[IO.File]::ReadAllText($configPath)
$registryKey=[Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Software\Microsoft\Windows\CurrentVersion\Run',$false)
if(!$registryKey) { throw 'Cannot open the current user startup registry key.' }
try { $previousRun=$registryKey.GetValue($runName,$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames) } finally { $registryKey.Dispose() }
try {
    try { $gateHeld=$gate.WaitOne(0) } catch [Threading.AbandonedMutexException] { $gateHeld=$true }
    if(!$gateHeld) { throw 'Another animation switch is running. Try again after it finishes.' }
    try { $playHeld=$play.WaitOne(0) } catch [Threading.AbandonedMutexException] { $playHeld=$true }
    if(!$playHeld) { throw 'An animation is playing. Let it finish before switching.' }
    $watchers=@(Get-CimInstance Win32_Process -Filter "Name='DragonCodexBoot.exe'" | Where-Object { $_.CommandLine -match '(?:^|\s)--watch(?:\s|$)' })
    foreach($watcher in $watchers) {
        if(!$watcher.ExecutablePath -or !$watcher.ExecutablePath.StartsWith($root+'\',[StringComparison]::OrdinalIgnoreCase)) { throw 'A watcher from another installation is running. Stop it before switching.' }
    }
    $previousWatcher=$watchers.Count -gt 0
    if($previousWatcher) {
        $stopEvent=$null
        if(![Threading.EventWaitHandle]::TryOpenExisting('Local\DragonCodexBootWatcherStop',[ref]$stopEvent)) { throw 'Cannot signal the running animation watcher.' }
        try { $null=$stopEvent.Set() } finally { $stopEvent.Dispose() }
        $deadline=[DateTime]::UtcNow.AddSeconds(12)
        do {
            $remaining=@($watchers | Where-Object { Get-Process -Id $_.ProcessId -ErrorAction SilentlyContinue })
            if(!$remaining.Count) { break }
            Start-Sleep -Milliseconds 200
        } while([DateTime]::UtcNow -lt $deadline)
        if($remaining.Count) { throw 'The animation watcher did not stop. No client process was terminated.' }
        $stopped=$true
    }
    [IO.File]::WriteAllText($configPath,$updated,[Text.UTF8Encoding]::new($false))
    $changed=$true
    $actual=Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if($actual.Video -cne $video -or $actual.AutoReplaceEntrypoints -or $actual.ScanAllLocalDrives) { throw 'Selected configuration was not written correctly.' }
    if($external -and $actual.ExternalAnimationLauncher -cne $launcher) { throw 'External launcher selection was not saved.' }
    $check=Start-Process -FilePath $activeExe -ArgumentList '--self-test' -WindowStyle Hidden -Wait -PassThru
    if($check.ExitCode -ne 0) { throw 'The selected configuration failed the launcher self-test.' }
    if($external) {
        $check=Start-Process -FilePath $launcher -ArgumentList '--self-test' -WindowStyle Hidden -Wait -PassThru
        if($check.ExitCode -ne 0) { throw 'The external animation failed its self-test.' }
    }
    $command='"'+$activeExe+'" --watch'
    New-ItemProperty -LiteralPath $runKey -Name $runName -Value $command -PropertyType String -Force | Out-Null
    if((Get-ItemPropertyValue -LiteralPath $runKey -Name $runName) -cne $command) { throw 'The watcher login entry was not saved.' }
    $worker=Start-Process -FilePath $activeExe -ArgumentList '--watch' -WorkingDirectory $root -WindowStyle Hidden -PassThru
    Start-Sleep -Milliseconds 1200
    $worker.Refresh()
    if($worker.HasExited) { throw 'The animation watcher exited during startup.' }
    Write-Output ('Enabled: '+$Variant)
    if($external) { Write-Output ('Launcher: '+$launcher) } else { Write-Output ('Video: '+$video) }
    Write-Output 'Desktop, taskbar and the enhanced launcher now use this animation.'
} catch {
    $failure=$_
    try {
        if($changed) { [IO.File]::WriteAllText($configPath,$previousConfig,[Text.UTF8Encoding]::new($false)) }
        if($null -eq $previousRun) { Remove-ItemProperty -LiteralPath $runKey -Name $runName -ErrorAction SilentlyContinue }
        else { New-ItemProperty -LiteralPath $runKey -Name $runName -Value $previousRun -PropertyType String -Force | Out-Null }
        if($stopped -and $previousWatcher) { Start-Process -FilePath $activeExe -ArgumentList '--watch' -WorkingDirectory $root -WindowStyle Hidden | Out-Null }
    } catch { Write-Warning ('Could not fully restore the previous selection: '+$_.Exception.Message) }
    throw $failure
} finally {
    if($playHeld) { $play.ReleaseMutex() }
    if($gateHeld) { $gate.ReleaseMutex() }
    $play.Dispose()
    $gate.Dispose()
}