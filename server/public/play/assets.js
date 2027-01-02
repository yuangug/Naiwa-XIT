// Shared cache of verified immutable byte ranges. Reopening a room or an
// interrupted download does not require fetching completed blocks again.
import {warm} from './warm.js';
import {registerVista} from './vista.js';
const url=key=>'/api/game/'+key;
const sleep=ms=>new Promise(resolve=>setTimeout(resolve,ms));
// Optional LAN play over a private IPv4 address. Validate the same content
// hashes even where the browser only provides Web Crypto on secure origins.
const localSubnet=location.protocol==='http:'&&/^(?:10|192\.168|172\.(?:1[6-9]|2\d|3[01]))\./.test(location.hostname)&&/^\d+\.\d+\.\d+\.\d+$/.test(location.hostname);
let localDigest;
const sha=async buf=>{
 if(crypto.subtle)return Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',buf)),b=>b.toString(16).padStart(2,'0')).join('');
 if(!localSubnet)throw Error('请使用 HTTPS 地址。');
 localDigest??=import('./js-sha256-0.11.1.js').then(()=>window.sha256);
 return (await localDigest)(new Uint8Array(buf))
};
const cachePromise=(async()=>{try{return await caches.open('xit-original-v1')}catch{return null}})();
const MEG=1e6;
export async function block(hash,bytes,tile=null){
 const [key,length,header]=tile||[hash,bytes,null];
 const cache=await cachePromise;
 const local=location.origin+'/__campus/'+hash;
 if(cache){
  try{
   const hit=await cache.match(local);
   if(hit){
    const bytes=await hit.arrayBuffer();
    if(bytes.byteLength===length&&await sha(bytes)===hash)return [bytes,true];
    await cache.delete(local);
   }
  }catch{}
 }
 for(let n=0;n<5;n++){
  if(n)await sleep(450*2**n);
  const abort=new AbortController(),timer=setTimeout(()=>abort.abort(),45000+n*10000);
  try{
   const req=await fetch(url(key)+(header?'?tile='+hash.slice(0,16):''),{signal:abort.signal,headers:header?{Range:header}:{},cache:n?'reload':'default'});
   if(req.status===429&&req.headers.get('X-XIT-Limit')==='transfer')throw Object.assign(Error('本服的游戏下载流量已用完。已下载的资源会保留，也可以用 Windows 版加入同一房间。'),{quota:true});
   if(!req.ok)throw Error('资源请求失败 '+req.status);
   let data=await req.arrayBuffer();
   if(header&&req.status===200){
    const offset=+header.match(/\d+/)[0];
    data=data.slice(offset,offset+length);
   }
   if(data.byteLength!==length||await sha(data)!==hash)throw Error('分块校验失败');
   if(cache)try{await cache.put(local,new Response(data,{headers:{'Content-Type':'application/octet-stream'}}))}catch{}
   return [data,false];
  }catch(error){if(n===4||error.quota)throw error}
  finally{clearTimeout(timer)}
 }
}
// Only verified blocks enter this queue. Keep the original zlib copy for retries
// and old clients. Hand off expanded data once, bounded by the cache budget.
class Facades{
 constructor(meta){
  this.worker=null;this.jobs=new Map();this.timeout=0;this.disabled=false;
  this.hot=new Map();this.bytes=0;this.revision=meta.rev;
  this.cap=meta.mobile?8*1024*1024:18*1024*1024;
 }
 abort(){
  this.disabled=true;
  this.worker?.terminate();this.worker=null;
  for(const job of this.jobs.values())job(null);
  this.jobs.clear();
 }
 async expand(id,buf){
  if(this.disabled||buf.byteLength<65536||buf.byteLength<5)return null;
  const size=new DataView(buf).getUint32(0,true);
  if(size+4>this.cap)return null;
  if(!this.worker){
   try{
    const w=new Worker(new URL('./facade-worker.js?v='+this.revision,import.meta.url));
    w.onmessage=({data})=>{
     const finish=this.jobs.get(data.id);
     if(!finish)return;
     this.jobs.delete(data.id);
     finish(data.raw);
     if(!this.jobs.size)this.timeout=setTimeout(()=>{
      if(this.worker===w&&!this.jobs.size){w.terminate();this.worker=null}
     },30000);
    };
    w.onerror=w.onmessageerror=()=>this.abort();
    this.worker=w;
   }catch{this.abort();return null}
  }
  clearTimeout(this.timeout);
  const raw=await new Promise(resolve=>{
   const deadline=setTimeout(()=>this.abort(),1500);
   this.jobs.set(id,data=>{clearTimeout(deadline);resolve(data)});
   // Keep the checked source available if a worker is unavailable or interrupted.
   try{this.worker.postMessage({id,buf})}catch{this.abort()}
  });
  if(!raw||raw.length!==size+4)return null;
  while(this.bytes+raw.length>this.cap&&this.hot.size)this.drop(this.hot.keys().next().value);
  this.hot.set(id,raw);this.bytes+=raw.length;
 }
 drop(id){
  const raw=this.hot.get(id);
  if(raw){this.hot.delete(id);this.bytes-=raw.byteLength}
  return raw;
 }
}
export class ExportData{
 constructor(meta,report){
  this.meta=meta;this.facades=new Facades(meta);this.report=report;this.total=meta.wasm.total+meta.pck.total;
  this.count=0;this.hits=0;this.activity=0;this.tiles=new Map();this.busy=new Map();
  this.faults=new Map();this.queue=[];this.bytes=0;this.downloads=0;
 }
 async build(info,threads){
  const out=new Uint8Array(info.size);
  let k=0;
  const work=async()=>{
   while(k<info.blocks.length){
    const [hash,n,offset,size,gzip]=info.blocks[k++];
    const [raw,cached]=await block(hash,n);
    const buf=gzip?await new Response(new Response(raw).body.pipeThrough(new DecompressionStream('gzip'))).arrayBuffer():raw;
    if(buf.byteLength!==size)throw Error('解压校验失败');
    out.set(new Uint8Array(buf),offset);
    this.count+=n;if(cached)this.hits+=n;
    this.report(this.count,this.total,this.hits);
   }
  };
  await Promise.all(Array.from({length:threads},work));
  return out;
 }
 want(tile,urgent){
  if(!this.meta.tiles[tile]||this.tiles.has(tile))return;
  if(this.busy.has(tile)){
   if(urgent){
    const at=this.queue.indexOf(tile);
    if(at>0){this.queue.splice(at,1);this.queue.unshift(tile)}
   }
   return;
  }
  if(this.failed(tile))return;
  this.busy.set(tile,true);
  if(urgent)this.queue.unshift(tile);else this.queue.push(tile);
  this.next();
 }
 failed(id){return !this.meta.tiles[id]||Date.now()<(this.faults.get(id)||0)}
 async next(){
  if(this.downloads>=(this.meta.mobile?3:5)||!this.queue.length)return;
  const id=this.queue.shift();this.downloads++;
  const [idx,start,len,hash]=this.meta.tiles[id];
  const [pack]=this.meta.packs[idx];
  try{
   const [buf]=await block(hash,len,[pack,len,'bytes='+start+'-'+(start+len-1)]);
   await this.facades.expand(id,buf);
   this.tiles.set(id,new Uint8Array(buf));this.bytes+=len;this.faults.delete(id);
   while(this.bytes>(this.meta.mobile?15:48)*MEG&&this.tiles.size>(this.meta.mobile?10:25)){
    const oldest=this.tiles.keys().next().value;
    this.bytes-=this.tiles.get(oldest).length;this.tiles.delete(oldest);this.facades.drop(oldest);
   }
  }catch(e){
   this.faults.set(id,Date.now()+(e.quota?3600000:5000));
   console.warn('等待建筑分块重试',id,e.message);
  }finally{this.downloads--;this.busy.delete(id);this.next()}
 }
 tile(id,expanded=false){
  const t=this.tiles.get(id);
  if(t){this.tiles.delete(id);this.tiles.set(id,t)}
  return (expanded&&this.facades.drop(id))||t;
 }
}
function script(path){
 return new Promise((resolve,reject)=>{
  const tag=document.createElement('script');
  tag.src=path;tag.onload=resolve;tag.onerror=()=>reject(Error('无法载入游戏引擎'));
  document.head.appendChild(tag);
 });
}
export async function launch(canvas,bridge,progress,log,fail){
 if(!window.WebAssembly||(!window.crypto?.subtle&&!localSubnet)||!window.DecompressionStream)throw Error('请用新版 Safari、Chrome 或 Edge 浏览器打开链接。');
 const temp=document.createElement('canvas').getContext('webgl2');
 if(!temp)throw Error('需要 WebGL 2。请打开浏览器的图形加速，或换用支持的电脑。');
 temp.getExtension('WEBGL_lose_context')?.loseContext();
 const mobile=bridge.touch;
 const res=await fetch(mobile?'/play/phone.json':'/play/manifest.json',{cache:'no-cache'});
 if(!res.ok)throw Error('场景清单暂时不可用');
 const meta=await res.json();
 const data=bridge.data=new ExportData(meta,progress);
 if(mobile){mobile.prepare(meta,block);mobile.resize()}
 await Promise.all([script('/play.js?v='+meta.rev),script('/play/context.js?v='+meta.rev)]);
 window.installDepthPass(canvas);
 const visibility=registerVista(meta.rev).catch(()=>{});
 const preparation=warm(canvas,meta.rev,(a,b)=>bridge.shader(a,b),!!mobile).catch(e=>console.warn('将由引擎编译材质',e.message));
 const options={args:['--main-pack','play.pck'],canvas,canvasResizePolicy:mobile?0:2,executable:'play',
  focusCanvas:false,experimentalVK:false,gdextensionLibs:[],unloadAfterInit:true,
  fileSizes:{'play.pck':meta.pck.size,'play.wasm':meta.wasm.size},
  onExit:()=>bridge.exitGame(),onPrint:(...args)=>log(args.join(' ')),onPrintError:(...args)=>{const s=args.join(' ');console.error(s);if(/memory access out of bounds|out of memory|Aborted\(|Cannot enlarge memory|WebGL context lost/i.test(s))fail(new Error('浏览器图形内存不足，请关闭其他 3D 页面后重试。'))}};
 const engine=new Engine(options);
 window.xitWasm=async()=>new Response(await data.build(meta.wasm,2),{headers:{'Content-Type':'application/wasm','Content-Length':String(meta.wasm.size)}});
 const init=engine.init('play');
 const put=async()=>{const pck=await data.build(meta.pck,mobile?3:6);await engine.preloadFile(pck.buffer,'play.pck')};
 await Promise.all([init,put(),preparation,visibility]);
 delete window.xitWasm;
 log('LOADING_CAMPUS');
 await engine.start();
}
