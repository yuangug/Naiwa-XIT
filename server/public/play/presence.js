// The landing page only reads anonymous totals. Register once when the campus becomes playable.
const $=id=>document.getElementById(id)
const landing=$('landing'),panel=$('play-counts'),button=$('presence')
const format=n=>n.toLocaleString('zh-CN')
let ready=false,registered=false,running=false,serial=0,timer=0,last=null,id=''
const api='/api/presence'
const payload=op=>JSON.stringify({id,channel:'web',op})
function refresh(){
 const slot=$('touch-visits')
 if(slot)slot.textContent=last?'　·　全服访问 '+format(last.visits)+' 次':''
}
function show(values){
 last=values;refresh()
 button.classList.toggle('count-live',!!values)
 $('online-value').textContent=values?format(values.online):'—'
 $('launch-value').textContent=values?format(values.visits):'—'
 for(const [key,field] of Object.entries({webVisits:'count-page',startsExe:'count-win',web:'count-web',exe:'count-exe',starts:'count-total'})){
   $(field).textContent=values?format(values[key]):'—'
 }
 button.setAttribute('aria-label',values?'在线 '+values.online+' 人，全服访问 '+values.visits+' 次，查看统计说明':'暂时无法读取人数，查看统计说明')
 $('count-status').textContent=values?'全服访问合计网页打开和 EXE 联网启动，含刷新。累计游玩只计进入游戏的次数。在线按最近 90 秒的游戏连接统计。':'暂时无法读取统计，可继续游玩。'
}
function dismiss(){panel.hidden=true;button.setAttribute('aria-expanded','false')}
button.addEventListener('click',()=>{
 if(panel.hidden){panel.hidden=false;button.setAttribute('aria-expanded','true')}
 else dismiss()
})
document.addEventListener('pointerdown',e=>{if(!panel.contains(e.target)&&!button.contains(e.target))dismiss()})
document.addEventListener('keydown',e=>{if(!panel.hidden&&e.key==='Escape'){e.preventDefault();dismiss();button.focus()}})
function reset(){
 clearTimeout(timer);serial++;running=false
}
function leave(){
 reset();dismiss()
 if(!registered||!id)return
 fetch(api,{method:'POST',headers:{'Content-Type':'application/json'},body:payload('leave'),keepalive:true,cache:'no-store',credentials:'omit'}).catch(()=>{})
}
async function read(){
 if(running||document.hidden)return
 const r=++serial
 running=true
 const abort=new AbortController()
 const limit=setTimeout(()=>abort.abort(),6500)
 const launch=ready
 try{
  const opts={cache:'no-store',credentials:'omit',signal:abort.signal}
  if(launch){
   if(!id)id=Array.from(crypto.getRandomValues(new Uint8Array(16)),x=>x.toString(16).padStart(2,'0')).join('')
   Object.assign(opts,{method:'POST',headers:{'Content-Type':'application/json'},body:payload(registered?'ping':'start')})
  }
  const response=await fetch(api,opts)
  if(!response.ok)throw Error('offline')
  const values=await response.json()
  if(!['online','web','exe','starts','visits','webVisits','startsExe'].every(k=>Number.isSafeInteger(values[k])&&values[k]>=0))throw Error('invalid')
  if(r===serial){if(launch)registered=true;show(values)}
 }catch{if(r===serial)show(null)}
 finally{
  clearTimeout(limit)
  if(r===serial){
   running=false
   timer=setTimeout(read,ready!==launch?0:30000)
  }
 }
}
export function playable(){
 if(ready)return
 ready=true;dismiss();clearTimeout(timer)
 read()
}
window.campusVisitors={refresh,counts:()=>last?JSON.stringify([last.online,last.web,last.exe,last.starts,last.visits]):''}
document.addEventListener('visibilitychange',()=>{
 if(document.hidden)leave()
 else{clearTimeout(timer);read()}
})
window.addEventListener('pagehide',leave)
window.addEventListener('pageshow',e=>{if(e.persisted)read()})
read()
