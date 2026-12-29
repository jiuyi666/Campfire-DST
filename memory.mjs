import {familiar,mention} from './familiar.mjs'
import { DatabaseSync } from 'node:sqlite'
import { fileURLToPath } from 'node:url'

function grams(text) {
  const terms=new Set()
  const clean=text.toLowerCase().replace(/[\s\p{P}\p{S}]+/gu,'')
  for(let index=0;index<clean.length-1;index++) terms.add(clean.slice(index,index+2))
  return terms
}

function overlap(text, query) {
  let score=0
  for (const term of grams(text)) if (query.has(term)) score++
  return score
}

export class Journal {
  constructor(path=fileURLToPath(new URL('runtime/campfire.sqlite',import.meta.url))) {
    this.db=new DatabaseSync(path)
    this.db.exec(`
      PRAGMA journal_mode=WAL;
      PRAGMA busy_timeout=2000;
      CREATE TABLE IF NOT EXISTS profile(
        actor TEXT PRIMARY KEY,bond INTEGER NOT NULL,friend INTEGER NOT NULL,feeling TEXT NOT NULL,day INTEGER NOT NULL
      );
      CREATE TABLE IF NOT EXISTS episodes(
        id INTEGER PRIMARY KEY,actor TEXT NOT NULL,day INTEGER NOT NULL,kind TEXT NOT NULL,
        story TEXT NOT NULL,weight INTEGER NOT NULL,
        UNIQUE(actor,day,kind,story)
      );
      CREATE INDEX IF NOT EXISTS actor_time ON episodes(actor,day,id);
      CREATE TABLE IF NOT EXISTS places(
        actor TEXT NOT NULL,branch TEXT NOT NULL,kind TEXT NOT NULL,day INTEGER NOT NULL,
        xpos INTEGER NOT NULL,zpos INTEGER NOT NULL,amount INTEGER NOT NULL,
        PRIMARY KEY(actor,branch,kind)
      );
    `)
    this.profile=this.db.prepare('SELECT * FROM profile WHERE actor=?')
    this.saveProfile=this.db.prepare('INSERT OR REPLACE INTO profile VALUES (?,?,?,?,?)')
    this.add=this.db.prepare('INSERT OR IGNORE INTO episodes(actor,day,kind,story,weight) VALUES (?,?,?,?,?)')
    this.latest=this.db.prepare('SELECT day,kind,story,weight FROM episodes WHERE actor=? AND day<=? ORDER BY id DESC LIMIT 320')
    this.highlights=this.db.prepare('SELECT day,kind,story,weight FROM episodes WHERE actor=? AND day<=? AND weight>=6 ORDER BY id DESC LIMIT 100')
    this.place=this.db.prepare('INSERT OR REPLACE INTO places VALUES (?,?,?,?,?,?,?)')
    this.map=this.db.prepare('SELECT kind,day,xpos,zpos,amount FROM places WHERE actor=? AND branch=? AND day<=? ORDER BY day DESC, amount DESC LIMIT 8')
    this.clean=this.db.prepare('DELETE FROM episodes WHERE actor=? AND weight<6 AND id NOT IN (SELECT id FROM episodes WHERE actor=? ORDER BY id DESC LIMIT 900)')
  }

  recall(actor,state) {
    const previous=this.profile.get(actor)
    const feeling=previous?.feeling ?? '轻松'
    const bond=previous?.bond ?? 50
    const friend=previous?.friend ?? 50
    const query=grams(state.message)
    const stories=new Map()
    const candidates=this.latest.all(actor,state.day).concat(this.highlights.all(actor,state.day))
    const names=familiar(candidates)
    for(const [index,note] of candidates.entries()) {
      if (stories.has(note.story) || note.story===state.message) continue
      // Old builds recorded a whole multi-person instruction for each actor. Keep the original
      // rows for the player, but never use those instructions as evidence of completed actions.
      if (note.kind==='任务' || note.kind==='询问') continue
      const reference=note.kind==='玩家说'&&mention(note.story)
      if(reference&&names[reference.kind]!==reference.value)continue
      if (note.kind==='玩家说' && note.weight<6 && /林野|小满|跟着我|跟我|砍树|挖矿|做把斧|交给我|送回来|原地等/.test(note.story)) continue
      const score=note.weight+Math.min(13,overlap(note.story,query)*3)+4/(1+index*.4)
      stories.set(note.story,{score,note})
    }
    const events=[...stories.values()].sort((first,second)=>second.score-first.score).slice(0,5)
      .map(({note})=>'第'+note.day+'天·'+note.kind+' '+note.story.slice(0,76))
    const places=this.map.all(actor,state.branch,state.day).map(note=>
      note.kind+' ('+note.xpos+','+note.zpos+') 第'+note.day+'天见过'+note.amount)
    return {bond,friend,feeling,events,places,names}
  }

  record(actor,state,reply,memory) {
    if (!actor || actor.startsWith('0-0:')) return
    const {day,message,partner,event,life}=state
    let {bond,friend}=memory
    const note=(kind,story,weight)=>story && this.add.run(actor,day,kind,story.slice(0,192),weight).changes>0
    this.db.exec('BEGIN IMMEDIATE')
    try {
      if (state.aside) {
        if(note("搭档说",message,3)&&/救|谢谢|合作|分工|没事/.test(message))friend++
      }else if (message) {
        const priority=mention(message)?9:/记住|名字|叫我|喜欢|讨厌|害怕|约好|下次|营地|计划/.test(message)?8:3
        const kind=!state.requested || state.requested==='chat'?'玩家说':state.requested==='status'?'询问':'任务'
        if(note(kind,message,kind==='玩家说'?priority:2)) {
          if (/谢谢|辛苦|做得好|喜欢你|多亏/.test(message)) bond+=2
          if (/笨蛋|废物|闭嘴|滚开/.test(message)) bond-=2
        }
      }
      if(state.trade) note('交接',state.trade,6)
      if (partner && note('听见',partner,2) && /救|谢谢|合作|分工/.test(partner)) friend++
      if (event && note('亲历',event,/救|收到|营地|死亡|受伤|重伤/.test(event)?7:3)) {
        if (/收到队友/.test(event)) bond+=2
        if (/队友救了我/.test(event)) {friend+=4;bond+=3}
        if (/救助队友/.test(event)) friend+=2
      }
      if (life && Number.isFinite(life.x) && Number.isFinite(life.z)) {
        for(const kind of ['food','wood','mine','flint','grass','twigs']) {
          if (state.nearby[kind]>0) this.place.run(actor,state.branch,kind,day,life.x,life.z,state.nearby[kind])
        }
        if(life.fire) this.place.run(actor,state.branch,'火源',day,life.x,life.z,1)
        if(life.enemy) this.place.run(actor,state.branch,'危险',day,life.x,life.z,1)
      }
      bond=Math.max(0,Math.min(100,bond))
      friend=Math.max(0,Math.min(100,friend))
      this.saveProfile.run(actor,bond,friend,reply.mood,day)
      if (message || event) this.clean.run(actor,actor)
      this.db.exec('COMMIT')
      return bond
    } catch(error) {
      this.db.exec('ROLLBACK')
      throw error
    }
  }

  trade(actor,day,text) {
    if(!actor.startsWith('0-0:') && text) this.add.run(actor,day,'交接',text.slice(0,120),6)
  }
  close() { this.db.close() }
}
