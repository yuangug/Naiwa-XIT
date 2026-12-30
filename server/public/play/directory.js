// Browsing never reserves a seat or loads the 3D scene. No external images.
import {publicRooms} from './room.js';
const $=id=>document.getElementById(id);
const paths={
 list:'M4 5h3v3H4z M11 6.5h9 M4 11h3v3H4z M11 12.5h9 M4 17h3v3H4z M11 18.5h9',
 close:'M6 6l12 12M6 18L18 6',
 sync:'M20 11a8 8 0 1 0-2.2 6.55M20 4v7h-7',
 group:'M4 20v-2a5 5 0 0 1 5-5h2a5 5 0 0 1 5 5v2 M13.5 7a3.5 3.5 0 1 0-7 0a3.5 3.5 0 1 0 7 0 M17 5a3 3 0 0 1 0 5.5M18 14a4 4 0 0 1 3 4v2',
 lock:'M5 10h14v11H5z M8 10V7a4 4 0 0 1 8 0v3 M12 14v3',
 arrow:'M5 12h14 M13 6l6 6-6 6',prev:'M15 6l-6 6 6 6',next:'M9 6l6 6-6 6',
 ticket:'M3 5h18v5a2 2 0 0 0 0 4v5H3v-5a2 2 0 0 0 0-4z M15 8v1 M15 12v1 M15 16v1'
};
const icon=k=>'<svg aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="'+paths[k]+'"/></svg>';
export function mountDirectory({start,byCode}){
 const main=$('entry'),join=$('join'),more=main.querySelector('.more');
 join.insertAdjacentHTML('beforebegin','<button type="button" class="secondary" id="browse">'+icon('list')+'房间列表</button>');
 join.className='';join.innerHTML=icon('ticket')+'房间码加入';
 more.prepend(join,document.createElement('i'));
 $('code').maxLength=512;
 const ui=document.createElement('dialog');
 ui.id='directory';ui.setAttribute('aria-labelledby','dir-title');
 ui.innerHTML=`<div class="dir-head"><h2 id="dir-title">房间列表</h2><button id="dir-close" class="icon" aria-label="关闭">${icon('close')}</button></div>
 <div id="create-panel" hidden>
 <p>破坏沙盒 · 最多 4 人 · 网页和 Windows 版互通</p>
 <button id="make-public" class="make"><i>${icon('group')}</i><span><b>公开房间</b><small>在房间列表中显示，所有玩家都能加入</small></span>${icon('arrow')}</button>
 <button id="make-private" class="make"><i>${icon('lock')}</i><span><b>仅邀请</b><small>隐藏房间，凭邀请链接或房间码加入</small></span>${icon('arrow')}</button>
 </div>
 <div id="list-panel">
 <div class="dir-toolbar"><span id="dir-total">正在查找公开房间…</span><button id="refresh-rooms">${icon('sync')}刷新</button></div>
 <p id="dir-error" role="alert" hidden></p>
 <div class="dir-results" id="dir-results" aria-live="polite"></div>
 <div class="dir-empty" id="dir-empty" hidden><img width="55" height="55" alt="" src="/favicon.svg"><b id="empty-title"></b><small id="empty-sub"></small></div>
 <div id="dir-pages" hidden><button id="dir-prev" aria-label="上一页">${icon('prev')}</button><span id="dir-page"></span><button id="dir-next" aria-label="下一页">${icon('next')}</button></div>
 <div class="dir-foot"><button id="by-code">${icon('ticket')}房间码加入</button><button id="dir-new" class="primary">创建房间 ${icon('arrow')}</button></div>
 </div>`;
 $('game').append(ui);
 let rev=0,page=0,busy=false,timer=0,signature='',nextRefresh=0;
 const visible=()=>ui.open&&!$('list-panel').hidden;
 function clear(){
  clearTimeout(timer);rev++;busy=false;
  $('refresh-rooms').disabled=false;$('dir-results').removeAttribute('aria-busy');
 }
 function close(){clear();ui.close()}
 function show(mode){
  clear();const create=mode==='make';
  $('dir-title').textContent=create?'创建房间':'房间列表';
  $('create-panel').hidden=!create;$('list-panel').hidden=create;
  if(!ui.open)ui.showModal();
  if(create)$('make-public').focus({preventScroll:true});
 }
 function make(){show('make')}
 function render(data){
  const {rooms,total,size}=data;
  const pages=Math.max(1,Math.ceil(total/size));
  if(page>=pages){page=pages-1;return false}
  $('dir-total').textContent=total+' 个公开房间 · 自动刷新';
  $('dir-pages').hidden=pages<2;
  $('dir-page').textContent=(page+1)+' / '+pages;
  $('dir-prev').disabled=page===0;$('dir-next').disabled=page+1===pages;
  $('dir-empty').hidden=rooms.length>0;
  $('empty-title').textContent='还没有公开房间';
  $('empty-sub').textContent='开个房间，等同学来一起玩吧';
  const sig=JSON.stringify(rooms);
  if(signature===sig)return true;
  signature=sig;
  const focus=document.activeElement?.dataset?.code,frag=document.createDocumentFragment();
  for(const r of rooms){
   const full=r.count>=r.capacity;
   const row=document.createElement('button');
   row.type='button';row.className='room-row';row.disabled=full;row.dataset.code=r.code;
   row.innerHTML='<span class="room-name"><b></b><small></small></span><span class="density"><span></span><i></i></span><span class="pick"></span>';
   row.querySelector('b').textContent=r.name;
   row.querySelector('small').textContent='房间码  '+r.code;
   row.querySelector('.density span').textContent=r.count+' / '+r.capacity+' 人';
   const indicators=row.querySelector('.density i');
   for(let j=0;j<4;j++){const dot=document.createElement('i');dot.className=j<r.count?'taken':'';indicators.append(dot)}
   row.querySelector('.pick').textContent=full?'已满':'加入';
   row.onclick=()=>{if(!row.disabled){close();start('join',r.code,false,true)}};
   frag.append(row);
  }
  $('dir-results').replaceChildren(frag);
  if(focus)Array.from($('dir-results').children).find(el=>el.dataset.code===focus)?.focus({preventScroll:true});
  return true;
 }
 async function refresh(force=false){
  if(!visible()||busy||document.hidden)return;
  const ticket=++rev;clearTimeout(timer);busy=true;
  $('refresh-rooms').disabled=true;$('dir-results').setAttribute('aria-busy','true');
  if(force){$('dir-error').hidden=true;$('dir-total').textContent='正在刷新…'}
  nextRefresh=7500;
  try{
   const data=await publicRooms(page);if(ticket!==rev||!visible())return;
   if(!force&&$('dir-error').dataset.network==='yes')$('dir-error').hidden=true;
   if(!render(data))nextRefresh=10;
  }catch(e){
   if(ticket!==rev||!visible())return;
   $('dir-total').textContent='暂时无法刷新';$('dir-error').hidden=false;$('dir-error').dataset.network='yes';
   $('dir-error').textContent=e.kind==='quota'?e.message:'房间列表暂时不可用，请刷新或凭房间码加入。';
   if(!$('dir-results').childElementCount)$('dir-empty').hidden=true;
   nextRefresh=e.kind==='quota'?300000:15000;
  }finally{
   if(ticket===rev){busy=false;$('refresh-rooms').disabled=false;$('dir-results').removeAttribute('aria-busy');
    if(visible()&&!document.hidden)timer=setTimeout(refresh,nextRefresh)}
  }
 }
 function browse(reason=''){
  show('list');page=0;signature='';$('dir-results').replaceChildren();
  $('dir-total').textContent='正在查找公开房间…';$('dir-pages').hidden=$('dir-empty').hidden=true;
  $('dir-error').textContent=reason;$('dir-error').hidden=!reason;$('dir-error').dataset.network='no';refresh();
 }
 function turn(d){clear();page=Math.max(0,page+d);refresh(true)}
 $('dir-prev').onclick=()=>turn(-1);$('dir-next').onclick=()=>turn(1);
 $('refresh-rooms').onclick=()=>refresh(true);
 $('dir-close').onclick=close;ui.onclose=()=>{if(!ui.open)clear()};
 $('browse').onclick=()=>browse();$('by-code').onclick=()=>{close();byCode()};
 $('dir-new').onclick=make;
 $('make-public').onclick=()=>{close();start('create','',true)};
 $('make-private').onclick=()=>{close();start('create','',false)};
 document.addEventListener('visibilitychange',()=>{if(!visible())return;if(document.hidden)clear();else refresh()});
 return {browse,make,isOpen:()=>ui.open}
}
