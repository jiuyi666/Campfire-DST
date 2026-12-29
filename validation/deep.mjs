// A field exercise on a disposable copy of a real cave. Only the starting
// supplies and the choice of entrance are controlled. No fabricated stations,
// boss progress, food plants, mobs, clues or map coordinates go to the party.
import assert from 'node:assert/strict'
import {setTimeout as delay} from 'node:timers/promises'
import {cpSync,existsSync,readFileSync} from 'node:fs'
import {join} from 'node:path'
const line=s=>s.trim().replace(/\s*\n\s*/g,' ')
export function copyCave(storage,pair) {
  assert(!process.env.CF_CAMPAIGN&&process.env.CAMPFIRE_QA==='1')
  const label=process.env.CF_BASELINE||'s02'
  assert(/^[a-z0-9]{1,14}$/.test(label))
  const base=join(storage,'CampfireQA','Base_'+label)
  assert(!existsSync(pair))
  assert.equal(JSON.parse(readFileSync(join(base,'record.json'),'utf8')).role,'seed')
  cpSync(base,pair,{recursive:true})
}
export async function deep(caves,master) {
  const entrance=Number(process.env.CF_EXIT||1)
  const cap=Number(process.env.CF_DEEP_TIME||2600)
  const rate=Number(process.env.CF_SPEED||8)
  assert(Number.isSafeInteger(entrance)&&entrance>0&&entrance<=50)
  assert(Number.isFinite(cap)&&cap>=60&&cap<=7200)
  assert(Number.isFinite(rate)&&rate>=1&&rate<=10)
  const task=process.env.CF_DEEP_GOAL||'ancient'
  if(process.env.CF_DEEP_BATTLE==='1'){
    const {caveBattle}=await import('./cave-battle.mjs')
    return caveBattle({master,caves,line,rate,task,entrance,cap})
  }
  if(['stalker','stalker_atrium'].includes(task)){
    const {ritual}=await import('./ritual.mjs')
    return ritual({master,caves,line,rate,task,entrance,cap})
  }
  const revisit=task==='returnkit'
  const matrix={returnkit:'ancient_altar',kit:'ruins_bat',ancient:'ancient_altar',club:'ruins_bat',crown:'ruinshat',mail:'armorruins',guard:'minotaur'}
  assert(Object.hasOwn(matrix,task))
  console.log('DRILL equipped cave survey',task,entrance,cap,'excluded from campaign')
  master.send('TheSim:SetTimeScale('+rate+')')
  caves.send(line(`
    local gate;for _,e in pairs(Ents) do if e.prefab=="cave_exit" and e.components.worldmigrator and
       tonumber(e.components.worldmigrator.id)==${entrance} then gate=e;break end end
    assert(gate,"CF_TEST_FAIL requested exit missing")
    local pos=gate:GetPosition();local offset=FindWalkableOffset(pos,0,4,18,true,true)
    local captain=TheWorld.cfanchor;captain.Transform:SetPosition((pos+offset):Get())
    local P=require("campfire_party");local g=P.command(captain,"lin");P.command(captain,"stop")
    assert(g.shard=="caves","CF_TEST_FAIL wrong layer")
    local a=g.lin;local i=a.inst;local inv=i.components.inventory;local J=require("campfire_journey")
    J.begin(g);g.entry={x=pos.x,z=pos.z};g.independent=false
    local function give(k,n) local item=SpawnPrefab(k);if n>1 then item.components.stackable:SetStackSize(n) end
        assert(inv:GiveItem(item),"CF_TEST_FAIL packed too much");return item end
    inv:Equip(give("armorwood",1));inv:Equip(give("footballhat",1))
    give("lantern",1);give("pickaxe",1);give("spear",1);give("spear",1);give("armorwood",1)
    give("flint",7);give("twigs",14);give("cutgrass",12);give("meatballs",3)
    if "${task}"=="club" or "${task}"=="kit" then give("livinglog",3) end
    assert(not next(g.journey.done),"CF_TEST_FAIL progress already present")
    TheWorld.cfcrew=g;TheWorld.startSurvey=GetTime();a.paused=false;a.retryModel=math.huge
    require("campfire_missions").start(a,{goal="${task==='guard'?'raid':(task==='kit'||revisit)?'ancient':task}",boss="${task==='guard'?'minotaur':''}",directed=true})
    TheSim:SetTimeScale(${rate});print("CF_DEEP_START",g.shard,gate.components.worldmigrator.id,g.session)
  `))
  await caves.wait('CF_DEEP_START')
  const started=Date.now()
  const report=line(`
    local g=TheWorld.cfcrew;local a=g.lin;local i=a.inst;local b=require("campfire_vitals").bag(i)
    local m=g.caveTrail or {};local count,seen,left=0,0,0
    for _,o in pairs(m.cells or {}) do count=count+1;if o.seen then seen=seen+1 elseif not o.checked then left=left+1 end end
    local clues={};for k,points in pairs(g.land or {}) do
        if k=="altar" or k=="broken" or k=="gems" or k=="fuelstatue" or k=="moss" or k=="jungle" or k=="sacred" or k=="scrap" then
            local n=0;for _,o in pairs(points) do n=n+1 end;if n>0 then clues[k]=n end
        end
    end
    local p=i:GetPosition();local light,spare=require("campfire_research").lightBudget(i,b)
    print("CF_DEEP",json.encode({t=math.floor(GetTime()-TheWorld.startSurvey),x=math.floor(p.x),z=math.floor(p.z),
    hp=math.floor(i.components.health.currenthealth),food=math.floor(i.components.hunger.current),spirit=math.floor(i.cf.spirit),
    light=light,spare=spare,slots=i.components.inventory:GetNumSlots()-i.components.inventory:NumItems(),ore=b.thulecite or 0,
    fuel=b.nightmarefuel or 0,axe=b.pickaxe_uses,bulb=b.lightbulb or 0,r=a.terrain,peak=m.peak,seen=seen,front=left,clues=clues,
    down=i.cf.down,paused=a.paused or a.fault,exit=a.atPortal or false,stage=a.stage or "",done=g.journey.done,bag=b}))
  `)
  const stages=[['ancient_altar','crown'],['ruinshat','mail'],['armorruins','club']]
  let row,stage=0
  while(Date.now()-started<(cap/rate+120)*1000) {
    const offset=caves.lines.length
    caves.send(report)
    row=JSON.parse((await caves.wait('CF_DEEP\t',13000,offset)).split('CF_DEEP\t')[1])
    const {bag,done,...view}=row
    console.log('SURVEY',JSON.stringify(view))
    if(row.paused||row.exit||row.down||row.t>=cap||done[matrix[task]])break
    if(task==='kit'&&stage<stages.length&&done[stages[stage][0]]){
      const next=stages[stage++][1]
      caves.send(line(`
        local a=TheWorld.cfcrew.lin;assert(not a.job or (not a.job.evacuating and a.job.goal~="ascend"),"CF_TEST_FAIL forced exit")
        require("campfire_missions").start(a,{goal="${next}",directed=true})
        print("CF_DEEP_ORDER","${next}")
      `))
      console.log('DRILL_ORDER',next)
    }
    await delay(2300)
  }
  if (revisit&&row?.done.ancient_altar&&!row.down&&!row.paused) {
    const {revisitForge}=await import('./revisit.mjs')
    await revisitForge({caves,master,started,cap,rate,line,row})
    return
  }
  console.log('DRILL_END',JSON.stringify(row))
  assert(!row?.paused,'companion stopped')
  assert(!row?.down,'companion down')
  assert(row?.done[matrix[task]],'target not attained before retreat or time limit')
  if(task==='kit')for(const k of ['ancient_altar','ruinshat','armorruins','ruins_bat'])assert(row.done[k],'missing '+k)
  assert(caves.lines.some(l=>l.includes('] ACHIEVED\tlin\t'+matrix[task]+'\t')))
  console.log('PASS equipped cave drill',task,row.t,'game seconds',Math.round((Date.now()-started)/1000),'real seconds')
}
