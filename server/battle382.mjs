import {climate,change,view} from './climate.mjs';
// A transient peer relay for one round. Poses never enter /api/rooms or disk.
import { randomInt } from 'node:crypto'
const alphabet='23456789ABCDEFGHJKLMNPQRSTUVWXYZ'
const lobbies=new Map()
const limits=[12,12,4,6,8,6,9,8,2]
const reply=(body,status=200)=>Response.json(body,{status,headers:{'Cache-Control':'no-store'}})
const error=(s,c=400)=>reply({error:s},c)
const valid=(n,lo,hi)=>Number.isSafeInteger(n)&&n>=lo&&n<=hi
const list=(a,max)=>Array.isArray(a)&&a.length<=max
const shape=(v,ranges)=>Array.isArray(v)&&v.length===ranges.length&&ranges.every(([lo,hi],i)=>valid(v[i],lo,hi))
const pose=[[-50000,50000],[-2500,9000],[-42000,42000],[-3150,3150],[-1600,1600],[-730,850],[0,1]]
const player=[...pose,[-1,16],[0,100],[0,65],[0,4],[0,1],[-1,5],[-1,5],[0,32],[0,32],[0,250],[0,250],[0,300],[0,300],[0,1200],[0,190000],[0,12],[-1,11],[0,1],[0,100000],[0,50],[0,128],[0,400],[0,200]]
const control=[[1,100000],[0,7],[-1,200],[-3150,3150],[-1600,1600]]
const vector=(a,n)=>Array.isArray(a)&&a.length===n
function inputs(data){
 return vector(data,11)&&valid(data[10],0,128)&&shape(data.slice(0,9),[...pose,[-1,16],[0,100000]])&&list(data[9],12)&&data[9].every(op=>shape(op,control))
}
function event(row){
 if(!list(row,9)||row.length<5||!row.every(n=>valid(n,-50000,100000)))return false
 const [id,kind,who,what,info]=row
 if(id<1||!valid(kind,1,14)||!valid(who,-1,11)||!valid(what,-1,16))return false
 switch(kind){
 case 7:return who>=0&&valid(what,0,5)&&row.length===9&&valid(info,0,32)
 case 8:return who>=0&&valid(what,0,11)&&row.length===6
 case 9:return valid(what,0,11)
 case 10:return what===-1
 case 5:case 6:return who>=0&&what>=0
 case 1:case 2:case 3:case 11:return who>=0&&valid(what,0,8)
 default:return who>=0&&what===-1
 }
}
export function snapshot(x,capacity=null){
 if(!vector(x,7)||!valid(x[0],1,1000000)||!valid(x[1],-4000,600000)||!valid(x[2],-1,11))return false
 const [,,,seats,items,cars,events]=x
 return Array.isArray(seats)&&limits.includes(seats.length)&&(!capacity||seats.length===capacity)&&seats.every(a=>shape(a,player))&&list(items,163)&&items.every(a=>shape(a,[[0,162],[-1,5]]))&&list(cars,17)&&cars.every(a=>shape(a,[[0,16],[-1,11],...pose.slice(0,4)]))&&list(events,34)&&events.every(event)
}
function code(){
 let value=''
 do {value=Array.from({length:6},()=>alphabet[randomInt(alphabet.length)]).join('')}while(lobbies.has(value))
 return value
}
function clean(now){
 for(const [k,r] of lobbies){
  if(now-r.people[0].time>(r.round&&!r.frame?46000:18000) || now-r.birth>1800000 || (r.round&&now-r.round>600000) || (r.end&&now-r.end>45000)){ lobbies.delete(k);continue }
  if(!r.round)r.people=r.people.filter((p,i)=>i===0||now-p.time<=16500)
 }
}
function membership(token,now,seat=0,skin=0){
 return {token,time:now,data:null,seen:0,seat,skin:valid(skin,0,10)?skin:0}
}
function vacant(r){
 let n=0
 while(r.people.some(p=>p.seat===n))n++
 return n
}
export async function BATTLE(req){
 if(!/^application\/json\b/i.test(req.headers.get('content-type')||'')||req.headers.get('sec-fetch-site')==='cross-site')return error('format',403)
 let a
 try{a=await req.json()}catch{return error('format')}
 if(!a||a.v!==382)return error('version',409)
 const now=Date.now();clean(now)
 if(a.op==='list'){
  const rooms=[...lobbies.values()].filter(r=>r.public&&!r.round&&r.people.length<limits[r.mode]).slice(-24).reverse()
  return reply({rooms:rooms.map(r=>[r.code,r.mode,r.zone,r.people.length])})
 }
 if(!/^[a-f0-9]{32}$/.test(a.token)||typeof a.token!=='string')return error('format')
 let r=lobbies.get(a.code)
 if(a.op==='create'){
  if(!valid(a.mode,0,limits.length-1)||!valid(a.zone,0,5))return error('format')
  r=[...lobbies.values()].find(x=>x.people[0].token===a.token)
  if(!r){
   if(lobbies.size>=80)return error('busy',503)
   r={code:code(),birth:now,weather:climate(now,0),mode:a.mode,zone:a.zone,seed:randomInt(1,0x3fffffff),public:a.public===true,round:0,end:0,people:[membership(a.token,now,0,a.skin)],frame:null}
   lobbies.set(r.code,r)
  }
 }
 if(!r)return error('closed',404)
 let i=r.people.findIndex(p=>p.token===a.token)
 if(i<0 && a.op==='join'){
  if(r.round)return error('playing',409)
  if(r.people.length>=limits[r.mode])return error('full',409)
  i=r.people.length;r.people.push(membership(a.token,now,vacant(r),a.skin))
 }
 if(i<0)return error('closed',403)
 const p=r.people[i]
 if(a.op==='leave'){
  if(!i){
   if(!r.end)lobbies.delete(r.code)
   else r.people[0].time=now+24000
  }else if(!r.round)r.people.splice(i,1)
  else{p.data=null;p.time=0;p.token=null}
  return reply({ok:true})
 }
 p.time=now
 let notice=''
 if(a.op==='pick'&&!r.round){
  if(a.mode!==undefined&&a.mode!==r.mode){
   if(i!==0)return error('owner',403)
   if(!valid(a.mode,0,limits.length-1))return error('format')
   if(limits[a.mode]<r.people.length)notice='capacity'
   else{
    r.mode=a.mode
    for(const q of r.people)if(q.seat>=limits[r.mode])q.seat=vacant(r)
   }
  }
  if(valid(a.skin,0,10))p.skin=a.skin
  if(a.seat!==undefined){
   if(!valid(a.seat,0,limits[r.mode]-1))notice='changed'
   else if(r.people.some(q=>q!==p&&q.seat===a.seat))notice='taken'
   else p.seat=a.seat
  }
 }
 if(a.op==='start'){
  if(i!==0)return error('owner',403)
  if(!r.round)r.round=now
 }
 if(a.op==='tick'){
  if(!r.round)return error('waiting',409)
  if(i===0){
   if(!snapshot(a.data,limits[r.mode]))return error('sync')
   if(!r.frame||a.data[0]>r.frame[0]){r.frame=a.data;change(r.weather,now,i,a.wx)}
   if(r.frame[2]!==-1&&!r.end)r.end=now
   const inputs=[]
   for(let j=1;j<r.people.length;j++){
    const q=r.people[j]
    if(!q.data||now-q.time>1400||q.seen===q.time)continue
    q.seen=q.time;inputs.push([j,q.data])
   }
   return reply({wx:view(r.weather,now,i),inputs,peers:r.people.filter(q=>now-q.time<12000).length})
  }
  if(!inputs(a.data))return error('sync')
  p.data=a.data
  if(!r.frame)return reply({wx:view(r.weather,now,i),frame:[]})
  const frame=r.frame.slice(0,6)
  frame.push(r.frame[6].filter(row=>row[0]>p.data[8]))
  return reply({wx:view(r.weather,now,i),frame})
 }
 if(!['create','join','wait','start','pick'].includes(a.op))return error('format')
 return reply({wx:view(r.weather,now,i),code:r.code,public:r.public,slot:i,mode:r.mode,zone:r.zone,seed:r.seed,count:r.people.length,playing:!!r.round,people:r.people.map(q=>[q.seat,q.skin]),notice})
}
