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
# Patch only the supported badge placement while preserving the installed agent.
$legacyPlacement = @'
    const nextRail = [...document.querySelectorAll('nav[data-app-navigation-rail]')].find(visible);
    if (rail !== nextRail) {
      if (rail) resizeObserver.unobserve(rail);
      rail = nextRail ?? null;
      if (rail) resizeObserver.observe(rail);
    }
    // The current app places its help/profile footer after the flexible navigation list.
    // Own a sibling before that footer; do not reparent any React-owned elements.
    const footer = rail && [...rail.children].filter(el => el !== badge && visible(el) && getComputedStyle(el).position !== 'absolute').at(-1);
    if (!rail || !footer) {
      badge.hidden = true;
      hideTooltip();
      return;
    }
    badge.hidden = false;
    if (badge.parentElement !== rail || badge.nextElementSibling !== footer) rail.insertBefore(badge, footer);
'@
$profilePlacement = @'
    const profile = [...document.querySelectorAll('.sidebar-item button[aria-haspopup="menu"]')]
      .find(button => button.closest('.h-toolbar') && visible(button));
    const toolbar = profile?.closest('.h-toolbar');
    const actions = toolbar && [...toolbar.children].find(el => el.classList.contains('empty:hidden') && !el.contains(profile));
    const legacyRail = actions ? null : [...document.querySelectorAll('nav[data-app-navigation-rail]')].find(visible);
    const nextRail = actions ?? legacyRail ?? null;
    if (rail !== nextRail) {
      if (rail) resizeObserver.unobserve(rail);
      rail = nextRail;
      if (rail) resizeObserver.observe(rail);
    }
    const nativeChildren = rail && [...rail.children].filter(el => el !== badge && el.id !== 'codex-animation-button');
    const footer = actions ? nativeChildren[0] ?? null :
      nativeChildren?.filter(el => visible(el) && getComputedStyle(el).position !== 'absolute').at(-1);
    if (!rail || (!actions && !footer)) {
      badge.hidden = true;
      hideTooltip();
      return;
    }
    badge.dataset.placement = actions ? 'profile' : 'rail';
    badge.hidden = false;
    if (badge.parentElement !== rail || badge.nextElementSibling !== footer) rail.insertBefore(badge, footer);
'@
$profileStyles = @'
    #codex-usage-badge[data-placement="profile"] {
      width: auto; height: 26px; flex: 0 0 auto; flex-direction: row;
      margin: 0; padding: 0 5px; gap: 2px;
    }
    #codex-usage-badge[data-placement="profile"] .usage-primary,
    #codex-usage-badge[data-placement="profile"] .usage-secondary:not([hidden]) {
      display: inline-flex; width: auto; flex: 0 0 auto; flex-direction: row;
      align-items: center; padding: 0; gap: 2px;
    }
    #codex-usage-badge[data-placement="profile"] .usage-ring {
      position: static; width: 14px; height: 14px; transform: none;
    }
    #codex-usage-badge[data-placement="profile"] .usage-window { display: none; }
    #codex-animation-button:has(+ #codex-usage-badge[data-placement="profile"]) {
      width: 26px; height: 26px; flex-basis: 26px; margin: 0;
    }
'@
$badgeVersion = 'function installUsageBadge() {' + [char]10 + '  const VERSION = 46;'
$profileVersion = 'function installUsageBadge() {' + [char]10 + '  const VERSION = 47;'
$normalized = $updated.Replace(([string][char]13 + [char]10), [string][char]10)
if (!$normalized.Contains($profilePlacement)) {
    $styleAnchor = '    #codex-usage-badge .usage-number {'
    foreach ($anchor in @($legacyPlacement, $badgeVersion, $styleAnchor)) {
        if (($normalized.Split([string[]]@($anchor),[StringSplitOptions]::None).Count - 1) -ne 1) { throw 'Unsupported badge version: profile placement anchors not found uniquely.' }
    }
    $updated = $normalized.Replace($legacyPlacement,$profilePlacement).Replace($badgeVersion,$profileVersion).Replace($styleAnchor,($profileStyles + [char]10 + $styleAnchor))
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
