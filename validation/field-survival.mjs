// Controlled reproductions from real runs. No score here counts as a graduation.
import assert from 'node:assert/strict'
export const scenarios=['heatfish','sunstroke','reforge','preserve','healing','banter','reserves','guide','seaswap','shadowfuel','shadows','stocklock','webrescue','duskreturn','bedroll','packraid','webstep']
export async function incident(suite,{send,order,check,wait,inspect,record,lines}){
  const hold='Q:order("lin");Q:order("stop");TheSim:SetTimeScale(3);'
  if(suite==='seaswap'){
    // Only the boat and the actor's embark/disembark positions are fixtures.
    // The ocean shadow must come from the normal population task.
    send(hold+'local a=Q.g.lin;local i=a.inst;local m=TheWorld.Map;for _,v in pairs(Ents) do if v.prefab=="grass" and v:IsOnValidGround() then local p=v:GetPosition();if m:IsVisualGroundAtPoint(p:Get()) and m:IsOceanAtPoint(p.x+13,0,p.z) and m:IsOceanAtPoint(p.x+8,0,p.z) and m:IsOceanAtPoint(p.x+18,0,p.z) and m:IsOceanAtPoint(p.x+13,0,p.z+5) and m:IsOceanAtPoint(p.x+13,0,p.z-5) then Q.beach=p;break end end end;assert(Q.beach,"CF_TEST_FAIL beach");local p=Q.beach;Q.hull=Q:drop("boat",p.x+13-Q.pos.x,p.z-Q.pos.z);i.Physics:Teleport(p.x+13,0,p.z);Q.hull.components.walkableplatform:AddEntityToPlatform(i);a.action="wait";a.next=math.huge;a.paused=false;Q:give(a,"carrot",6);i.components.inventory:Equip(Q:give(a,"armorwood"));i.components.sanity:SetPercent(.01);TheWorld:PushEvent("ms_setclocksegs",{day=1,dusk=14,night=1});TheWorld:PushEvent("ms_setphase","dusk");i:DoPeriodicTask(20,function() print("CF_TEST_AFLOAT",i:GetCurrentPlatform()==Q.hull,math.floor(i.components.sanity.current),math.floor(i:GetDistanceSqToInst(Q.hull)),TheWorld.state.phase) end);TheSim:SetTimeScale(5);print("CF_TEST_BOAT",#AllPlayers,i:GetCurrentPlatform()==Q.hull)')
    await wait(/CF_TEST_BOAT\s+0\s+true/,8000)
    await wait(/SANITY_ENCOUNTER\s+campfire_lin\s+oceanhorror/,58000)
    send('local i=Q.g.lin.inst;local p=Q.beach;for _,e in pairs(Ents) do if e.cf_shadowOwner==i and e.prefab=="oceanhorror" then Q.shadow=e;if not e.components.combat.target then e.components.combat:SuggestTarget(i) end;break end end;Q.hull:RemovePlatformFollower(i);i.Physics:Teleport(p:Get());print("CF_TEST_LANDED",i:GetCurrentPlatform()==nil,TheWorld.Map:IsVisualGroundAtPoint(p:Get()))')
    await wait(/SANITY_SWAP\s+campfire_lin\s+oceanhorror\s+terrorbeak/,15000)
    send('local a=Q.g.lin;local i=a.inst;for _,e in pairs(Ents) do if e.prefab=="terrorbeak" and e.cf_shadowOwner==i and e.spawnedforplayer==i then print("CF_TEST_LINKED",#AllPlayers,e.cf_shadowSession==i.cf_shadowWatching);break end end')
    await wait(/CF_TEST_LINKED\s+0\s+true/,5000)
    record('landed',await inspect())
    console.log('PASS 原生海上暗影跟随同伴上岸，接力成尖喙，归属正确，无真人席位')
  }else if(suite==='shadows'||suite==='shadowfuel'){
    send(hold+'local a=Q.g.lin;local S=require("campfire_survival");S.built(a,"magic",Q:drop("researchlab4",-4,2));S.built(a,"lab",Q:drop("researchlab2",3,3));Q:give(a,"torch");Q:give(a,"carrot",6);Q:give(a,"cutgrass",10);Q:give(a,"log",3);Q:give(a,"twigs",5);Q:give(a,"flint",4);Q:give(a,"spear");a.inst.components.inventory:Equip(Q:give(a,"armorwood"));a.inst.components.inventory:Equip(Q:give(a,"footballhat"));TheWorld:PushEvent("ms_setclocksegs",{day=5,dusk=10,night=1});TheWorld:PushEvent("ms_setphase","dusk");a.inst.components.sanity:SetPercent(.03);a.paused=false;a.action="wait";a.next=math.huge;TheSim:SetTimeScale(6);print("CF_TEST_NATIVE_MIND",#AllPlayers,a.inst.replica.sanity~=nil,a.inst.components.sanity:IsCrazy())')
    await wait(/CF_TEST_NATIVE_MIND\s+0\s+true\s+true/,9000)
    await wait(/SANITY_ENCOUNTER\s+campfire_lin/,70000)
    if(process.env.CF_INSPECT_MIND==='1')send('local a=Q.g.lin;local i=a.inst;local tick=0;i:DoPeriodicTask(.75,function() tick=tick+1;if tick>135 then return end;local p=i:GetPosition();local seen={};for _,v in ipairs(TheSim:FindEntities(p.x,0,p.z,48,{"shadowcreature"})) do local co=v.components.combat;table.insert(seen,table.concat({v.GUID,v.prefab,v.sg.currentstate.name,math.floor(v.components.health.currenthealth),math.floor(i:GetDistanceSqToInst(v)^.5*10),co.target==i and 1 or 0,math.floor(co:GetCooldown()*10),i.components.combat:CanAttack(v) and 1 or 0,v:IsAsleep() and 1 or 0,v.wantstodespawn and 1 or 0},":"));if not v.cf_test_watch then v.cf_test_watch=true;v:ListenForEvent("onremove",function(e)print("CF_GONE",e.GUID,e.sg and e.sg.currentstate and e.sg.currentstate.name,e.wantstodespawn,e:IsAsleep())end) end end;print("CF_SIGHT",tick,a.prey and a.prey.GUID,a.duel and a.duel.hits,i.sg.currentstate.name,math.floor(i.components.sanity.current),table.concat(seen," ")) end)')
    const trial=suite==='shadowfuel'
    const missing=trial?'Q:give(a,"nightmarefuel",6);Q:give(a,"livinglog",3);Q:give(a,"purplegem");':''
    send('local a=Q.g.lin;print("CF_TEST_MIND_ALIVE",#AllPlayers,a.inst.cf.down,a.inst.components.health.currenthealth);'+missing+'require("campfire_missions").start(a,{goal="'+(trial?'shadow':'fuelgem')+'",qty=1,directed=true})')
    await wait(/CF_TEST_MIND_ALIVE\s+0\s+false/,12000)
    await wait(/(?:PREY|ENGAGE|DUEL)\s+lin\s+(?:crawlinghorror|terrorbeak|nightmarebeak|crawlingnightmare)|HURT\s+lin\s+(?:crawlinghorror|terrorbeak|nightmarebeak|crawlingnightmare)/,52000)
    record('native',await inspect())
    assert(!lines.some(l=>/HURT\s+lin\s+panic/.test(l)))
    if(trial){
      await wait(/PREY\s+lin\s+(?:crawlinghorror|terrorbeak|nightmarebeak|crawlingnightmare)/,49000)
      await wait(/LOOT\s+lin\s+nightmarefuel\s+[1-9]/,10000)
      await wait(/BUILT\s+lin\s+shadow/,22000)
      const result=await inspect()
      assert(!result.lin.down&&!result.lin.bag.livinglog&&!result.lin.bag.purplegem)
      record('built',result)
      console.log('PASS 少最后一份噩梦燃料，击杀自然生成的暗影怪，拾取材料回家造四本')
    }
    console.log('PASS 真实低精神触发原生暗影生物和接触战斗，未注册真人或重复扣血')
  }else if(suite==='guide'){
    send(hold+'local a=Q.g.lin;Q:give(a,"nightmarefuel",6);Q:give(a,"livinglog",3);Q:give(a,"purplegem");Q:give(a,"monstermeat",1);Q:give(a,"meat",2);Q:give(a,"berries",4);Q:give(a,"carrot",6);Q:give(a,"log",3);Q:give(a,"twigs",4);Q:give(a,"cutgrass",5);a.action="stay";a.paused=false;a.next=math.huge')
    for(const [q,re] of [
      ['林野，做四本还差什么？',/还差1.*噩梦燃料/],
      ['林野，救赎之心怎么做？',/蜘蛛腺体.*40|40.*蜘蛛腺体/],
      ['林野，手头能不能煮肉汤？',/能配出肉汤/],
      ['林野，你包里这些食材能做什么？',/能做.*肉汤.*肉丸/],
    ]){
      const from=lines.length
      order(q)
      await wait(re,15000,from)
    }
    record('readOnly',await check('按当局配方和当前实物答疑，材料、数量、留守不变',s=>s.lin.bag.nightmarefuel===6&&s.lin.bag.monstermeat===1&&s.lin.bag.meat===2&&s.lin.action==='stay',10))
  }else if(suite==='duskreturn'){
    send(hold+'local a=Q.g.lin;local S=require("campfire_survival");Q.hot=Q:drop("firepit",1,-2);S.built(a,"camp",Q.hot);Q.hot.components.fueled:DoDelta(10000);Q:give(a,"log",6);Q:give(a,"berries",12);local lantern=Q:give(a,"lantern");lantern.components.fueled:DoDelta(-20000);local offset=FindWalkableOffset(Q.pos,0,80,32,true,true);assert(offset);a.inst.Transform:SetPosition((Q.pos+offset):Get());TheWorld:PushEvent("ms_setclocksegs",{day=10,dusk=1,night=5});TheWorld:PushEvent("ms_setphase","dusk");a.inst.components.health:SetCurrentHealth(55);a.action="wait";a.next=math.huge;a.paused=false;print("CF_TEST_DUSK",math.floor(math.sqrt(a.inst:GetDistanceSqToInst(Q.hot))),Q.vitals.canLight(a.inst))')
    await wait(/CF_TEST_DUSK\s+\d+\s+false/)
    await wait(/LIGHT_ROUTE\s+lin/,12000)
    const arrived=await check('空灯、缺草且受伤时，黄昏从远处返营',s=>s.lin.distance<5&&s.lin.hp>=55&&s.lin.bag.lantern_pct===0,28)
    record('home',arrived)
    record('safe',await check('夜里留在真实火光下，没有黑暗伤害',s=>s.phase==='night'&&s.time-arrived.time>=22&&s.lin.distance<6&&s.lin.hp>=55,30))
    assert(!lines.some(l=>l.includes('DARK_DAMAGE')))
  }else if(suite==='bedroll'){
    send(hold+'local a=Q.g.lin;Q:give(a,"cutgrass",12);Q:give(a,"log",6);Q:give(a,"twigs",3);local S=require("campfire_survival");S.built(a,"science",Q:drop("researchlab",-3,2));Q.hot=Q:drop("firepit",2,1);S.built(a,"camp",Q.hot);Q.hot.components.fueled:DoDelta(10000);TheWorld:PushEvent("ms_setclocksegs",{day=6,dusk=4,night=6});TheWorld:PushEvent("ms_setphase","night");a.inst.components.health:SetCurrentHealth(75);a.inst.components.hunger:SetCurrent(136);a.paused=false;a.action="wait";a.next=math.huge')
    await wait(/MADE\s+lin\s+bedroll_straw/,16000)
    await wait(/REST_START\s+lin/,17000)
    record('rest',await check('夜里守火铺草席，真实扣饱食并恢复生命',s=>s.lin.hp>=85&&s.lin.hunger<120&&s.lin.bag.grass===3,22))
    order('林野，原地等我')
    await wait(/REST_END\s+lin/,15000)
    record('awake',await check('听到新指令醒来，草席消耗，行动改为留守',s=>!s.lin.bag.bedroll_straw&&s.lin.action==='stay',15))
  }else if(suite==='packraid'){
    send(hold+'local a=Q.g.lin;local S=require("campfire_survival");local box=Q:drop("treasurechest",3,-3);S.built(a,"chest",box);for _,k in ipairs({"twigs","cutgrass","axe","pickaxe","flint","log","spear","torch","trap","heatrock","berries","carrot","acorn_cooked","cookedmeat","meat"}) do Q:give(a,k,k=="berries" and 5 or nil) end;Q:order("stop");local inv=a.inst.components.inventory;assert(inv:IsFull(),"CF_TEST_FAIL pack needs 15 items");local M=require("campfire_missions");M.start(a,{goal="raid",boss="beequeen",project=true});a.action="wait";a.paused=false;a.automatic=false;a.next=math.huge;a.inst.components.hunger:SetCurrent(100);Q.box=box;Q.owner:DoPeriodicTask(.5,function() if Q.a then return end;if inv:GetNumSlots()-inv:NumItems()>=2 then Q.a=true;print("CF_TEST_SLOTS",inv:GetNumSlots()-inv:NumItems(),Q.vitals.count(a.inst,"meat"),Q.vitals.count(a.inst,"spear")) else require("campfire_pack").step(a,2,{meat=true},true) end end)')
    await wait(/CF_TEST_SLOTS\s+[2-9]\s+1\s+1/,15000)
    assert(lines.some(l=>/STOW\s+lin\s+trap/.test(l)))
    assert(lines.some(l=>/SNACK_SLOT\s+lin\s+/.test(l)))
    console.log('PASS 复现满包备战，入箱闲置陷阱、吃一小份腾两格，保留武器和大肉')
  }else if(suite==='webrescue'||suite==='webstep'){
    send('local a,b=Q.g.man,Q.g.lin;Q.g.mode="radio";TheSim:SetTimeScale(5);Q:give(a,"spear");a.inst.components.inventory:Equip(Q:give(a,"armorwood"));a.inst.components.inventory:Equip(Q:give(a,"footballhat"));Q:give(a,"cutgrass",11);Q:give(a,"twigs",5);Q:give(a,"log",4);Q:give(a,"carrot",8);Q:give(a,"perogies",4);Q.dens={};for k=1,8 do local d=FindWalkableOffset(Q.pos,k*PI/4,k<=4 and 26 or 48,24,true,true);if d then local o=Q:drop("spiderden",d.x,d.z);o:ListenForEvent("creepactivate",function(e,data) if data and data.target==a.inst then print("CF_TEST_CREEP",e.GUID,e.components.childspawner and e.components.childspawner.childreninside,e.entity:IsAwake()) end end);table.insert(Q.dens,o) end end;print("CF_TEST_DENS",#Q.dens);b.inst.components.health:DoDelta(-999,false,"simulation");a.next=0;a.paused=false')
    if(process.env.CF_WEB_PROBE==='1')send('for _,den in ipairs(Q.dens) do den:ListenForEvent("creepactivate",function(h)for k=0,5 do h:DoTaskInTime(k*.4,function(n) local c=n.components.childspawner;if c then for k0,v0 in pairs(c.childrenoutside) do local v=type(k0)=="table" and k0 or v0;if type(v)=="table" and v.Transform then local a=Q.g.man;print("CF_TEST_KID",k,v.prefab,v:IsValid(),v:IsInLimbo(),v:IsAsleep(),v:HasTag("companion"),v:HasTag("NOCLICK"),v:HasTag("INVISIBLE"),v.components.follower and v.components.follower:GetLeader(),v.IsOnValidGround and v:IsOnValidGround(),v.sg and v.sg.currentstate.name,math.floor(math.sqrt(v:GetDistanceSqToInst(a.inst))),require("campfire_research").nearest(a,{"silkbeast"})~=nil) end end end end)end end)end')
    if(process.env.CF_WEB_PROBE==='1')send('local i=Q.g.man.inst;i:DoPeriodicTask(.4,function(o) local p=i:GetPosition();local on=TheWorld.GroundCreep:OnCreep(p:Get());local nearby=FindEntity(i,8,function(e)return e.prefab=="spiderden"end);if nearby and nearby.components.childspawner then local c=nearby.components.childspawner;local v=TheWorld.GroundCreep:GetTriggeredCreepSpawners(p:Get());print("CF_TEST_WEB_STATUS",math.floor(math.sqrt(i:GetDistanceSqToInst(nearby))),on,#(v or {}),nearby.entity:IsAwake(),nearby:IsAsleep(),c:CanSpawn(),c.childreninside,i.components.locomotor.wasoncreep,i.components.locomotor.triggerscreep) end end)')
    await wait(/RESCUE_PLAN\s+man\s+lin/,32000)
    await wait(/CF_TEST_CREEP/,46000)
    await wait(/(?:DUEL|PREY)\s+man\s+spider(?:\s|_warrior)/,80000)
    assert(!lines.some(l=>/PREY\s+man\s+spiderden/.test(l)),'救援不应靠拆巢获取腺体')
    if(suite==='webrescue'){
      await wait(/RESCUE_OK\s+man\s+lin/,175000)
      assert(lines.some(l=>/HEART_COST\s+man\s+40/.test(l)))
      record('rescued',await check('没有赠送腺体，踏网引蜘蛛、取腺体、真扣血制心、返回救同伴',s=>!s.lin.down&&!s.man.down&&!s.man.bag.reviver,11))
    }else record('web',await inspect())
  }else if(suite==='heatfish'){
    send(hold+'local a=Q.g.lin;TheWorld:PushEvent("ms_setseason","summer");Q:give(a,"nitre",2);Q:give(a,"rocks",18);Q:give(a,"goldnugget",4);Q:give(a,"log",5);Q:give(a,"cutgrass",8);Q:give(a,"flint",3);Q:give(a,"twigs",4);Q:give(a,"carrot",6);Q:give(a,"fishingrod");Q.pond=Q:drop("pond",9,0);local S=require("campfire_survival");S.built(a,"science",Q:drop("researchlab",-4,1));S.built(a,"lab",Q:drop("researchlab2",-4,-3));a.paused=false;require("campfire_missions").start(a,{goal="coolpit",directed=true})')
    record('built',await check('营地用二本原料实际建冷火坑，扣掉两份硝石',s=>s.camp.coolpit&&!s.lin.bag.nitre,32))
    send('local a=Q.g.lin;local f=require("campfire_survival").inspect(Q.g,true).coolpit;f.components.fueled:DoDelta(-10000);Q.chillspot=f;local j=require("campfire_missions");j.start(a,{goal="fish",directed=true,qty=2,destination="owner",deliver=true});TheSim:SetTimeScale(1);print("CF_TEST_EMPTY_FIRE",f.components.fueled:IsEmpty())')
    await wait(/CF_TEST_EMPTY_FIRE\s+true/)
    await wait(/CAST\s+lin/,29000)
    send('local a=Q.g.lin;local w=TheWorld.components.worldtemperature or TheWorld.net.components.worldtemperature;assert(w);w:SetTemperatureMod(0,81);a.inst.cf.temperature=63;print("CF_TEST_HEAT",a.fishing~=nil,TheWorld.state.temperature);TheSim:SetTimeScale(4)')
    await wait(/CF_TEST_HEAT\s+true\s+81/)
    await wait(/COOL\s+lin/,12000)
    await wait(/STOKE\s+lin/,13000)
    record('shade',await check('81 度环境中取消钓鱼，用真燃料重燃冷火并在火边降温',s=>s.lin.job==='fish'&&s.lin.temp<44&&s.lin.hp>=172&&s.ambient>=80,38))
    send('local w=TheWorld.components.worldtemperature or TheWorld.net.components.worldtemperature;w:SetTemperatureMod(1,0)')
    record('resumed',await check('离开危险温度后继续相同委托，钓两条鱼交付',s=>s.drops.pondfish===2&&!s.lin.down,66))
    assert(lines.filter(l=>/CAST\s+lin/.test(l)).length>=3)
  }else if(suite==='sunstroke'){
    send(hold+'local a=Q.g.lin;local w=TheWorld.components.worldtemperature or TheWorld.net.components.worldtemperature;w:SetTemperatureMod(0,80);Q:give(a,"cutgrass",16);Q:give(a,"twigs",3);Q:give(a,"log",3);Q:give(a,"carrot",6);Q:tree(-4,-1);a.action="wait";a.next=math.huge;a.paused=false;a.inst.cf.temperature=60')
    await wait(/SUN_HAT\s+lin\s+strawhat/,15000)
    const s=await check('高温时现编草帽并戴上，树荫避暑',s=>s.ambient>76&&s.lin.bag.strawhat===1&&s.lin.bag.grass===4&&s.lin.temp<57&&s.lin.hp===175,48)
    record('hatted',s)
    assert(lines.some(l=>/COOL\s+lin.*树荫/.test(l)))
    assert(!lines.some(l=>l.includes('WEATHER_DAMAGE')))
  }else if(suite==='reforge'||suite==='preserve'){
    send(hold+'local a=Q.g.lin;local S=require("campfire_survival");S.built(a,"science",Q:drop("researchlab",-3,2));S.built(a,"lab",Q:drop("researchlab2",-3,-3));local J=require("campfire_journey");J.begin(Q.g);local l=Q:drop("researchlab4",0,3);S.built(a,"magic",l);a.inst.Transform:SetPosition(Q.pos:Get());J.mark(a,"researchlab4","build",l);Q.lab=l;Q:give(a,"twigs",6);Q:give(a,"cutgrass",5);Q:give(a,"log",16);Q:give(a,"carrot",5)')
    if(suite==='reforge'){
      send('local a=Q.g.lin;Q.lab:Remove();require("campfire_survival").inspect(Q.g,true);Q:give(a,"silk",6);Q:give(a,"petals_evil",4);for k=1,4 do Q:give(a,"rabbit") end;a.paused=false;require("campfire_missions").start(a,{goal="fuelgem",directed=true,qty=1})')
      await wait(/REBUILD\s+lin\s+magic/,12000)
      await wait(/TECH_COST\s+lin\s+researchlab4\s+log=16,rabbit=4,tophat=1/,42000)
      record('recovered',await check('旧三本损毁后重新消耗原料建造，再加工恶魔花瓣',s=>s.camp.magic&&s.lin.bag.nightmarefuel===1&&!s.lin.bag.petals_evil,40))
      assert.equal(lines.filter(l=>/ACHIEVED\s+lin\s+researchlab4/.test(l)).length,1)
    }else{
      send('local a=Q.g.lin;local d=FindWalkableOffset(Q.pos,0,65,32,true,true);assert(d);a.inst.Transform:SetPosition((Q.pos+d):Get());Q:give(a,"petals_evil",26);a.paused=false;require("campfire_missions").start(a,{goal="fuelgem",project=true,qty=6})')
      record('preserved',await check('带 26 片易腐花瓣返回三本，六次合成保留余下两片',s=>s.lin.bag.nightmarefuel===6&&s.lin.bag.petals_evil===2,49))
      assert.equal(lines.filter(l=>/PRESERVE_FUEL\s+lin/.test(l)).length,6)
    }
  }else if(suite==='healing'){
    send(hold+'local a=Q.g.lin;local S=require("campfire_survival");S.built(a,"pot",Q:drop("cookpot",-3,2));Q:give(a,"fishmeat_small",2);Q:give(a,"ice",4);Q:give(a,"twigs",6);Q:give(a,"cutgrass",4);Q:give(a,"log",3);a.inst.components.health:SetCurrentHealth(79);a.inst.components.hunger:SetCurrent(92);a.paused=false;a.next=0')
    await wait(/DAY_PLAN\s+lin\s+\d+\s+heal/,25000)
    await wait(/ATE\s+campfire_lin\s+fishsticks/,30000)
    record('recovered',await check('有伤时主动选做两份炸鱼排补血，恢复后能继续其他事',s=>s.lin.hp>=146&&!s.lin.down&&!s.lin.bag.fishmeat_small,59))
    assert.equal(lines.filter(l=>/COOKPOT\s+lin\s+.*fishsticks/.test(l)).length,2)
  }else if(suite==='banter'){
    send('Q:order("stop");Q.g.mode="radio";Q.g.nextchat=0;Q.g.quietUntil=0;for _,a in ipairs({Q.g.lin,Q.g.man}) do Q:give(a,"log",4);Q:give(a,"cutgrass",5);Q:give(a,"twigs",4);Q:give(a,"carrot",4);a.paused=false;a.action="wait";a.next=math.huge end;local a=Q.g.lin;a.milestone="camp";a.event="我刚搭好了火坑";a.lastdone=a.event;a.action=nil;a.next=0;require("campfire_survival").built(a,"camp",Q:drop("firepit",-3,-1));TheSim:SetTimeScale(1)')
    await wait(/BANTER\s+man\s+lin\s+camp/,39000)
    const first=lines.find(l=>/\[Campfire\]\s+lin\s+\S/.test(l)&&!l.includes('【系统】'))
    const second=lines.find(l=>/\[Campfire\]\s+man\s+\S/.test(l)&&!l.includes('【系统】'))
    assert(first&&second)
    assert.notEqual(first.split('\t')[2],second.split('\t')[2])
    send('TheSim:SetTimeScale(6)')
    const t=(await inspect()).time
    record('exchange',await check('一个真实事件带出一轮双人接话，留守者不换任务',s=>s.time>t+20&&s.man.action==='wait',12))
    assert.equal(lines.filter(l=>l.includes('] BANTER')).length,1)
  }else if(suite==='reserves'){
    send('Q:order("stop");local a,b=Q.g.lin,Q.g.man;local s=require("campfire_support");local m=require("campfire_missions");local p=Q.pos;local d=FindWalkableOffset(p,0,46,24,true,true);assert(d);a.inst.Transform:SetPosition((p+d):Get());Q:give(a,"purplegem");Q:give(a,"nightmarefuel",6);a.paused=false;m.start(a,{goal="shadow",project=true});Q.g.mode="radio";local t=s.pool(b);print("CF_TEST_RESERVED",t.mate.purplegem==nil,t.prepared.purplegem,t.prepared.nightmarefuel,s.total(b,"nightmarefuel"));Q.g.mode="spatial";local z=s.pool(b);print("CF_TEST_DISTANCE",z.role==nil,z.prepared.purplegem==nil,z.mate.nightmarefuel==nil);Q.g.mode="radio";a.job.directed=true;local x=s.pool(b);print("CF_TEST_PROMISED",x.mate.purplegem==nil,x.prepared.purplegem==nil,s.total(b,"nightmarefuel"))')
    await wait(/CF_TEST_RESERVED\s+true\s+1\s+6\s+0/)
    await wait(/CF_TEST_DISTANCE\s+true\s+true\s+true/)
    await wait(/CF_TEST_PROMISED\s+true\s+true\s+0/)
    console.log('PASS 区分公共项目已备料、队友可借材料、距离断联与用户下单保留')
  }else if(suite==='stocklock'){
    send(hold+'local a=Q.g.lin;local S=require("campfire_survival");Q.box=Q:drop("treasurechest",3,1);S.built(a,"chest",Q.box);Q:give(a,"goldnugget",5);Q:give(a,"carrot",3)')
    order('林野把包里的5个金子放进箱子里')
    await wait(/RECEIPT\s+lin\s+goldnugget\s+5\s+5/,25000)
    send('Q:order("stop");Q:load();local S=require("campfire_survival");local k="goldnugget";print("CF_TEST_PROTECTED",Q.box.components.container:Has(k,5),S.stock(Q.g,k)==nil,S.available(Q.box,k));Q.box.components.container:RemoveItemBySlot(1);Q.owner:DoTaskInTime(.5,function()local item=SpawnPrefab(k);Q.box.components.container:GiveItem(item);print("CF_TEST_REUSED",S.stock(Q.g,k)==Q.box,S.available(Q.box,k))end)')
    await wait(/CF_TEST_PROTECTED\s+true\s+true\s+0/)
    await wait(/CF_TEST_REUSED\s+true\s+1/)
    console.log('PASS 玩家货物交进自家箱子后保留，取空后新库存可供队友使用')
  }
}
