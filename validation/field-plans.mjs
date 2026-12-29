// Controlled tests from recorded failures, never scored as expeditions.
import assert from 'node:assert/strict'
export const planSuites=['lastbunny','patcharmor','guardmind','mindrest','choosepath','returnplan']
export async function checkPlans(suite,{send,wait,check,record,inspect,lines}){
  const hold='Q:order("lin");Q:order("stop");local a=Q.g.lin;local i=a.inst;local inv=i.components.inventory;local M=require("campfire_missions");local S=require("campfire_survival");'
  const setup='S.built(a,"science",Q:drop("researchlab",-4,0));S.built(a,"lab",Q:drop("researchlab2",4,0));S.built(a,"chest",Q:drop("treasurechest",0,-4));'
  const run=code=>send(hold+setup+code.trim().replace(/\s*\n\s*/g,' '))
  if(suite==='lastbunny'){
    run(`
      Q:give(a,"tophat");Q:give(a,"log",16);for q=1,3 do Q:give(a,"rabbit") end
      Q:give(a,"carrot",2);Q:give(a,"twigs",4);Q:give(a,"cutgrass",4);Q:give(a,"torch");Q:give(a,"monstermeat",5);Q:give(a,"petals",5);
      Q:give(a,"axe");Q:give(a,"pickaxe");Q:give(a,"spear");Q:give(a,"flint",15);
      assert(inv:IsFull(),"CF_TEST_FAIL full inventory before hat")
      local chest=S.store(Q.g);assert(chest.components.container:GiveItem(SpawnPrefab("rabbit")),"CF_TEST_FAIL fourth rabbit")
      i.components.sanity:SetPercent(.45);a.paused=false;M.start(a,{goal="magic",project=true,directed=true});TheSim:SetTimeScale(4)
    `)
    await wait(/WEAR_TOPHAT\s+lin/,17000)
    await wait(/WITHDRAW\s+lin\s+rabbit\s+1/,19000)
    await wait(/TECH_COST\s+lin\s+researchlab4\s+log=16,rabbit=4,tophat=1/,23000)
    record('receipt',await check('满包戴礼帽腾格，取第4只兔子，三本实际消耗穿戴中的礼帽一次',s=>s.camp.magic&&!s.lin.bag.tophat&&!s.lin.bag.rabbit,9))
  }else if(suite==='patcharmor'){
    run(`
      require("campfire_journey").begin(Q.g);Q:give(a,"cutgrass",12);Q:give(a,"log",13);Q:give(a,"twigs",6);Q:give(a,"flint",5);Q:give(a,"spear");Q:give(a,"carrot",5);
      local old=Q:give(a,"armorwood");old.components.armor:SetCondition(old.components.armor.maxcondition*.12);inv:Equip(old);
      i.cf.learned.armorwood=true;i.components.sanity:SetPercent(.55);a.paused=false;M.start(a,{goal="shadow",project=true});
      a.reviewAt=math.huge;TheSim:SetTimeScale(2)
    `)
    await wait(/ARMOR_RESERVE\s+lin\s+wear/,13000)
    await wait(/RESUME\s+lin\s+shadow/,13000)
    const r=await check('真木甲替换低耐久木甲，消耗原木和草并恢复四本项目',s=>s.lin.bag.armor_pct===100&&s.lin.job==='shadow',8)
    assert((r.lin.bag.log||0)<=5&&(r.lin.bag.grass||0)<=6)
    record('replacement',r)
  }else if(suite==='guardmind'){
    run(`
      Q:give(a,"spear");inv:Equip(Q:give(a,"armorwood"));inv:Equip(Q:give(a,"footballhat"));Q:give(a,"carrot",5);Q:give(a,"torch");
      Q:give(a,"cutgrass",6);Q:give(a,"twigs",5);Q:give(a,"log",4);
      TheWorld:PushEvent("ms_setclocksegs",{day=1,dusk=14,night=1});TheWorld:PushEvent("ms_setphase","dusk");
      i.components.sanity:SetPercent(.04);a.paused=false;a.action="wait";a.next=math.huge;TheSim:SetTimeScale(5);
    `)
    await wait(/SANITY_ENCOUNTER\s+campfire_lin/,55000)
    await wait(/INTERCEPT\s+lin\s+(crawlinghorror|terrorbeak)\s+free/,35000)
    await wait(/PREY\s+lin\s+(crawlinghorror|terrorbeak)/,42000)
    await wait(/LOOT\s+lin\s+nightmarefuel/,25000)
    const state=await inspect()
    assert(!state.lin.down&&state.lin.bag.nightmarefuel>=1)
    record('guard',state)
    console.log('PASS 没接战斗或材料任务时，自己防御原生暗影怪，杀死后捡到燃料')
  }else if(suite==='mindrest'){
    run(`
      local f=Q:drop("firepit",1,1);f.components.fueled:DoDelta(900);S.built(a,"camp",f)
      Q:give(a,"cutgrass",12);Q:give(a,"twigs",4);Q:give(a,"log",4);i.components.sanity:SetPercent(.32)
      TheWorld:PushEvent("ms_setclocksegs",{day=5,dusk=3,night=8});TheWorld:PushEvent("ms_setphase","night")
      a.paused=false;a.action="wait";a.next=math.huge;TheSim:SetTimeScale(4)
    `)
    await wait(/REST_START\s+lin/,18000)
    record('rest',await check('满血但精神低时主动用草席，实际消耗饱食来恢复精神',s=>s.lin.hp===175&&s.lin.hunger<132&&s.lin.mind>=58,18))
  }else if(suite==='choosepath'){
    run(`
      S.built(a,"magic",Q:drop("researchlab4",0,4));require("campfire_journey").begin(Q.g);
      Q:give(a,"axe");Q:give(a,"shovel");Q:give(a,"spear");inv:Equip(Q:give(a,"armorwood"));Q:give(a,"twigs",5);
      Q:give(a,"carrot",6);Q:give(a,"cutgrass",6);Q:give(a,"flint",5);Q:give(a,"torch");
      for q=1,5 do Q:drop("flower_evil",8,q) end;Q:drop("livingtree",15,-6)
      M.start(a,{goal="shadow",project=true});a.paused=false;
      M.reconsider(a,"flowers");TheSim:SetTimeScale(3)
    `)
    await wait(/PLAN_ROUTE\s+lin\s+shadow\s+flowers/,8000)
    await wait(/GATHER\s+lin\s+flower_evil/,10000)
    await wait(/(?:MADE\s+lin\s+nightmarefuel|PRESERVE_FUEL\s+lin)/,22000)
    assert(!lines.slice(0,lines.findIndex(l=>l.includes('flower_evil'))).some(l=>/WORK_LOOT\s+lin\s+livingtree/.test(l)))
    record('source',await inspect())
    console.log('PASS 在缺活木时改走采花路线，先实际精炼燃料，四本目标保持')
  }else if(suite==='returnplan'){
    run(`
      local P=require("campfire_plans");require("campfire_journey").begin(Q.g);M.start(a,{goal="shadow",project=true});
      M.reconsider(a,"graves");a.need="purplegem";a.deficit=1;P.pause(a,"food");M.start(a,{goal="food",project=true});
      local data={active=true};P.observe(a,data);assert(data.unfinished and data.unfinished.missing=="purplegem","CF_TEST_FAIL interruption")
      M.start(a,{goal="shadow",project=true});P.resume(a,"shadow");local d={active=true};P.observe(a,d);
      assert(not d.unfinished and d.pursuit.previous=="graves","CF_TEST_FAIL lost previous source")
      Q:give(a,"redgem");P.observe(a,d);assert(d.pursuit.gain=="redgem","CF_TEST_FAIL gain")
      print("CF_TEST_RECOVERED",d.pursuit.goal,d.pursuit.gain)
    `)
    await wait(/CF_TEST_RECOVERED\s+shadow\s+redgem/,9000)
    console.log('PASS 主动觅食后保留原目标和试过的材料来源，只认真实增加的物品')
  }
}
