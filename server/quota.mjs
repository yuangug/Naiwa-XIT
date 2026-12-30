// One instance per data directory. Pre-debit each transfer. On a crash the
// last unused reservation is lost, never granted twice. Keep 32 UTC dates,
// so shifting a calendar-month boundary cannot grant two download budgets.
import {readFileSync,mkdirSync} from 'node:fs';
import {DatabaseSync} from 'node:sqlite';
import {fileURLToPath} from 'node:url';
import {join} from 'node:path';
const GiB=2**30;
function ceiling(key,fallback){
 const raw=process.env[key]??fallback;
 const bytes=Math.floor(Number(raw)*GiB);
 if(!Number.isSafeInteger(bytes)||bytes<0)throw Error('Bad egress cap '+key);
 return bytes;
}
export function budget(clock=Date.now){
 const dir=process.env.XIT_DATA||fileURLToPath(new URL('./state/',import.meta.url));
 mkdirSync(dir,{recursive:true});
 const db=new DatabaseSync(join(dir,'egress.sqlite3'));
 db.exec(`PRAGMA journal_mode=WAL; PRAGMA synchronous=FULL; PRAGMA busy_timeout=2000;
 CREATE TABLE IF NOT EXISTS ledger(day INTEGER NOT NULL, bucket TEXT NOT NULL, n INTEGER NOT NULL, PRIMARY KEY(day,bucket));
 CREATE TABLE IF NOT EXISTS meter(id INTEGER PRIMARY KEY, total INTEGER NOT NULL);`);
 const add=db.prepare('INSERT INTO ledger(day,bucket,n) VALUES(?,?,?) ON CONFLICT(day,bucket) DO UPDATE SET n=n+excluded.n');
 const sum=db.prepare('SELECT bucket,sum(n) n FROM ledger WHERE day>=? GROUP BY bucket');
 const tx=process.env.XIT_TX_PATH;
 const setMeter=db.prepare('INSERT INTO meter VALUES(1,?) ON CONFLICT(id) DO UPDATE SET total=excluded.total');
 const cap={web:ceiling('XIT_WEB_GIB',140),room:ceiling('XIT_ROOM_GIB',15),net:ceiling('XIT_NET_GIB',170)};
 let day=-1,committed={},left={},last=-1,prev=db.prepare('SELECT total FROM meter WHERE id=1').get()?.total??0;
 function sample(){
  const now=clock(),today=Math.floor(now/86400000);
  if(today!==day){
   committed={web:0,room:0,net:0};left={web:0,room:0};
   for(const row of sum.all(today-31))committed[row.bucket]=row.n;
   day=today;
  }
  if(tx&&!process.argv.includes('--traffic')&&(last===-1||now-last>=4000)){
   const n=Number(readFileSync(tx,'ascii').trim());
   if(!Number.isSafeInteger(n)||n<0)throw Error('Cannot read interface counter');
   const count=n>=prev?n-prev:n;
   db.exec('BEGIN IMMEDIATE');
   try{
    add.run(day,'net',count);setMeter.run(n);db.exec('COMMIT');
   }catch(e){db.exec('ROLLBACK');throw e}
   committed.net+=count;prev=n;last=now;
  }
 }
 sample();
 return {
  allow(bucket,bytes){
   if(!Number.isSafeInteger(bytes)||bytes<0||!['web','room'].includes(bucket))throw Error('Invalid charge');
   sample();
   if(committed.net>=cap.net)return false;
   const need=bytes-left[bucket];
   if(need>0){
    const spare=cap[bucket]-committed[bucket];
    if(need>spare)return false;
    const amount=Math.min(spare,Math.max(need,bucket==='web'?1048576:65536));
    add.run(day,bucket,amount);
    committed[bucket]+=amount;left[bucket]+=amount;
   }
   left[bucket]-=bytes;return true;
  },
  status(){sample();return {day,cap,committed:{...committed},reserved:{...left}}},
  close(){db.close()}
 };
}
