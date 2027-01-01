import {pauseMenu,choiceSheet} from './pause.js';
import {cardPage} from './phone-pages.js';
import {streamDetails} from './closeup.js';
const $=k=>document.getElementById(k);
export function useTouch(){
 const query=new URL(location.href).searchParams;
 if(query.get('desktop')==='1'||query.get('mobile')==='0')return false;
 return query.get('mobile')==='1'||(/Android|iPad|iPhone|iPod/i.test(navigator.userAgent)||(navigator.maxTouchPoints>0&&(matchMedia('(pointer:coarse)').matches||/Macintosh/.test(navigator.userAgent))));
}
const rideName=['步行','跑车','推土机','滑翔翼','夜鸢'],rides=['walk','car','dozer','glide','plane'];
const guns=['火箭筒','连发炮','重力弹'];
const shades=['流畅','均衡','精细'];
function saved(){try{return localStorage.getItem('xit-touch-tier')}catch{return null}}
function startTier(){
 const preference=saved();
 if(['0','1','2'].includes(preference))return +preference;
 return ((navigator.hardwareConcurrency||6)<=4||(navigator.deviceMemory||6)<4||navigator.connection?.saveData)?0:1;
}
const marks={
 bars:'M4 6h16M4 12h16M4 18h16',
 map:'M3 6l6-3 6 3 6-3v15l-6 3-6-3-6 3ZM9 3v15M15 6v15',
 down:'M5 9l7 7 7-7',x:'M6 6l12 12M18 6 6 18',
 arrow:'M4 12h15m-6-6 6 6-6 6',back:'M20 12H4m6 6-6-6 6-6',
 launch:'M5 16 3 21l5-2m0-4-4-3 5-2C12 4 17 3 21 3c0 5-2 10-7 12l-2 5-4-5Zm7-6h.2',
 tap:'M12 2v4M12 18v4M2 12h4M18 12h4M5 12a7 7 0 1 0 14 0 7 7 0 0 0-14 0',
 jump:'M5 11l7-7 7 7M12 4v15M5 21h14',
 run:'M3 18l6-6-6-6m9 12 6-6-6-6',day:'M12 2v2M12 20v2M2 12h2M20 12h2M5 5l1 1M18 18l1 1M5 19l1-1M18 6l1-1M7 12a5 5 0 1 0 10 0 5 5 0 0 0-10 0'
};
const ico=id=>'<svg width="21" height="21" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="2" aria-hidden="true"><path d="'+marks[id]+'"/></svg>';
const btn=(id,word,cl='',icon='')=>'<button type="button" class="'+cl+'" data-cmd="'+id+'">'+(icon?ico(icon):'')+(word?'<span>'+word+'</span>':'')+'</button>';
const hold=(mask,word,cl='',icon='')=>'<button type="button" class="hold '+cl+'" data-hold="'+mask+'">'+(icon?ico(icon):'')+word+'</button>';
const set=(id,val)=>{const el=$(id);if(el&&el.textContent!==val)el.textContent=val};
export function installTouch(bridge,canvas,toast){
 const doc=document.documentElement;doc.classList.add('touch');
 const css=document.createElement('link');css.rel='stylesheet';css.href='/play/phone.css';document.head.append(css);
 const el=document.createElement('div');el.id='touch';el.hidden=true;el.setAttribute('aria-label','触屏操控');
 el.innerHTML='<div id="look-pad"></div><div id="play-pad"><div id="thumb"><i id="knob"></i></div><div id="radial"><i></i></div><div id="caps"></div><div id="actions"></div><div id="hint"></div><div id="touch-message"></div><div id="near-life"></div></div><div id="hud-pages"></div>';
 $('game').append(el);
 const manual=$('manual-panel');
 manual.innerHTML='<h2>触屏操作</h2><div class="guide">'+[
 ['移动、转向','左侧摇杆'],['转动视角','拖动画面'],['跑车、推土机、滑翔翼、夜鸢','点当前载具'],['发射、连发','点按或按住'],['滑翔翼升降','按住 ↑ 或 ↓'],['飞机油门、滚转','左摇杆纵向、横向'],['飞机俯仰、方向舵','右侧拖动、左右舵'],['全房复原、画质','右上角菜单']
 ].map(([a,b])=>'<span>'+a+'</span><kbd>'+b+'</kbd>').join('')+'</div><p>建议横屏游玩。联机共享破坏与复原。单人模式可体验校园生活。</p>';
 const low='请用系统浏览器打开，横屏游玩时可隐藏地址栏。';
 if(!doc.requestFullscreen&&!doc.webkitRequestFullscreen)$('fullscreen').hidden=true;
 const close=$('dialog');
 function enableSound(){
  const ctx=bridge.touch?.context;
  if(ctx&&['suspended','interrupted'].includes(ctx.state))ctx.resume()?.catch(()=>{});
 }
 for(const k of ['pointerdown','touchend','click'])window.addEventListener(k,enableSound,{capture:true,passive:true});
 let level=startTier(),scale=1,hud=null,signature='',drawer='',ready=false,online=false,slow=0,fast=0,lastChange=0,checked=0,resized;
 const phone=bridge.touch={tier:level,playing:false,menu:true,visible,full,resize,
  prepare(meta,block){Object.assign(bridge,streamDetails(meta,block,phone));phone.rev=meta.rev;resize()}};
 let x=0,y=0,dx=0,dy=0,mask=0,dirty=false,commands=[],stickID=null,lookID=null;
 const fingers=new Map();
 function reset(drop=false){
  fingers.clear();stickID=lookID=null;x=y=dx=dy=mask=0;dirty=true;
  if(drop)commands=[];
  $('knob').style.transform='';$('thumb').classList.remove('held');
  el.querySelectorAll('.held').forEach(n=>n.classList.remove('held'));
 }
 function visible(value){
  ready=value;el.hidden=!ready;
  if(!ready){phone.playing=false;phone.menu=true;reset(true)}
  else {resize();signature='';if(hud)draw()}
 }
 function resize(){
  const w=doc.clientWidth||innerWidth,h=doc.clientHeight||innerHeight;
  if(!w||!h)return;
  const target=Math.min(devicePixelRatio||1.0,Math.sqrt([325000,505000,799000][level]/(w*h))*scale,[890,1120,1440][level]*scale/Math.max(w,h));
  const width=Math.max(2,Math.round(w*target*.5)*2),height=Math.max(2,Math.round(h*target*.5)*2);
  if(canvas.width!==width)canvas.width=width;
  if(canvas.height!==height)canvas.height=height;
  phone.resolution=[width,height];phone.ratio=scale;
 }
 function screenChange(){reset(true);clearTimeout(resized);resized=setTimeout(resize,130)}
 async function full(){
  try{
   if(document.fullscreenElement||document.webkitFullscreenElement){if(document.exitFullscreen)await document.exitFullscreen();else document.webkitExitFullscreen?.();return}
   if(doc.requestFullscreen)await doc.requestFullscreen({navigationUI:'hide'});
   else if(doc.webkitRequestFullscreen)await doc.webkitRequestFullscreen();
   else {toast(low);return}
   try{await screen.orientation?.lock?.('landscape')}catch{}
  }catch{toast(low)}
  screenChange()
 }
 addEventListener('resize',screenChange);
 addEventListener('orientationchange',screenChange);
 document.addEventListener('fullscreenchange',screenChange);
 document.addEventListener('visibilitychange',()=>{reset(true);if(!document.hidden)resize();else if(ready&&phone.playing)add('suspend')});
 addEventListener('pagehide',()=>reset(true));
 addEventListener('blur',()=>reset(true));
 new MutationObserver(()=>{if(close.open)reset(true)}).observe(close,{attributes:true,attributeFilter:['open']});
 el.addEventListener('contextmenu',e=>e.preventDefault());
 function adjustRate(fps){
  const now=performance.now();
  if(!phone.playing||phone.menu||!fps||document.hidden||now-checked<940)return;
  checked=now;
  if(now-lastChange<4500)return;
  if(fps<[22,23,28][level]){slow++;fast=0}
  else if(fps>=[29,29,40][level]){fast++;slow=0}
  else fast=slow=0;
  const next=slow>=3?Math.max(.67,scale-.11):fast>=9?Math.min(1,scale+.055):scale;
  if(Math.abs(next-scale)>.001){scale=next;lastChange=now;fast=slow=0;resize()}
 }
 function add(id){if(commands.length<18)commands.push(id);dirty=true}
 bridge.tier=level;
 bridge.controls=()=>{
  if(!dirty)return '';
  dirty=false;
  const raw=JSON.stringify([x,y,mask,dx,dy,commands]);dx=dy=0;commands=[];
  return raw
 };
 bridge.hud=raw=>{
  hud=bridge.phoneStats=JSON.parse(raw);
  if(!ready)return;
  draw();adjustRate(hud[10])
 };
 function lotusButtons(state){
  const [,phase,paused,out]=state;
  $('caps').innerHTML='<span></span><div class="touch-tools battle-tools">'+(paused?btn('lotus/exit',online?'退出房间':'返回沙盒','tool'):'')+btn('lotus/menu',paused?'继续':'菜单','tool','bars')+'</div>';
  $('actions').innerHTML=paused||out?'':hold(1,'冲刺','sprint','run')
    +hold(16,'射击','round primary-action','tap')
    +(phase===2?btn('lotus/dash','闪身','round aim','tap'):hold(1024,'瞄准','round aim','tap'))
    +hold(4,'跳跃','round secondary-action','jump');
  $('radial').hidden=true;$('touch-message').textContent='';$('near-life').textContent='';$('hint').classList.remove('on');
 }
 function competitionButtons(m,watch){
  $('caps').innerHTML='<span></span><div class="touch-tools battle-tools">'+btn('br/score','战绩','tool')+btn('br/map','地图','tool','map')+btn('br/pause','菜单','tool','bars')+'</div>';
  let html=hold(1,m===0?'冲刺':'加速','sprint','run');
  if(watch)html=btn('br/jump','下一位','round primary-action');
  else if(m!==0)html+=hold(2,'刹车','round secondary-action')+btn('br/use','下车','round primary-action');
  else{
    html+=hold(16,'射击','round primary-action','tap')+hold(1024,'瞄准','round aim','tap')
      +btn('br/jump','跳跃','round secondary-action','jump')+btn('br/use','拾取','round br-pick')
      +'<div class="battle-rail">'+btn('br/med','治疗')+btn('br/swap','切枪')+btn('br/reload','换弹')+btn('br/inspect','检视')+'</div>';
  }
  $('actions').innerHTML=html;$('radial').hidden=true;
  $('touch-message').textContent='';$('near-life').textContent='';$('hint').classList.remove('on');
 }
 function buttons(m,arena,weapon){
  const chair=!arena && m===0 && hud[39]==='seat'&&hud[42]==='起身';
  $('caps').innerHTML='<button data-cmd="map" id="gps">'+ico('map')+'<span><b id="loc"></b><small id="speed"></small></span></button><div class="touch-tools">'+(arena?btn('arsenal',guns[weapon],'tool gun','down'):'')+btn('rides',rideName[m],'tool','down')+'<button class="tool menu" data-cmd="pause" aria-label="菜单">'+ico('bars')+'</button></div>';
  let html=hold(1,m===0?'快跑':m===4?'翻滚':'加速','sprint','run');
  if(m===0)html+=btn('jump','跳跃','round secondary-action','jump');
  if(m===1||m===2)html+=hold(2,'刹车','round secondary-action');
  if(m===2)html+=btn('blade','铲斗','round extra-action');
  if(m===3)html+=hold(4,'上升','round secondary-action')+hold(8,'下降','round extra-action');
  if(m===4)html+=hold(2,'刹车','round secondary-action')+hold(64,'左舵','rudder-left')+hold(128,'右舵','rudder-right');
  if(arena){
   html+=hold(16,m===4?'连投':'发射','round primary-action','launch');
   if(m===4)html+=hold(32,'机枪','round extra-action');
   html+=hold(1024,m===4?'俯视':'瞄准','round aim','tap')
  }else if(chair){
   html='<div class="shift-chairs">'+btn('chair/l','左移','tool')+btn('chair/u','前排','tool')+btn('chair/d','后排','tool')+btn('chair/r','右移','tool')+'</div>'+btn('use','起身','round primary-action');
  }else html+=m===0?btn('use','互动','round primary-action'):btn('walk','步行','round primary-action');
  $('actions').innerHTML=html;
  $('radial').hidden=!arena;
 }
 function title(word,content,cl=''){
  return '<section class="touch-card '+cl+'"><div class="touch-title"><b>'+word+'</b><button aria-label="关闭" data-cmd="close">'+ico('x')+'</button></div>'+content+'</section>'
 }
 const grid=items=>'<div class="chip-grid">'+items.join('')+'</div>';
 function panel(s,m,a,w){
  const stage=$('hud-pages');
  stage.className='';
  let page='';
  if(s.startsWith('br_')){stage.className='transparent';page=''}else if(s==='actors'||s==='map'){stage.className='selector';page=cardPage(s,hud)}else if(s==='home'){
   stage.className='start';
   page='<div class="touch-home"><small>厦门工学院　/　单人游玩<span id="touch-visits"></span></small><h2>奶蛙<span>游厦工</span></h2><div class="home-switch">'+btn('mode0','日常漫游',hud[22]?'':'chosen')+btn('mode1','破坏沙盒',hud[22]?'chosen':'')+btn('battle','吃鸡模式','br-entry')+'</div><p>'+(hud[22]?'撞断树木、推倒墙面，随时可以复原。':'逛逛学生街，去书馆坐坐，或在食堂点餐。')+'</p>'+btn('start',hud[22]?'进入沙盒':'进入校园','main-touch','arrow')+'<div class="home-foot">'+btn('actors','更换奶蛙')+btn('quality','画质 · '+shades[level])+btn('landing','返回大厅')+'</div></div>';
  }else if(s==='pause'){
   page=pauseMenu(hud,drawer,level,shades,title,!!(doc.requestFullscreen||doc.webkitRequestFullscreen),online);
  }else if(s){
   stage.className='transparent';
   page='<button id="touch-back" data-cmd="back">'+ico('back')+'返回</button>';
  }
  if(drawer){
   stage.className='';
   if(drawer==='arsenal')page=title('选择武器',choiceSheet(guns,['wep0','wep1','wep2'],m===4?['连投','连续轰炸','重力轰炸']:['范围破坏','按住连发','抛物线'],w)+btn('restore',online?'全房复原':'复原场景','inline-warn'),'toolbox');
   if(drawer==='rides')page=title('切换出行方式',choiceSheet([...rideName,'换视角'],[...rides,'view'],['步行探索','高速驾驶','铲斗作业','自由升降','固定翼飞行','切换镜头'],m),'toolbox');
   if(drawer==='quality')page=title('画面设置',grid(shades.map((k,i)=>btn('t'+i,k,i===level?'chosen':'')))+'<p>流畅档减少远处细节和实时阴影。各档会随帧率自动调整分辨率。</p><small id="phone-fps"></small>','small-card');
   if(drawer==='restore'||drawer==='leave')page=title(drawer==='leave'?(online?'退出当前房间？':'返回单人主页？'):(online?'为房间内所有人复原？':'复原当前场景？'),'<p>'+(drawer==='leave'?'退出后可从大厅重新进入。':'建筑、树木和物品会恢复到初始状态。')+'</p><div class="touch-ask">'+btn('close','取消')+btn(drawer==='leave'?'home':'reset',drawer==='leave'?(online?'退出房间':'返回主页'):(online?'全房复原':'确认复原'),'chosen')+'</div>','small-card')
  }
  stage.innerHTML=page;stage.hidden=!page;window.campusVisitors?.refresh();
  if(page){stage.scrollTop=0;stage.querySelector('.touch-card')?.setAttribute('role','dialog');}
 }
 function draw(){
  const [s,m,a,w,time,place,speed,alt,broken,trees,fps]=hud;
  if(phone.screen!==s){drawer='';phone.screen=s}
  el.classList.toggle('open-game-menu',s==='pause'||!!drawer);
  online=!!hud[24];
  phone.playing=!s;phone.menu=!!s||!!drawer;
  const br=Array.isArray(hud.at(-1))?hud.at(-1):null;
  el.classList.toggle('br-active',!!br);
  const noStick=br?.[0]==='lotus'&&(br[2]||br[3]);
  $('thumb').hidden=!!noStick;
  const sig=[s,m,a,w,br?br.join('-'):'',s==='pause'?time:0,hud[22],online,hud[19],hud[29],hud[32],hud[33],hud[39]==='seat'&&hud[42]==='起身',drawer,level].join('|');
  if(sig!==signature){
   const changed=signature;signature=sig;
   if(changed)reset();
   $('play-pad').hidden=phone.menu;
   if(!phone.menu){if(br?.[0]==="lotus")lotusButtons(br);else if(br)competitionButtons(m,br[2]!==br[3]);else buttons(m,a,w)}
   panel(s,m,a,w);
   el.dataset.mode=m;el.classList.toggle('sandbox',a);
   if(!br&&!s&&!drawer&&m!==phone.lastMode){
    phone.lastMode=m;
    const hint=['左侧摇杆移动 · 拖动画面转向','上推加速 · 下拉倒车','推杆前进 · 点铲斗升降','按住上升或下降 · 松开悬停','左杆油门与滚转 · 右手下拉抬头'][m];
    set('hint',hint);$('hint').classList.add('on');clearTimeout(phone.hint);phone.hint=setTimeout(()=>$('hint').classList.remove('on'),4000);
   }
  }
  if(drawer==='quality')set('phone-fps',fps+' FPS　·　'+canvas.width+' × '+canvas.height);
  if(!phone.menu&&!br){
   const line=String(hud[43]||'').replace(/方向键换座/g,'点按换座').replace(/U 起身/g,'点起身').replace(/按 R/g,'在菜单中').replace(/按 U/g,'点互动').replace(/H 返回跟随/,'从菜单返回跟随');
   const message=$('touch-message');
   set('touch-message',line);
   const tip=m===0&&!a?hud[42]||'':'';
   set('near-life',tip?('互动 · '+tip.split('  ·')[0]):'');
   set('loc',place||'厦门工学院');
   set('speed',m===0?(a?'破坏 '+broken+' 块 · '+trees+' 株':'校园漫游'):speed+' km/h'+(m>=3?'  ·  '+(m===4?hud[30]:alt)+' m':''));
  }
 }
 function click(cmd){
  if(!cmd||!hud)return;
  if(cmd==='resume'&&hud[0]!=='pause')return;
  if(['arsenal','rides','quality','restore','leave','social','options'].includes(cmd)){drawer=cmd;draw();return}
  if(cmd==='close'){
   if(drawer){drawer='';draw()}else if(hud[0]==='pause')add('back');
   return
  }
  if(cmd==='full'){full();return}
  if(cmd==='share'&&online){$('invite').click();return}
  if(/^t[012]$/.test(cmd)){
   level=Number(cmd[1]);bridge.tier=phone.tier=level;add(cmd);
   try{localStorage.setItem('xit-touch-tier',String(level))}catch{}
   slow=fast=0;scale=1;lastChange=performance.now();resize();draw();return
  }
  if(cmd==='landing'){$('friends').click();return}
  if(cmd==='resume')cmd='back';
  if(hud[0]==='pause'&&!['back','home','music','damp'].includes(cmd))add('back');
  if(cmd==='home'&&online){$('return').click()}else add(cmd);
  if(drawer){drawer='';draw()}
 }
 el.addEventListener('click',e=>{if(e.target===$('hud-pages')&&drawer){click('close');return}const target=e.target.closest('[data-cmd]');if(target){e.stopPropagation();click(target.dataset.cmd)}});
 function joystick(t,px,py){
  const ax=(px-t.x)/t.radius,ay=(py-t.y)/t.radius;
  const l=Math.hypot(ax,ay);
  const power=Math.min(1,Math.max(0,(l-.11)/.89));
  x=l>0?ax/l*power:0;y=l>0?-ay/l*power:0;
  $('knob').style.transform='translate('+(x*t.radius)+'px,'+(-y*t.radius)+'px)';
  dirty=true
 }
 function look(t,e){
  const factor=Math.min(3,1040/Math.max(innerWidth,innerHeight));
  const k=(mask&1024)?.56:1;
  dx+=(e.clientX-t.x)*factor*k;dy+=(e.clientY-t.y)*factor*k;
  t.x=e.clientX;t.y=e.clientY;dirty=true;
 }
 function recompute(){
  mask=0;for(const f of fingers.values())if(f.mask)mask|=f.mask;
  dirty=true
 }
 el.addEventListener('pointerdown',e=>{
  if(close.open||!hud||e.target.closest('[data-cmd]'))return;
  if(e.pointerType==='mouse'&&e.button!==0)return;
  const h=e.target.closest('[data-hold]');
  if(e.target.closest('.touch-card,.touch-home,.selection'))return;
  const t={x:e.clientX,y:e.clientY,id:e.pointerId};
  if(phone.menu){
   if(!drawer&&!['pause','home'].includes(hud[0]))t.tap=true;else return
  }else if(h){
   t.mask=Number(h.dataset.hold);t.node=h;h.classList.add('held');
   if(t.mask===16)add('fire');
   if(t.mask===4&&hud?.at(-1)?.[0]==='lotus')add('jump');
   if(t.mask===32)add('gun_tap');
  }else if(!$('thumb').hidden&&stickID===null&&(e.target.closest('#thumb')||(e.clientX<innerWidth*.34&&e.clientY>innerHeight*.43))){
   const thumb=$('thumb'),box=thumb.getBoundingClientRect();stickID=t.id;
   t.x=box.left+box.width/2;t.y=box.top+box.height/2;t.radius=box.width*.34;
   if(Math.hypot(e.clientX-t.x,e.clientY-t.y)>box.width*.64){t.x=e.clientX;t.y=e.clientY}
   thumb.classList.add('held');joystick(t,e.clientX,e.clientY)
  }else if(lookID===null)lookID=t.id;else return;
  fingers.set(t.id,t);recompute();
  el.setPointerCapture(e.pointerId);e.preventDefault();
 });
 el.addEventListener('pointermove',e=>{
  const t=fingers.get(e.pointerId);if(!t)return;
  if(t.tap&&hud[0]==='br_gear'){
    if(Math.hypot(e.clientX-t.x,e.clientY-t.y)>5||t.swipe){
     add('br/drag/'+(e.clientX-t.x)*1.25+'/'+(e.clientY-t.y)*1.25);t.x=e.clientX;t.y=e.clientY;t.swipe=true;
    }
   }else if(t.id===stickID)joystick(t,e.clientX,e.clientY);
  else if(t.id===lookID||t.mask===16||t.mask===32||t.mask===1024)look(t,e);
  e.preventDefault()
 });
 function release(e){
  const t=fingers.get(e.pointerId);if(!t)return;
  if(t.id===stickID){x=y=0;$('knob').style.transform='';$('thumb').classList.remove('held');stickID=null}
  if(t.id===lookID)lookID=null;
  if(t.node)t.node.classList.remove('held');
  if(t.tap&&!t.swipe&&e.type==='pointerup'&&Math.hypot(e.clientX-t.x,e.clientY-t.y)<20){
   const b=canvas.getBoundingClientRect();add('tap/'+((t.x-b.left)/b.width)+'/'+((t.y-b.top)/b.height))
  }
  fingers.delete(t.id);recompute()
 }
 for(const k of ['pointerup','pointercancel','lostpointercapture'])el.addEventListener(k,release);
 resize()
}
