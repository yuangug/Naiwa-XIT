// Detail belongs to this view only. The server always receives original campus IDs.
export function streamDetails(meta,read,phone) {
 const list=Object.entries(meta.near).map(([id,d])=>({id:+id,pack:meta.packs[d[0]][0],start:d[1],size:d[2],hash:d[3],x:d[4],z:d[5],w:d[6],h:d[7],tri:d[8]}));
 const installed=new Map(),waiting=new Map(),loading=new Set(),faults=new Map();
 let work=[],wanted=new Set(),remove=[],gx=1e6,gz=1e6,last=0,lastTier=-1,next=0,mode=-1,dim=false,lastEye=0;
 const mb=1e6;
 const stats=phone.stream={requested:0,received:0,cached:0,errors:0,live:0,bytes:0,ready:0,limit:0};
 const saving=!!navigator.connection?.saveData;
 function go(){
  if(document.hidden||waiting.size>4||dim)return;
  while(work.length&&loading.size<(saving?1:2)){
   const it=work.shift();
   if(loading.has(it.id)||waiting.has(it.id)||installed.has(it.id)||!wanted.has(it.id)||(faults.get(it.id)||0)>Date.now())continue;
   loading.add(it.id);stats.requested++;
   read(it.hash,it.size,[it.pack,it.size,'bytes='+it.start+'-'+(it.start+it.size-1)]).then(([buf,hit])=>{
    if(wanted.has(it.id))waiting.set(it.id,{it,buf:new Uint8Array(buf)});
    if(hit)stats.cached+=it.size;else stats.received+=it.size;
    faults.delete(it.id);
   }).catch(e=>{stats.errors++;faults.set(it.id,Date.now()+(e.quota?3600000:30000))}).finally(()=>{
    stats.ready=waiting.size;loading.delete(it.id);go()
   });
  }
 }
 return {
  nearby(x,y,z,m,t){
   const now=performance.now();
   if(document.hidden||!phone.playing||phone.menu)return;
   const distant=(m===4&&y>46)||(m===3&&y>62);
   if(t===lastTier&&m===mode&&distant===dim&&now-last<1800&&(x-gx)**2+(z-gz)**2<(m===0?5:28))return;
   gx=x;gz=z;mode=m;lastTier=t;last=now;dim=distant;lastEye=y;
   const radius=saving?24:[36,56,81][t],hard=saving?3:[6,11,17][t],max=saving?14:[34,58,82][t];
   const candidates=[];
   if(!dim)for(const it of list){
    const dx=Math.max(0,Math.abs(x-it.x)-it.w),dz=Math.max(0,Math.abs(z-it.z)-it.h);
    if(dx>radius+16||dz>radius+16)continue;
    const d=Math.sqrt(dx*dx+dz*dz)-(installed.has(it.id)?10:0);
    if(d>radius)continue;
    it.distance=d;
    candidates.push(it)
   }
   candidates.sort((a,b)=>a.distance-b.distance||b.tri-a.tri);
   wanted=new Set();work=[];let amount=0;
   for(const it of candidates){
    if(wanted.size>=max)break;
    if(amount+it.size>hard*mb)continue;
    amount+=it.size;wanted.add(it.id);
    if(!installed.has(it.id))work.push(it)
   }
   for(const id of waiting.keys())if(!wanted.has(id))waiting.delete(id);
   remove=Array.from(installed.keys()).filter(id=>!wanted.has(id)&&(faults.get(id)||0)<=Date.now());
   stats.limit=hard;stats.ready=waiting.size;go()
  },
  detail(){
   if(document.hidden||!phone.playing||phone.menu||performance.now()<next)return 0;
   if(remove.length)return -remove.pop();
   return waiting.size?waiting.keys().next().value:0;
  },
  high(id){return waiting.get(id)?.buf||null},
  installed(id,ok){
   if(id<0){
    if(ok){stats.bytes-=installed.get(-id)?.size||0;installed.delete(-id)}
    else faults.set(-id,Date.now()+4000)
   }else{
    const item=waiting.get(id);
    if(ok&&item){installed.set(id,item.it);stats.bytes+=item.it.size}
    else faults.set(id,Date.now()+10000);
    waiting.delete(id);stats.ready=waiting.size;
   }
   stats.live=installed.size;
   next=performance.now()+(lastTier===0?94:48);go()
  }
 };
}
