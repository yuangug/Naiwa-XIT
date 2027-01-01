// This is a causal event stream. Poses are replaceable. Persistent events are
// sequenced by the server and acknowledged by their client-generated nonce.
const now=()=>performance.now();
const ticket=()=>Array.from(crypto.getRandomValues(new Uint8Array(16)),b=>b.toString(16).padStart(2,'0')).join('');
const messages={quota:'本服的联机流量已用完，请先单人游玩。',full:'这间房已有 4 人，换个房间试试',missing:'房间已过期或不存在',code:'请输入 8 位房间码',expired:'正在重连',offline:'联机服务暂时没有响应',format:'网络消息格式有误'};
async function post(body,ms=7500){
 const c=new AbortController(),timer=setTimeout(()=>c.abort(),ms);
 try {
  const r=await fetch('/api/rooms382',{method:'POST',body:JSON.stringify(body),headers:{'Content-Type':'application/json'},cache:'no-store',signal:c.signal});
  const v=await r.json();
  if(!r.ok)throw Object.assign(new Error(messages[v.error]||'房间服务暂不可用'),{kind:v.error,status:r.status});
  return v;
 }finally{clearTimeout(timer)}
}
export async function publicRooms(page=0){
 const r=await post({op:'list',page},6500);
 if(!Array.isArray(r?.rooms)||!Number.isInteger(r.total)||r.size!==4||r.page!==page)throw Error('列表不可用');
 return r;
}
export function roomCode(s){return (s||'').trim().replace(/[\s-]/g,'').toUpperCase().slice(0,8)}
export function invitation(code){
 const url=new URL(location.origin+'/');if(code)url.searchParams.set('room',code);
 return url.href
}
export class Party {
 constructor(events){
  this.handlers=events;
  this.token=ticket();this.key=ticket().slice(0,7);
  this.serial=0;this.events=[];this.since=0;this.tick=0;this.fail=0;
  this.closed=false;this.online=false;this.started=false;this.peers=1;
  this.rtt=0;this.lastMoved=0;this.replaying=true;
  this.poke=()=>!document.hidden&&this.schedule(0);
  this.leave=ev=>{if(!ev.persisted)this.close()};
 }
 async open(code,listed=false){
  const r=await post({code,token:this.token,pose:this.handlers.pose(),op:code?'join':'create',...(code?{}:{listed})},14000);
  Object.assign(this,r);
  if(this.closed){this.release();return}
  this.online=true;
  document.addEventListener('visibilitychange',this.poke);
  window.addEventListener('online',this.poke);
  window.addEventListener('pagehide',this.leave);
  return r
 }
 start(){this.started=true;this.schedule(0)}
 publish(a){
  if(!this.started||this.closed)return;
  const nonce=this.key+(++this.serial).toString(36);
  // No event older than a local reset needs to be resent after a disconnect.
  if(!a[0])this.events=this.events.slice(0,this.sent||0);
  this.events.push({a,nonce});this.lastMoved=now();this.schedule(0);
 }
 schedule(ms){
  if(this.closed||this.sending||!this.started)return;
  clearTimeout(this.timer);this.timer=setTimeout(()=>this.flush(),ms);
 }
 health(status){this.handlers.health?.(status,this.rtt,this.events.length)}
 async flush(){
  if(this.sending||this.closed)return;
  this.sending=true;let delay=180;
  const start=now(),pose=this.handlers.pose(),sent=this.events.slice(0,8);
  this.sent=sent.length;
  try{
   if(this.fail>=2||this.renew){
    const info=await post({op:'join',token:this.token,code:this.code,pose});
    if(this.closed){this.release();return}
    if(info.player!==this.player){
     this.since=0;this.replaying=true;this.handlers.event([0],false,true);
     this.handlers.seat?.(info.slot,info.player);
    }
    Object.assign(this,info);
    this.renew=false;this.tick=0;
   }
   const r=await post({op:'sync',token:this.token,code:this.code,pose,tick:++this.tick,since:this.since,actions:sent,lotus:this.lotus,...(this.requestWx?{wx:this.requestWx}:{})});
   if(this.closed)return;
   this.events.splice(0,sent.length);
   this.rtt=Math.round(now()-start);this.peers=r.people.length;
   const motion=JSON.stringify(pose);
   if(this.lastPose!==motion||sent.length||r.log.length)this.lastMoved=now();
   this.lastPose=motion;
   if(r.wx){
    this.wx=r.wx
    if(this.requestWx && (this.requestWx[0]!==r.wx[0]||!r.wx[6]||this.requestWx[1]===r.wx[1]))this.requestWx=null
    this.handlers.climate?.(r.wx)
   }
   this.handlers.lotus?.(r.lotus??null,this.rtt);
   this.handlers.people(r.people,this.player,this.replaying,r.now);
   // Optimistic local changes are already visible. On an ordering conflict, a
   // remote reset must also clear earlier optimistic actions. Replay live ones.
   let reset=-1;
   for(const [seq,id,nonce,a,age] of r.log){
    if(seq<=this.since)continue;
    this.since=seq;
    if(a[0]===0)reset=seq;
    if(id!==this.player||reset>=0||this.replaying){
     this.handlers.event(a,id!==this.player,this.replaying||age>2800||id===this.player);
    }
   }
   if(reset>=0)for(const ev of this.events)this.handlers.event(ev.a,false,true);
   if(!r.more)this.replaying=false;
   if(this.fail)this.handlers.notice('已恢复联机');
   this.fail=0;this.online=true;this.health(r.more?'catching':'live');
   const idle=now()-this.lastMoved;
   const cadence=r.lotus?96:this.peers<2?(idle<1900?400:900):idle>14000?320:108;
   delay=(r.more||this.events.length)?8:document.hidden?2000:Math.max(12,cadence-this.rtt);
  }catch(e){
   if(this.closed)return;
   if(['action','pose','format','ticket','size','missing','full','quota'].includes(e.kind)){
    this.close();this.handlers.lost(e.message);return
   }
   if(e.kind==='expired')this.renew=true;
   this.fail++;this.online=false;
   if(this.fail===1)this.health('retry');
   delay=this.renew&&this.fail===1?80:Math.min(4500,250*(1<<Math.min(5,this.fail-1)));
  }finally{
   this.sent=0;this.sending=false;this.schedule(delay);
  }
 }
 release(){
  if(!this.code)return;
  fetch('/api/rooms382',{method:'POST',keepalive:true,headers:{'Content-Type':'application/json'},body:JSON.stringify({op:'leave',code:this.code,token:this.token})}).catch(()=>{});
 }
 close(){
  if(this.closed)return;
  this.closed=true;clearTimeout(this.timer);
  document.removeEventListener('visibilitychange',this.poke);
  window.removeEventListener('online',this.poke);
  window.removeEventListener('pagehide',this.leave);
  this.release();
 }
}
