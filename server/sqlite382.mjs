import {syncLotus} from './lotus.mjs';
import {climate,change,view} from './climate.mjs';
import {DatabaseSync} from 'node:sqlite';
import {mkdirSync,readFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {join} from 'node:path';
const dir=process.env.XIT_DATA||fileURLToPath(new URL('./state/',import.meta.url));
let db;
const cache=new Map();
export function init(){
 mkdirSync(dir,{recursive:true});db=new DatabaseSync(join(dir,'rooms382.sqlite3'));
 db.exec('PRAGMA foreign_keys=ON; PRAGMA journal_mode=WAL; PRAGMA synchronous=NORMAL; PRAGMA busy_timeout=3500;');
 if(!db.prepare("SELECT 1 FROM sqlite_master WHERE type='table' AND name='camp'").get()){
  db.exec("BEGIN;"+readFileSync(new URL('./schema.sql',import.meta.url),'utf8')+";COMMIT;");
 }
 db.exec("CREATE TABLE IF NOT EXISTS climate383(room TEXT PRIMARY KEY REFERENCES camp(code) ON DELETE CASCADE, state TEXT NOT NULL)");
 db.exec("CREATE TABLE IF NOT EXISTS lotus_room(room TEXT PRIMARY KEY REFERENCES camp(code) ON DELETE CASCADE, state TEXT NOT NULL)");
 db.exec(readFileSync(new URL('./directory.sql',import.meta.url),'utf8'));
}
export function close(){if(db)db.close()}
function stmt(query){
 if(!cache.has(query)){if(cache.size>64)cache.delete(cache.keys().next().value);cache.set(query,db.prepare(query))}
 return cache.get(query)
}
export const env={DB:{
 prepare(query){
  return {bind(...args){return {run(){return stmt(query).run(...args)},rows(){return {results:stmt(query).all(...args)}}}}}
 },
 // Called only after a successful join or authenticated monotone tick, inside its transaction.
 lotus(code,...args){return syncLotus(stmt,code,...args)},
 climate(code,now,player,command){
  const row=stmt("SELECT state FROM climate383 WHERE room=?").get(code)
  const c=row?JSON.parse(row.state):climate(now,player)
  let save=!row
  if(!stmt("SELECT 1 FROM seat WHERE room=? AND id=? AND seen>?").get(code,c.owner,now-160000)){
    c.owner=stmt("SELECT id FROM seat WHERE room=? AND seen>? ORDER BY num LIMIT 1").get(code,now-160000).id
    c.rev++
    save=true
  }
  if(change(c,now,player,command)||save)
    stmt("INSERT INTO climate383 VALUES(?,?) ON CONFLICT(room) DO UPDATE SET state=excluded.state").run(code,JSON.stringify(c))
  return view(c,now,player)
 },
 batch(commands,commit){
  db.exec("BEGIN IMMEDIATE");
  try{
   const page=commands.map(c=>c.rows());
   if(commit)commit(page);
   db.exec("COMMIT");return page;
  }catch(e){db.exec("ROLLBACK");throw e}
 }
}};
