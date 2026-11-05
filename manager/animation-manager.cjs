'use strict';
const fs = require('node:fs');
const {execFile, spawn} = require('node:child_process');
const path = require('node:path');
const root = process.env.CODEX_ANIMATION_ROOT || (() => {
  try { return JSON.parse(fs.readFileSync(path.join(__dirname, 'animation-manager-config.json'), 'utf8')).animationRoot || ''; }
  catch { return ''; }
})();
const variants = ['dragon-codex-boot','codex-dragon-boot','dsh-boot-suite','dsh-startup-screen','dsh-86-short','dsh-86-long'];
let busy = false;
function active() {
  try {
    const cfg = JSON.parse(fs.readFileSync(root + '\\launcher.json','utf8').replace(/^\uFEFF/,''));
    const path = String(cfg.ExternalAnimationLauncher || cfg.Video || '').toLowerCase().replace(/\//g,'\\');
    return variants.find(v => path.includes('\\' + v + '\\')) || '';
  } catch { return ''; }
}
function install() {
  const key='__codexAnimationManager';
  if(window[key]) {
    const manager=window[key];
    if(!manager.fourAnimations){
      let queued=null,working=false;const take=manager.take,update=manager.update;
      manager.take=()=>{const previous=take();if(previous)return previous;const value=queued;queued=null;return value;};
      manager.update=value=>{
        update(value);if(value.result)working=false;
        const rows=document.querySelector('#codex-animation-menu .animation-rows');if(!rows)return;
        let row=rows.querySelector('[data-codex-animation-extra]');
        if(!row){row=document.createElement('div');row.className='animation-row';row.dataset.codexAnimationExtra='1';
          const label=document.createElement('span');label.className='animation-name';
          const select=document.createElement('button'),preview=document.createElement('button');preview.textContent='预览';preview.title='播放动画预览';
          const send=action=>{if(working)return;working=true;queued={action,id:'dsh-startup-screen'};select.disabled=true;preview.disabled=true;document.querySelector('#codex-animation-menu .animation-status').textContent=action==='switch'?'正在切换…':'正在打开预览…';};
          select.onclick=()=>send('switch');preview.onclick=()=>send('preview');row.append(label,select,preview);rows.appendChild(row);}
        const active=value.active==='dsh-startup-screen';row.children[0].textContent='Codex Canvas 光场'+(active?' · 当前':'');row.children[1].textContent=active?'已启用':'启用';row.children[1].disabled=working||active;row.children[2].disabled=working;
      };manager.fourAnimations=true;
    }
    if(!manager.sixAnimations){
      let queued86=null,working86=false;const take86=manager.take,update86=manager.update;
      manager.take=()=>{const previous=take86();if(previous)return previous;const value=queued86;queued86=null;return value;};
      manager.update=value=>{
        update86(value);if(value.result)working86=false;
        const rows=document.querySelector('#codex-animation-menu .animation-rows');if(!rows)return;
        for(const [id,name] of [['dsh-86-short','86 启动 · 短版'],['dsh-86-long','86 启动 · 长版']]){
          let row=Array.from(rows.children).find(x=>x.dataset.codexAnimation86===id);
          if(!row){row=document.createElement('div');row.className='animation-row';row.dataset.codexAnimation86=id;
            const label=document.createElement('span');label.className='animation-name';const select=document.createElement('button'),preview=document.createElement('button');preview.textContent='预览';preview.title='播放动画预览';
            const send=action=>{if(working86)return;working86=true;queued86={action,id};select.disabled=true;preview.disabled=true;document.querySelector('#codex-animation-menu .animation-status').textContent=action==='switch'?'正在切换…':'正在打开预览…';};
            select.onclick=()=>send('switch');preview.onclick=()=>send('preview');row.append(label,select,preview);rows.appendChild(row);}
          const active=value.active===id;row.children[0].textContent=name+(active?' · 当前':'');row.children[1].textContent=active?'已启用':'启用';row.children[1].disabled=working86||active;row.children[2].disabled=working86;
        }
      };manager.sixAnimations=true;
    }
    manager.place();return;
  }
  const button=document.createElement('button');
  button.id='codex-animation-button'; button.type='button'; button.title='启动动画'; button.setAttribute('aria-label','管理启动动画'); button.setAttribute('aria-expanded','false');
  button.innerHTML='<svg viewBox="0 0 24 24" width="20" height="20" aria-hidden="true"><circle cx="12" cy="12" r="9" fill="none" stroke="currentColor" stroke-width="1.6"/><path d="M10 8.4 16 12l-6 3.6z" fill="currentColor"/></svg>';
  const menu=document.createElement('section'); menu.id='codex-animation-menu'; menu.hidden=true; menu.setAttribute('aria-label','启动动画管理');
  const style=document.createElement('style'); style.textContent=`#codex-animation-button{align-self:center;display:grid;place-items:center;flex:0 0 32px;width:32px;height:32px;padding:0;margin:0 0 6px;border:1px solid rgba(45,118,88,.22);border-radius:12px;background:rgba(255,255,255,.32);color:#158164;cursor:pointer}#codex-animation-button:hover{background:rgba(35,152,112,.12)}#codex-animation-button:focus-visible,#codex-animation-menu button:focus-visible{outline:2px solid #199b73;outline-offset:2px}#codex-animation-menu[hidden]{display:none!important}#codex-animation-menu{position:fixed;z-index:2147483646;width:290px;padding:14px;border:1px solid rgba(73,122,104,.25);border-radius:15px;background:#f7fbf9;color:#18352b;box-shadow:0 12px 36px rgba(0,0,0,.18);font:13px system-ui,sans-serif}#codex-animation-menu h2{margin:0 0 4px;font-size:15px}#codex-animation-menu p{margin:0 0 10px;color:#557369;font-size:12px}#codex-animation-menu .animation-row{display:flex;align-items:center;gap:6px;padding:7px 0;border-top:1px solid rgba(73,122,104,.13)}#codex-animation-menu .animation-name{flex:1;min-width:0}#codex-animation-menu button{padding:5px 7px;border:1px solid #b8d7cb;border-radius:7px;background:#fff;color:#206a53;cursor:pointer;font:inherit}#codex-animation-menu button:disabled{opacity:.5;cursor:default}#codex-animation-menu .animation-status{min-height:16px;margin:8px 0 0;font-size:12px;color:#356956}html.dark #codex-animation-menu,html[data-theme="dark"] #codex-animation-menu{background:#202b27;color:#e5f4ed;border-color:#395b4d}html.dark #codex-animation-menu button,html[data-theme="dark"] #codex-animation-menu button{background:#2c3932;color:#d3f4e4;border-color:#526f60}`;
  menu.innerHTML='<h2>启动动画</h2><p>选择下次启动时使用的动画</p><div class="animation-rows"></div><p class="animation-status" role="status" aria-live="polite"></p>';
  document.head.appendChild(style); document.body.appendChild(menu);
  const names=[['dragon-codex-boot','初代龙动画'],['codex-dragon-boot','龙动画 4K'],['dsh-boot-suite','Codex 光影动画'],['dsh-startup-screen','Codex Canvas 光场'],['dsh-86-short','86 启动 · 短版'],['dsh-86-long','86 启动 · 长版']];
  const rows=menu.querySelector('.animation-rows'), status=menu.querySelector('.animation-status'); let queue=null, chosen='', pending=false;
  function render() { rows.replaceChildren(); for(const [id,name] of names){ const row=document.createElement('div');row.className='animation-row';const label=document.createElement('span');label.className='animation-name';label.textContent=name+(chosen===id?' · 当前':''); const select=document.createElement('button');select.textContent=chosen===id?'已启用':'启用';select.disabled=pending||chosen===id;select.onclick=()=>send('switch',id);const preview=document.createElement('button');preview.textContent='预览';preview.disabled=pending;preview.title=(id==='dsh-boot-suite'||id==='dsh-startup-screen'||id==='dsh-86-short'||id==='dsh-86-long')?'播放动画预览':'播放动画视频素材';preview.onclick=()=>send('preview',id);row.append(label,select,preview);rows.appendChild(row); } }
  function send(action,id){if(pending)return;queue={action,id};pending=true;status.textContent=action==='switch'?'正在切换…':'正在打开预览…';render();}
  function position(){const r=button.getBoundingClientRect();menu.style.left=Math.max(8,Math.min(r.right+10,innerWidth-menu.offsetWidth-8))+'px';menu.style.top=Math.max(8,Math.min(r.top,innerHeight-menu.offsetHeight-8))+'px';}
  function place(){const badge=document.getElementById('codex-usage-badge'); if(!badge || badge.hidden || !badge.parentElement){button.remove();menu.hidden=true;return;} if(button.parentElement!==badge.parentElement || button.nextElementSibling!==badge) badge.parentElement.insertBefore(button,badge);if(!menu.hidden)position();}
  button.onclick=()=>{menu.hidden=!menu.hidden;button.setAttribute('aria-expanded',String(!menu.hidden));if(!menu.hidden)position();};
  document.addEventListener('keydown',e=>{if(e.key==='Escape'&&!menu.hidden){menu.hidden=true;button.setAttribute('aria-expanded','false');button.focus();}});
  document.addEventListener('click',e=>{if(!menu.hidden&&!menu.contains(e.target)&&!button.contains(e.target)){menu.hidden=true;button.setAttribute('aria-expanded','false');}});
  window.addEventListener('resize',()=>{if(!menu.hidden)position();});
  window[key]={sixAnimations:true,fourAnimations:true,stableUpdates:true,place,take(){const q=queue;queue=null;return q;},update(value){const next=value.active||'';const changed=chosen!==next||!!value.result;chosen=next;if(value.result){pending=false;status.textContent=value.result;}if(changed)render();place();}};
  render();place();
}
function script() { return `(${install.toString()})()`; }
async function poll(session) {
  const res=await session.evaluate('window.__codexAnimationManager?.take() ?? null');
  const action=res?.result?.value;
  if(!action || !variants.includes(action.id) || !['switch','preview'].includes(action.action)) {
    await session.evaluate(`window.__codexAnimationManager?.update(${JSON.stringify({active:active()})})`); return;
  }
  if(!root){await session.evaluate(`window.__codexAnimationManager?.update(${JSON.stringify({active:'',result:'请先配置启动动画目录'})})`);return;}
  if(busy){await session.evaluate(`window.__codexAnimationManager?.update(${JSON.stringify({active:active(),result:'另一项操作正在进行，请稍后重试'})})`);return;}
  busy=true;
  const done=async result=>{busy=false;try{await session.evaluate(`window.__codexAnimationManager?.update(${JSON.stringify({active:active(),result})})`);}catch{}};
  if(action.action==='switch') {
    execFile(process.env.SystemRoot+'\\System32\\WindowsPowerShell\\v1.0\\powershell.exe',['-NoProfile','-NonInteractive','-ExecutionPolicy','Bypass','-File',root+'\\Switch-Animation.ps1','-Variant',action.id],{windowsHide:true,timeout:30000},(error,stdout,stderr)=>{done(error?'切换失败：'+String(stderr||error.message).trim().slice(-220):'切换成功，下次启动生效');});
  } else {
    const web=action.id==='dsh-boot-suite'||action.id==='dsh-startup-screen'||action.id==='dsh-86-short'||action.id==='dsh-86-long';const file=web?root+'\\'+action.id+'\\codex\\CodexBootSuite.exe':root+'\\'+action.id+'\\media\\startup.mp4';
    if(!fs.existsSync(file)){await done('预览文件不存在');return;}
    const child=web?spawn(file,['--preview'],{detached:true,stdio:'ignore'}):spawn(process.env.SystemRoot+'\\explorer.exe',[file],{detached:true,stdio:'ignore'});
    child.once('error',error=>done('预览失败：'+error.message));child.once('spawn',()=>{child.unref();done(web?'已打开动画预览':'已打开视频素材预览');});
  }
}
module.exports={script,poll};