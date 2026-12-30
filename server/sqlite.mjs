import {DatabaseSync} from 'node:sqlite';
import {mkdirSync,readFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {join} from 'node:path';
const dir=process.env.XIT_DATA||fileURLToPath(new URL('./state/',import.meta.url));
let db;
const cache=new Map();
export function init(){
 mkdirSync(dir,{recursive:true});db=new DatabaseSync(join(dir,'rooms.sqlite3'));
 db.exec('PRAGMA foreign_keys=ON; PRAGMA journal_mode=WAL; PRAGMA synchronous=NORMAL; PRAGMA busy_timeout=3500;');
 if(!db.prepare("SELECT 1 FROM sqlite_master WHERE type='table' AND name='camp'").get()){
  db.exec("BEGIN;"+readFileSync(new URL('./schema.sql',import.meta.url),'utf8')+";COMMIT;");
 }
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
 batch(commands){
  db.exec("BEGIN IMMEDIATE");
  try{
   const page=commands.map(c=>c.rows());
   db.exec("COMMIT");return page;
  }catch(e){db.exec("ROLLBACK");throw e}
 }
}};
