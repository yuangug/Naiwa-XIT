// White Lotus | room authority, executed inside the existing seat + action transaction.
// The IDs are immutable fracture indices. sync.py checks all three shipped atlases.
export const pond = k => Number.isInteger(k) && k >= 247711 && k < 247845;
const OPEN = [0,8738,6720], HP = [0,9600,12000], END_MS=6250, GONE=16000, LIMIT=22500;
const clamp=(x,lo,hi)=>Math.max(lo,Math.min(hi,x));
const valid=(x,hi)=>Number.isSafeInteger(x)&&x>=0&&x<=hi;
const alive=(s,people,now)=>people.filter(r=>r.seen>now-GONE && s.team[r.id]);
function finish(s,reason,now){s.end=reason;s.final=now}
function activeSeat(r,now){
 if(!(r.tick>0 && r.seen>now-3500))return false;
 // Pending web downloads keep polling with this reserved spawn, but cannot acknowledge the scene.
 const p=typeof r.pose==='string'?JSON.parse(r.pose):r.pose;
 return !(p?.[0]===86.44 && p[1]===-2.85 && p[2]===183.81);
}
function spawn(seq,now){
 return {id:seq,seed:crypto.getRandomValues(new Uint32Array(1))[0]%2147483646+1,
   p:1,hp:HP[1],start:now+360,team:{},end:"",final:0,lastBreak:-10000,stagger:0,cracks:0,last:now};
}
function credit(s,me,cmd,now,pose){
 if(!Array.isArray(cmd) || (cmd.length<4 || cmd.length>8) || cmd[0]!==s.id || cmd[1]!==s.p ||
    !valid(cmd[2],1000000)|| !valid(cmd[3],100) || me.hp===0) return;
 const [, ,total,hp]=cmd;
 if(total<me.ack) return;
 me.hp=hp;
 // Siphon is settled once per missed wisp, bounded per turn and seat.
 const missed=cmd[4]??0;
 if(s.p===2 && valid(missed,1200) && missed>(me.missed||0) && now-s.start>=10000){
   const count=Math.min(3,missed-(me.missed||0));
   me.missed=missed;
   if(!me.drainAt || now-me.drainAt>=12500){
     s.hp=Math.min(HP[2],s.hp+132*count);
     me.drainAt=now;
   }
 }
 const n=total-me.ack;
 me.ack=total; // An invalid or late shot cannot become effective by retrying.
 const t=now-s.start;
 if(!n || t<OPEN[s.p]-85 || pose[6]!==0 || Math.hypot(pose[0]-35.512314,pose[2]-109.45903)>18 ||
    Math.abs(pose[1]+2.95)>8) return;
 // A shot is reported only after a local crosshair ray passed the occlusion and
 // active core tests. Reprice it here. Neither HP nor bonus is client supplied.
 // A small burst reserve tolerates batched hits under jitter, bounded by actual time.
 const tokens=clamp((now-me.meter)/130,0,12);
 const use=Math.min(n,Math.floor(tokens));
 me.meter=now-(tokens-use)*130;
 for(let i=0;i<use;i++){
   const exposed=s.p===2 && now-s.lastBreak<2820;
   s.hp=Math.max(0,s.hp-(exposed?60:30));
   if(!s.hp){
     if(s.p===2)finish(s,'clear',now);
     else {
       s.p=2;s.start=now+225;s.hp=HP[2];s.stagger=0;
       for(const a of Object.values(s.team)){
         a.ack=0;a.meter=s.start+OPEN[2]-260;
         if(a.hp>0)a.hp=100;
       }
     }
     return;
   }
   if(s.p===2 && !exposed){
     s.stagger+=30;
     if(s.stagger>=1530){s.cracks++;s.lastBreak=now;s.stagger=0}
   }
 }
}
// One target per pass, selected from live players' latest in-arena positions.
// Clients supply only their move number/start, never another player's coordinates.
const LOCK_MS=[519,2251,3856];
function cuts(s,cmd,roster,now,seat){
 if(s.wait || s.end || s.p!==1)return;
 const age=now-s.start;
 if(Array.isArray(cmd)&&cmd.length===8&&cmd[0]===s.id&&cmd[1]===1&&
   valid(cmd[6],700)&&valid(cmd[7],1800000)&&cmd[7]>=OPEN[1]-2&&
   cmd[7]<=age+425&&cmd[7]+7200>=age&&s.team[seat.id]?.hp>0&&
   (!s.cut||cmd[6]>s.cut.turn&&cmd[7]>s.cut.start+4900)){
   s.cut={turn:cmd[6],start:cmd[7],locks:[]};
 }
 const c=s.cut;
 if(!c || age-c.start>6550 || c.locks.length===3 || age-c.start<LOCK_MS[c.locks.length])return;
 const candidates=[];
 for(const row of alive(s,roster,now)){
   if(!s.team[row.id].hp || now-row.seen>3300)continue;
   const p=typeof row.pose==='string'?JSON.parse(row.pose):row.pose;
   if(!p||p[6]!==0||!Number.isFinite(p[0]+p[2])||Math.abs(p[1]+2.95)>8||
      Math.hypot(p[0]-35.512314,p[2]-109.45903)>16.95)continue;
   candidates.push([row.num,p[0],p[2]]);
 }
 if(!candidates.length)return;
 while(c.locks.length<3 && age-c.start>=LOCK_MS[c.locks.length]){
   const prev=c.locks.at(-1);
   const next=prev?(candidates.find(r=>r[0]>prev[0])||candidates[0]):candidates[(s.seed+c.turn)%candidates.length];
   c.locks.push(next);
 }
}
export function advance(s,now,seat,people,events,cmd,pose){
 // Never start from a history read or a repeated nonce.
 if(s && s.end!=="clear" && ((s.end && now-s.final>=END_MS) || now-s.last>90000))s=null;
 for(const [seq,a] of events){
   if(a[0]===0){s=null;continue}
   if(a[0]!==1 || !a.slice(14).some(pond))continue;
   // A new fracture after the return animation must not be lost to result retention.
   if(!s || (s.end==="down" && now-s.final>=5300)){
     s=spawn(seq,now);
     if(Array.isArray(cmd) && cmd.length===6){
       // Capture only seats already moving in the sandbox, not those downloading it.
       s.wait=people.filter(r=>r.id===seat.id || activeSeat(r,now)).map(r=>r.id);
       s.until=now+LIMIT;s.start=s.until+300;
     }
   }
 }
 if(!s)return [null,null];
 s.last=now;
 // A defeated basin is a persistent part of this sandbox until a reset.
 // After the end card, keep a small state instead of starting a second fight.
 if(s.end==='clear'&&now-s.final>=END_MS){
   const state={id:s.id,end:'clear',final:s.final,last:now};
   return [state,{id:s.id,ruins:true}];
 }
 const current=new Set(people.map(r=>r.id));
 for(const k of Object.keys(s.team))if(!current.has(k))delete s.team[k];
 if(!s.end){
   // Web reserves its seat during asset download. Count only loaded clients.
   if(Array.isArray(cmd) && cmd.length>0){
     const me=s.team[seat.id]??={hp:100,ack:0,meter:Math.max(now-260,s.start+OPEN[s.p]-260)};
     if(s.wait){
       const ok=cmd[0]===s.id && cmd[1]===1 && cmd[5]===1;
       s.wait=s.wait.filter(k=>current.has(k) && !(ok && k===seat.id));
       if(!s.wait.length || now>=s.until){
         s.start=now+300;
         delete s.wait; delete s.until;
         for(const v of Object.values(s.team))v.meter=s.start+OPEN[1]-260;
       }
     }else credit(s,me,cmd,now,pose);
   }
   cuts(s,cmd,people,now,seat);
   const here=alive(s,people,now);
   if(!s.end && now-s.start>1200 && here.length && here.every(r=>s.team[r.id].hp===0))
     finish(s,"down",now);
   if(!s.end && now-s.start>1800000)finish(s,"down",now);
 }
 const party=alive(s,people,now).map(r=>[r.num,s.team[r.id].hp]);
 const me=s.team[seat.id];
 return [s,{id:s.id,seed:s.seed,p:s.p,hp:s.hp,ms:s.wait?0:now-s.start,preparing:s.wait?.length||0,party,cut:s.p===1?s.cut:undefined,end:s.end,age:s.end?now-s.final:0,
    ack:me?.ack??0,life:me?.hp??0,cracks:s.cracks,stagger:s.stagger,breach:s.cracks?now-s.lastBreak:-1}];
}
export function syncLotus(stmt,code,...args){
 const old=stmt("SELECT state FROM lotus_room WHERE room=?").get(code);
 const [s,packet]=advance(old?JSON.parse(old.state):null,...args);
 if(s)stmt("INSERT INTO lotus_room VALUES(?,?) ON CONFLICT(room) DO UPDATE SET state=excluded.state").run(code,JSON.stringify(s));
 else if(old)stmt("DELETE FROM lotus_room WHERE room=?").run(code);
 return packet;
}
