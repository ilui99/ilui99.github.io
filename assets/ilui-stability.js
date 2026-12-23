/* ILUI 10.9.23 — resilient controls bridge.
   Keeps the 10.9.18 site behavior and only recovers clicks when another layer
   intercepts the pointer. Normal clicks are left untouched. */
(()=>{'use strict';
  const CONTROL_SELECTOR=[
    '.ilui-work-tabs button[data-work-filter]',
    '.ilui-theme-palette button[data-theme-choice]',
    '.ilui-language-flags button[data-lang-choice]',
    '#gear',
    '#set select',
    '#set input',
    '#set button'
  ].join(',');
  const CARD_SELECTOR='#worksGrid button.portfolio-work-card';
  const isUsable=el=>!!el&&!el.disabled&&!el.hidden&&el.getAttribute('aria-disabled')!=='true';
  const inOpenModal=()=>!!document.querySelector('#m.o');
  function resolveAt(x,y){
    if(!Number.isFinite(x)||!Number.isFinite(y))return null;
    const stack=document.elementsFromPoint(x,y);
    return stack.find(el=>el instanceof Element && el.matches(CONTROL_SELECTOR) && isUsable(el))
      || stack.map(el=>el.closest?.(CONTROL_SELECTOR)).find(el=>isUsable(el));
  }
  document.addEventListener('click',event=>{
    if(event.__iluiRecovered || event.detail===0 || inOpenModal())return;
    const direct=event.target instanceof Element ? event.target.closest(CONTROL_SELECTOR+', '+CARD_SELECTOR) : null;
    if(direct)return;
    const intended=resolveAt(event.clientX,event.clientY);
    if(!intended)return;
    // Don't replay clicks through an open settings panel onto controls behind it.
    const set=document.getElementById('set');
    if(set?.classList.contains('o') && !set.contains(intended) && intended.id!=='gear')return;
    event.preventDefault();
    event.stopImmediatePropagation();
    intended.click();
  },true);
  // Keep portfolio format tabs responsive after re-renders and across touch devices.
  const tabs=document.querySelector('.ilui-work-tabs');
  if(tabs&&!tabs.dataset.iluiStableBound){
    tabs.dataset.iluiStableBound='1';
    tabs.addEventListener('click',event=>{
      const button=event.target.closest('button[data-work-filter]');
      if(!button||!tabs.contains(button))return;
      const grid=document.getElementById('worksGrid');
      if(!grid)return;
      const kind=button.dataset.workFilter==='reel'?'reel':'long';
      grid.dataset.currentFilter=kind;
      try{sessionStorage.setItem('ilui-work-filter',kind)}catch(_){}
      tabs.querySelectorAll('button[data-work-filter]').forEach(item=>{
        const active=item===button;
        item.classList.toggle('is-active',active);
        item.setAttribute('aria-selected',String(active));
      });
      grid.querySelectorAll('.portfolio-work-card').forEach(card=>{
        card.hidden=card.dataset.kind!==kind;
      });
      const add=grid.querySelector('.work-add');
      if(add){add.classList.toggle('is-vertical',kind==='reel');add.classList.toggle('is-horizontal',kind!=='reel');}
    },false);
  }
  // A reliable keyboard close for the settings panel; preserve the existing toggle behavior.
  document.addEventListener('keydown',event=>{
    if(event.key==='Escape')document.getElementById('set')?.classList.remove('o');
  });
})();
