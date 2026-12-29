// Compact text evidence only. Never read player profiles, recording devices or production memory.
import {readFileSync} from 'node:fs'
import {basename} from 'node:path'
export function summarize(id) {
  if(basename(id)!==id||!/^[a-zA-Z0-9_-]+$/.test(id))throw Error('run id')
  const rows=readFileSync(new URL('../runtime/field-'+id+'.log',import.meta.url),'utf8').split(/\r?\n/)
  const checks=rows.filter(r=>r.includes('CF_CHECK_')).flatMap(r=>{
    try{return [JSON.parse(r.split('\t')[1])]}catch{return []}
  })
  if(!checks.length)return {id,checks:0}
  const first=checks[0],end=checks.at(-1)
  const achieved=rows.filter(r=>r.includes('] ACHIEVED\t')).map(r=>{
    const [,role,id,via,day,elapsed,shard]=r.trim().split('\t')
    return {role,id,via,day:+day,elapsed:+elapsed,shard}
  })
  const drill=rows.find(r=>r.includes('CF_TEST_ENEMY\t'))?.trim().split('\t')
  const exercise=drill?{boss:drill[1],initial:+drill[2],kit:drill[3],lastHealth:end.raid?.hp,hits:end.raid?.hits,
    confirmed:!!(end.raid?.hits>0&&achieved.some(x=>x.id===drill[1]&&x.via===end.raid?.credit?.via&&
      (x.via==='kill'||x.via==='defeat'&&['daywalker','daywalker2','sharkboi'].includes(x.id)&&end.raid.defeated&&end.raid.hp<=1&&rows.some(l=>l.includes('] BOSS_DEFEAT')))))}:null
  const milestones=rows.filter(r=>r.includes('] BUILT')).map(r=>r.split('\t').slice(1,3).join('/'))
  const days={}
  const agents={}
  const tally=(actions,k)=>{actions[k]=(actions[k]||0)+1}
  for(const k of ['lin','man']){
    const list=checks.filter(r=>r[k])
    if(list.length<=1)continue
    const person=end[k]||list.at(-1)[k]
    const moves=rows.filter(r=>r.includes('] CHOICE\t'+k+'\t')).map(r=>r.split('\t'))
    const auto=moves.filter(r=>['auto','review','strategy'].includes(r[2]))
    const minimum=field=>Math.floor(Math.min(...list.map(s=>s[k][field]??Infinity)))
    const actions={}
    const activity={}
    const dishes={},loot={},receipts=[]
    for(const row of rows){
      const match=row.match(/\[Campfire\] ([A-Z_]+)\t(?:campfire_)?(lin|man)\t(.*)/)
      if(!match||match[2]!==k)continue
      const [,kind,,extra]=match, values=extra.trim().split('\t')
      tally(activity,kind)
      if(kind==='COOKPOT')tally(dishes,values.join(' → '))
      if(kind==='LOOT')loot[values[0]]=(loot[values[0]]||0)+Number(values[1]||0)
      if(kind==='INTERRUPT')tally(activity,'interrupt_'+values[0])
      if(kind==='STOKE')tally(activity,'burn_'+values[0])
      if(kind==='HURT')tally(activity,'hurt_'+values[0])
      if(kind==='RECEIPT')receipts.push({item:values[0],quantity:+values[1],chest:+values[2],floor:+values[3]})
    }
    const stone=list.map(s=>s[k].stone).filter(Number.isFinite)
    for(const r of moves)tally(actions,r[4])
    const meals={}
    for(const r of rows.filter(r=>r.includes('] ATE\tcampfire_'+k+'\t')))tally(meals,r.split('\t')[2])
    agents[k]={hp:Math.floor(person.hp),hunger:Math.floor(person.hunger),minHealth:minimum('hp'),minHunger:minimum('hunger'),minTemp:minimum('temp'),
      stone:stone.length?[Math.min(...stone),Math.max(...stone)]:[],distance:Math.floor(person.distance),current:person.label,inventory:person.bag,actionCount:auto.length,options:auto.length?[Math.min(...auto.map(r=>+r[3])),Math.max(...auto.map(r=>+r[3]))]:[],actions,meals,
      activity,dishes,loot,receipts,gear:{spear:list.some(s=>s[k].bag.spear),armor:list.some(s=>s[k].bag.armor_pct),stone:list.some(s=>s[k].bag.heatrock)},down:list.some(s=>s[k].down)}
    for(const s of list){
      const d=days[s.day]??={season:s.season,days:s.day}
      const health=d[k]??={hp:k==='lin'?175:150,hunger:150,temp:100,far:0}
      for(const field of ['hp','hunger','temp'])health[field]=Math.min(health[field],Math.floor(s[k][field]??100))
      health.far=Math.max(health.far,Math.floor(s[k].distance))
    }
  }
  return {id,count:checks.length,session:first.session,dt:Math.floor(end.time-first.time),day:end.day,phase:end.phase,season:end.season,temperature:end.ambient,
    ghost:end.ghost,home:Object.keys(end.camp??{}),milestones,garden:end.garden,faults:rows.filter(r=>/CF_FAULT|LUA ERROR|error calling|request failed/.test(r)).length,
    ...(end.ledger?{ledger:end.ledger}:{}),...(end.cattle?.cows?.length?{cattle:end.cattle}:{}),...(end.grove?{grove:end.grove}:{}),
    ...(end.journey?{journey:end.journey}:{}),...(achieved.length?{achieved}:{}),...(exercise?{exercise}:{}),agents,days}
}
for(const id of process.argv.slice(2)){
  const report=summarize(id)
  const {days,...summary}=report
  if(!days){console.log(id,0);continue}
  console.log(JSON.stringify(summary))
  if(process.env.CF_DAILY)for(const d of Object.values(days))console.log(d.days,d.season,...['lin','man'].map(k=>d[k]?[d[k].hp,d[k].hunger,d[k].temp,d[k].far].join('/'):''))
}
