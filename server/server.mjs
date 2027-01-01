// Node 24+ deployment. Includes the exact room handler compiled from the hosted TypeScript route.
import {createServer} from 'node:http';
import {createReadStream,existsSync,readFileSync,statSync,readdirSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {extname,join,relative,sep} from 'node:path';
import {createHash} from 'node:crypto';
import {presence,pageVisit} from './presence.mjs';
import {budget} from './quota.mjs';
import {BATTLE} from './battle.mjs';
import {BATTLE as BATTLE382} from './battle382.mjs';
import {POST as POST382} from './rooms382.mjs';
import {init as init382,close as close382} from './sqlite382.mjs';
import {POST} from './rooms.mjs';
import {init,close} from './sqlite.mjs';
const root=fileURLToPath(new URL('.',import.meta.url)),pub=join(root,'public');
const m=JSON.parse(readFileSync(join(pub,'play','manifest.json'),'utf8'));
const blocks=new Map([...m.wasm.blocks,...m.pck.blocks,...m.packs].map(([k,s])=>[k,s]));
const phoneFile=join(pub,'play','phone.json');
const phone=existsSync(phoneFile)?JSON.parse(readFileSync(phoneFile,'utf8')):null;
if(phone)for(const [k,s] of [...phone.pck.blocks,...phone.wasm.blocks,...phone.packs])blocks.set(k,s);
const file=k=>join(root,'blocks',k);
const missing=[...blocks].filter(([k,s])=>!/^[0-9a-f]{64}$/.test(k)||!existsSync(file(k))||statSync(file(k)).size!==s);
if(missing.length)throw new Error("Incomplete release. Missing or invalid parts: "+missing.length);
if(process.argv.includes('--verify')){
 let bytes=0;
 for(const [k,s] of blocks){
   const hash=createHash('sha256');
   for await(const chunk of createReadStream(file(k)))hash.update(chunk);
   if(hash.digest('hex')!==k)throw Error('Invalid asset '+k);
   bytes+=s;
 }
 console.log(JSON.stringify({verified:blocks.size,bytes,rev:m.rev,mobile:phone?.rev??null,detail:Object.keys(phone?.near||{}).length,tiles:Object.keys(m.tiles).length}));
 process.exit(0);
}
const allowance=budget();
if(process.argv.includes('--traffic')){
 console.log(JSON.stringify(allowance.status()));allowance.close();process.exit(0);
}
function limited(res){
 const body='{"error":"quota"}';
 res.writeHead(429,{'Retry-After':'3600','Cache-Control':'no-store','X-XIT-Limit':'transfer','Content-Type':'application/json','Content-Length':Buffer.byteLength(body)});
 res.end(body);
}
// The public listener is Caddy, which sets X-Forwarded-For. The in-memory
// counters retain no room identifiers and are never written to disk.
const clients=new Map();
function rate(req,res,path){
 if(process.env.XIT_PROXY!=='1')return true;
 const ip=(req.headers['x-forwarded-for']||req.socket.remoteAddress||'local').split(',').at(-1).trim();
 const now=Date.now(), key=path==='/api/presence'?'p'+ip:((path==='/api/rooms'||path==='/api/rooms382'||path==='/api/match')?'r':'w')+ip;
 const rpm=key[0]==='p'?8:key[0]==='r'?160:90, burst=key[0]==='p'?48:rpm*3;
 let rec=clients.get(key);
 if(!rec){
  if(clients.size>=4096)clients.delete(clients.keys().next().value);
  rec={t:now,count:burst};clients.set(key,rec);
 }
 rec.count=Math.min(burst,rec.count+Math.max(0,now-rec.t)*rpm/1000);rec.t=now;
 if(rec.count<1){res.setHeader('Retry-After','2');httpError(res,429);return false}
 rec.count--;return true;
}
const types={'.js':'text/javascript; charset=utf-8','.html':'text/html; charset=utf-8','.css':'text/css; charset=utf-8','.svg':'image/svg+xml','.jpg':'image/jpeg','.png':'image/png','.json':'application/json; charset=utf-8','.txt':'text/plain; charset=utf-8','.wasm':'application/wasm'};
const assets=new Map();
function enumerate(dir){
 for(const f of readdirSync(dir,{withFileTypes:true})){
  if(f.name.startsWith('.')||f.isSymbolicLink())continue;
  const path=join(dir,f.name);
  if(f.isDirectory()){enumerate(path);continue}
  if(!f.isFile())continue;
  const rel='/'+relative(pub,path).split(sep).join('/');
  const type=types[extname(path)]||'application/octet-stream';
  const size=statSync(path).size;
  const etag='"'+createHash('sha256').update(readFileSync(path)).digest('hex')+'"';
  assets.set(rel,{path,type,size,etag});
 }
}
enumerate(pub);assets.set('/',assets.get('/index.html'));
const httpError=(res,status)=>{res.writeHead(status,{'Cache-Control':'no-store','Content-Length':'0'});res.end()};
function serve(req,res,item,immutable=false){
 const {path,type,size,etag}=item;
 const headers={'Content-Type':type,'Accept-Ranges':'bytes','Content-Length':size,ETag:etag,'Cache-Control':immutable?'public, max-age=31536000, immutable, no-transform':'no-cache'};
 const range=req.headers.range;
 if(req.headers['if-none-match']===etag){
  delete headers['Content-Length'];res.writeHead(304,headers);res.end();return;
 }
 let opts,code=200;
 if(range){
  const match=/^bytes=(\d+)-(\d*)$/.exec(range);
  const start=match?Number(match[1]):-1,end=match?.[2]?Number(match[2]):size-1;
  if(start<0||start>end||end>=size||!Number.isSafeInteger(start)||!Number.isSafeInteger(end)){
   res.setHeader('Content-Range','bytes */'+size);return httpError(res,416);
  }
  opts={start,end};code=206;
  headers['Content-Range']='bytes '+start+'-'+end+'/'+size;headers['Content-Length']=end-start+1;
 }
 if(req.method!=='HEAD'&&!allowance.allow('web',headers['Content-Length']+768))return limited(res);
 res.writeHead(code,headers);
 if(req.method==='HEAD')return res.end();
 const stream=createReadStream(path,opts);
 stream.on('error',()=>res.destroy());res.on('close',()=>stream.destroy());stream.pipe(res);
}
async function handle(req,res){
 res.setHeader('X-Content-Type-Options','nosniff');res.setHeader('Referrer-Policy','no-referrer');
 res.setHeader('Cross-Origin-Resource-Policy','same-origin');
 const path=req.url.split('?',1)[0];
 if(!rate(req,res,path))return;
 if(path==='/api/presence'){
  if(!['GET','POST'].includes(req.method))return httpError(res,405);
  if(!allowance.allow('room',768))return limited(res);
  let size=0;const chunks=[];
  for await(const part of req){
   size+=part.length;if(size>256)return httpError(res,413);
   chunks.push(part);
  }
  const headers={'content-type':req.headers['content-type']||'','sec-fetch-site':req.headers['sec-fetch-site']||''};
  const reply=await presence(new Request('http://room.local/api/presence',{method:req.method,headers,body:req.method==='POST'?Buffer.concat(chunks):undefined}));
  res.writeHead(reply.status,Object.fromEntries(reply.headers));res.end(await reply.text());return;
 }
 if(path==='/health'&&req.method==='GET'){
  res.writeHead(200,{'Content-Type':'application/json','Cache-Control':'no-store'});
  return res.end(JSON.stringify({ok:true,lotus:2,weather:1,battle:382,accepted:[381,382],directory:1,version:m.version,rev:m.rev,mobile:phone?.rev??null,parts:blocks.size}));
 }
 if((path==='/api/rooms'||path==='/api/rooms382'||path==='/api/match')&&req.method==='POST'){
  if(Number(req.headers['content-length'])>32000)return httpError(res,413);
  if(!allowance.allow('room',512))return limited(res);
  let size=0;const pieces=[];
  for await(const chunk of req){
    size+=chunk.length;if(size>32000)return httpError(res,413);
    pieces.push(chunk);
  }
  const hdr={'content-type':req.headers['content-type']||'','sec-fetch-site':req.headers['sec-fetch-site']||''};
  const payload=Buffer.concat(pieces);
  let handler=path==='/api/rooms382'?POST382:POST;
  if(path==='/api/match'){
    let proto;
    try {proto=JSON.parse(payload)?.v} catch {}
    handler=proto===382?BATTLE382:BATTLE;
  }
  const v=await handler(new Request('http://room.local'+path,{method:'POST',headers:hdr,body:payload}));
  const body=Buffer.from(await v.arrayBuffer());
  if(!allowance.allow('room',body.byteLength))return limited(res);
  res.writeHead(v.status,Object.fromEntries(v.headers));res.end(body);return;
 }
 if(!['GET','HEAD'].includes(req.method))return httpError(res,405);
 if(path.startsWith('/api/game/')){
  const id=path.slice(10);if(!blocks.has(id))return httpError(res,404);
  return serve(req,res,{path:file(id),type:'application/octet-stream',size:blocks.get(id),etag:'"'+id+'"'},true)
 }
 let item;try{item=assets.get(decodeURIComponent(path))}catch{return httpError(res,400)}
 if(!item)return httpError(res,404);
 if(item===assets.get('/') && req.method==='GET' && !req.headers.range &&
     !/prefetch|prerender/i.test([req.headers.purpose,req.headers['sec-purpose']].join(' '))){
  res.once('finish',()=>{
   if(res.statusCode===200||res.statusCode===304){
    try{pageVisit()}catch(e){console.error('Visit counter unavailable',e.code||e.name)}
   }
  })
 }
 return serve(req,res,item);
}
init();init382();
const server=createServer({requestTimeout:20000,headersTimeout:12000,keepAliveTimeout:18000},(req,res)=>{
 handle(req,res).catch(e=>{console.error('Request error',e.code||e.name);if(!res.headersSent)httpError(res,503);else res.destroy()})
});
const host=process.env.XIT_BIND||'127.0.0.1',port=Number(process.env.PORT||8787);
server.listen(port,host,()=>console.log('XIT '+m.version+' ('+m.rev+') http://'+host+':'+port+'  |  '+blocks.size+' blocks'));
for(const s of ['SIGTERM','SIGINT'])process.once(s,()=>{server.close(()=>{close382();close();allowance.close();process.exit(0)})});
