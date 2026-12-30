// node syncqa.mjs [URL]   With no URL launch an isolated local instance.
import assert from 'node:assert/strict'
import {randomBytes} from 'node:crypto'
import {mkdtempSync, existsSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
const local=!process.argv[2], site=process.argv[2]||'http://127.0.0.1:18783'
const keys=Array.from({length:4},()=>randomBytes(16).toString('hex'))
if(local){
 process.env.XIT_BIND='127.0.0.1';process.env.PORT='18783'
 process.env.XIT_DATA=mkdtempSync(join(tmpdir(),'game383-'))
 await import(new URL(existsSync(new URL('./server.mjs',import.meta.url))?'./server.mjs':'../../editions/Rain383/outputs/server/server.mjs',import.meta.url))
}
const api=async(path,id,op,data={},status=200)=>{
 const r=await fetch(site+'/api/'+path,{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify({op,token:keys[id],pose:[80+id,-2.8,-20,0,0,0,1,0,1,0,0,0],...data})})
 const j=await r.json();assert.equal(r.status,status,op+' '+JSON.stringify(j.error))
 return j
}
const room=(...a)=>api('rooms382',...a)
const test=async()=>{
 const health=await (await fetch(site+'/health')).json()
 assert.equal(health.weather,1);assert.equal(health.version,'3.8.3')
 const init=await room(0,'create',{listed:false}), code=init.code
 const sync=async(id,tick,wx,status=200,actions=[])=>room(id,'sync',{code,tick,since:0,wx,actions},status)
 try {
  assert.equal(init.wx[6],1)
  const a=await sync(0,1,[0,7]);assert.deepEqual(a.wx.slice(0,2),[1,7])
  await new Promise(r=>setTimeout(r,680))
  const b=await room(1,'join',{code})
  assert.equal(b.wx[6],0);assert.equal(b.wx[1],7);assert(b.wx[2]>=600)
  assert.equal((await sync(1,1,[1,0])).wx[1],7)
  await sync(0,1,[1,0],409)
  for(const [i,v] of [[2,[0,0]],[3,[1,9]],[4,[1,2.7]],[5,[1,null]]])assert.equal((await sync(0,i,v)).wx[1],7)
  assert.equal((await sync(1,2,null,200,[{nonce:'restore383',a:[0]}])).wx[1],7)
  const d=await sync(0,6,[1,3]);assert.equal(d.wx[1],3);assert(d.wx[4]>0)
  const rejoin=await room(1,'join',{code});assert.equal(rejoin.player,b.player);assert.equal(rejoin.wx[1],3);assert.equal(rejoin.wx[4],d.wx[4])
  console.log('PASS join-in-rain, owner-only, duplicate, stale, invalid, reset, wet-on-reconnect')
  await room(0,'leave',{code})
  const next=await sync(1,1);assert.equal(next.wx[6],1);assert.equal(next.wx[1],3)
  assert.equal((await sync(1,2,[next.wx[0],6])).wx[1],6)
  const late=await room(2,'join',{code});assert.equal(late.wx[6],0);assert.equal(late.wx[1],6)
  const clone=await room(3,'create',{listed:false});assert.equal(clone.wx[1],0)
  await room(3,'leave',{code:clone.code})
  console.log('PASS host migration, vacancy reuse, private isolation')
 }finally{for(const id of [0,1,2])await room(id,'leave',{code})}
 const v=382
 const lobby=await api('match',0,'create',{v,zone:1,mode:8,public:false})
 const match=(id,op,p={})=>api('match',id,op,{code:lobby.code,v,...p})
 try{
  await match(1,'join');assert.equal((await match(0,'start')).wx[6],1)
  const person=Array(30).fill(0)
  const data=[1,23,-1,[person,person],[],[],[]]
  assert.equal((await match(0,'tick',{data,wx:[0,6]})).wx[1],6)
  assert.equal((await match(0,'tick',{data,wx:[1,0]})).wx[1],6)
  const ctrl=[0,0,0,0,0,0,0,0,0,[],0]
  const response=await match(1,'tick',{data:ctrl,wx:[1,0]})
  assert.equal(response.wx[6],0);assert.equal(response.wx[1],6)
  assert.deepEqual(response.frame,data)
  data[0]=2
  await match(0,'tick',{data,wx:[1,7]})
  assert.equal((await match(1,'tick',{data:ctrl})).wx[1],7)
  console.log('PASS match rain, night, frame order, guest restriction')
 }finally{for(const id of [1,0])await match(id,'leave')}
}
try {await test()}finally{if(local)process.emit('SIGTERM')}
