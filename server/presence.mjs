// Session presence for one XIT server. No account, room, location or IP is stored here.
// The only durable rows are aggregate access and launch counters in rooms.sqlite3.
import {env} from './sqlite.mjs'
const active=new Map()
const recent=new Map()
const windowMs=90_000
let totals
const stmt=(sql,...values)=>env.DB.prepare(sql).bind(...values)
function open(){
 if(totals)return
 stmt('CREATE TABLE IF NOT EXISTS play_totals(channel TEXT PRIMARY KEY, starts INTEGER NOT NULL)').run()
 const rows=stmt('SELECT channel, starts FROM play_totals').rows().results
 totals={web:0,exe:0,page:0}
 for(const row of rows)if(Object.hasOwn(totals,row.channel))totals[row.channel]=row.starts
}
// Count document loads at the HTTP boundary, never asset requests or the stats API.
export function pageVisit(){
 open()
 stmt("INSERT INTO play_totals(channel, starts) VALUES ('page',1) ON CONFLICT(channel) DO UPDATE SET starts=starts+1").run()
 totals.page++
}
function prune(now){
 // Insertion order is update order. Remember old IDs briefly to absorb startup retries.
 for(const [id,row] of active){if(row.until>now)break;active.delete(id)}
 for(const [id,expires] of recent){if(expires>now)break;recent.delete(id)}
}
function output(body,code=200){return Response.json(body,{status:code,headers:{'Cache-Control':'no-store'}})}
export async function presence(req,clock=Date.now){
 let msg
 if(req.method==='POST'){
  if(req.headers.get('sec-fetch-site')==='cross-site'||!/^application\/json\b/i.test(req.headers.get('content-type')||''))return output({error:'format'},403)
  try{msg=await req.json()}catch{return output({error:'format'},400)}
  if(typeof msg?.id!=='string'||!/^[a-f0-9]{32}$/.test(msg.id)||!['web','exe'].includes(msg.channel)||!['start','ping','leave'].includes(msg.op))return output({error:'format'},400)
 }else if(req.method!=='GET')return output({error:'method'},405)
 open()
 const now=clock();prune(now)
 if(msg){
  const {channel,op}=msg,key=channel+msg.id
  if(op==='leave')active.delete(key)
  else{
   if(!active.has(key)&&active.size>=4096)return output({error:'busy'},503)
   if(op==='start'&&!active.has(key)&&!recent.has(key)){
    stmt('INSERT INTO play_totals(channel, starts) VALUES (?,1) ON CONFLICT(channel) DO UPDATE SET starts=starts+1',channel).run()
    totals[channel]++
   }
   active.delete(key);active.set(key,{channel,until:now+windowMs})
   recent.delete(key)
   if(recent.size>=16384)recent.delete(recent.keys().next().value)
   recent.set(key,now+1_800_000)
  }
 }
 let web=0
 for(const item of active.values())if(item.channel==='web')web++
 return output({visits:totals.page+totals.exe,webVisits:totals.page,online:active.size,web,exe:active.size-web,starts:totals.web+totals.exe,startsWeb:totals.web,startsExe:totals.exe,window:windowMs/1000})
}
