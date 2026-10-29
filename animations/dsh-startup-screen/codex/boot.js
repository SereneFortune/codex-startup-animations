/* Codex desktop adaptation of the DSH boot animation.
 * Original animation: 沈宏宏. Upstream integration/maintenance: LeeRolling.
 * This page adapts branding and the native handoff; it does not modify Codex chat content.
 */
(function () {
  'use strict';
  var query = new URLSearchParams(location.search);
  var reduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  var nativeBridge = window.chrome && window.chrome.webview;
  var ready = false;
  var finished = false;
  var skipped = false;
  var sentComplete = false;
  var phase = 'animation';

  function post(message) {
    if (nativeBridge) nativeBridge.postMessage(message);
  }
  function status(message) {
    var label = document.getElementById('codex-client-status');
    if (label) label.textContent = message;
  }
  function reportComplete() {
    if (!finished || !ready || sentComplete) return;
    sentComplete = true;
    phase = 'ready';
    document.documentElement.setAttribute('data-codex-state', phase);
    post('animation-complete');
  }
  function finishAnimation() {
    finished = true;
    phase = ready ? 'ready' : 'waiting-client';
    document.documentElement.setAttribute('data-codex-state', phase);
    var surface = document.getElementById('codex-handoff');
    if (surface) surface.classList.add('is-active');
    if (!nativeBridge) status('动画播放完毕，可关闭此窗口。');
    else if (ready) status('工作区已就绪，正在进入 Codex…');
    post('phase:complete');
    reportComplete();
  }
  function skip() {
    if (skipped || sentComplete) return;
    skipped = true;
    post('skip');
    if (!finished && window.__DSH_STARTUP_API__) window.__DSH_STARTUP_API__.skip();
    finishAnimation();
  }
  if (nativeBridge) {
    nativeBridge.addEventListener('message', function (event) {
      var message = event.data;
      if (!message || message.type !== 'client-status') return;
      ready = message.ready === true;
      status(ready ? '工作区已就绪，正在进入 Codex…' : (message.message || '正在准备 Codex 工作区…'));
      reportComplete();
    });
  }
  // The original host supplies a template; the standalone page supplies the same v1 archive data.
  window.__DSH_STARTUP__ = {
    enabled: true, mode: 'always', theme: 'light', speed: reduced ? 2 : 1.25,
    requireInteraction: query.get('auto') !== '1', allowSkip: true,
    sound: query.get('quiet') !== '1' && !reduced,
    voice: false, voiceSource: 'tts', voiceLang: 'en',
    sfx: 'synth', soundVolume: 0.35, voiceVolume: 0.75,
    identity: 'USER', identityId: 'CODEX-01', accessLevel: '3',
    brand1: 'CODEX', brand2: 'IDEAS INTO REALITY', brand3a: 'LOCAL', brand3b: 'WORKSPACE',
    orgZh: '开始创造', orgEn: 'CODEX', orgSub: 'YOUR LOCAL WORKSPACE',
    welcomeBox: 'CODEX WORKSPACE', footer: 'CODEX · READY TO BUILD',
    accent: '#ff7500', glitchA: '#ff3b30', glitchB: '#2971b8',
    transitionIn: 'dissolve', transitionJoin: 'dissolve', transitionOut: 'dissolve', transitionMs: 600
  };
  window.__DSH_STARTUP_SCRIPT_URL__ = 'splash-codex.js';
  window.addEventListener('dsh-startup:done', finishAnimation);
  document.addEventListener('keydown', function (event) {
    if (event.key !== 'Escape') return;
    event.preventDefault();
    event.stopImmediatePropagation();
    skip();
  }, true);
  document.addEventListener('DOMContentLoaded', function () {
    document.getElementById('codex-skip').addEventListener('click', skip);
    document.documentElement.setAttribute('data-codex-state', phase);
  });
  window.addEventListener('load', function () { post('page-ready'); });
  window.addEventListener('error', function () {
    if (!finished) {
      status('动画暂不可用，正在准备 Codex…');
      skip();
    }
  });
  window.codexBoot = Object.freeze({
    skip: skip,
    status: function () { return {phase: phase, ready: ready, finished: finished, skipped: skipped}; }
  });
})();