(()=>{'use strict';
const root=document.documentElement;
const names=[['','Тёмная'],['light','Светлая'],['gold','Золотистая'],['mint','Мятная'],['crimson','Малиновая'],['aqua','Аква'],['bw','Чёрно-белая'],['cb','Для дальтоников']];
const colors={'':'#e8b46e',light:'#b96b36',crimson:'#f09aab',gold:'#f0d39a',bw:'#eeeeee',cb:'#e69f00',mint:'#a4e4ce',aqua:'#96e3db'};
const apply=v=>{v=v||'';root.dataset.theme=v;try{localStorage.setItem('ilui-theme',v)}catch(_){}root.style.setProperty('--ilui-logo-color',colors[v]||colors['']);const legacy=document.querySelector('#th');if(legacy)legacy.value=v;document.querySelectorAll('[data-theme-choice]').forEach(button=>{const active=button.dataset.themeChoice===v;button.classList.toggle('is-active',active);button.setAttribute('aria-pressed',String(active));});document.dispatchEvent(new CustomEvent('ilui:theme-change',{detail:{theme:v,logoColor:colors[v]||colors['']}}));};
let saved='';try{saved=localStorage.getItem('th')||localStorage.getItem('ilui-theme')||''}catch(_){}if(!names.some(([v])=>v===saved)){saved='';try{localStorage.setItem('th','');localStorage.setItem('ilui-theme','')}catch(_){}}apply(saved);
const legacy=document.querySelector('#th');
if(legacy){
  legacy.value=saved;legacy.classList.add('ilui-theme-native');
  legacy.addEventListener('change',()=>{apply(legacy.value);try{localStorage.setItem('th',legacy.value)}catch(_){}});
  let palette=document.querySelector('.ilui-theme-palette');
  if(!palette){
    palette=document.createElement('div');palette.className='ilui-theme-palette';palette.setAttribute('role','group');palette.setAttribute('aria-label','Цветовая тема');
    palette.innerHTML=names.map(([value,label])=>`<button type="button" data-theme-choice="${value}" aria-pressed="false"><i aria-hidden="true" style="--theme-swatch:${colors[value]||colors['']}"></i><span>${label}</span></button>`).join('');
    legacy.insertAdjacentElement('afterend',palette);
    palette.addEventListener('click',event=>{const button=event.target.closest('[data-theme-choice]');if(!button)return;legacy.value=button.dataset.themeChoice;legacy.dispatchEvent(new Event('change',{bubbles:true}));});
  }
  apply(saved);
}
if(!legacy&&!document.querySelector('.ilui-theme-switch')){const wrap=document.createElement('label');wrap.className='ilui-theme-switch';wrap.innerHTML='<span>Тема</span><select aria-label="Цветовая тема">'+names.map(([v,n])=>`<option value="${v}">${n}</option>`).join('')+'</select>';const select=wrap.querySelector('select');select.value=saved;select.addEventListener('change',()=>apply(select.value));document.body.append(wrap);}

try{localStorage.removeItem('ilui-visual-style')}catch(_){}delete root.dataset.visualStyle;
window.__ILUI_THEME_READY__=true;document.dispatchEvent(new Event('ilui:theme-ready'));
// Interactive tilt is delegated so all logos (home, previews, order) behave consistently.
const resetLogo=logo=>{logo.style.setProperty('--logo-rx','0deg');logo.style.setProperty('--logo-ry','0deg');};
const trackLogo=e=>{const logo=e.target.closest?.('.logo-mask');if(!logo||e.pointerType==='touch')return;const r=logo.getBoundingClientRect();if(!r.width||!r.height)return;const x=Math.max(-.5,Math.min(.5,(e.clientX-r.left)/r.width-.5));const y=Math.max(-.5,Math.min(.5,(e.clientY-r.top)/r.height-.5));logo.style.setProperty('--logo-rx',`${(-y*9).toFixed(2)}deg`);logo.style.setProperty('--logo-ry',`${(x*12).toFixed(2)}deg`);};
document.addEventListener('pointermove',trackLogo,{passive:true});
document.addEventListener('pointerout',e=>{const logo=e.target.closest?.('.logo-mask');if(logo&&!logo.contains(e.relatedTarget))resetLogo(logo);},{passive:true});
document.addEventListener('focusout',e=>{const logo=e.target.closest?.('.logo-mask');if(logo)resetLogo(logo);});
document.querySelectorAll('.logo-mask').forEach(logo=>{logo.setAttribute('tabindex','0');logo.setAttribute('aria-label',logo.getAttribute('aria-label')||'ILUI');});
})();
