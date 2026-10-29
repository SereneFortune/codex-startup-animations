[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$BadgeRoot,
    [Parameter(Mandatory=$true)][string]$AnimationRoot
)
$ErrorActionPreference = 'Stop'
$badge = (Resolve-Path -LiteralPath $BadgeRoot).Path
$animations = (Resolve-Path -LiteralPath $AnimationRoot).Path
$agent = Join-Path $badge 'agent.cjs'
$module = Join-Path $badge 'animation-manager.cjs'
$configuration = Join-Path $badge 'animation-manager-config.json'
$source = Join-Path $PSScriptRoot 'animation-manager.cjs'
foreach ($required in @($agent, $source, (Join-Path $animations 'launcher.json'), (Join-Path $animations 'Switch-Animation.ps1'))) {
    if (!(Test-Path -LiteralPath $required -PathType Leaf)) { throw "Required file not found: $required" }
}
$original = [IO.File]::ReadAllText($agent)
$bootstrap = @'
  return [installUsageBadge,installProjectColors,installProjectSizes,installThreadTokens].map(fn=>`(${fn.toString()})()`).join(';\n');
'@.Trim()
$patchedBootstrap = @'
  return [installUsageBadge,installProjectColors,installProjectSizes,installThreadTokens].map(fn=>`(${fn.toString()})()`).join(';\n') + ';\n' + require('./animation-manager.cjs').script();
'@.Trim()
$scan = 'await session.evaluate(buildBootstrapScript());'
$patchedScan = "await session.evaluate(buildBootstrapScript());`n          await require('./animation-manager.cjs').poll(session);"
$updated = $original
if (!$updated.Contains($patchedBootstrap)) {
    if (($updated.Split([string[]]@($bootstrap),[StringSplitOptions]::None).Count - 1) -ne 1) { throw 'Unsupported badge version: bootstrap anchor not found uniquely.' }
    $updated = $updated.Replace($bootstrap, $patchedBootstrap)
}
if (!$updated.Contains("await require('./animation-manager.cjs').poll(session);")) {
    if (($updated.Split([string[]]@($scan),[StringSplitOptions]::None).Count - 1) -ne 1) { throw 'Unsupported badge version: scan anchor not found uniquely.' }
    $updated = $updated.Replace($scan, $patchedScan)
}
$oldModule = if (Test-Path -LiteralPath $module -PathType Leaf) { [IO.File]::ReadAllBytes($module) } else { $null }
$oldConfiguration = if (Test-Path -LiteralPath $configuration -PathType Leaf) { [IO.File]::ReadAllBytes($configuration) } else { $null }
try {
    [IO.File]::WriteAllText($configuration, (@{animationRoot=$animations} | ConvertTo-Json), [Text.UTF8Encoding]::new($false))
    [IO.File]::WriteAllBytes($module, [IO.File]::ReadAllBytes($source))
    [IO.File]::WriteAllText($agent, $updated, [Text.UTF8Encoding]::new($false))
    if ([IO.File]::ReadAllText($agent) -cne $updated -or (Get-FileHash -LiteralPath $source).Hash -cne (Get-FileHash -LiteralPath $module).Hash) { throw 'Installation readback failed.' }
    $saved = Get-Content -LiteralPath $configuration -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($saved.animationRoot -cne $animations) { throw 'Configuration readback failed.' }
} catch {
    [IO.File]::WriteAllText($agent, $original, [Text.UTF8Encoding]::new($false))
    if ($null -ne $oldModule) { [IO.File]::WriteAllBytes($module, $oldModule) } elseif (Test-Path -LiteralPath $module) { Remove-Item -LiteralPath $module }
    if ($null -ne $oldConfiguration) { [IO.File]::WriteAllBytes($configuration, $oldConfiguration) } elseif (Test-Path -LiteralPath $configuration) { Remove-Item -LiteralPath $configuration }
    throw
}
Write-Output 'Animation manager installed. Restart the badge worker to load it.'
