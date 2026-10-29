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
  window.__DSH_STARTUP_TEMPLATE__ = {"schemaVersion":1,"id":"codex-archive-warm","name":"Codex 档案启动","author":"沈宏宏","homepage":"https://github.com/LeeRolling/dsh-boot-suite","license":"MIT","version":"1.1.0","description":"暖白技术档案底板 + 五步授权。原作者沈宏宏，合并与维护：LeeRolling。","tags":["minimal","light","archive"],"theme":{"accent":"#ff7500","glitchA":"#ff3b30","glitchB":"#2971b8"},"steps":[{"zh":"需要访问许可","en":"ACCESS PERMISSION REQUIRED","say":"Access permission required.","audio":"line-1","log":"等待用户授权…","logEn":"AWAITING OPERATOR CONSENT","badge":"AUTHORIZATION","action":"grant","btnZh":"授予访问权限","btnEn":"GRANT ACCESS","hold":900,"progress":0.34},{"zh":"身份资料确认","en":"IDENTITY VERIFICATION","say":"Identity verification.","audio":"line-2","log":"核对身份资料…","logEn":"MATCHING OPERATOR RECORD","badge":"IDENTITY","action":"confirm","btnZh":"确认身份","btnEn":"CONFIRM IDENTITY","hold":700,"progress":0.5},{"zh":"接收访问需求","en":"ACCESS REQUEST RECEIVED","say":"Access request received.","audio":"line-3","log":"接收访问需求，建立会话通道…","logEn":"HANDSHAKE ESTABLISHED","badge":"REQUEST","action":"auto","hold":1200,"progress":0.66,"assembleLogo":true},{"zh":"开始读取权限","en":"PERMISSION READ STARTED","say":"Beginning permission read.","audio":"line-4","log":"开始读取权限，索引工作区与会话…","logEn":"READING PERMISSION SET","badge":"READ","action":"auto","hold":1200,"progress":0.8,"hex":true},{"zh":"读取完毕 · 核验通过","en":"READ COMPLETE · VERIFIED","say":"Read complete. Verification passed.","audio":"line-5","log":"读取完毕，核验通过，权限已授予","logEn":"PERMISSION AUTHORIZED","badge":"VERIFY","action":"auto","hold":1600,"progress":0.93,"reticle":true}],"adaptedBy":"LeeRolling","gates":[]};
  window.__DSH_STARTUP__ = {
    enabled: true, mode: 'always', theme: 'light', speed: reduced ? 2 : 1.25,
    requireInteraction: query.get('auto') !== '1', allowSkip: true,
    sound: query.get('quiet') !== '1' && !reduced,
    voice: query.get('quiet') !== '1', voiceSource: 'tts', voiceLang: 'en',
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