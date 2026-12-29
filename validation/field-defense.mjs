import assert from 'node:assert/strict'
export const defenseSuites=['shorttorch','foodresume','nativehunt','cachepause','feedfull','carryore','allyheal','nightpair','greenrelief','fallen','cavearmor','redress']
export async function defense(suite,{send,wait,inspect,check,record,lines}){
  const run=body=>send(body.trim().replace(/\s*\n\s*/g,' '))
  const full='for _,k in ipairs({"spear","axe","pickaxe","shovel","livinglog","redgem","bluegem","gears","nightmarefuel","purplegem","twigs","flint","cutgrass","log","torch"}) do Q:give(b,k,k=="cutgrass" and 3 or nil) end; assert(b.inst.components.inventory:IsFull(),"CF_TEST_FAIL inventory empty slots")'
  const pair='Q:order("stop");local a,b=Q.g.lin,Q.g.man;Q.g.mode="radio";a.inst.Transform:SetPosition(Q.pos:Get());b.inst.Transform:SetPosition(Q.pos.x+1.5,0,Q.pos.z);a.paused=false;b.paused=false;a.next=math.huge;b.next=math.huge;a.action="wait";b.action="wait";'
  const one='Q:order("lin");Q:order("stop");local a=Q.g.lin;local i=a.inst;i.Transform:SetPosition(Q.pos:Get());local inv=i.components.inventory;local M=require("campfire_missions");local S=require("campfire_survival");'
  if(suite==='shorttorch'){
    run(one+`
      local torch=Q:give(a,"torch");torch.components.fueled:SetPercent(.16)
      Q:give(a,"carrot",5);Q:drop("twigs",-4,1,6);Q:drop("cutgrass",-2,4,6);
      TheWorld:PushEvent("ms_setclocksegs",{day=10,dusk=4,night=2});TheWorld:PushEvent("ms_setphase","dusk")
      i:DoTaskInTime(.6,function()a.paused=false;M.start(a,{goal="soup",qty=10,directed=true,deliver=true,destination="owner"})end);
      TheSim:SetTimeScale(3)
    `)
    await wait(/NIGHT_PLAN\s+lin/,16000)
    await wait(/RESUME\s+lin\s+soup/,18000)
    const r=await inspect()
    assert(!lines.some(l=>l.includes('DARK_DAMAGE')))
    assert(r.lin.target===10&&r.lin.job==='soup')
    record('torch',r)
    console.log('PASS 黄昏将残余火把按秒计算，补足草和树枝后继续十份肉汤')
  }else if(suite==='foodresume'){
    run(one+`
      M.start(a,{goal="soup",qty=10,directed=true,deliver=true,destination="owner",text="做十份肉汤给我"})
      a.job.produced=2;a.job.delivered=2;a.suspended={job=a.job,task=a.task,action="mission"}
      M.start(a,{goal="food",qty=4});a.job.emergency=true;a.paused=false
      Q:give(a,"carrot",4);i.components.hunger:SetCurrent(54);a.pocketAt=math.huge;M.step(a)
      print("CF_TEST_AFTER_FOOD",a.job and a.job.goal,a.job and a.job.target,a.job and a.job.delivered,i.cf_orderFood)
    `)
    await wait(/DETOUR_DONE\s+lin\s+food/,12000)
    await wait(/CF_TEST_AFTER_FOOD\s+soup\s+10\s+2\s+bonestew/,9000)
    console.log('PASS 保命采集先结算时仍能恢复委托，原来已交两份的记录保持')
  }else if(suite==='nativehunt'){
    run(one+`
      Q:give(a,"spear");inv:Equip(Q:give(a,"armorwood"));Q:give(a,"cutgrass",9);Q:give(a,"twigs",7);Q:give(a,"log",3);Q:give(a,"flint",6);Q:give(a,"carrot",12);Q:give(a,"torch");
      S.built(a,"science",Q:drop("researchlab",3,2));S.built(a,"pot",Q:drop("cookpot",-3,-2));
      a.action="wait";a.next=math.huge;a.paused=false;TheSim:SetTimeScale(9);
      i:DoTaskInTime(4,function()print("CF_TEST_GAMEHUNT",#AllPlayers,i.cf_tracking,i.components.areaaware:GetCurrentArea()~=nil)end)
    `)
    await wait(/CF_TEST_GAMEHUNT\s+0\s+true\s+true/,9000)
    await wait(/HUNT_TRAIL\s+\d+/,120000)
    run('local a=Q.g.lin;require("campfire_missions").start(a,{goal="soup",qty=1,directed=true,deliver=true,destination="owner",method="huntFood"});TheSim:SetTimeScale(6)')
    await wait(/FIELD_TRACK\s+campfire_lin/,26000)
    await wait(/TRACK_PRINT\s+lin\s+[2-9]/,22000)
    await wait(/HUNT_NEAR\s+lin|TRACK_RISK\s+lin/,44000)
    assert(lines.filter(l=>l.includes('] FIELD_TRACK')).length>1)
    record('tracks',await inspect())
    console.log('PASS 使用自然冷却并经真实交互连续跟踪痕迹，真人席位0',lines.some(l=>l.includes('TRACK_RISK'))?'遇到爪印及时放弃':'原生追踪抵达猎物区域')
  }else if(suite==='cachepause'){
    run(one+`
      local d=require("campfire_delivery");local box=Q:drop("treasurechest",3,-1);
      S.built(a,"chest",box);M.start(a,{goal="gold",qty=20,directed=true,deliver=true,destination="chest"});
      Q:give(a,"goldnugget",20);a.job.unloading=true;i.Transform:SetPosition(Q.pos.x-13,0,Q.pos.z);
      a.unloadDest=box;a.unloadUntil=GetTime()-5;a.unloadBest=1;a.lastDispatchStep=GetTime()-18;a.paused=false;
      TheSim:SetTimeScale(4);print("CF_TEST_PAUSE",inv:Has("goldnugget",20))
    `)
    await wait(/RECEIPT\s+lin\s+goldnugget\s+20\s+20\s+0/,20000)
    const f=await inspect()
    assert(!f.lin.bag.goldnugget&&!f.drops.goldnugget)
    record('resume',f)
    console.log('PASS 绕路觅食后回箱交20金，无脚边回退')
  }else if(suite==='feedfull'){
    run(pair+full+';Q:give(a,"meatballs",2);a.inst.components.hunger:SetCurrent(120);b.inst.components.hunger:SetCurrent(7);print("CF_TEST_FEED",require("campfire_missions").aid(a),b.inst.components.inventory:IsFull(),math.floor(b.inst.components.hunger.current))')
    await wait(/FED\s+campfire_lin\s+campfire_man\s+meatballs/,9000)
    await wait(/CF_TEST_FEED\s+true\s+true\s+69/,5000)
    const s=await inspect()
    assert(s.lin.bag.meatballs===1&&s.man.bag.bluegem&&s.man.bag.gears&&s.man.bag.livinglog&&s.man.bag.purplegem&&!s.man.bag.meatballs)
    record('fed',s)
    console.log('PASS 满包饥饿时近身分吃一份肉丸，保留15格原物，扣除林野一份食物')
  }else if(suite==='carryore'){
    run(pair+full+';require("campfire_journey").begin(Q.g);require("campfire_missions").start(b,{goal="shadow",project=true});a.action="stay";a.next=math.huge;TheSim:SetTimeScale(2)')
    await wait(/DIVIDE_LOAD\s+man\s+lin\s+gears/,10000)
    record('ore',await check('搭档当面代拿齿轮，四本材料仍在小满身上',s=>s.lin.bag.gears===1&&!s.man.bag.gears&&s.man.bag.livinglog===1&&s.man.bag.purplegem===1&&s.man.bag.nightmarefuel===1,8))
  }else if(suite==='allyheal'){
    run(pair+'Q:give(a,"spidergland",2);b.inst.components.health:SetCurrentHealth(45);require("campfire_missions").aid(a)')
    await wait(/CARE\s+lin\s+man\s+8/,8000)
    record('aid',await check('走近后用自己的腺体给受伤搭档治疗',s=>s.man.hp>=53&&s.lin.bag.spidergland===1,7))
  }else if(suite==='nightpair'){
    run(one+`
      Q:give(a,"carrot",5);Q:give(a,"torch");Q:give(a,"spear");
      local coat=Q:give(a,"armorwood");coat.components.armor:SetCondition(coat.components.armor.maxcondition*.55);inv:Equip(coat);
      Q:give(a,"cutgrass",6);Q:give(a,"twigs",4);Q:give(a,"flint",5);Q:give(a,"axe");
      i.components.sanity:SetPercent(.07);a.paused=false;a.action="wait";a.next=math.huge;Q.dead=0;
      TheWorld:PushEvent("ms_setclocksegs",{day=1,dusk=14,night=1});TheWorld:PushEvent("ms_setphase","dusk");
      for k=-1,1,2 do local e=Q:animal("terrorbeak",k*5,3);e.entity:SetCanSleep(false);
        e:ListenForEvent("death",function(v,d)if d and d.afflicter==i then Q.dead=Q.dead+1;print("CF_TEST_PAIR_DEATH",Q.dead,math.floor(i.components.health.currenthealth)) end end);
        e.components.combat:SuggestTarget(i) end;i:DoPeriodicTask(3,function()local p=i:GetPosition();local f=a.lootSpot;print("CF_PAIR_STATE",math.floor(GetTime()),math.floor(i.components.sanity.current),i.components.sanity:IsCrazy(),i.sg.currentstate.name,a.prey and a.prey.GUID or "-",a.hazard and 1 or 0,f and math.floor(math.sqrt((f.x-p.x)^2+(f.z-p.z)^2)) or -1,a.stage or "-") end);TheSim:SetTimeScale(5)
    `)
    await wait(/CF_TEST_PAIR_DEATH\s+2/,44000)
    await wait(/LOOT\s+lin\s+nightmarefuel/,18000)
    const s=await inspect()
    const injury=lines.filter(l=>/HURT\s+lin\s+terrorbeak/.test(l)).length
    assert(!s.lin.down&&s.lin.bag.nightmarefuel>=1)
    record('pair',s)
    console.log('PASS 55%木甲单人面对两只预置尖喙，核实两次本人击杀和掉落，受击',injury,'次，剩余',s.lin.hp,'生命')
  }else if(suite==='greenrelief'){
    run(one+`
      local f=Q:drop("firepit",1,0);S.built(a,"camp",f);f.components.fueled:DoDelta(900);
      Q:give(a,"meat");Q:give(a,"green_cap",2);Q:give(a,"cutgrass",4);Q:give(a,"log",4);Q:give(a,"twigs",4)
      i.components.sanity:SetPercent(.24);i.components.hunger:SetCurrent(105);a.paused=false;a.action="wait";a.next=math.huge;TheSim:SetTimeScale(3)
    `)
    await wait(/ROAST\s+lin\s+green_cap_cooked/,12000)
    await wait(/CALM_FOOD\s+campfire_lin\s+green_cap_cooked/,12000)
    record('caps',await check('先把绿蘑菇烤熟再吃，保留大肉，复核精神变化',s=>s.lin.bag.meat===1&&s.lin.mind>=60&&!s.lin.bag.green_cap,10))
  }else if(suite==='fallen'){
    run(pair+`
      local i=b.inst;i.components.sanity:SetPercent(.05);local e=Q:animal("terrorbeak",5,1);
      e.entity:SetCanSleep(false);e.components.combat:SuggestTarget(i);
      assert(e.components.combat.target==i,"CF_TEST_FAIL missing aggro")
      i.components.health:DoDelta(-900,false,"simulation");
      print("CF_TEST_FALLEN",i.cf.down,i:HasTag("notarget"),e.components.combat.target==nil);
      Q:give(a,"reviver");a.next=0;TheSim:SetTimeScale(3)
    `)
    await wait(/CF_TEST_FALLEN\s+true\s+true\s+true/,7000)
    await wait(/RESCUE_OK\s+lin\s+man|已使用救赎之心救助队友/,24000)
    run('local i=Q.g.man.inst;i:DoTaskInTime(12,function() print("CF_TEST_REVIVED",i.cf.down,i:HasTag("notarget"),math.floor(i.components.health.currenthealth),Q.vitals.count(Q.g.lin.inst,"reviver")) end)')
    await wait(/CF_TEST_REVIVED\s+false\s+false\s+[1-9]\d*\s+0/,12000)
    record('restored',await inspect())
    console.log('PASS 倒地时丢失旧仇恨，救起后恢复正常可被攻击状态，原地观察12秒')
  }else if(suite==='cavearmor'){
    run(one+`
      Q:give(a,"lantern");Q:give(a,"spear");Q:give(a,"pickaxe");Q:give(a,"cutgrass",14);Q:give(a,"twigs",5);Q:give(a,"log",12);Q:give(a,"carrot",4);
      local old=Q:give(a,"armorwood");old.components.armor:SetCondition(old.components.armor.maxcondition*.55);inv:Equip(old);
      S.built(a,"lab",Q:drop("researchlab2",-3,1));local R=require("campfire_research");
      i.cf.learned.armorwood=true;M.start(a,{goal="descend",project=true});a.paused=true;
      print("CF_TEST_CAVE_KIT",R.packed(a)==true);M.packTravel(a);print("CF_TEST_REPLACED",R.packed(a)==true)
    `)
    await wait(/CF_TEST_CAVE_KIT\s+false/,8000)
    await wait(/PACK_SUIT\s+lin/,9000)
    await wait(/CF_TEST_REPLACED\s+true/,9000)
    record('suit',await inspect())
    console.log('PASS 单人下洞前用实物补齐备用木甲再检查出发条件')
  }else if(suite==='redress'){
    run(one+`
      inv:Equip(Q:give(a,"armorwood"));Q:give(a,"cutgrass",18);Q:give(a,"log",10);Q:give(a,"twigs",4);Q:give(a,"carrot",4)
      S.built(a,"science",Q:drop("researchlab",-3,1));local pit=Q:drop("firepit",1,0);S.built(a,"camp",pit);pit.components.fueled:DoDelta(800)
      i.components.health:SetCurrentHealth(73);i.components.hunger:SetCurrent(128);a.paused=false;M.start(a,{goal="heal",project=true});
      TheWorld:PushEvent("ms_setclocksegs",{day=1,dusk=10,night=5});TheWorld:PushEvent("ms_setphase","dusk");TheSim:SetTimeScale(4)
    `)
    await wait(/REST_START\s+lin/,18000)
    record('recover',await check('重伤且有食物，在黄昏守火睡觉恢复',s=>s.lin.hp>84&&s.lin.hunger<114,12))
  }
}
