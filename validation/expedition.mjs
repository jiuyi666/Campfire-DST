// Read-only reconstruction from the saved journal. Output never includes
// transfer packets, prompts or model transcripts. One row per role and day.
import {readFileSync} from 'node:fs'
import {join} from 'node:path'
import {fileURLToPath} from 'node:url'
const root=fileURLToPath(new URL('../runtime/campaigns/',import.meta.url))
const id=process.argv[2]
if(!/^[a-z0-9_-]{1,36}$/.test(id))throw new Error('Specify a campaign id')
const data=readFileSync(join(root,id,'observations.jsonl'),'utf8').trim().split(/\r?\n/).flatMap(t=>{try{return [JSON.parse(t)]}catch{return []}})
const samples=data.filter(e=>e.type==='start'||e.type==='sample')
const eventRows=data.filter(e=>e.type==='event')
const roles=Object.keys(samples[0].actors)
const leading=(table,n=3)=>Object.entries(table).sort((a,b)=>b[1]-a[1]).slice(0,n).map(([k,v])=>k+'×'+v).join(' ')
const inc=(h,k)=>h[k]=(h[k]||0)+1
const tail=Number(process.argv[3]||6)
const start=Math.max(1,samples.at(-1).day-tail+1)
const eventsOf=(day,k)=>eventRows.filter(e=>e.day===day).map(e=>e.text.split('] ').at(-1).split(/\s+/)).filter(parts=>parts[1]?.replace('campfire_','')===k)
for(let day=start;day<=samples.at(-1).day;day++){
  const list=samples.filter(e=>e.day===day)
  if(!list.length)continue
  for(const role of roles){
    const actors=list.map(e=>e.actors[role])
    const a=actors.at(-1)
    const low=x=>Math.min(...actors.map(a=>a[x]??999))
    const focus={},food={},moves={},hurt={},log=[]
    let distance=0
    for(let i=0;i<actors.length;i++) {
      const it=actors[i]
      inc(focus,it.stage||it.job||it.aim||'空闲')
      if(i&&list[i].zone===list[i-1].zone)distance+=Math.hypot(it.x-actors[i-1].x,it.z-actors[i-1].z)
    }
    for(const [kind,who,key,count,...rest] of eventsOf(day,role)){
      if(kind==='HURT')inc(hurt,key)
      if(kind==='ATE'||kind==='RATION')inc(food,key)
      if(kind==='CHOICE')inc(moves,rest[0])
      if(['ACHIEVED','TRAP_STOCK','REPAIR_ALTAR','RETURN_SAFELY','BACK_SAFE','RESCUE_OK','ASSIST_GIVEN','PREY','CAVE_TRAIL','DOWN'].includes(kind))log.push(kind+'/'+(key||''))
    }
    const stock=['silk','tophat','rabbit','livinglog','purplegem','redgem','bluegem','petals_evil','nightmarefuel','thulecite','lightbulb','lantern_pct','heatrock','food'].map(k=>a.bag[k]?k+'='+a.bag[k]:'').filter(Boolean).join(' ')
    console.log([day,role,list.at(-1).zone,'低点 '+[low('hp'),low('hunger'),low('temp')].join('/'),'移动≥'+Math.floor(distance),leading(focus),leading(moves),'吃 '+leading(food),'伤 '+leading(hurt),stock,[...new Set(log)].join(' ')].join(' | '))
  }
}
