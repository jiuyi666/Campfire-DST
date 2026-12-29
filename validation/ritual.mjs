// An equipped, controlled ritual on a new copy of the cave baseline.
// Choose the arena and give the input kit. Never place a gate, skeleton,
// enemy or loot, assign a form, modify combat stats, or set area tags.
import assert from 'node:assert/strict'
import {setTimeout as delay} from 'node:timers/promises'
export async function ritual({master,caves,line,rate,task,entrance,cap}){
  const gate=task==='stalker_atrium'
  const pair=process.env.CF_RITUAL_TEAM!=='lin'
  const split=pair&&process.env.CF_RITUAL_SHARE==='1'
  const start=Date.now()
  console.log('DRILL equipped cave ritual',task,pair?'both':'lin','excluded from campaign')
  master.send('TheWorld:PushEvent("ms_setclocksegs",{day=1,dusk=1,night=14});TheWorld:PushEvent("ms_setphase","night");TheSim:SetTimeScale('+rate+')')
  caves.send(line(`
    local m
    for _,e in pairs(Ents) do
      if e:IsValid() and (${gate?'e.prefab=="atrium_gate"':'e.prefab=="cave_exit" and e.components.worldmigrator and tonumber(e.components.worldmigrator.id)=='+entrance}) then m=e;break end
    end
    assert(m,"CF_TEST_FAIL missing natural fixture site")
    local p=m:GetPosition();local d=FindWalkableOffset(p,0,${gate?12:16},36,true,true)
    assert(d,"CF_TEST_FAIL no safe approach")
    local captain=TheWorld.cfanchor;captain.Transform:SetPosition((p+d):Get())
    local P=require("campfire_party");local g=P.command(captain,"${pair?'both':'lin'}");P.command(captain,"stop")
    local J=require("campfire_journey");assert(g.shard=="caves","CF_TEST_FAIL wrong layer")
    TheWorld.cfcrew=g;TheWorld.testRite=m;TheWorld.riteTime=GetTime()
    local j=J.state(g)
    assert(not next(j.done),"CF_TEST_FAIL nonempty ledger")
    for _,a in ipairs({g.lin,g.man}) do
      local i=a.inst;local inv=i.components.inventory
      local function item(k,n)
        local o=SpawnPrefab(k);if n>1 then o.components.stackable:SetStackSize(n) end
        assert(inv:GiveItem(o),"CF_TEST_FAIL not enough kit slots");return o
      end
      inv:Equip(item("armorruins",1));inv:Equip(item("ruinshat",1))
      item("hambat",1);item("lantern",1);item("lightbulb",8);item("armorwood",1);item("footballhat",1)
      item("perogies",12);item("cutgrass",8);item("twigs",8);item("meatballs",2);item("flint",4)
      if a.key=="lin" then item("fossil_piece",${split?3:8});item("shadowheart",1);item("hammer",1);${gate?'item("purpleamulet",1);':''}${gate&&!split?'item("atrium_key",1);':''}
      else ${split?'item("fossil_piece",5);':''}${gate&&split?'item("atrium_key",1);':''} end
      i:DoPeriodicTask(5,function()
        if a.prey and a.prey:IsValid() and a.prey.components.health then
          print("CF_RITE_ENEMY",a.key,a.prey.prefab,a.prey.GUID,math.floor(a.prey.components.health.currenthealth),a.prey.sg and a.prey.sg.currentstate.name,a.prey.hasshield or false,a.prey.components.commander and a.prey.components.commander:GetNumSoldiers(),a.prey.sleeptask~=nil)
        end
      end)
      a.retryModel=math.huge;a.inspectDuel=true;a.paused=false
      require("campfire_missions").start(a,{goal="raid",boss="${task}",directed=true,method="kite"})
    end
    TheSim:SetTimeScale(${rate})
    print("CF_RITE_START",m.prefab,TheWorld.state.phase,g.session)
  `))
  await caves.wait('CF_RITE_START')
  let state
  while(Date.now()-start<(cap/rate+35)*1000){
    const index=caves.lines.length
    caves.send(line(`
      local g=TheWorld.cfcrew;local m=TheWorld.testRite
      local v=require("campfire_vitals")
      local function look(a)
        if not a then return end
        local i=a.inst
        return {hp=math.floor(i.components.health.currenthealth),job=a.job and a.job.goal,down=i.cf.down,off=a.paused,what=a.stage,problem=a.problem,
          inAtrium=i.components.areaaware and i.components.areaaware:CurrentlyInTag("Atrium") or false,
          distance=math.floor(math.sqrt(i:GetDistanceSqToInst(m))),keys=v.count(i,"atrium_key"),bone=v.count(i,"fossil_piece"),heart=v.count(i,"shadowheart")}
      end
      print("CF_RITE_FRAME",json.encode({t=math.floor(GetTime()-TheWorld.riteTime),day=TheWorld.state.cycles+1,night=TheWorld.state.isnight,
        gate=m.IsWaitingForStalker and m:IsWaitingForStalker(),lin=look(g.lin),man=look(g.man),done=g.journey.done}))
    `))
    state=JSON.parse((await caves.wait('CF_RITE_FRAME\t',12000,index)).split('CF_RITE_FRAME\t')[1])
    console.log('RITUAL',state.t,...[state.lin,state.man].filter(Boolean).map(x=>[x.hp,x.bone,x.heart,x.keys,x.distance,x.inAtrium?'A':'C',x.what||x.problem||'-'].join('/')))
    if(state.done[task]||state.t>=cap||state.lin.down&&(!state.man||state.man.down)||state.lin.off)break
    await delay(1550)
  }
  console.log('RITUAL_END',JSON.stringify(state))
  const hits=mark=>caves.lines.filter(l=>l.includes('] '+mark+'\t'))
  if(split){
    assert(hits('RITUAL_SHARE').some(l=>/man\s+lin\s+fossil_piece\s+5/.test(l)))
    if(gate)assert(hits('RITUAL_SHARE').some(l=>/man\s+lin\s+atrium_key\s+1/.test(l)))
  }
  assert.equal(hits('FOSSIL_BASE').length,1,'a real initial piece is required')
  assert.equal(hits('FOSSIL_BUILD').length,7,'seven repairs after the foundation')
  assert.equal(hits('GATE_KEY').length,gate?1:0,'socket only the requested key')
  assert.equal(hits('FOSSIL_HEART').length,1,'must spend the heart')
  // A defeated cave skeleton can return real fossils and a heart to
  // either actor. Check the deductions at the ritual, before picking loot.
  assert(hits('FOSSIL_BUILD').some(l=>/FOSSIL_BUILD\s+lin\s+8\s+0/.test(l)))
  assert(hits('FOSSIL_HEART').some(l=>l.trim().endsWith(task+'\t0')))
  if(gate)assert.equal(state.lin.keys,0)
  assert(hits('BOSS_BEGIN').some(l=>l.includes('\t'+task+'\t')),'encounter identity')
  assert.equal(state.done[task]?.via,'kill','kill was not verified')
  assert.equal(state.done[task].zone,'caves')
  assert(hits('BOSS_KILL').some(l=>l.includes('\t'+task+'\t')),'native kill event missing')
  console.log('PASS cave ritual',task,'day',state.day,state.t,'game seconds',Math.round((Date.now()-start)/1000),'real seconds')
}
