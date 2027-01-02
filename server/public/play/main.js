import {playable} from './presence.js';
import {ExportData,launch} from './assets.js';
import {useTouch,installTouch} from './phone.js';
const mobile=useTouch();
import {downloadPanel} from './release.js';
import {mountDirectory} from './directory.js';
import {Party,roomCode,invitation} from './room.js';
const $=s=>document.getElementById(s);
const canvas=$('canvas'),modal=$('dialog'),entry=$('entry'),loading=$('loading');
const places=[['car1','一号门'],['car2','四号门'],['cover2','红砖长廊'],['cover0','校名墙'],['cover5','一号门 · 黄昏']];
let slide=0,party=null,phase='landing',hasGame=false,screen='home',pulse=0,roster=[],lastOpen='solo',lastCode='',health='live',prefill=roomCode(new URL(location.href).searchParams.get('room')),queued={},lastPose=[86.44,-2.85,183.81,.625,0,0,0,0,0,0,0,0];
let shaderCount=0,shaderTotal=0,downloaded=false;
const syntax=/^[A-HJ-NP-Z2-9]{8}$/;
const ref=syntax.test(prefill)?prefill:'';
function focus(){canvas.focus({preventScroll:true})}
function toast(message){
 const el=$('note-pop');
 clearTimeout(pulse);el.innerText=message;el.hidden=false;
 pulse=setTimeout(()=>{el.hidden=true},2500);
}
function next(d){
 slide=(slide+places.length+d)%places.length;
 $('view').style.backgroundImage='url(/play/'+places[slide][0]+'.jpg)';
 $('caption').textContent=places[slide][1];
}
$('next').onclick=()=>next(1);$('prev').onclick=()=>next(-1);
$('fullscreen').onclick=()=>{if(mobile&&window.xit?.touch){window.xit.touch.full();return}if(document.fullscreenElement)document.exitFullscreen?.();else document.documentElement.requestFullscreen?.().catch(()=>toast('请在浏览器中按 F11 全屏'))};
function openPanel(id){
 for(const el of ['manual','room','join'])$(el+'-panel').hidden=el!==id;
 if(!modal.open)modal.showModal();
 if(id==='join'){$('code-error').textContent='';$('code').value=ref;$('code').focus();$('code').select()}
}
$('manual').onclick=$('how').onclick=()=>openPanel('manual');
$('close').onclick=()=>modal.close();modal.onclose=()=>{if(hasGame)focus()};
$('join').onclick=()=>openPanel('join');
// Permit full links from a Windows host, but don't redirect to arbitrary origins.
$('code').addEventListener('paste',e=>{
 const raw=(e.clipboardData?.getData('text/plain')||'').trim();
 if(!raw.includes('://'))return;
 e.preventDefault();
 try{
  const u=new URL(raw);
  if(u.origin!==location.origin)throw Error('server');
  const code=(u.searchParams.get('room')||'').toUpperCase();
  if(!syntax.test(code))throw Error('code');
  $('code').value=code;$('code-error').textContent='';
 }catch(err){$('code').value='';$('code-error').textContent=err.message==='server'?'邀请链接来自另一台服务器，请确认地址。':'邀请链接里没有有效的房间码。'}
});
$('code').addEventListener('input',()=>{$('code-error').textContent=''});
$('room-form').onsubmit=e=>{
 e.preventDefault();const value=($('code').value||'').trim().replace(/[\s-]/g,'').toUpperCase();
 if(value==='66666666'||value==='86868686'){
  window.__brReward=value;
  try{localStorage.setItem('xit-br-looks-v1',String((Number(localStorage.getItem('xit-br-looks-v1'))||0)|(value==='66666666'?1:2)))}catch{}
  modal.close();$('code').value='';competition('');return;
 }
 if(!syntax.test(value)){$('code-error').textContent='请检查房间码，共 8 位，不含 I、O、0 或 1。';return}
 modal.close();start('join',value)
};
function showInvitation(){
 if(ref){$('create-word').textContent='加入好友房间';$('pitch').textContent='朋友邀请你加入房间 '+ref+'，一起逛校园。';$('join').textContent='其他房间'}
 if(mobile)$('note').textContent='建议横屏 · 首次约 317 MB，附近细节按需载入。';
}
showInvitation();
const directory=mountDirectory({start,byCode:()=>openPanel('join')});
let lastPublic=false;
const back=()=>{if(party)party.close();location.replace(location.origin+'/')};
$('create').onclick=()=>ref?start('join',ref):directory.make();
const batt=new URL(location.href).searchParams.get('battle')?.trim().toUpperCase()||'';
const invited=/^[A-HJ-NP-Z2-9]{6}$/.test(batt);
function competition(code){
 const url=new URL(location.href);
 url.searchParams.delete('room');url.searchParams.delete('battle');url.searchParams.delete('survival');
 if(code)url.searchParams.set('battle',code);else url.searchParams.set('survival','1');
 history.replaceState(null,'',url);
 if(hasGame)queued.battle=code||'';
 start('solo','')
}
$('survival').onclick=()=>competition(invited?batt:'');
if(invited){
 $('create-word').textContent='加入吃鸡房间';
 $('pitch').textContent='朋友邀请你参加吃鸡对局，房间码 '+batt+'。';
 $('create').onclick=()=>competition(batt);$('join').onclick=()=>competition('');
 $('join').textContent='其他对局';
}
$('solo').onclick=()=>{
 history.replaceState(null,'',location.pathname+(mobile?'?mobile=1':''));
 start('solo','')
};
$('friends').onclick=()=>{if(hasGame){phase='landing';showLanding();history.replaceState(null,'','/')}};
$('cancel').onclick=$('dismiss').onclick=back;
$('again').onclick=()=>{
 if(!started){start(lastOpen,lastCode,lastPublic);return}
 sessionStorage.setItem('resume-xit',JSON.stringify([lastOpen,lastCode]));
 location.reload();
};
function showLanding(){
 window.xit.touch?.visible(false);
 $('landing').hidden=false;$('entry').hidden=false;loading.hidden=true;
 $('failure').hidden=true;$('friends').hidden=$('mini').hidden=true;
 if(hasGame)$('note').textContent='校园已加载。创建房间邀请朋友，或返回单人游玩。';
}
async function copy(){
 if(!party?.code)return;
 const value=invitation(party.code);
 try{await navigator.clipboard.writeText(value);if(modal.open)modal.close();toast('已复制邀请链接，发给朋友即可同房')}
 catch{window.prompt('复制邀请链接',value)}
}
for(const id of ['invite','copy','ready-copy'])$(id).onclick=copy;
$('room-open').onclick=()=>{if(!document.pointerLockElement)openPanel('room')};
$('return').onclick=()=>{modal.close();detach();queued={exit:true};focus()};
function detach(){
 party?.close();party=null;roster=[];health='live';queued={};history.replaceState(null,'','/');updateUI();
}
let inLotus=false;
function updateUI(){
 const online=!!party?.code;
 $('mini').hidden=!(online&&!inLotus&&hasGame&&phase==='play'&&!screen.endsWith('!'));
 $('friends').hidden=!(hasGame&&phase==='play'&&!online&&screen==='home');
 $('ready-row').hidden=!online;
 if(!online)return;
 const n=Math.max(1,roster.length),code=party.code;
 $('status-dot').classList.toggle('wait',health!=='live');
 $('room-label').textContent=health==='retry'?'正在重连':code;
 $('count').textContent=n+'/4';
 $('room-code').textContent=code;
 $('ready-code').textContent=(party.listed?'公开房间 ':'仅邀请 ')+code;
 $('room-panel').querySelector('h2').textContent=party.listed?party.name:'仅邀请房间';
 $('network').textContent=health==='retry'?'网络波动，正在重连。':health==='catching'?'正在同步场景…':party.listed?'公开房间，其他玩家可从房间列表直接加入。':'凭房间码或邀请链接加入，房间列表中不可见。';
 $('seats').textContent=n+' / 4 人';
}
let started=false;
function failure(e){
 console.warn('校园加载暂停',e.message);
 phase='error';window.xit.touch?.visible(false);
 if(party)party.close();
 party=null;updateUI();
 entry.hidden=loading.hidden=true;$('failure').hidden=false;$('landing').hidden=false;
 $('why').textContent=e.message?.includes('资源请求失败')?'有部分资源暂时无法下载，重试会保留已完成的分块。':/[\u4e00-\u9fff]/.test(e.message)?e.message:'连接未完成，请检查网络后重试。已下载的资源会尽量保留。';
}
async function start(op,code='',listed=false,fromList=false){
 if(phase==='loading')return;
 phase='loading';lastOpen=op;lastCode=code;lastPublic=listed;
 entry.hidden=$('failure').hidden=true;loading.hidden=false;
 $('phase').textContent=op==='solo'?'准备校园':op==='create'?'正在创建房间':'正在加入房间';
 $('ratio').textContent='';$('size').textContent='正在检查本地缓存';$('fill').style.width='0%';
 try{
  if(op!=='solo'){
   if(invited)history.replaceState(null,'',location.pathname);
   const session=new Party({
    pose:()=>lastPose,
    climate:v=>queued.wx=v,
    lotus:(v,lag)=>{queued.lotus=v;queued.lotusLag=lag},
    people:(rows,id,replaying,serverTime)=>{
     // Reservations made while the game is loading have a bootstrap pose,
     // not coordinates to draw. Wait for the first real spawn.
     rows=rows.filter(row=>row[1]===id||row[2][0]!==86.44||row[2][1]!==-2.85||row[2][2]!==183.81);
     const countChanged=roster.length!==rows.length,previous=roster;
     roster=rows;
     if(countChanged||rows.some((v,i)=>v[1]!==id&&(previous[i]?.[1]!==v[1]||previous[i]?.[3]!==v[3]))){
      queued.others=rows.filter(row=>row[1]!==id).map(row=>[...row,serverTime-row[4]]);
     }
     if(countChanged)updateUI()
    },
    seat:(slot)=>{if(hasGame)queued.reseat=slot},
    event:(a,other,silent)=>{(queued.events??=[]).push([a,!!silent])},
    notice:m=>queued.message=m,
    health:(s)=>{if(health!==s){health=s;updateUI()}},
    lost:m=>{detach();if(hasGame)queued={exit:true};else{lastOpen='solo';lastCode=''}toast(m)}
   });
   const result=await session.open(code,listed);
   if(!result)return;
   party=session;lastCode=party.code;lastOpen='join';
   history.replaceState(null,'',invitation(party.code));
   session.start();updateUI();
  }
  if(hasGame){enter();return}
  started=true;
  $('phase').textContent=mobile?'载入手机版校园':'载入原版校园';
  await launch(canvas,window.xit,progress,log,failure);
 }catch(e){
  if(fromList&&!party){phase='landing';showLanding();directory.browse(e.message||'加入失败，请刷新后再试。');return}
  failure(e)
 }
}
function progress(now,total,hits){
 const p=Math.min(100,now/total*100),mb=n=>Math.round(n/1e6);
 $('fill').style.width=p+'%';$('ratio').textContent=Math.floor(p)+'%';
 $('size').textContent=mb(now)+' / '+mb(total)+' MB'+(hits?'　·　缓存 '+mb(hits)+' MB':'');
 if(p>=99.999){downloaded=true;shaderProgress(shaderCount,shaderTotal)}
}
function shaderProgress(done,total){
 shaderCount=done;shaderTotal=total;
 if(!downloaded||hasGame)return;
 if(total>0&&done<total){
  $('phase').textContent='预编译光照与特效';
  $('ratio').textContent=Math.floor(done/total*100)+'%';
  $('size').textContent='校园已下载。正在提前准备车辆、树木和破坏效果。';
  $('fill').style.width=done/total*100+'%';
 }
}
function log(line){
 console.log(line);
 if(!hasGame&&line.includes('LOADING_CAMPUS')){
  $('fill').style.width='100%';loading.classList.add('preparing');$('phase').textContent='构建三维场景';$('ratio').textContent='';$('size').textContent='下载完成，正在载入游戏引擎。';
 }else if(line.includes('SURFACES'))$('size').textContent='正在载入建筑、树木和道路材质。';
 else if(line.includes('WORLD_READY')){$('phase').textContent='准备光照与阴影';$('size').textContent='首次着色器编译可能需要一两分钟，请保持页面打开。'}
}
function enter(){
 phase='play';$('landing').hidden=true;window.xit.touch?.visible(true);
 if(party){queued.join=party.slot;if(party.wx)queued.wx=party.wx}
 focus();updateUI();
}
window.xit={
 data:null,stats:null,shader:shaderProgress,
 ready(){hasGame=true;playable();enter()},
 screen(name){screen=name;updateUI()},
 take(){
  if(!Object.keys(queued).length)return '';
  const out=queued;queued={};return JSON.stringify(out)
 },
 report(report){this.stats=JSON.parse(report)},
 lotusView(value){inLotus=!!value;updateUI()},
 lotus(raw){if(party)party.lotus=JSON.parse(raw)},
 weather(rev,sky){
  if(!party||!party.wx||!party.wx[6]||party.wx[0]!==rev)return;
  party.requestWx=[rev,sky];party.lastMoved=performance.now();party.schedule(0)
 },
 pose(raw){const next=JSON.parse(raw);if(next.length===12&&next.every(Number.isFinite))lastPose=next},
 publish(raw){if(party)party.publish(JSON.parse(raw))},
 leaveGame(){detach()},
 exitGame(){back()},
 want(tile,urgent){this.data.want(tile,urgent)},
 available(tile){return this.data.tiles.has(tile)},
 failed(tile){return this.data.failed(tile)},
 tile(tile,expanded=false){return this.data.tile(tile,expanded)}
};
if(mobile)installTouch(window.xit,canvas,toast);
downloadPanel(mobile,ref||invited);
if(!mobile&&canvas.requestPointerLock){
 const grab=canvas.requestPointerLock.bind(canvas);
 canvas.requestPointerLock=function(){
  if(document.pointerLockElement===canvas||navigator.userActivation&&!navigator.userActivation.isActive){
   if(!document.pointerLockElement)setTimeout(()=>{if(!document.pointerLockElement&&phase==='play')toast('点击画面控制视角，按 Esc 暂停')},300);
   return Promise.resolve();
  }
  return Promise.resolve(grab()).catch(()=>{});
 };
}
canvas.addEventListener('contextmenu',e=>e.preventDefault());
canvas.addEventListener('webglcontextlost',e=>{e.preventDefault();failure(Error('浏览器图形上下文已丢失，请关闭其他游戏窗口后重试。'))});
canvas.addEventListener('pointerdown',()=>{
 if(!mobile&&screen===''&&!document.pointerLockElement&&canvas.requestPointerLock)canvas.requestPointerLock()?.catch(()=>{});
});
document.addEventListener('keydown',e=>{
 if(directory.isOpen()||$('pc-download').open)return;
 if(e.key==='Enter'&&phase==='landing'&&!modal.open&&document.activeElement===document.body)$('create').click();
 if(phase!=='play'||modal.open)return;
 if(e.key==='F11'||e.metaKey)return;
 if((e.key==='F2'||e.key==='Insert')&&party){e.preventDefault();copy()}
});
document.addEventListener('pointerlockerror',()=>{if(!mobile&&screen===''&&phase==='play')toast('点一下游戏画面以控制视角')});
const again=sessionStorage.getItem('resume-xit');
if(again){sessionStorage.removeItem('resume-xit');try{const [op,code]=JSON.parse(again);if(['create','join','solo'].includes(op))start(op,code)}catch{}}
