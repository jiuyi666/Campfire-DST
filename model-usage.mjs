import {DatabaseSync} from 'node:sqlite'
import {join} from 'node:path'
import {runtime} from './model-config.mjs'

function calendar(time){
  const d=new Date(time)
  return [d.getFullYear(),String(d.getMonth()+1).padStart(2,'0'),String(d.getDate()).padStart(2,'0')].join('-')
}
const valid=n=>Number.isSafeInteger(n)&&n>=0&&n<=1000000000
export const poolOf=cfg=>cfg.mode==='offline'?'offline':cfg.remote?'remote':'local'

// Reserve BEFORE fetch. The check and increment share one SQLite statement
// across both characters, probes and any open settings processes.
export class Usage {
  constructor(file=join(runtime,'model-usage.sqlite'),clock=Date.now){
    this.clock=clock
    this.db=new DatabaseSync(file)
    this.db.exec('PRAGMA busy_timeout=3000; CREATE TABLE IF NOT EXISTS requests('+
      'day TEXT NOT NULL, pool TEXT NOT NULL, calls INTEGER NOT NULL DEFAULT 0,'+
      'ok INTEGER NOT NULL DEFAULT 0, metered INTEGER NOT NULL DEFAULT 0,'+
      'prompt INTEGER NOT NULL DEFAULT 0, completion INTEGER NOT NULL DEFAULT 0,'+
      'lastMs INTEGER NOT NULL DEFAULT 0, PRIMARY KEY(day,pool));')
    this.take=this.db.prepare('INSERT INTO requests(day,pool,calls) VALUES(?,?,1) '+
      'ON CONFLICT(day,pool) DO UPDATE SET calls=calls+1 WHERE ?=0 OR calls<? RETURNING calls')
    this.finish=this.db.prepare('UPDATE requests SET ok=ok+?,metered=metered+?,prompt=prompt+?,completion=completion+?,lastMs=? WHERE day=? AND pool=?')
    this.status=this.db.prepare('SELECT calls,ok,metered,prompt,completion,lastMs FROM requests WHERE day=? AND pool=?')
  }
  reserve(cfg){
    const time=this.clock(),day=calendar(time),pool=poolOf(cfg)
    if(!this.take.get(day,pool,cfg.cap,cfg.cap))return null
    let done=false
    return (success,usage)=>{
      if(done)return
      done=true
      const measured=valid(usage?.prompt_tokens)&&valid(usage?.completion_tokens)
      this.finish.run(success?1:0,measured?1:0,measured?usage.prompt_tokens:0,measured?usage.completion_tokens:0,
        Math.max(0,Math.round(this.clock()-time)),day,pool)
    }
  }
  view(cfg){
    const day=calendar(this.clock()),pool=poolOf(cfg)
    const values=this.status.get(day,pool)??{calls:0,ok:0,metered:0,prompt:0,completion:0,lastMs:0}
    return {day,pool,cap:cfg.cap,...values,left:cfg.cap?Math.max(cfg.cap-values.calls,0):null}
  }
  close(){if(this.db){this.db.close();this.db=null}}
}
