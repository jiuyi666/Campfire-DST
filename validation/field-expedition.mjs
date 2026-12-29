import assert from 'node:assert/strict'
export const expeditionSuites=['greensnack','torchsupply','handspace','travelspace','firesiege','lowfire','litaxe','saveplace','sidearm','longtrip','lightmeter','campmind','sparespear','gemsource']
export async function tripCheck(suite,{send,wait,check,inspect,record,lines}){
  const run=s=>send(s.trim().replace(/\s*\n\s*/g,' '))
  const base='Q:order("lin");Q:order("stop");local a=Q.g.lin;local i=a.inst;i.Transform:SetPosition(Q.pos:Get());local inv=i.components.inventory;local M=require("campfire_missions");local S=require("campfire_survival");local V=require("campfire_vitals");local R=require("campfire_research");'
  if(suite==='greensnack'){
    run(base+`
      local f=Q:drop("firepit",0,0);S.built(a,"camp",f);f.components.fueled:DoDelta(999)
      local d=FindWalkableOffset(Q.pos,0,73,44,true,true);assert(d)
      local p=Q.pos+d;i.Transform:SetPosition(p:Get())
      local carrot=SpawnPrefab("carrot");carrot.Transform:SetPosition(p:Get())
      Q:give(a,"green_cap");i.components.sanity:SetPercent(.37);i.cf.spirit=i.components.sanity.current
      i.components.hunger:SetCurrent(22);i.cf.temperature=19
      print("CF_TEST_CALORIES",V.mustCook(i)==nil,V.mustCook(i,true)==nil,math.floor(math.sqrt(i:GetDistanceSqToInst(f))))
      a.paused=false;a.retryModel=math.huge;M.start(a,{goal="food",qty=1})
      TheSim:SetTimeScale(3)
    `)
    await wait(/CF_TEST_CALORIES\s+true\s+true\s+7\d/)
    await wait(/ATE\s+campfire_lin\s+carrot/,10000)
    record('food',await check('先吃脚边的胡萝卜，不为一朵不充饥的烤绿蘑菇空跑回家',s=>s.lin.bag.green_cap===1&&s.lin.hunger>=30&&s.lin.distance>45,6))
  }else if(suite==='torchsupply'){
    run(base+`
      TheWorld:PushEvent("ms_setseason","spring")
      TheWorld:PushEvent("ms_setclocksegs",{day=6,dusk=4,night=6});TheWorld:PushEvent("ms_setphase","dusk")
      Q.crate=Q:drop("treasurechest",1,0);S.built(a,"chest",Q.crate);Q.crate.components.container:GiveItem(SpawnPrefab("torch"))
      Q:give(a,"torch");Q:give(a,"cutgrass",7);Q:give(a,"twigs",7)
      Q:give(a,"flint",6);Q:give(a,"carrot",4);Q:give(a,"spear");Q:give(a,"redgem")
      Q:give(a,"axe");Q:give(a,"pickaxe");Q:give(a,"heatrock");Q:give(a,"log",6)
      i.components.hunger:SetCurrent(115);i.cf.temperature=26
    `)
    await check('进入春季黄昏，背包只有一支火把',s=>s.phase==='dusk'&&s.season==='spring'&&s.lin.bag.torch===1,9)
    run(base.replace('Q:order("lin");Q:order("stop");','')+`
      a.paused=false;a.retryModel=math.huge;a.next=math.huge
      M.start(a,{goal="purple",project=true});a.job.fetchGem=true;a.retry=GetTime()+60
      local P=require("campfire_pack")
      i:DoPeriodicTask(.75,function()
        if a.job and a.job.goal=="purple" then P.step(a,7,nil,true) end
      end)
      TheSim:SetTimeScale(3)
    `)
    await wait(/WITHDRAW\s+lin\s+torch\s+1/,11000)
    const first=await inspect()
    record('held',await check('补给取用已存火把，十五游戏秒后保留两支，不反复制作',s=>s.time>first.time+15&&s.lin.bag.torch===2&&s.lin.bag.grass===7&&s.lin.bag.twigs===7,18))
    assert(!lines.some(l=>/STOW\s+lin\s+torch|SECURE_LIGHT\s+lin|NIGHT_PLAN\s+lin/.test(l)))
    send('local _,n=Q.crate.components.container:Has("torch",1);print("CF_TEST_LIGHT_COUNT",n)')
    await wait(/CF_TEST_LIGHT_COUNT\s+0/)
  }else if(suite==='handspace'){
    run(base+`
      inv:Equip(Q:give(a,"armorwood"));Q:give(a,"spear").components.finiteuses:SetUses(61)
      Q:give(a,"livinglog",3);Q:give(a,"nightmarefuel",7);Q:give(a,"twigs",6);Q:give(a,"log",3)
      Q:give(a,"pickaxe");Q:give(a,"axe");Q:give(a,"cutgrass",4);Q:give(a,"shovel");Q:give(a,"flint",4)
      Q:give(a,"redgem");Q:give(a,"carrot",4);Q:give(a,"heatrock");Q:give(a,"torch");Q:give(a,"lantern")
      while not inv:IsFull() do Q:give(a,"lantern") end
      M.start(a,{goal="shadow",directed=true})
      assert(require("campfire_pack").step(a,1,{purplegem=true},true),"CF_TEST_FAIL cannot hold spear")
      local w=inv:GetEquippedItem(EQUIPSLOTS.HANDS)
      local b=V.bag(i)
      print("CF_TEST_WIELD",w and w.prefab,b.spear,b.spear_uses,b.wearing_spear,V.count(i,"spear"),not inv:IsFull())
      Q:give(a,"bluegem");print("CF_TEST_GEM",V.count(i,"bluegem"),V.count(i,"redgem"),V.count(i,"livinglog"),V.count(i,"nightmarefuel"))
    `)
    await wait(/CF_TEST_WIELD\s+spear\s+1\s+61\s+1\s+1\s+true/)
    await wait(/CF_TEST_GEM\s+1\s+1\s+3\s+7/)
    run('Q:order("stop");Q:load();local i=Q.g.lin.inst;local v=Q.vitals;local held=i.components.inventory:GetEquippedItem(EQUIPSLOTS.HANDS);print("CF_TEST_RELOAD_HAND",held and held.prefab,v.count(i,"spear"),v.bag(i).spear_uses);assert(v.light(i));print("CF_TEST_SWITCH",v.count(i,"spear"),v.bag(i).spear_uses,i.components.inventory:GetEquippedItem(EQUIPSLOTS.HANDS).prefab)')
    await wait(/CF_TEST_RELOAD_HAND\s+spear\s+1\s+61/)
    await wait(/CF_TEST_SWITCH\s+1\s+61\s+lantern/)
    record('switch',await check('最后一格放蓝宝石，重载和换灯后矛只有一把且耐久不变',s=>s.lin.bag.spear===1&&s.lin.bag.spear_uses===61&&s.lin.bag.bluegem===1,5))
  }else if(suite==='travelspace'){
    run(base+`
      Q.lock=Q:drop("treasurechest",1,0);S.built(a,"chest",Q.lock)
      local J=require("campfire_journey");J.begin(Q.g)
      inv:Equip(Q:give(a,"armorwood"));inv:Equip(Q:give(a,"footballhat"))
      Q:give(a,"spear").components.finiteuses:SetUses(58);Q:give(a,"spear").components.finiteuses:SetUses(135)
      Q:give(a,"cutgrass",12);Q:give(a,"twigs",12);Q:give(a,"pickaxe");Q:give(a,"thulecite",4);Q:give(a,"nightmarefuel",4)
      Q:give(a,"torch");Q:give(a,"torch");Q:give(a,"heatrock");Q:give(a,"log",4);Q:give(a,"flint",4)
      while not inv:IsFull() do Q:give(a,"lantern") end
      M.start(a,{goal="crown",directed=true})
      assert(require("campfire_pack").step(a,1,nil,true),"CF_TEST_FAIL did not make room")
      local obj=Q.lock.components.container:FindItem(function(o) return o.prefab=="spear" end)
      local b=V.bag(i);print("CF_TEST_TRAVEL_ROOM",obj and obj.components.finiteuses:GetUses(),b.spear_uses,b.torch,b.thulecite,b.nightmarefuel,not inv:IsFull())
      Q:give(a,"meatballs",3);print("CF_TEST_RATIONS",V.count(i,"meatballs"),a.job.goal)
    `)
    await wait(/CF_TEST_TRAVEL_ROOM\s+58\s+135\s+2\s+4\s+4\s+true/,10000)
    await wait(/CF_TEST_RATIONS\s+3\s+crown/,8000)
    record('room',await check('满包远征只寄存低耐久长矛，火把、铥矿、燃料和路粮都在',s=>s.lin.bag.spear===1&&s.lin.bag.meatballs===3&&s.lin.bag.torch===2,6))
  }else if(suite==='litaxe'){
    // Late winter failure in p16both. No torch, spear or spare body armour.
    run(base.replace('Q:order("lin")','Q:order("man")').replace("Q.g.lin","Q.g.man")+`
      local old=Q:give(a,"armorwood");old.components.armor:SetCondition(old.components.armor.maxcondition*.47);inv:Equip(old)
      Q:give(a,"axe").components.finiteuses:SetUses(39);Q:give(a,"twigs",5);Q:give(a,"cutgrass")
      Q:give(a,"pinecone",3);i.components.hunger:SetCurrent(22)
      TheWorld:PushEvent("ms_setclocksegs",{day=1,dusk=1,night=14});TheWorld:PushEvent("ms_setphase","night")
      Q.f=Q:drop("firepit",1,0);S.built(a,"camp",Q.f);Q.f.components.fueled:DoDelta(700)
      S.built(a,"chest",Q:drop("treasurechest",-2,-1));S.built(a,"science",Q:drop("researchlab",1,3.6))
      a.paused=false;a.action="wait";a.retryModel=math.huge;a.next=math.huge;i.components.sanity:SetPercent(.02)
      Q.siege=Q:animal("terrorbeak",5,-1);Q.siege.components.combat:SuggestTarget(i)
      i:ListenForEvent("attacked",function(_,d)
        local t=d.attacker
        if t and t:IsValid() and t.components.combat then
          local r=a.duel or {}
          print("CF_TEST_DODGE",t.prefab,t.GUID,math.floor(t.components.health.currenthealth),
          math.floor(i:GetDistanceSqToInst(t)^.5*100),math.floor(i:GetDistanceSqToInst(Q.f)^.5*100),i.sg.currentstate.name,
          r.dodges or 0,r.hits or 0,i:GetPosition().x-Q.pos.x,i:GetPosition().z-Q.pos.z)
        end
      end)
      Q.hits=0;Q.siege:ListenForEvent("attacked",function(t,d) if d.attacker==i then Q.hits=Q.hits+1 end end)
      Q.siege:ListenForEvent("death",function(t,d)
        print("CF_TEST_FELL",d and d.afflicter==i,Q.hits)
      end)
      local p,dark,far=0,0,0
      i:DoPeriodicTask(.25,function()
        p=p+1
        if V.dark(i) then dark=dark+1 end
        far=math.max(far,i:GetDistanceSqToInst(Q.f))
        if p==188 then print("CF_TEST_AXE_GUARD",dark,math.floor(math.sqrt(far)*10),V.bag(i).axe_uses or 0,math.floor(i.components.health.currenthealth),TheWorld.state.phase) end
      end)
      TheSim:SetTimeScale(5)
    `)
    await wait(/SIDEARM\s+man\s+axe/,17000)
    const row=(await wait(/CF_TEST_AXE_GUARD/,23000)).trim().split(/\s+/).slice(-5)
    const [dark,far,uses,hp]=row.map(Number)
    assert(row.at(-1)==='night'&&hp>=85&&uses<39&&dark<18&&far<54,row.join(' '))
    assert(lines.some(l=>/CF_TEST_FELL\s+true\s+\d+/.test(l)), '未记录小满亲手击败目标')
    assert(!lines.some(l=>/\] (?:DOWN|DARK_DAMAGE)/.test(l)))
    record('sidearm',await inspect())
    console.log('PASS 夜间无火把与长矛，小满穿四成七木甲用斧反击尖喙，最远距离',far/10,'余血',hp)
  }else if(suite==='firesiege'||suite==='lowfire'){
    run(base+`
      inv:Equip(Q:give(a,"armorwood"));Q:give(a,"spear");Q:give(a,"log",4);Q:give(a,"twigs",1);${suite==='lowfire'?'i.components.hunger:SetCurrent(10);':'Q:give(a,"carrot",4);'}
      TheWorld:PushEvent("ms_setclocksegs",{day=1,dusk=1,night=14});TheWorld:PushEvent("ms_setphase","night")
      Q.f=Q:drop("firepit",1,0);S.built(a,"camp",Q.f);Q.f.components.fueled:DoDelta(700)
      a.paused=false;a.action="wait";a.retryModel=math.huge;a.next=math.huge;i.components.sanity:SetPercent(.04)
      Q.siege=Q:animal("terrorbeak",6,-1);Q.siege.components.combat:SuggestTarget(i)
      local p=0;local dark,far=0,0;i:DoPeriodicTask(.3,function() p=p+1
        if V.dark(i) then dark=dark+1 end;far=math.max(far,i:GetDistanceSqToInst(Q.f))
        if p==128 then print("CF_TEST_CIRCLE",dark,math.floor(math.sqrt(far)*10),V.bag(i).spear_uses,math.floor(i.components.health.currenthealth),TheWorld.state.phase) end
      end);TheSim:SetTimeScale(4)
    `)
    await wait(/HOLD_LIGHT\s+lin/,21000)
    const row=(await wait(/CF_TEST_CIRCLE/,24000)).trim().split(/\s+/).slice(-5)
    const [dark,far,hits,hp]=row.map(Number)
    assert(row.at(-1)==='night'&&dark<12&&far<54&&hits<150&&hp>80,row.join(' '))
    assert(!lines.some(l=>l.includes('] DARK_DAMAGE')))
    record('nightguard',await inspect())
    console.log('PASS 手边没有火把，用真火坑照明抵御尖喙，最远距离',far/10,'长矛剩余',hits,'生命',hp)
  }else if(suite==='saveplace'){
    run(base+`
      local d=FindWalkableOffset(Q.pos,0,43,40,true,true);assert(d);Q.site=Q.pos+d
      i.Transform:SetPosition(Q.site:Get());Q:give(a,"purplegem",3);Q:give(a,"pickaxe").components.finiteuses:SetUses(24)
      Q:load();local b=Q.g.lin;local restored=b.inst;restored:DoTaskInTime(2,function()
          print("CF_TEST_WORKSITE",restored:GetPosition():DistSq(Q.site)<.05,V.count(restored,"purplegem"),V.bag(restored).pickaxe_uses,not restored:IsNear(Q.owner,32))
      end)
    `)
    await wait(/CF_TEST_WORKSITE\s+true\s+3\s+24\s+true/,11000)
    record('restored',await inspect())
    console.log('PASS 同一层保存并重载后仍在远处原工作点，背包和工具耐久不变')
  }else if(suite==='sidearm'){
    run(base+`
      inv:Equip(Q:give(a,"armorwood"));Q:give(a,"spear").components.finiteuses:SetUses(1);Q:give(a,"axe");
      Q:give(a,"torch");Q:give(a,"carrot",6);i.components.sanity:SetPercent(.05);
      TheWorld:PushEvent("ms_setclocksegs",{day=1,dusk=14,night=1});TheWorld:PushEvent("ms_setphase","dusk");
      local e=Q:animal("terrorbeak",5,-1);e.components.combat:SuggestTarget(i);
      e:ListenForEvent("death",function(_,d) if d and d.afflicter==i then print("CF_TEST_TOOL_DEATH",V.bag(i).axe_uses) end end)
      a.paused=false;a.action="wait";a.next=math.huge;TheSim:SetTimeScale(5)
    `)
    await wait(/SIDEARM\s+lin\s+axe/,18000)
    await wait(/CF_TEST_TOOL_DEATH/,28000)
    const s=await inspect()
    assert(!s.lin.down&&!s.lin.bag.spear&&s.lin.bag.axe_uses<100)
    record('sidearm',s)
    console.log('PASS 长矛最后一击后用斧头接着自卫，真实消耗斧头耐久并击败尖喙')
  }else if(suite==='lightmeter'||suite==='campmind'){
    run(base+`
      Q:give(a,"carrot",6);i.components.sanity:SetPercent(.95);
      TheWorld:PushEvent("ms_setclocksegs",{day=1,dusk=1,night=14});TheWorld:PushEvent("ms_setphase","night");
      a.paused=false;a.action="wait";a.next=math.huge;
    `+(suite==='lightmeter'?'Q:give(a,"lantern");V.light(i);':'local f=Q:drop("firepit",1,0);Q.f=f;S.built(a,"camp",f);f.components.fueled:DoDelta(900);')+`
      local p=0;i:DoPeriodicTask(3,function() p=p+1;local lamp=inv:GetEquippedItem(EQUIPSLOTS.HANDS)
        local t=lamp and lamp._light
        print("CF_TEST_LUX",p,math.floor(i.LightWatcher:GetLightValue()*1000),math.floor(i.components.sanity.rate*1000),math.floor(i.components.sanity.current),i.cf.torch,t and t.entity:IsAwake(),V.dark(i))
      end)
      TheSim:SetTimeScale(4)
    `)
    await wait(/CF_TEST_LUX\s+12\s/,22000)
    const samples=lines.filter(l=>l.includes('CF_TEST_LUX')).map(l=>l.trim().split(/\s+/))
    const clean=samples.filter(row=>Number(row[2])>=3&&Number(row[2])<=12)
    const s=await inspect()
    assert(clean.length>=9&&s.lin.hp===175)
    assert(!lines.some(l=>l.includes('DARK_DAMAGE')))
    record('lit',s)
    console.log('LUX',suite,JSON.stringify(clean.map(x=>x.slice(2,9))))
    assert(clean.every(row=>Number(row[3])>=100||Number(row[4])>-200),'照明正常时不应按全黑扣精神')
    run('local i=Q.g.lin.inst;Q.g.lin.paused=true;local f=Q.f or i.components.inventory:GetEquippedItem(EQUIPSLOTS.HANDS);f.components.fueled:DoDelta(-999999);i:DoTaskInTime(4,function()print("CF_TEST_DIM",math.floor(i.components.sanity.rate*1000),Q.vitals.dark(i))end)')
    const dim=await wait(/CF_TEST_DIM\s+-\d+\s+true/,8500)
    assert(Number(dim.trim().split(/\s+/).at(-2))<-700,'熄灭后应恢复黑暗惩罚')
    console.log('PASS 实耗燃料，灭火/灯空后实测黑暗惩罚恢复')
  }else if(suite==='longtrip'||suite==='sparespear'){
    run(base+`
      S.built(a,"lab",Q:drop("researchlab2",-3,1));S.built(a,"magic",Q:drop("researchlab4",3,1));local J=require("campfire_journey");J.begin(Q.g)
      Q:give(a,"livinglog",3);Q:give(a,"nightmarefuel",7);Q:give(a,"purplegem");local C=require("campfire_craft")
      local function build(n)
        if C.execute(a,"shadow",true) then return end
        assert(n>0,"CF_TEST_FAIL no legal site for fourth tier")
        i:DoTaskInTime(.35,function() build(n-1) end)
      end
      build(35);
      local old=Q:give(a,"armorwood");old.components.armor:SetCondition(old.components.armor.maxcondition*.65);inv:Equip(old)
      Q:give(a,"spear").components.finiteuses:SetUses(17);Q:give(a,"lantern");Q:give(a,"pickaxe");Q:give(a,"log",12);Q:give(a,"flint",6);Q:give(a,"cutgrass",18);Q:give(a,"twigs",10);Q:give(a,"carrot",5);
      i.cf.learned.spear=true;i.cf.learned.armorwood=true;TheSim:SetTimeScale(3)
    `)
    await wait(/TECH_COST\s+lin\s+researchlab3/,13000)
    if(suite==='sparespear'){
      run('local a=Q.g.lin;require("campfire_missions").start(a,{goal="livewood",project=true});a.paused=false;a.reviewAt=math.huge')
      await wait(/SPARE_SPEAR\s+lin\s+167/,12000)
      await wait(/RESUME\s+lin\s+livewood/,5000)
      console.log('PASS 武器耐久不足提前制作备用长矛，再返回原项目')
    }else{
      run('local a=Q.g.lin;local i=a.inst;local V=Q.vitals;local M=require("campfire_missions");local R=require("campfire_research");'+`
        a.paused=false;M.start(a,{goal="descend",project=true});a.action="wait";a.next=math.huge;a.reviewAt=math.huge;a.weaponAfter=math.huge;assert(not R.packed(a),"CF_TEST_FAIL old gear")
        local n=0;i:DoPeriodicTask(1,function() if n>12 then return end;n=n+1;if R.packed(a) then print("CF_TEST_DEEP_READY",V.bag(i).spear_uses,V.count(i,"armorwood"));n=13;return end;M.packTravel(a)end)
      `)
      await wait(/PACK_SUIT\s+lin/,11000)
      await wait(/PACK_WEAPON\s+lin\s+167/,11000)
      await wait(/CF_TEST_DEEP_READY\s+167\s+1/,11000)
      const r=await inspect()
      assert(r.lin.bag.spear===2&&(r.lin.bag.log||0)===4&&r.lin.bag.grass<=9)
      record('provisions',r)
      console.log('PASS 四本后为深洞实际多备甲和长矛，包里共167次长矛攻击')
    }
  }else if(suite==='gemsource'){
    run(base+`
      S.built(a,"lab",Q:drop("researchlab2",-3,1));S.built(a,"magic",Q:drop("researchlab4",3,1))
      Q:give(a,"livinglog",3);Q:give(a,"nightmarefuel",7);Q:give(a,"bluegem");Q:give(a,"spear");Q:give(a,"torch");Q:give(a,"carrot",6);Q:give(a,"twigs",6);Q:give(a,"cutgrass",7);Q:give(a,"flint",4)
      inv:Equip(Q:give(a,"armorwood"));inv:Equip(Q:give(a,"footballhat"))
      Q:animal("bishop",16,2);M.start(a,{goal="shadow",directed=true});M.reconsider(a,"bishop");a.paused=false;TheSim:SetTimeScale(5)
    `)
    await wait(/PREY\s+lin\s+bishop/,36000)
    await wait(/LOOT\s+lin\s+purplegem/,12000)
    await wait(/TECH_COST\s+lin\s+researchlab3/,24000)
    const s=await inspect()
    assert(s.camp.shadow&&!s.lin.down&&s.lin.bag.bluegem===1)
    record('bishop',s)
    console.log('PASS 红宝石缺货时打原生发条主教拿实物紫宝石，造四本并保留蓝宝石')
  }
}
