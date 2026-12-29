// Deliberately staged encounters. Only the first guardian is spawned here:
// every subsequent form must be spawned by the actual game.
import assert from 'node:assert/strict'
export const lateSuites=['lunarcage','tripmeal','cooltrail','summerkit','trailmeal','helmetduty','shareharvest','fieldtrap','warmrescue','saferation','watchnight','duolamp','icehole','lifelight','newstock','lunar','oldcall','newlamp','amulettable']
export async function checkLate(suite,{send,wait,check,record,lines,inspect}){
  const run=s=>send(s.trim().replace(/\s*\n\s*/g,' '))
  if(suite==='cooltrail'){
    run(`
      Q:order("lin");Q:order("stop");local a=Q.g.lin;local p=Q.pos
      a.inst.Transform:SetPosition(p:Get());Q.g.home={x=p.x,z=p.z}
      local S=require("campfire_survival");S.built(a,"science",Q:drop("researchlab",-3,0))
      Q.rocks={}
      for n=1,6 do Q.rocks[n]=Q:drop("rock1",12+math.floor(n/3)*4,n%3*5-5) end
      Q:give(a,"twigs",4);Q:give(a,"flint",4);Q:give(a,"cutgrass",6)
      Q:give(a,"torch");Q:give(a,"carrot",5)
      a.paused=false;a.retryModel=math.huge
      require("campfire_missions").start(a,{goal="coolpack",directed=true})
      TheSim:SetTimeScale(4)
    `)
    await wait(/MADE\s+lin\s+pickaxe/,13000)
    await wait(/COOL_PACKED\s+lin\s+cutgrass=3,nitre=2/,48000)
    run(`
      local a=Q.g.lin;local broken=0
      for _,r in ipairs(Q.rocks) do if not r:IsValid() then broken=broken+1 end end
      print("CF_TEST_MINED",broken,a.inst.cf.learned.coldfire,a.inst.cf.coolKit)
    `)
    await wait(/CF_TEST_MINED\s+[1-6]\s+true\s+true/)
    record('kit',await check('没有硝石和镐，先制镐开采矿石、回一本实扣材料并带走预制冷火',s=>s.lin.bag.coldfire_kit===1&&s.lin.bag.pickaxe_uses<33&&s.lin.job!=='coolpack',9))
    assert(!lines.some(l=>l.includes('] COOL_FIRE')))
    return
  }
  if(suite==='summerkit'){
    run('Q:order("lin");Q:order("stop");TheWorld:PushEvent("ms_setseason","summer")')
    await check('切换至夏季物资准备',s=>s.season==='summer',10)
    run(`
      local a=Q.g.lin;local i=a.inst;local S=require("campfire_survival")
      local p=Q.pos;i.Transform:SetPosition(p:Get());Q.g.home={x=p.x,z=p.z}
      S.built(a,"lab",Q:drop("researchlab2",-4,-1))
      local fire=Q:drop("coldfirepit",4,1);S.built(a,"coolpit",fire);fire.components.fueled:DoDelta(-10000)
      local box=Q:drop("treasurechest",1,-1);S.built(a,"chest",box)
      for k,n in pairs({cutgrass=26,nitre=2,log=8}) do
        local item=SpawnPrefab(k);item.components.stackable:SetStackSize(n);assert(box.components.container:GiveItem(item))
      end
      local worn=Q:give(a,"strawhat");worn.components.fueled:SetPercent(.17);i.components.inventory:Equip(worn)
      Q:give(a,"twigs",6);Q:give(a,"torch");Q:give(a,"berries",4)
      i.cf.temperature=45;a.retryModel=math.huge;a.paused=false
      require("campfire_missions").start(a,{goal="mine",qty=5});a.retry=GetTime()+190
      TheSim:SetTimeScale(3);Q.cap=worn;Q.box=box;Q.fire=fire
    `)
    await wait(/HAT_RESERVE\s+lin/,14000)
    await wait(/COOL_PACKED\s+lin\s+cutgrass=3,nitre=2/,18000)
    await wait(/STOKE\s+lin\s+log/,14000)
    record('prepared',await check('旧草帽戴在头上，另有备用草帽、木柴和预制冷火',s=>s.lin.bag.strawhat===2&&s.lin.bag.coldfire_kit===1&&s.lin.bag.log>=2&&!s.lin.bag.nitre,10))
    run(`
      local a=Q.g.lin;local i=a.inst;local d=FindWalkableOffset(Q.pos,0,165,60,true,true);assert(d)
      local S=require("campfire_survival");local V=Q.vitals
      print("CF_TEST_PACKCOST",S.available(Q.box,"cutgrass")+V.count(i,"cutgrass"),S.available(Q.box,"nitre")+V.count(i,"nitre"),Q.cap==i.components.inventory:GetEquippedItem(EQUIPSLOTS.HEAD))
      i.Transform:SetPosition((Q.pos+d):Get());local w=TheWorld.components.worldtemperature or TheWorld.net.components.worldtemperature
      w:SetTemperatureMod(0,84);i.cf.temperature=62;Q.cap.components.fueled:DoDelta(-99999)
    `)
    await wait(/CF_TEST_PACKCOST\s+11\s+0\s+true/)
    await wait(/COOL_FIRE\s+lin/,15000)
    record('cooled',await check('165 距离外用掉预制冷火，换上新草帽，降温后仍记得原来的活',s=>!s.lin.bag.coldfire_kit&&s.lin.bag.strawhat===1&&s.lin.bag.strawhat_pct>80&&s.lin.job==='mine'&&s.lin.temp<43&&s.lin.hp===175,35))
    assert.equal(lines.filter(l=>l.includes('] COOL_PACKED')).length,1)
    assert.equal(lines.filter(l=>l.includes('] COOL_FIRE')).length,1)
    return
  }
  if(suite==='trailmeal'){
    run(`
      Q:order("stop");local l,m=Q.g.lin,Q.g.man;local S=require("campfire_survival")
      local p=Q.pos;Q.g.home={x=p.x,z=p.z};l.inst.Transform:SetPosition(p:Get())
      Q.box=Q:drop("treasurechest",1,-1);S.built(l,"chest",Q.box)
      local item=SpawnPrefab("carrot");item.components.stackable:SetStackSize(6)
      assert(Q.box.components.container:GiveItem(item));Q.box.cf_reserved={carrot=true}
      Q:give(l,"berries",22);l.retryModel=math.huge;l.paused=false
      require("campfire_missions").start(l,{goal="mine",qty=5});l.retry=GetTime()+150
      TheSim:SetTimeScale(2)
    `)
    await wait(/FOOD_CACHE\s+lin\s+berries\s+13\s+9/,12000)
    run(`
      local l,m=Q.g.lin,Q.g.man;l.paused=true
      m.inst.Transform:SetPosition(Q.pos:Get());m.inst.components.hunger:SetCurrent(82);m.retryModel=math.huge;m.paused=false
      require("campfire_missions").start(m,{goal="wood",qty=5});m.retry=GetTime()+150
    `)
    await wait(/ROAD_FOOD\s+man\s+berries\s+5/,9500)
    run(`
      local c=Q.box.components.container;local _,v=c:Has("carrot",1);local _,n=c:Has("berries",1)
      print("CF_TEST_PANTRY",v,n,require("campfire_survival").available(Q.box,"carrot"))
    `)
    await wait(/CF_TEST_PANTRY\s+6\s+8\s+0/)
    record('exchange',await check('分批路粮合计仍为22颗，保留箱里6根委托胡萝卜',s=>s.man.bag.berries===5&&s.lin.bag.berries===9&&!s.man.bag.carrot,6))
    return
  }
  if(suite==='helmetduty'){
    run(`
      Q:order("lin");Q:order("stop");TheWorld:PushEvent("ms_setseason","summer")
      local a=Q.g.lin;local i=a.inst;local inv=i.components.inventory
      inv:Equip(Q:give(a,"armorwood"));inv:Equip(Q:give(a,"footballhat"));Q:give(a,"strawhat")
      Q:give(a,"spear");Q:give(a,"berries",8);Q:give(a,"torch");Q:give(a,"torch")
      a.retryModel=math.huge
    `)
    await check('准备夏季远行',s=>s.season==='summer',9)
    run(`
      local a=Q.g.lin;a.inst.cf.temperature=54;a.paused=false
      require("campfire_missions").start(a,{goal="raid",boss="leif",directed=true,method="kite"})
      TheSim:SetTimeScale(2)
      a.inst:DoTaskInTime(5,function(i)
        local head=i.components.inventory:GetEquippedItem(EQUIPSLOTS.HEAD)
        print("CF_TEST_HEAT_CAP",head and head.prefab)
        local p=i:GetPosition();local d=FindWalkableOffset(p,0,5,16,true,true)
        assert(d,"CF_TEST_FAIL no space next to actor")
        local e=SpawnPrefab("leif");e.Transform:SetPosition((p+d):Get());e.entity:SetCanSleep(false)
      end)
    `)
    await wait(/CF_TEST_HEAT_CAP\s+strawhat/,11000)
    await wait(/BOSS_BEGIN\s+lin\s+leif/,15000)
    await wait(/REARM\s+lin\s+footballhat/,7500)
    assert.equal(lines.filter(l=>l.includes('] SUN_HAT')).length,1)
    record('armor',await inspect())
    console.log('PASS 夏季搜寻时戴一次草帽，到达目标再换头盔')
    return
  }
  if(suite==='shareharvest'){
    run(`
      Q:order("stop");local l,m=Q.g.lin,Q.g.man
      Q:give(l,"berries",33);m.inst.Transform:SetPosition(Q.pos.x+1,0,Q.pos.z)
      for _,a in ipairs({l,m}) do a.paused=false;a.action="wait";a.retryModel=math.huge;a.next=math.huge end
      m.inst.components.hunger:SetCurrent(78)
      require("campfire_missions").start(l,{goal="boards",directed=true,qty=20})
      l.retry=GetTime()+30
      l.inst:DoTaskInTime(3,function()
        print("CF_TEST_PROMISE",Q.vitals.count(l.inst,"berries"),Q.vitals.count(m.inst,"berries"))
        l.finish(l,"fixture complete");l.retryModel=math.huge
      end)
    `)
    await wait(/CF_TEST_PROMISE\s+33\s+0/,8000)
    await wait(/PACK_LUNCH\s+lin\s+man\s+berries\s+6\s+27/,8000)
    record('lunch',await check('近身分出6颗浆果，搭档不用等到挨饿，委托执行期间没有动用库存',s=>s.lin.bag.berries===27&&s.man.bag.berries===6,5))
    return
  }
  if(suite==='fieldtrap'){
    run('Q:order("lin");Q:order("stop");TheWorld:PushEvent("ms_setseason","spring")')
    await check('兔洞关闭的春季',s=>s.season==='spring',8)
    run(`
      local a=Q.g.lin;local i=a.inst
      i.Transform:SetPosition(Q.pos:Get());Q:give(a,"trap");Q:give(a,"carrot",4);Q:give(a,"torch")
      i.components.inventory:Equip(Q:give(a,"armorwood"));a.paused=false;a.next=math.huge;a.action="wait";a.retryModel=math.huge
      Q.frog=Q:animal("frog",1.8,.1);Q.frog.components.combat:SetTarget(i)
      TheSim:SetTimeScale(3)
    `)
    await wait(/FIELD_TRAP\s+lin\s+frog/,12000)
    run(`
      local a=Q.g.lin;local h=require("campfire_hunt")
      local task;task=TheWorld:DoPeriodicTask(.5,function()
        local t=h.ready(a)
        if Q.frog and Q.frog:IsValid() then
          local trap=FindEntity(Q.frog,18,function(o)return o.prefab=="trap" end,nil,{"INLIMBO"})
          if trap then print("CF_TEST_LOOPS",math.floor(math.sqrt(Q.frog:GetDistanceSqToInst(trap))*10),trap.components.trap.isset,trap.components.trap:IsSprung()) end
        end
        if t then
          print("CF_TEST_FROG",t.cf_trap==a.group.session,t.components.trap:IsSprung())
          require("campfire_missions").start(a,{goal="hunt",directed=true})
          task:Cancel()
        end
      end)
    `)
    await wait(/CF_TEST_FROG\s+true\s+true/,13000)
    await wait(/CHECKTRAP\s+lin/,15000)
    record('springfood',await check('青蛙追来时放自己的陷阱，原生触发后收出蛙腿',s=>(s.lin.bag.froglegs||s.lin.bag.froglegs_cooked||0)>=1,10))
    return
  }
  if(suite==='warmrescue'){
    run(`
      Q:order("stop");local a,b=Q.g.lin,Q.g.man;local S=require("campfire_survival")
      Q.pit=Q:drop("firepit",1,1);S.built(a,"camp",Q.pit);Q.pit.components.fueled:DoDelta(-10000)
      Q:give(a,"log",4);Q:give(a,"torch");Q:give(a,"torch");Q:give(a,"spidergland");Q:give(a,"cutgrass",3);Q:give(a,"carrot",5)
      b.inst.components.health:DoDelta(-500,false,"test_bite");b.inst.cf.temperature=-10
      a.retryModel=math.huge;b.retryModel=math.huge;a.paused=false;b.paused=false
      require("campfire_missions").start(a,{goal="rescuecrew",directed=true})
      TheSim:SetTimeScale(3)
    `)
    await wait(/RESCUE_OK\s+lin\s+man/,22000)
    const fuel=lines.findIndex(l=>/STOKE\s+lin\s+log/.test(l))
    const cost=lines.findIndex(l=>/HEART_COST\s+lin\s+40/.test(l))
    assert(fuel>=0&&cost>fuel,'先用真柴生火再用心')
    assert(lines.some(l=>/RESCUE_TORCH\s+lin\s+man/.test(l)))
    record('warm',await check('救援前添柴、造心、分一根火把，醒来后回温且两人都有光源',s=>!s.man.down&&s.man.temp>=6&&s.man.hp>35&&
      (s.man.bag.torch||s.man.torch>0)&&(s.lin.bag.torch||s.lin.torch>0)&&!s.lin.bag.spidergland,18))
    return
  }
  if(suite==='saferation'){
    run(`
      Q:order("lin");Q:order("stop");local a=Q.g.lin;local i=a.inst
      local f=Q:drop("firepit",2,-1);require("campfire_survival").built(a,"camp",f);f.components.fueled:DoDelta(500)
      Q:give(a,"monstermeat",1);i.components.hunger:SetCurrent(15)
      a.paused=false;a.action="wait";a.next=math.huge;a.retryModel=math.huge;TheSim:SetTimeScale(2)
    `)
    await wait(/ROAST\s+lin\s+cookedmonstermeat/,12000)
    await wait(/RATION\s+campfire_lin\s+cookedmonstermeat/,13000)
    record('food',await check('没有其他食物时在真火边把怪物肉烤熟，扣实际代价后止饥',s=>s.lin.hp>160&&s.lin.hp<175&&s.lin.hunger>=28&&!s.lin.bag.monstermeat&&!s.lin.bag.cookedmonstermeat,8))
    return
  }
  if(suite==='watchnight'){
    run(`
      Q:order("lin");Q:order("stop")
      local a=Q.g.lin;local i=a.inst;local J=require("campfire_journey");local M=require("campfire_missions")
      local S=require("campfire_survival")
      Q:give(a,"spear");Q:give(a,"carrot",5);Q:give(a,"torch")
      i.components.inventory:Equip(Q:give(a,"armorwood"))
      Q.orb=Q:drop("terrarium",2,0);Q.orb.cf_terrarium=Q.g.session
      S.built(a,"camp",Q:drop("firepit",-2,1));J.begin(Q.g)
      TheWorld:PushEvent("ms_setclocksegs",{day=11,dusk=2,night=3});TheWorld:PushEvent("ms_setphase","day")
      a.paused=false;a.retryModel=math.huge;a.automatic=true
      M.start(a,{goal="raid",boss="eyeofterror",project=true})
      TheSim:SetTimeScale(3)
    `)
    await wait(/NIGHT_DATE\s+lin\s+eyeofterror/,13000)
    await wait(/DONE\s+lin\s+raid/,8000)
    run(`
      local a=Q.g.lin;local raid=require("campfire_raid");local plan=raid.appointment(Q.g)
      print("CF_TEST_WAIT_DAY",Q.orb.is_on,plan and plan.who,a.job==nil,a.combatInvite==nil)
      require("campfire_missions").start(a,{goal="boards",qty=20,directed=true})
      a.retry=GetTime()+110;TheWorld:PushEvent("ms_setphase","dusk")
    `)
    await wait(/CF_TEST_WAIT_DAY\s+true\s+lin\s+true\s+true/)
    await check('傍晚先做玩家指派的二十块木板，不用夜战取消订单',s=>s.phase==='dusk'&&s.lin.job==='boards'&&s.lin.target===20,8)
    run(`
      local a=Q.g.lin;local raid=require("campfire_raid")
      print("CF_TEST_WATCH_LOCKED",a.combatInvite==nil,a.job.directed)
      a.finish(a,"test finished");a.retryModel=math.huge
    `)
    await wait(/CF_TEST_WATCH_LOCKED\s+true\s+true/)
    await wait(/TEAM_INVITE\s+lin\s+eyeofterror/,13000)
    run('local a=Q.g.lin;print("CF_TEST_DUSK_DECISION",a.combatInvite and a.combatInvite.phase,Q.g.journey.counters.eyeofterror or 0,a.job==nil)')
    await wait(/CF_TEST_DUSK_DECISION\s+watch\s+0\s+true/)
    assert.equal(lines.filter(l=>l.includes('] TERRARIUM_ON')).length,1)
    record('offer',await inspect())
    console.log('PASS 白天打开盒子后先腾出时间，临近夜晚把是否回去接战交给模型')
    return
  }
  if(suite==='tripmeal'){
    run(`
      Q:order("stop");local g=Q.g;local a,b=g.lin,g.man;local S=require("campfire_survival")
      local R=require("campfire_research");local J=require("campfire_journey");local M=require("campfire_missions")
      local tower=Q:drop("researchlab3",3,-3);S.built(a,"shadow",tower);J.begin(g);J.mark(a,"researchlab3","build",tower)
      for _,c in ipairs({a,b}) do
        local i=c.inst;i.Transform:SetPosition(Q.pos.x+(c==a and 0 or 1),0,Q.pos.z)
        local inv=i.components.inventory;inv:Equip(Q:give(c,"armorwood"));inv:Equip(Q:give(c,"footballhat"))
        Q:give(c,"lantern");Q:give(c,"pickaxe");Q:give(c,"spear");Q:give(c,"cutgrass",6);Q:give(c,"twigs",6)
        c.paused=false;c.retryModel=math.huge
      end
      Q:give(a,"meatballs",2);a.inst.components.hunger:SetCurrent(125);b.inst.components.hunger:SetCurrent(83)
      M.start(a,{goal="descend",project=true});a.retry=GetTime()+160
      M.start(b,{goal="boards",directed=true,qty=20});b.retry=GetTime()+160
      print("CF_TEST_TRIP_LOCK",R.invitation(b)==nil,b.job.goal,b.job.directed)
      b.inst:DoTaskInTime(3,function()
        print("CF_TEST_BEFORE_FOOD",Q.vitals.count(a.inst,"meatballs"),Q.vitals.count(b.inst,"meatballs"))
        b.finish(b,"fixture done");b.retryModel=math.huge
        M.start(b,{goal="wood",qty=2});b.retry=GetTime()+160
      end)
    `)
    await wait(/CF_TEST_TRIP_LOCK\s+true\s+boards\s+true/)
    await wait(/CF_TEST_BEFORE_FOOD\s+2\s+0/)
    await wait(/TRIP_INVITE\s+lin\s+man\s+descend/,9000)
    run(`
      local a,b=Q.g.lin,Q.g.man;local R=require("campfire_research");local M=require("campfire_missions")
      local status={};R.describe(b,status)
      print("CF_TEST_VISIBLE_TRIP",status.journey.travel.invited,R.packed(a)==true,R.packed(b)==true)
      M.start(b,{goal="descend",project=true});b.retry=GetTime()+160
      M.packTravel(b)
      print("CF_TEST_AFTER_FOOD",R.packed(a)==true,R.packed(b)==true)
    `)
    await wait(/CF_TEST_VISIBLE_TRIP\s+true\s+true\s+false/)
    await wait(/TRIP_MEAL\s+lin\s+man\s+meatballs\s+1/)
    await wait(/CF_TEST_AFTER_FOOD\s+true\s+true/)
    record('bothready',await check('邀约避开玩家委托，真实路粮两份拆开后两人均够出发',s=>s.lin.bag.meatballs===1&&s.man.bag.meatballs===1,6))
    return
  }
  if(suite==='duolamp'){
    run(`
      Q:order("stop");local g=Q.g;local a,b=g.lin,g.man;local S=require("campfire_survival")
      local R=require("campfire_research");local J=require("campfire_journey");local M=require("campfire_missions")
      S.built(a,"lab",Q:drop("researchlab2",-2,0));local tower=Q:drop("researchlab3",2,-2)
      S.built(a,"shadow",tower);J.begin(g);J.mark(a,"researchlab3","build",tower)
      for _,c in ipairs({a,b}) do
        local i=c.inst;local inv=i.components.inventory
        inv:Equip(Q:give(c,"armorwood"));inv:Equip(Q:give(c,"footballhat"));Q:give(c,"torch");Q:give(c,"torch")
        Q:give(c,"cutgrass",14);Q:give(c,"twigs",14);Q:give(c,"pickaxe");Q:give(c,"spear");Q:give(c,"flint",4);Q:give(c,"carrot",5)
        c.paused=false;c.retryModel=math.huge
      end
      local d=FindWalkableOffset(Q.pos,0,68,32,true,true);assert(d)
      b.inst.Transform:SetPosition((Q.pos+d):Get())
      Q:give(a,"lightbulb");Q:give(b,"lightbulb",4);Q:give(b,"lantern")
      M.start(a,{goal="descend",project=true});M.start(b,{goal="descend",project=true});b.retry=GetTime()+300
      print("CF_TEST_LAMP_GAP",math.floor(math.sqrt(a.inst:GetDistanceSqToInst(b.inst))),R.packed(a)==true)
      TheSim:SetTimeScale(4)
    `)
    await wait(/CF_TEST_LAMP_GAP\s+\d+\s+false/,6000)
    await wait(/MEET\s+lin\s+man\s+lightbulb\s+1\s+[56-8]\d/,12000)
    await wait(/LAMP_LINK\s+man\s+lin\s+1\s+3/,23000)
    await wait(/SECOND_LAMP\s+lin\s+1/,23000)
    record('pair',await check('同一个远征目标下，隔六十多个单位碰面补一颗果实，回二本各自有灯',s=>s.lin.bag.lantern===1&&!s.lin.bag.lightbulb&&s.man.bag.lantern===1&&s.man.bag.lightbulb===3,8))
    assert(!lines.some(l=>l.includes('探路找荧光果')))
    return
  }
  if(suite==='lifelight'){
    run(`
      Q:order("lin");Q:order("stop")
      local a=Q.g.lin;local i=a.inst;local S=require("campfire_survival")
      Q.private=Q:drop("treasurechest",1,-1);Q.locked=Q:drop("treasurechest",-2,1);Q.cache=Q:drop("treasurechest",6,1)
      S.built(a,"chest",Q.locked);S.built(a,"chest",Q.cache)
      Q.private.components.container:GiveItem(SpawnPrefab("torch"))
      Q.locked.components.container:GiveItem(SpawnPrefab("torch"));Q.locked.cf_reserved={torch=true}
      local t=SpawnPrefab("torch");t.components.fueled:SetPercent(.68);Q.cache.components.container:GiveItem(t)
      local f=Q:drop("firepit",2,3);S.built(a,"camp",f);f.components.fueled:DoDelta(-10000)
      TheWorld:PushEvent("ms_setclocksegs",{day=8,dusk=2,night=6});TheWorld:PushEvent("ms_setphase","night")
    `)
    await check('无柴的夜晚，旧火坑已熄灭',s=>s.phase==='night',8)
    run(`
      local a=Q.g.lin;local i=a.inst
      i.components.sanity:SetPercent(.32);i.components.hunger:SetCurrent(69);a.paused=false;a.retryModel=math.huge
      require("campfire_missions").start(a,{goal="boards",directed=true,qty=20})
      a.retry=GetTime()+90;TheSim:SetTimeScale(2)
    `)
    await wait(/LAMP_SAFE\s+lin\s+torch/,11000)
    record('lit',await check('没有随身照明时取出箱里的半支火把，真实点亮并保留玩家订单',s=>s.lin.torch>12&&s.lin.torch<55&&s.lin.hp===175,10))
    run('local _,p=Q.private.components.container:Has("torch",1);local _,s=Q.locked.components.container:Has("torch",1);local _,o=Q.cache.components.container:Has("torch",1);local a=Q.g.lin;local j=a.suspended and a.suspended.job or a.job;print("CF_TEST_LIGHT_RESERVE",p,s,o,j and j.goal,j and j.target,j and j.directed)')
    await wait(/CF_TEST_LIGHT_RESERVE\s+1\s+1\s+0\s+boards\s+20\s+true/)
    assert(!lines.some(l=>l.includes('DARK_DAMAGE')))
    return
  }
  if(suite==='icehole'){
    run(`
      Q:order("stop");TheWorld:PushEvent("ms_setseason","winter")
      assert(TheWorld.components.sharkboimanager,"CF_TEST_FAIL arena manager missing")
    `)
    await check('在冬季观察天然冰钓洞',s=>s.season==='winter',9)
    run(`
      local m=TheWorld.components.sharkboimanager
      if not m.arena then assert(m:TryToPlaceOceanArena(),"CF_TEST_FAIL no suitable ocean") end
      Q:order("stop");TheSim:SetTimeScale(3)
      TheWorld:DoTaskInTime(2,function()
        assert(m.arena and m.arena.fishinghole and m.arena.caughtfish==0,"CF_TEST_FAIL fishing hole unavailable")
        Q.hole=m.arena.fishinghole;local p=Q.hole:GetPosition();Q.pos=p
        local d=FindWalkableOffset(p,0,7,20,true,true);assert(d,"CF_TEST_FAIL no ice to stand on")
        Q.owner.Transform:SetPosition((p+d):Get());Q:order("here")
          print("CF_TEST_FLOE",Q.hole.prefab,m.arena.caughtfish,m:GetArenaStateString())
      end)
    `)
    await wait(/CF_TEST_FLOE\s+icefishing_hole\s+0/,14000)
    run(`
      local p=Q.pos
      for _,a in ipairs({Q.g.lin,Q.g.man}) do
        local i=a.inst;local inv=i.components.inventory
        local d=FindWalkableOffset(p,a.key=="lin" and .7 or 3.6,6,18,true,true);assert(d)
        i.Transform:SetPosition((p+d):Get())
        inv:Equip(Q:give(a,"armorruins"));inv:Equip(Q:give(a,"ruinshat"))
        Q:give(a,"hambat");Q:give(a,"oceanfishingrod");Q:give(a,"lantern")
        Q:give(a,"lightbulb",5);Q:give(a,"armorwood");Q:give(a,"footballhat")
        Q:give(a,"perogies",10);Q:give(a,"cutgrass",10);Q:give(a,"twigs",10)
        Q:give(a,"log",6);Q:give(a,"meatballs",5);Q:give(a,"heatrock").components.temperature:SetTemperature(50)
        a.retryModel=math.huge;a.inspectDuel=true;a.paused=false
        require("campfire_missions").start(a,{goal="raid",boss="sharkboi",directed=true,method="kite"})
      end
      TheWorld:DoPeriodicTask(6,function()
        local m=TheWorld.components.sharkboimanager;local a=Q.g.lin.iceFishing and Q.g.lin or Q.g.man.iceFishing and Q.g.man or Q.g.lin;local f=a.iceFishing
        local rod=f and f.rod:IsValid() and f.rod.components.oceanfishingrod
        local target=rod and rod.target
        local foe=a.prey and a.prey:IsValid() and a.prey
        print("CF_TEST_ICE",m.arena and m.arena.caughtfish,a.stage,a.inst.sg.currentstate.name,
          target and target.prefab,target and target.entity:IsAwake(),target and math.floor(target:GetPosition().y*10),target and Q.hole:IsValid() and target:IsNear(Q.hole,1.7),foe and foe.prefab,foe and foe.components.health and foe.components.health.currenthealth,
          Q.g.man.stage,Q.g.man.inst.sg.currentstate.name)
      end)
      TheSim:SetTimeScale(5)
    `)
    await wait(/ICE_CAST\s+\w+/,18000)
    await wait(/BOSS_BEGIN\s+\w+\s+sharkboi/,77000)
    assert(lines.filter(l=>/\] ICE_FISH\s+/.test(l)).length>=3,'未观察到由同伴实际钓起三条鱼')
    record('surfaced',await inspect())
    await wait(/BOSS_DEFEAT\s+\w+\s+sharkboi/,142000)
    run('local g=Q.g;local e=g.journey.done.sharkboi;print("CF_TEST_FROSTJAW",e and e.via,e and e.prefab,g.journey.counters.sharkboi)')
    await wait(/CF_TEST_FROSTJAW\s+defeat\s+sharkboi\s+1/)
    record('victory',await inspect())
    console.log('PASS 只有装备和起始冰场预置，实际冰钓引出大霜鲨，认输后只记一次')
    return
  }
  if(suite==='newstock'){
    run(`
      Q:order("lin");Q:order("stop");local a=Q.g.lin;local i=a.inst;local S=require("campfire_survival")
      Q.box=Q:drop("treasurechest",1,0);S.built(a,"chest",Q.box);S.built(a,"science",Q:drop("researchlab",3,1));S.built(a,"lab",Q:drop("researchlab2",1,3))
      local stack=SpawnPrefab("silk");stack.components.stackable:SetStackSize(5);Q.box.components.container:GiveItem(stack)
      Q:give(a,"log",16);Q:give(a,"carrot",4);Q:give(a,"spear");Q:give(a,"torch")
      i.components.inventory:Equip(Q:give(a,"armorwood"));a.retryModel=math.huge
      require("campfire_journey").begin(Q.g)
      require("campfire_missions").start(a,{goal="silk",project=true,qty=1});a.paused=false
      i:DoTaskInTime(2,function()
        local _,n=Q.box.components.container:Has("silk",1)
        print("CF_TEST_NO_RECOUNT",n,Q.vitals.count(i,"silk"),a.job and a.job.goal)
        local e=SpawnPrefab("silk");e.Transform:SetPosition(i.Transform:GetWorldPosition())
      end)
    `)
    await wait(/CF_TEST_NO_RECOUNT\s+5\s+0\s+silk/,10000)
    await wait(/DONE\s+lin\s+silk/,14000)
    assert(!lines.some(l=>/WITHDRAW\s+lin\s+silk/.test(l)),'重复挪用了原有库存')
    run(`
      local a=Q.g.lin;local S=require("campfire_support")
      print("CF_TEST_SIX",S.total(a,"silk"))
      Q:order("stop");local c=Q.box.components.container
      for n=1,4 do Q:give(a,"rabbit") end
      a.paused=false;a.retryModel=math.huge;TheSim:SetTimeScale(4)
      require("campfire_missions").start(a,{goal="magic",directed=true})
    `)
    await wait(/CF_TEST_SIX\s+6/,7000)
    await wait(/MADE\s+lin\s+tophat/,22000)
    await wait(/TECH_COST\s+lin\s+researchlab4/,45000)
    run('local _,n=Q.box.components.container:Has("silk",1);print("CF_TEST_PAID_SILK",n,Q.vitals.count(Q.g.lin.inst,"silk"))')
    await wait(/CF_TEST_PAID_SILK\s+0\s+0/)
    record('six',await check('补缺时库存五丝不算新增，补一份后合并六丝做帽并完成三本',s=>!!s.camp.magic,8))
    return
  }
  if(suite==='lunarcage'){
    const team=process.env.CF_ROSTER==='lin'?'lin':'both'
    run(`
      Q:order("${team}");Q:order("stop");Q:walk(42,0);Q:order("here")
      Q.first=Q:animal("alterguardian_phase1_lunarrift",8,0)
      Q.origin=Q.first.GUID;Q.cages={};Q.deaths=0
      Q.first:ListenForEvent("death",function() Q.deaths=Q.deaths+1 end)
      print("CF_TEST_RIFT_START",Q.origin,Q.first.components.health.currenthealth)
      for _,a in ipairs({Q.g.lin,Q.g.man}) do
        local i=a.inst;local inv=i.components.inventory;i.Transform:SetPosition(Q.pos.x-4,0,Q.pos.z+(a.key=="lin" and 2 or -2))
        inv:Equip(Q:give(a,"armorruins"));inv:Equip(Q:give(a,"ruinshat"))
        Q:give(a,"hambat");Q:give(a,"lantern");Q:give(a,"armorruins");Q:give(a,"armorruins")
        Q:give(a,"footballhat");Q:give(a,"footballhat");Q:give(a,"ruinshat")
        Q:give(a,"perogies",16);Q:give(a,"meatballs",4);Q:give(a,"lightbulb",6);Q:give(a,"cutgrass",6);Q:give(a,"twigs",6)
        local cage=Q:give(a,"gestalt_cage");Q.cages[a.key]=cage
        a.retryModel=math.huge;a.paused=false;a.inspectDuel=true
        require("campfire_missions").start(a,{goal="raid",boss=Q.first.prefab,directed=true,method="kite"})
      end
      TheWorld:DoPeriodicTask(4,function()
        local e=Q.first
        if not e:IsValid() then return end
        local c=e.sg.statemem.gestalt
        local p=c and c:IsValid() and c.components.gestaltcapturable
        print("CF_TEST_RIFT",math.floor(e.components.health.currenthealth),e.sg.currentstate.name,p and p:IsEnabled(),Q.g.lin.stage,Q.g.man and Q.g.man.stage,Q.g.journey.done[e.prefab]~=nil)
      end)
      TheSim:SetTimeScale(5)
    `)
    await wait(/CF_TEST_RIFT_START\s+\d+\s+8000/,14000)
    await wait(/BOSS_HIT\s+\w+\s+alterguardian_phase1_lunarrift/,18000)
    await wait(/LUNAR_CAPTURE\s+\w+\s+\d+\s+\d+\s+\d+/,125000)
    await wait(/LUNAR_CAGE\s+\w+\s+\d+\s+1/,9500)
    run(`
      local k="alterguardian_phase1_lunarrift";local g=Q.g;local result=g.journey.done[k]
      local a=result and g[result.role];local n=0
      for _,c in pairs(Q.cages) do if not c:IsValid() then n=n+1 end end
      print("CF_TEST_RIFT_END",Q.origin,n,Q.deaths,result and result.via,g.journey.counters[k],a and Q.vitals.count(a.inst,"gestalt_cage_filled3"))
    `)
    const end=await wait(/CF_TEST_RIFT_END\s+\d+\s+1\s+0\s+defeat\s+1\s+1/)
    const id=end.trim().split(/\s+/).at(-6)
    assert(lines.some(l=>l.includes('] LUNAR_CAPTURE')&&l.includes('\t'+id+'\t')))
    assert(lines.some(l=>l.includes('] BOSS_DEFEAT')&&l.includes('\talterguardian_phase1_lunarrift\t'+id+'\t')))
    assert(!lines.some(l=>l.includes('] BOSS_KILL')&&l.includes('alterguardian_phase1_lunarrift')))
    record('captured',await inspect())
    console.log('PASS 实耗空笼捕获仇灵，三阶笼入包，不能把暂时倒地当成击杀')
    return
  }
  if(suite==='lunar'){
    const team=process.env.CF_ROSTER==='lin'?'lin':'both'
    run(`
      Q:order("${team}");Q:order("stop");Q:walk(42,0);Q:order("here")
      Q.first=Q:animal("alterguardian_phase1",8,0);Q.count=0;Q.guardian=Q.first
      Q.activeStages={}
      print("CF_TEST_LUNAR_OPEN",Q.first.GUID,Q.first.components.health.currenthealth)
      for _,a in ipairs({Q.g.lin,Q.g.man}) do
        local i=a.inst;local inv=i.components.inventory
        i.Transform:SetPosition(Q.pos.x-4,0,Q.pos.z+(a.key=="lin" and 2 or -2))
        inv:Equip(Q:give(a,"armorruins"));inv:Equip(Q:give(a,"ruinshat"))
        Q:give(a,"hambat");Q:give(a,"lantern");Q:give(a,"armorruins");Q:give(a,"armorruins");Q:give(a,"armorruins")
        Q:give(a,"footballhat");Q:give(a,"footballhat");Q:give(a,"footballhat");Q:give(a,"footballhat")
        Q:give(a,"perogies",18);Q:give(a,"meatballs",4);Q:give(a,"lightbulb",6);Q:give(a,"cutgrass",6);Q:give(a,"twigs",6)
        a.retryModel=math.huge;a.paused=false;a.inspectDuel=true
        require("campfire_missions").start(a,{goal="raid",boss="alterguardian_phase1",directed=true,method="kite"})
      end
      Q.owner:DoPeriodicTask(.35,function()
        local e=Q.guardian
        if not e or not e:IsValid() or e.components.health:IsDead() then
          e=nil
          for _,o in pairs(Ents)do
            if o:IsValid() and o.components.health and not o.components.health:IsDead() and
              (o.prefab=="alterguardian_phase2" or o.prefab=="alterguardian_phase3") then e=o;break end
          end
          Q.guardian=e
        end
        if e and not Q.activeStages[e.prefab] then
          Q.activeStages[e.prefab]=e.GUID
          print("CF_TEST_STAGE",e.prefab,e.GUID,e.components.health.maxhealth,Q.g.journey.done.alterguardian_phase1~=nil)
          e:ListenForEvent("attacked",function(_,d)
            if d.attacker and d.attacker:HasTag("campfire_friend") then Q.count=Q.count+1 end
          end)
        end
        if e and (Q.readAfter or 0)<GetTime() then
          Q.readAfter=GetTime()+9
          print("CF_TEST_LUNAR",e.prefab,math.floor(e.components.health.currenthealth),e.sg.currentstate.name,Q.count,
            math.floor(Q.g.lin.inst.components.health.currenthealth),Q.g.man and math.floor(Q.g.man.inst.components.health.currenthealth))
        end
      end)
      TheSim:SetTimeScale(6)
    `)
    await wait(/CF_TEST_LUNAR_OPEN\s+\d+\s+10000/,13000)
    const stages=[]
    for(let n=1;n<=3;n++){
      const id='alterguardian_phase'+n
      const line=await wait(new RegExp('CF_TEST_STAGE\\s+'+id+'\\s+\\d+\\s+\\d+(?:\\.\\d+)?\\s+false'),100000)
      const [,entity,health]=line.trim().split(/\s+/).slice(-4)
      assert(Number(health)>=[10000,13000,14000][n-1])
      stages.push(entity)
      await wait(new RegExp('BOSS_HIT\\s+(lin|man)\\s+'+id+'\\s+'),60000)
      record('phase'+n,await inspect())
    }
    assert.equal(new Set(stages).size,3)
    await wait(/BOSS_KILL\s+(lin|man)\s+alterguardian_phase1\s+/,145000)
    run('local f=Q.g.journey.done.alterguardian_phase1;print("CF_TEST_LUNAR_END",f and f.via,f and f.prefab,Q.g.journey.counters.alterguardian_phase1,Q.count)')
    await wait(/CF_TEST_LUNAR_END\s+kill\s+alterguardian_phase3\s+1\s+[1-9]/)
    assert.equal(lines.filter(l=>/\] ACHIEVED\s+(lin|man)\s+alterguardian_phase1\s+/.test(l)).length,1)
    record('victory',await inspect())
    console.log('PASS 只放第一形态，三个不同实体均有真实交战，第三形态倒下后只计一次')
    return
  }
  if(suite==='oldcall'){
    // Simulate receiving a cached decision just after a real kill.
    run(`
      Q:order("stop");local g=Q.g;local l,m=g.lin,g.man
      require("campfire_journey").begin(g)
      for _,a in ipairs({l,m}) do
        a.retryModel=math.huge
        local i=a.inst;local inv=i.components.inventory
        inv:Equip(Q:give(a,"armorwood"));inv:Equip(Q:give(a,"footballhat"))
        Q:give(a,"spear");Q:give(a,"carrot",4);Q:give(a,"torch");a.paused=false;a.action="wait";a.next=math.huge
      end
      Q.tree=Q:animal("leif",6,0)
      require("campfire_missions").start(l,{goal="raid",boss="leif",directed=true})
      TheSim:SetTimeScale(5)
    `)
    await wait(/BOSS_KILL\s+lin\s+leif/,79000)
    run('local a=Q.g.man;require("campfire_missions").start(a,{goal="raid",boss="leif",project=true});print("CF_TEST_STALE",a.job.defer~=nil)')
    await wait(/CF_TEST_STALE\s+true/,5000)
    await wait(/RAID_CLOSED\s+man\s+leif/,5000)
    record('closed',await check('迟来的自主计划发现目标已击杀，不再二次开战',s=>s.man.job!=='raid',10))
    run('local a=Q.g.man;require("campfire_missions").start(a,{goal="raid",boss="leif",directed=true});print("CF_TEST_REMATCH",a.job.directed,a.job.defer==nil,a.job.startKills)')
    await wait(/CF_TEST_REMATCH\s+true\s+true\s+1/,5500)
    return
  }
  const amulet=suite==='amulettable'
  run(`
    Q:order("lin");Q:order("stop");local a=Q.g.lin;local i=a.inst;local inv=i.components.inventory
    local S=require("campfire_survival");S.built(a,"lab",Q:drop("researchlab2",-2,1))
    local table=Q:drop("researchlab3",2,0);S.built(a,"shadow",table)
    local J=require("campfire_journey");J.begin(Q.g);J.mark(a,"researchlab3","build",table)
    inv:Equip(Q:give(a,"armorwood"));inv:Equip(Q:give(a,"footballhat"))
    Q:give(a,"spear");Q:give(a,"cutgrass",14);Q:give(a,"twigs",15);Q:give(a,"torch");Q:give(a,"torch")
    Q:give(a,"flint",4);Q:give(a,"pickaxe");Q:give(a,"carrot",5);a.retryModel=math.huge;a.paused=false
    ${amulet?`
      Q:give(a,"shadowheart");Q:give(a,"nightmarefuel",4);Q:give(a,"goldnugget",6);Q:give(a,"purplegem")
      require("campfire_missions").start(a,{goal="raid",boss="stalker_atrium",directed=true})
    `:`
      Q:give(a,"lightbulb",2)
      require("campfire_missions").start(a,{goal="descend",project=true})
    `}
    TheSim:SetTimeScale(3)
  `)
  if(amulet){
    record('talisman',await check('在四本旁做梦魇护符，付六金四燃料一紫宝石，心脏留在身上',s=>s.lin.bag.purpleamulet===1&&s.lin.bag.shadowheart===1&&!s.lin.bag.nightmarefuel&&!s.lin.bag.purplegem&&!s.lin.bag.goldnugget,18))
    assert(lines.some(l=>/MADE\s+lin\s+purpleamulet/.test(l)))
  }else{
    await wait(/SECOND_LAMP\s+lin\s+1/,21000)
    record('lamp',await check('再次深入之前先用带回来的两颗荧光果在二本处做提灯',s=>s.lin.bag.lantern===1&&!s.lin.bag.lightbulb&&s.lin.bag.lantern_pct>98,10))
  }
}
