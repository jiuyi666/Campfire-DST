// A winter route where the team's spare fuel is outside the fire radius.
// The camp, weather and carried items are fixtures. No temperature boost,
// post-setup inventory handout or scripted fuel addition is allowed.
import assert from 'node:assert/strict'
export async function snowChecks(suite,{send,wait,check,record,lines,inspect}){
  const run=s=>send(s.trim().replace(/\s*\n\s*/g,' '))
  if(suite==='twobenches'){
    run(`
      Q:order("both");Q:order("stop");local a=Q.g.lin;local m=Q.g.man
      local W=require("campfire_workshop");local J=require("campfire_journey");J.begin(Q.g)
      local off=FindWalkableOffset(a.inst:GetPosition(),0,9,60,true,true);assert(off)
      Q.first=Q:drop("ancient_altar_broken",0,0);Q.other=Q:drop("ancient_altar_broken",off.x,off.z)
      local t=Q.first;local here=t:GetPosition()
      a.inst.Transform:SetPosition(here.x+1,0,here.z)
      Q:give(a,"thulecite",1);Q:give(m,"thulecite",4);Q:give(m,"thulecite_pieces",6)
      assert(W.pay(a,t));assert(not Q.g.journey.done.ancient_altar)
      m.inst.Transform:SetPosition(Q.other.Transform:GetWorldPosition())
      print("CF_TEST_BENCH_1",t.components.workable:GetWorkLeft(),Q.other.components.workable:GetWorkLeft())
      Q:load()
    `)
    await wait(/CF_TEST_BENCH_1\s+2\.5\s+1/)
    run(`
      local W=require("campfire_workshop");local R=require("campfire_research");local m=Q.g.man
      local t=Q.first;local p=t:GetPosition()
      local found=R.nearest(m,{"broken"})
      assert(found==t,"CF_TEST_FAIL wrong station")
      assert(not W.pay(m,Q.other),"CF_TEST_FAIL split")
      assert(Q.g.caveTrail.repair and Q.g.caveTrail.repair.missing==7.5,"CF_TEST_FAIL lost progress")
      m.inst.Transform:SetPosition(p.x+1,0,p.z);local v=Q.vitals
      for n=1,10 do assert(not Q.g.journey.done.ancient_altar);assert(W.pay(m,t)) end
      local mark=Q.g.journey.done.ancient_altar
      print("CF_TEST_BENCH_2",not t:IsValid(),mark and mark.role,Q.other.components.workable:GetWorkLeft(),v.count(m.inst,"thulecite"),v.count(m.inst,"thulecite_pieces"),Q.g.caveTrail.repair==nil)
    `)
    await wait(/CF_TEST_BENCH_2\s+true\s+man\s+1\s+0\s+0\s+true/)
    assert.equal(lines.filter(l=>l.includes('] ALTAR_PAID')).length,11)
    record('paid',await inspect())
    console.log('PASS 两座破站，林野投入一矿后重载，小满认出同一座站并用四矿六碎片修完，另一座未动')
    return
  }
  if(suite==='warmkit'){
    run('Q:order("lin");Q:order("stop");TheWorld:PushEvent("ms_setseason","winter")')
    await check('已入冬',s=>s.season==='winter',12)
    run(`
      local a=Q.g.lin;local i=a.inst;local V=Q.vitals;local S=require("campfire_survival")
      local M=require("campfire_missions");local J=require("campfire_journey");J.begin(Q.g)
      local t=Q:drop("researchlab3",2,0);S.built(a,"shadow",t);J.mark(a,"researchlab3","build",t)
      i.components.inventory:Equip(Q:give(a,"armorwood"));Q:give(a,"armorwood");Q:give(a,"lantern");Q:give(a,"spear")
      Q:give(a,"pickaxe").components.finiteuses:SetUses(6);Q:give(a,"twigs",12);Q:give(a,"flint",4)
      Q:give(a,"cutgrass",9);Q:give(a,"log",2);i.components.hunger:SetCurrent(135)
      M.start(a,{goal="ancient",project=true});a.paused=true;M.packTravel(a)
      assert(i.cf.warmKit,"CF_TEST_FAIL packing did not buffer the fire")
      local E=require("campfire_expedition");local k,n=E.plan(a,V.bag(i),true,false)
      assert(require("campfire_craft").packWarm(a))
      print("CF_TEST_PAID_KIT",V.count(i,"log"),V.count(i,"cutgrass"),i.cf.warmKit,k,n,V.canFire(i))
      Q:load()
    `)
    await wait(/CF_TEST_PAID_KIT\s+0\s+6\s+true\s+flint\s+6\s+true/)
    run(`
      local a=Q.g.lin;local i=a.inst;local v=Q.vitals;local sk=require("campfire_skills")
      assert(i.cf.warmKit and v.bag(i).campfire_kit==1,"CF_TEST_FAIL reload")
      local l=Q:drop("lantern",1,0);local n=0
      local function deploy()
        n=n+1;assert(n<=24,"CF_TEST_FAIL no site")
        if not sk.campfire(a,true) then i:DoTaskInTime(.4,deploy);return end
        local fire=a.warm;assert(fire and fire.prefab=="campfire" and fire:IsValid(),"CF_TEST_FAIL no campfire")
        sk.campfire(a,true)
        print("CF_TEST_SPENT",v.count(i,"log"),v.count(i,"cutgrass"),v.bag(i).campfire_kit or 0,v.canFire(i),not fire.components.fueled:IsEmpty())
      end
      deploy()
    `)
    await wait(/CF_TEST_SPENT\s+0\s+6\s+0\s+false\s+true/,16000)
    for(const marker of ['WARM_PACKED','WARM_PLACED'])assert.equal(lines.filter(l=>l.includes('] '+marker)).length,1)
    record('warm',await inspect())
    console.log('PASS 暖石缺席时预制一堆营火，重载后在提灯附近放下，留够火把原料并识别低耐久换镐缺口')
    return
  }
  if(suite==='bulbkit'){
    run(`
      Q:order("lin");Q:order("stop");local g=Q.g;local a=g.lin;local i=a.inst
      local S=require("campfire_survival");local M=require("campfire_missions");local R=require("campfire_research")
      local J=require("campfire_journey");J.begin(g)
      S.built(a,"lab",Q:drop("researchlab2",-3,1))
      local tower=Q:drop("researchlab3",3,-1);S.built(a,"shadow",tower);J.mark(a,"researchlab3","build",tower)
      i.components.inventory:Equip(Q:give(a,"armorwood"));Q:give(a,"pickaxe")
      Q:give(a,"cutgrass",6);Q:give(a,"twigs",6);Q:give(a,"spear").components.finiteuses:SetUses(82)
      Q:give(a,"torch");Q:give(a,"torch")
      i.components.hunger:SetCurrent(105)
      M.start(a,{goal="ancient",project=true});local deep=R.packed(a)==true
      M.start(a,{goal="lantern",project=true});local shore=R.packed(a)==true
      i.components.hunger:SetCurrent(29)
      print("CF_TEST_BULBS",deep,shore,R.packed(a)==true,Q.vitals.count(i,"lightbulb"),Q.vitals.count(i,"lantern"))
      a.paused=true
    `)
    await wait(/CF_TEST_BULBS\s+false\s+true\s+false\s+0\s+0/)
    record('budget',await inspect())
    console.log('PASS 同一行囊够去洞口采灯料，去远古区需再补装，挨饿时两者都不出发')
    return
  }
  const cold=suite==='frozenfire'
  run(`
    Q:order("lin");Q:order("stop")
    TheWorld:PushEvent("ms_setseason","winter")
    TheWorld:PushEvent("ms_setclocksegs",{day=4,dusk=4,night=8});TheWorld:PushEvent("ms_setphase","night")
    local w=TheWorld.components.worldtemperature or TheWorld.net.components.worldtemperature
    w:SetTemperatureMod(0,-28)
  `)
  await check('冬夜，气温低于零下25度',s=>s.season==='winter'&&s.phase==='night'&&s.ambient<=-25,12)
  run(`
    local g=Q.g;local a=g.lin;local i=a.inst;local p=Q.pos
    g.home={x=p.x,z=p.z}
    local S=require("campfire_survival")
    local d=FindWalkableOffset(p,0,9,36,true,true);assert(d)
    local box=Q:drop("treasurechest",d.x,d.z);S.built(a,"chest",box)
    local pile=SpawnPrefab("pinecone");pile.components.stackable:SetStackSize(15)
    assert(box.components.container:GiveItem(pile))
    local f=Q:drop("firepit",0,0);S.built(a,"camp",f);f.components.fueled:DoDelta(-10000)
    Q.box=box;Q.fire=f
    i.Transform:SetPosition((p+d*.7):Get());i.components.hunger:SetCurrent(47)
    Q:give(a,"boards",3)
    ${cold?'Q:give(a,"twigs",6);Q:give(a,"cutgrass",1);':''}
    i.cf.temperature=${cold?-13:18};a.retryModel=math.huge;a.paused=false
    require("campfire_missions").start(a,{goal="boards",qty=20,directed=true})
    a.retry=GetTime()+245;a.reviewAt=math.huge;Q.original=a.job.serial
    print("CF_TEST_ICECAMP",f.components.fueled:IsEmpty(),math.floor(math.sqrt(box:GetDistanceSqToInst(f))),i.cf.temperature)
    ${cold?'TheWorld:DoTaskInTime(10,function() TheWorld:PushEvent("ms_setphase","day") end)':''}
    TheSim:SetTimeScale(3)
  `)
  await wait(/CF_TEST_ICECAMP\s+true\s+[89]\s+/)
  if(cold){
    await wait(/THAW_BEGIN\s+lin/,8500)
    await wait(/STOKE\s+lin\s+twigs/,10000)
  }
  await wait(/FUEL_STOCK\s+lin\s+pinecone/,15000)
  await wait(/STOKE\s+lin\s+pinecone/,15000)
  if(cold)await wait(/THAWED\s+lin\s+1[7-9]/,20000)
  // If warmth was restored before the next sample the survivor may already
  // be looking for food. Check the actual saved job, then let it resume.
  run(`
    local a=Q.g.lin;local j=a.suspended and a.suspended.job or a.job
    print("CF_TEST_PROMISE",j and j.serial==Q.original,j and j.directed,j and j.target,Q.vitals.count(a.inst,"boards"))
    if a.job and a.job.emergency and a.job.goal=="food" then Q:give(a,"carrot",3) end
  `)
  await wait(/CF_TEST_PROMISE\s+true\s+true\s+20\s+3/)
  const r=await check('使用真实库存稳住火堆，保留木板委托及已有3块木板',s=>s.lin.hp>=150&&s.lin.temp>=16&&s.lin.job==='boards'&&s.lin.target===20&&s.lin.bag.boards===3,16)
  run('print("CF_TEST_FIRE_TOTAL",Q.fire.components.fueled:GetPercent()>.07,require("campfire_survival").available(Q.box,"pinecone")<15)')
  await wait(/CF_TEST_FIRE_TOTAL\s+true\s+true/)
  assert(!lines.some(l=>l.includes('] STOKE\tlin\tboards')))
  if(!cold)assert(!lines.some(l=>l.includes('] WEATHER_DAMAGE')||l.includes('] DARK_DAMAGE')))
  record('safe',r)
}
