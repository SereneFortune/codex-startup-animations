(function(){
  'use strict';
  var bridge=window.chrome && window.chrome.webview;
  window.__DSH_86_STARTUP_ASSET_BASE__='../assets/';
  window.__DSH_86_STARTUP__={enabled:true,mode:'always',length:'short',autoPlay:'full',speed:1,allowSkip:true,sound:true,voice:true};
  window.addEventListener('dsh-86-startup:done',function(){if(bridge)bridge.postMessage('animation-complete');});
  window.addEventListener('load',function(){if(bridge)bridge.postMessage('page-ready');});
})();