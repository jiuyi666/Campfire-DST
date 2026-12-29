import assert from 'node:assert/strict'
export async function surfaceBird({send,wait,record,inspect,lines}){
  const run=s=>send(s.trim().replace(/\s*\n\s*/g,' '))
  run(`
    Q:order("lin");Q:order("stop");local a=Q.g.lin;local i=a.inst;i.Transform:SetPosition(Q.pos:Get())
    local S=require("campfire_survival");S.built(a,"science",Q:drop("researchlab",2,2));S.built(a,"lab",Q:drop("researchlab2",-2,2));
    for _,pair in ipairs({{"cutreeds",8},{"goldnugget",6},{"seeds",16},{"cutgrass",12},{"twigs",15},{"log",14},{"silk",12},{"pumpkin",1},{"carrot",8},{"flint",4}}) do Q:give(a,pair[1],pair[2]) end
    a.paused=false;require("campfire_missions").start(a,{goal="raid",boss="toadstool_dark",directed=true});a.reviewAt=math.huge;TheSim:SetTimeScale(7)
    print("CF_TEST_CANARY",#AllPlayers,i.cf.cageKit)
  `)
  await wait(/CAGE_PACKED\s+lin\s+cutreeds=8,goldnugget=6,seeds=2/,20000)
  await wait(/BUILT\s+lin\s+scarecrow/,17000)
  await wait(/BIRD_BAIT\s+lin/,29000)
  await wait(/BIRD_CAUGHT\s+lin\s+canary/,122000)
  run('Q:order("stop");Q:load();Q:order("stop")')
  const s=await inspect()
  assert.equal(s.lin.bag.canary,1)
  assert.equal(s.lin.bag.birdcage_kit,1)
  assert(!s.lin.bag.pumpkin&&!s.lin.bag.cutreeds&&!s.lin.bag.goldnugget)
  assert(lines.some(l=>l.includes('BIRD_TRAP')))
  record('caught',s)
  console.log('PASS 实耗8芦苇、6金和2种子预制鸟笼，建稻草人、诱捕金丝雀，读档后保留预制和捕获物')
}
// The trial locates a real cave cap for the unattended test marker. It does
// not poison the bird, change the cap, spawn a boss or award a kill.
export async function caveBird(master,caves){
  const run=s=>caves.send(s.trim().replace(/\s*\n\s*/g,' '))
  master.send('TheSim:SetTimeScale(7)')
  run(`
    TheSim:SetTimeScale(7);local w=TheWorld;w:DoTaskInTime(22,function() local t=w.components.toadstoolspawner
    print("CF_TOAD_WORLD",t~=nil,t and t:IsEmittingGas(),#AllPlayers)
    for k,v in pairs(Ents) do
      if v.prefab=="toadstool_cap" and v.components.workable and v.components.workable:CanBeWorked() then
        local p=v:GetPosition();local d=FindWalkableOffset(p,0,12,20,true,true)
        if d then w.cfanchor.Transform:SetPosition((p+d):Get());w.testcap=v;print("CF_REAL_CAP",v.GUID,v._dark:value());break end
      end
    end
    end)
  `)
  const world=await caves.wait('CF_TOAD_WORLD',32000)
  assert.match(world,/true\s+true\s+0/)
  const found=await caves.wait('CF_REAL_CAP',12000)
  assert.match(found,/false/)
  run(`
    local w=TheWorld;local p=w.cfanchor;local party=require("campfire_party");local g=party.command(p,"lin");party.command(p,"stop");w.cfcrew=g
    local a=g.lin;local i=a.inst;local inv=i.components.inventory
    local function add(k,n) local o=SpawnPrefab(k);if n then o.components.stackable:SetStackSize(n) end;assert(inv:GiveItem(o));return o end
    inv:Equip(add("armorwood"));inv:Equip(add("footballhat"));add("hambat");add("axe");add("green_cap_cooked",8);add("twigs",23);add("flint",22);add("cutgrass",10);add("lightbulb",15);add("lantern");add("canary");add("perogies",6);add("carrot",15);add("log",6)
    local q=i:GetPosition();local d=FindWalkableOffset(q,0,3,18,true,true);assert(d)
    local cage=SpawnPrefab("birdcage");cage.Transform:SetPosition((q+d):Get());require("campfire_survival").built(a,"birdcage",cage)
    i:ListenForEvent("dropitem",function(_,data) local v=data.item;if v and v.prefab=="canary_poisoned" then v:DoPeriodicTask(.5,function(o) print("CF_TEST_BIRD_POS",math.floor(10*math.sqrt(o:GetDistanceSqToInst(w.testcap))),o.sg.currentstate.name,o.entity:IsAwake(),o:IsAsleep(),o.AnimState:GetCurrentAnimationTime(),o.AnimState:GetCurrentAnimationLength()) end);v:ListenForEvent("onremove",function() print("CF_TEST_BIRD_GONE") end) end end)
    w.testcap:ListenForEvent("poisonburst",function(c,data)print("CF_BURST_WITNESS",c.GUID,data.source and data.source.prefab or "-")end)
    w:ListenForEvent("birdpoisoned",function(_,data)print("CF_SICK_BIRD",data.poisoned_prefab)end)
    i:DoPeriodicTask(30,function()local q=cage.components.occupiable and cage.components.occupiable:GetOccupant();local t=w.testcap;print("CF_CANARY_WATCH",math.floor(GetTime()),a.stage or "-",math.floor(i.components.health.currenthealth),math.floor(i.components.sanity.current),q and q._gaslevel or -1,t:IsValid() and t._dark:value())end)
    a.paused=false;require("campfire_missions").start(a,{goal="raid",boss="toadstool_dark",directed=true});a.reviewAt=math.huge
  `)
  await caves.wait('CANARY_CAGED',24000)
  await caves.wait('CF_SICK_BIRD',148000)
  await caves.wait('CANARY_READY',22000)
  await caves.wait('CANARY_DROP',29000)
  assert.match(await caves.wait('CF_BURST_WITNESS',13000),/canary_poisoned/)
  await caves.wait('CAP_CHANGED',17000)
  const start=await caves.wait('BOSS_BEGIN',30000)
  assert.match(start,/toadstool_dark/)
  assert(!caves.lines.some(l=>l.includes('] BOSS_KILL')||l.includes('] BOSS_DEFEAT')))
  console.log('PASS 真实洞穴现有的蘑菇旁放鸟笼，金丝雀原生中毒，取出、释放、触发变异蟾蜍并开战，不记击杀')
}
