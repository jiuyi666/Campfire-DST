import assert from 'node:assert/strict'
export async function fieldGrowth(suite,{send,wait,check,record,inspect,lines}){
  const run=s=>send(s.trim().replace(/\s*\n\s*/g,' '))
  if(suite==='gates'){
    // Validate route memory in a separate fixture. No party achievement,
    // real map, activation, or travel record is modified by these calls.
    run(`
      Q:order("lin");Q:order("stop")
      local G=require("campfire_gates");local p=Q.g.lin.inst:GetPosition()
      local g={independent=true,journey={active=true},land={}}
      local a={inst=Q.g.lin.inst,job={goal="descend"},group=g}
      local function visit(dist,rank,goal)
        g.shard="caves";g.entry={x=1,z=5}
        G.arrive(g,{x=p.x+dist,z=p.z,goal=goal or "ancient"})
        G.clue(g,{x=150,z=50},rank)
        g.shard="surface";G.arrive(g,{})
      end
      visit(50,1);visit(50,1);visit(250,3);visit(250,6);visit(120,1,"lantern")
      local d={};G.describe(a,d);local v=d.gates
      print("CF_TEST_ROUTE_COUNTS",v.seen,v.shortest,v.stale,v.best,v.toClue,v.fresh)
      print("CF_TEST_ROUTE_CHOICE",G.select(a,"ruinsGate"),a.job.entryChoice)
      a.job.directed=true
      print("CF_TEST_GATE_ORDER",G.select(a,"otherGate")==false,a.job.entryChoice)
    `)
    await wait(/CF_TEST_ROUTE_COUNTS\s+3\s+50\s+1\s+6\s+250\s+120/)
    await wait(/CF_TEST_ROUTE_CHOICE\s+true\s+clue/)
    await wait(/CF_TEST_GATE_ORDER\s+true\s+clue/)
    record('memory',await inspect())
    console.log('PASS 相同洞口反复没收获时保留其他路线，短途采荧光果不算深入，玩家的明确任务不被改道')
    return
  }
  if(suite!=='gecko')throw Error('Unknown test')
  run(`
    Q:order("lin");Q:order("stop");local a=Q.g.lin;local i=a.inst
    local pt,offset
    for _,o in pairs(Ents) do
      if o.Transform and o:IsValid() and not o:IsInLimbo() and (o.prefab=="evergreen" or o.prefab=="rock1" or o.prefab=="sapling") and o:IsOnValidGround() then
        local p=o:GetPosition()
        if not FindEntity(o,15,function(v)return v.prefab=="cutgrass" or v.prefab=="grass" or v.prefab=="grassgekko" or v:HasTag("structure") or v:HasTag("hostile") end,nil,{"INLIMBO","FX"}) then
          local q=FindWalkableOffset(p,0,2,12,true,true)
          local delta=q and FindWalkableOffset(p+q,1.3,5,20,true,true)
          if delta then pt=p+q;offset=delta;break end
        end
      end
    end
    assert(pt,"CF_TEST_FAIL no clear patch")
    Q.pos=pt;Q.owner.Transform:SetPosition(pt:Get());Q:order("here");i.Transform:SetPosition(pt:Get())
    Q.gecko=Q:animal("grassgekko",offset.x,offset.z)
    Q.dropGrass=0
    Q.gecko:ListenForEvent("loot_prefab_spawned",function(o,d)
      if d and d.loot and d.loot.prefab=="cutgrass" then
        Q.dropGrass=Q.dropGrass+1
        print("CF_TEST_GECKO_DROP",o.GUID,d.loot.GUID,Q.dropGrass)
      end
    end)
    Q:give(a,"carrot",3);Q:give(a,"torch")
    a.paused=false;a.retryModel=math.huge
    require("campfire_missions").start(a,{goal="grass",directed=true,qty=1,destination="owner",deliver=true})
    print("CF_TEST_GECKO_START",Q.gecko.GUID,Q.gecko.hasTail,Q.vitals.count(i,"cutgrass"))
    TheSim:SetTimeScale(3)
  `)
  const first=await wait(/CF_TEST_GECKO_START\s+\d+\s+true\s+0/)
  const animal=first.trim().split(/\s+/).at(-3)
  await wait(new RegExp('CF_TEST_GECKO_DROP\\s+'+animal+'\\s+\\d+\\s+1'),13000)
  await wait(/RECEIPT\s+lin\s+cutgrass\s+1\s+0\s+1/,12000)
  run(`
    Q.g.lin.inst:DoTaskInTime(2,function(i)
      local e=Q.gecko
      print("CF_TEST_GECKO_OK",not e.components.health:IsDead(),not e.hasTail,not i:HasTag("scarytoprey"),Q.dropGrass,e.components.health:GetPercent()>=.999)
    end)
  `)
  await wait(/CF_TEST_GECKO_OK\s+true\s+true\s+true\s+1\s+true/)
  assert(!lines.some(l=>l.includes('] BOSS_KILL')))
  record('tail',await check('草蜥蜴自行甩下草尾，林野捡到并交给玩家，动物没有受伤',s=>!s.lin.down&&s.lin.job!=='grass',9))
}
