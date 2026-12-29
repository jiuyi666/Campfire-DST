// Preselect a usable beach. For seabird also place a combat kit and a live
// opponent in the ocean. The actor makes the raft and oar, chooses a berth,
// boards, steers, fights and returns without any scripted movement.
import assert from 'node:assert/strict'
export const seaSuites=['seabird','seacrab','seasupply','raft','raftlong','raftload','raftturn','raftsink']
export async function seaCheck(suite,{send,wait,check,record,inspect,lines}){
  const crab=suite==='seacrab'
  const raid=crab||suite==='seabird'
  const deep=crab&&process.env.CF_CLOSE!=='1'
  const boss=crab?'crabking':'malbatross'
  const jewel=process.env.CF_GEM||'redgem'
  const throwing=crab&&(!process.env.CF_SEA_KIT||process.env.CF_SEA_KIT==='throw')
  const frozen=crab&&process.env.CF_SEA_KIT==='reach'
  const reach=process.env.CF_SEA_KIT==='reach'
  const backup=reach||process.env.CF_SEA_KIT==='ancient'||crab
  assert(['bluegem','redgem','greengem','purplegem','orangegem','yellowgem'].includes(jewel))
  const run=s=>send(s.trim().replace(/\s*\n\s*/g,' '))
  if(suite==='seasupply'){
    run(`
      Q:order("lin");Q:order("stop");local a=Q.g.lin;local i=a.inst;local inv=i.components.inventory
      i.Transform:SetPosition(Q.pos:Get())
      inv:Equip(Q:give(a,"armorwood"));Q:give(a,"spear");Q:give(a,"torch")
      Q:give(a,"redgem",9);Q:give(a,"carrot",4);Q:give(a,"boards",8)
      Q:give(a,"voidcloth_boomerang").components.finiteuses:SetUses(2)
      a.retryModel=math.huge;a.paused=false
      require("campfire_missions").start(a,{goal="raid",boss="crabking",directed=true,method="prepare"})
      a.reviewAt=math.huge
    `)
    await wait(/CRAB_SHORT\s+lin\s+2\s+9/,17000)
    run(`
      local a=Q.g.lin;local v=Q.vitals;local i=a.inst
      print("CF_TEST_NO_WASTE",a.job.boss,v.count(i,"redgem"),v.count(i,"boards"),i:GetCurrentPlatform()==nil)
      Q:drop("shadow_forge",2,0);a.knownAfter=0
      Q:give(a,"horrorfuel",12);Q:give(a,"voidcloth",6)
    `)
    await wait(/CF_TEST_NO_WASTE\s+crabking\s+9\s+8\s+true/)
    await wait(/CRAB_READY\s+lin\s+9/,22000)
    run(`
      local a=Q.g.lin;local v=Q.vitals;local i=a.inst;Q:order("stop")
      print("CF_TEST_VOLLEY",require("campfire_crab").budget(i),v.count(i,"horrorfuel"),v.count(i,"voidcloth"),
        v.count(i,"redgem"),not i.cf.learned.voidcloth_boomerang)
    `)
    await wait(/CF_TEST_VOLLEY\s+257\s+0\s+0\s+9\s+true/)
    assert.equal(lines.filter(l=>/\] TECH_COST\s+lin\s+voidcloth_boomerang\s+horrorfuel=4,voidcloth=2/.test(l)).length,3)
    assert(!lines.some(l=>l.includes('] CRAB_GEM')))
    record('stock',await inspect())
    console.log('PASS 帝王蟹战备不足时没有开船、花宝石，补齐基座和材料后实际制造三把，原来的两次耐久还在')
    return
  }
  run(`
    Q:order("lin");Q:order("stop");local map=TheWorld.Map;local land=nil
    for _,o in pairs(Ents) do
      if not land and o.prefab=="grass" and o:IsOnValidGround() and not o:IsInLimbo() then
        local p=o:GetPosition()
        for k=0,7 do
          local x=math.cos(k*PI/4);local z=math.sin(k*PI/4)
          if map:IsOceanAtPoint(p.x+x*8,0,p.z+z*8) and map:IsOceanAtPoint(p.x+x*21,0,p.z+z*21)
            and not map:IsOceanAtPoint(p.x,0,p.z) then land=p;break end
        end
      end
    end
    assert(land,"CF_TEST_FAIL no shoreline")
    local a=Q.g.lin;local i=a.inst;Q.pos=land;i.Transform:SetPosition(land:Get())
    Q.owner.Transform:SetPosition(land:Get());Q:order("here")
    Q:give(a,"cutgrass",12);Q:give(a,"twigs",6);Q:give(a,"log",${crab?20:3});${throwing?'':'Q:give(a,"flint",4);'}Q:give(a,"torch");Q:give(a,"carrot",5)
    a.retryModel=math.huge;a.paused=false
    ${raid?`
      require("campfire_survival").built(a,"science",Q:drop("researchlab",-2,1))
      Q:give(a,"boards",8)
      i.components.inventory:Equip(Q:give(a,"${throwing?'armor_voidcloth':'armorruins'}"));i.components.inventory:Equip(Q:give(a,"${throwing?'voidclothhat':'ruinshat'}"))
      Q:give(a,"hambat")
      ${throwing?'for n=1,4 do Q:give(a,"voidcloth_boomerang") end':`Q:give(a,"${frozen?'icestaff':backup?'armorruins':'armorwood'}");Q:give(a,"${frozen?'icestaff':backup?'ruinshat':'footballhat'}")`}
      Q:give(a,"perogies",${backup?18:9})
      ${reach?'Q:give(a,"whip")':''}
      ${crab?`Q:give(a,"${jewel}",9);Q.gem="${jewel}";Q:give(a,"boatpatch",18)`:''}
      a.inspectDuel=true
      require("campfire_missions").start(a,{goal="raid",boss="${boss}",directed=true,method="kite"})
      a.job.seaRange=65
    `:`require("campfire_missions").start(a,{goal="sail",directed=true})
    a.job.seaRange=${['raftlong','raftturn','raftsink'].includes(suite)?45:10}`}
    i:DoPeriodicTask(2,function(me)
      local boat=me:GetCurrentPlatform();local b=a.seaBoat;local p=me:GetPosition();local h=me.components.inventory:GetEquippedItem(EQUIPSLOTS.HANDS)
      if ${deep?'true':'false'} and not Q.found and b and b:IsValid() and boat==b and a.job and a.job.voyage and (a.job.voyage.farthest or 0)>=18 then
        Q.found=true
        print("CF_TEST_OPEN_WATER",b.GUID,math.floor(a.job.voyage.farthest))
      end
      print("CF_TEST_SEA",me.sg.currentstate.name,boat and boat.prefab or "-",math.floor(Q.pos:DistSq(p)^.5*10),
          b and b:IsValid() and math.floor(Q.pos:DistSq(b:GetPosition())^.5*10) or -1,h and h.prefab or "-",a.stage or "-",b and b:IsValid() and b.entity:IsAwake(),b and b:IsValid() and b.components.walkableplatform.platform_radius,me:HasTag("ignorewalkableplatforms"))
    end)
    TheSim:SetTimeScale(3)
  `)
  await wait(/SEA_MADE\s+lin\s+oar/,15000)
  if(raid){
    await wait(/BUILT\s+lin\s+charts/,40000)
    await wait(/SEA_MADE\s+lin\s+boat_item/,40000)
  }else await wait(/SEA_MADE\s+lin\s+boat_grass_item/,15000)
  await wait(/SEA_LAUNCH\s+lin/,95000)
  await wait(raid?/SEA_ON\s+lin\s+boat\s*$/:/SEA_ON\s+lin\s+boat_grass/,18000)
  await wait(/SEA_ROW\s+lin/,15000)
  if(deep)await wait(/CF_TEST_OPEN_WATER\s+\d+\s+\d+/,45000)
  if(raid){
    run(`
      local a=Q.g.lin;local i=a.inst;local b=i:GetCurrentPlatform()
      assert(b and b==a.seaBoat and b.cf_sailing==a.group.session and b.prefab=="boat","CF_TEST_FAIL unowned boat")
      assert(Q.vitals.count(i,"boards")==0 and not Q.vitals.find(i,"boat_item"),"CF_TEST_FAIL unspent boards or hull")
      local x=b:GetPosition();local q=Vector3(a.job.voyage.goal.x,0,a.job.voyage.goal.z)
      local diff=q-x;local d=diff:Length()
      if d<.5 then diff=x-Vector3(a.job.voyage.launch.x,0,a.job.voyage.launch.z);d=diff:Length() end
      local pt
      for _,range in ipairs(${crab?'{11,12,13,14,15,9,8}':'{7,6,5,8.5,10}'}) do
        local p=x+diff*(range/d)
        if TheWorld.Map:IsOceanAtPoint(p:Get()) and not TheWorld.Map:IsVisualGroundAtPoint(p:Get()) and
            not TheWorld.Map:GetPlatformAtPoint(p.x,p.z) then pt=p break end
      end
      assert(pt,"CF_TEST_FAIL no open water for bird")
      local bird=SpawnPrefab("${boss}");bird.Transform:SetPosition(pt:Get());Q.bird=bird
      ${crab?`
        i:ListenForEvent("onmissother",function(me,d)
          if d and d.weapon and d.weapon.prefab=="icestaff" then print("CF_TEST_ICE_MISS",d.target and d.target.prefab,me.sg.currentstate.name) end
        end)
        for _,staff in pairs(i.components.inventory.itemslots) do
          if staff.prefab=="icestaff" then
            staff:ListenForEvent("weapononattack",function(w,d) print("CF_TEST_ICE_HIT",w.GUID,w.components.finiteuses:GetUses(),d.target and d.target.prefab) end)
            staff:ListenForEvent("weapononprojectilelaunched",function(w,d)
              local shot=d.projectile
              local at=GetTime()
              print("CF_TEST_ICE_LAUNCH",w.GUID,shot and shot.prefab,shot and shot:IsAsleep(),d.attacker==i,d.target==bird)
              if shot and shot:IsValid() then
                shot:ListenForEvent("onremove",function(o)
                  print("CF_TEST_ICE_END",math.floor((GetTime()-at)*30),o:IsAsleep(),bird:IsValid() and math.floor(math.sqrt(o:GetDistanceSqToInst(bird))*10),
                    bird:IsValid() and bird.components.freezable and bird.components.freezable.coldness)
                end)
              end
            end)
          end
        end
        assert(not bird:HasTag("epic") and (not bird.socketed or #bird.socketed==0),"CF_TEST_FAIL must start inert")
        bird:ListenForEvent("activate",function(o)
          print("CF_TEST_CRAB_WOKE",o.GUID,o:HasTag("epic"),#o.socketed,Q.vitals.count(i,Q.gem))
        end)
      `:''}
      Q.seaHits=0;Q.bare=0;Q.deck=b;Q.checkMiss=0
      bird:ListenForEvent("onremove",function(o)
        print("CF_TEST_SEA_LOST",o.prefab,o.GUID,o.sg and o.sg.currentstate.name,o.components.health and math.floor(o.components.health.currenthealth))
      end)
      bird:ListenForEvent("freeze",function(o) print("CF_TEST_FROZEN_AT_SEA",o.GUID,o.sg.currentstate.name,Q.vitals.bag(i).icestaff_uses) end)
      b:ListenForEvent("healthdelta",function(o,d)
        if d and d.amount and math.abs(d.amount)>=6 then print("CF_TEST_HULL",math.floor(d.amount),math.floor(o.components.health.currenthealth),tostring(d.cause or "-")) end
      end)
      print("CF_TEST_BIRD_LIVE",bird.GUID,bird.components.health.currenthealth,b.GUID)
      bird:ListenForEvent("attacked",function(o,d)
        if d and d.attacker==i and (d.damage or 0)>0 then
          if i:GetCurrentPlatform()==b then Q.seaHits=Q.seaHits+1 else Q.bare=Q.bare+1 end
        end
      end)
      bird:ListenForEvent("death",function(o,d)
        print("CF_TEST_BIRD_DOWN",o.GUID,d and d.afflicter and d.afflicter.prefab,Q.seaHits,Q.bare)
      end)
      i:DoPeriodicTask(4,function()
        if not bird:IsValid() then return end
        print("CF_TEST_BIRD_SEA",bird.sg.currentstate.name,math.floor(bird.components.health.currenthealth),Q.seaHits,
          math.floor(math.sqrt(i:GetDistanceSqToInst(bird))*10),i:GetCurrentPlatform()==b,
          a.duel and a.duel.deck or false,b:IsValid() and math.floor(b.components.health.currenthealth),
          b:IsValid() and math.floor(math.sqrt(i:GetDistanceSqToInst(b))*10),
          b:IsValid() and math.floor(math.sqrt(bird:GetDistanceSqToInst(b))*10),i.components.inventory:NumItems(),
          bird.socketed and #bird.socketed or 0,bird:HasTag("notarget"),bird.components.combat.target==i)
      end)
      TheSim:SetTimeScale(4)
    `)
    const live=await wait(/CF_TEST_BIRD_LIVE\s+\d+\s+[1-9]\d+\s+\d+/)
    const [id,,boat]=live.trim().split(/\s+/).slice(-3)
    if(crab){
      await wait(new RegExp('CF_TEST_CRAB_WOKE\\s+'+id+'\\s+true\\s+9\\s+0'),65000)
      await wait(new RegExp('CRAB_GEM\\s+lin\\s+'+id+'\\s+'+jewel+'\\s+9\\s+0'),11000)
      assert.equal(lines.filter(l=>l.includes('] CRAB_GEM\tlin\t'+id+'\t')).length,9)
      assert(!lines.slice(0,lines.findIndex(l=>l.includes('CF_TEST_CRAB_WOKE'))).some(l=>l.includes('] BOSS_HIT\tlin\tcrabking')))
    }
    await wait(new RegExp('DECK_DUEL\\s+lin\\s+'+boss+'\\s+'+id+'\\s+'+boat),21000)
    const kill=await wait(new RegExp('CF_TEST_BIRD_DOWN\\s+'+id+'\\s+campfire_lin\\s+[1-9]\\d*\\s+0|\\] SEA_(?:HOME|SINK)\\s+lin'),110000)
    assert(kill.includes('CF_TEST_BIRD_DOWN'),'海上没有确认到原目标死亡 '+kill.slice(0,155))
    await wait(new RegExp('BOSS_KILL\\s+lin\\s+'+boss+'\\s+'+id))
    const landed=await wait(/SEA_LAND\s+lin/,97000)
    const spent=Number(landed.trim().split(/\s+/).at(-2))
    run('local a=Q.g.lin;local i=a.inst;print("CF_TEST_BIRD_SAFE",i:GetCurrentPlatform()==nil,TheWorld.Map:IsVisualGroundAtPoint(i.Transform:GetWorldPosition()),a.group.journey.counters.'+boss+',Q.deck:IsValid())')
    await wait(/CF_TEST_BIRD_SAFE\s+true\s+true\s+1\s+true/)
    const done=await inspect()
    assert(!done.lin.down&&done.lin.bag.oar_uses===500-spent&&spent>=1)
    assert(!lines.some(l=>l.includes('] SEA_SINK')||l.includes('] SEA_ASHORE')))
    record('landed',done)
    console.log('PASS 预置岸边装备、一本、八块木板和海中目标，自造船桨、智囊团、木船，海战全程在船上，确认击杀后划回岸边',boss,throwing?'throw':frozen?'ice':reach?'reach':backup?'ancient':'field',crab?jewel:'-',spent)
    return
  }
  if(suite==='raftsink'){
    await wait(/SEA_ROW\s+lin\s+11\s/,38000)
    run(`
      local a=Q.g.lin;local i=a.inst;local b=i:GetCurrentPlatform()
      assert(b and b==a.seaBoat and b.cf_sailing==a.group.session and b.components.health,"CF_TEST_FAIL missing test raft")
      Q.lostBoat=b;Q.wetBefore=i.cf.wet;Q.hullhp=i.components.health.currenthealth
      print("CF_TEST_WRECK",b.prefab,b.components.health.currenthealth,math.floor(i.cf.wet))
      b.components.health:DoDelta(-b.components.health.maxhealth*2,false,"reef_test")
    `)
    await wait(/SEA_SINK\s+campfire_lin/,35000)
    await wait(/SEA_ASHORE\s+lin/,23000)
    run(`
      local a=Q.g.lin;local i=a.inst;local p=i:GetPosition()
      print("CF_TEST_WASHED",TheWorld.Map:IsVisualGroundAtPoint(p:Get()),not i:GetCurrentPlatform(),not a.returnBoat,
        not a.seaBoat,i.components.health.currenthealth<Q.hullhp,i.cf.wet>Q.wetBefore,not i.components.health:IsInvincible())
    `)
    await wait(/CF_TEST_WASHED\s+true\s+true\s+true\s+true\s+true\s+true\s+true/)
    record('stranded',await check('沉筏后由游戏选择岸边，承受落水代价，取消已损失的船',s=>!s.lin.down&&s.lin.job!=='sail'&&!s.lin.bag.boat_grass_item,15))
    assert(!lines.some(l=>l.includes('] SEA_LAND')||l.includes('DONE\\tlin\\tsail')))
    return
  }
  if(suite==='raftload'){
    run('Q:load();local a=Q.g.lin;a.retryModel=math.huge;local j=a.job;print("CF_TEST_BOAT_LOAD",j and j.goal,j and j.voyage and j.voyage.strokes or -1)')
    await wait(/CF_TEST_BOAT_LOAD\s+sail\s+[1-9]/)
  }
  if(suite==='raftturn'){
    await wait(/SEA_ROW\s+lin\s+21/,30000)
    run('Q:order("stop");print("CF_TEST_TURN",Q.g.lin.paused,Q.g.lin.returnBoat~=nil);Q:order("resume");Q.g.lin.retryModel=math.huge')
    await wait(/CF_TEST_TURN\s+true\s+true/)
  }
  const complete=await wait(/SEA_LAND\s+lin/,suite==='raftlong'?118000:62000)
  const [strokes,dist]=complete.trim().split(/\s+/).slice(-2).map(Number)
  assert(dist>=(suite==='raftlong'?40:10)&&strokes>=3,'实际离开筏子下水点的距离不足 '+dist)
  const done=await inspect()
  assert(!done.lin.down&&done.lin.bag.oar_uses===500-strokes&&!done.lin.bag.boat_grass_item,'未匹配真实船桨耐久')
  record('landed',done)
  console.log('PASS 自制草筏、船桨、离岸、划船往返、跳回陆地，距离',dist,'划桨',strokes)
}
