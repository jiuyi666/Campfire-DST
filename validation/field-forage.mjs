import assert from 'node:assert/strict'

// Replays of situations from the end of p14. Each item, packet of food,
// rod use and point of hunger in these checks comes from the live server.
export async function forageCheck(suite,{send,order,wait,check,record,lines}){
  const run=s=>send(s.trim().replace(/\s*\n\s*/g,' '))
  if(suite==='surfmeal'){
    run(`
      Q:order("man");Q:order("stop");local a=Q.g.man
      TheWorld:PushEvent("ms_setseason","spring");TheSim:SetTimeScale(5)
      local S=require("campfire_survival")
      S.built(a,"science",Q:drop("researchlab",-5,1));S.built(a,"pot",Q:drop("cookpot",-5,-3))
      Q:give(a,"silk",2);Q:give(a,"twigs",8);Q:give(a,"cutgrass",6);Q:give(a,"monstermeat",1)
      Q:give(a,"ice",4);Q:give(a,"carrot",4);Q.pond=Q:drop("pond",7,0)
    `)
    order('小满，帮我做一份海鲜牛排，省点大肉，做好给我')
    await wait(/ORDER\s+man\s+surfnturf/,16000)
    await wait(/COOKPOT\s+man\s+.*surfnturf/,67000)
    await wait(/RECEIPT\s+man\s+surfnturf\s+1/,34000)
    const pots=lines.filter(l=>l.includes('] COOKPOT'))
    assert.equal(pots.length,1)
    assert(!pots[0].includes('ice'))
    assert.equal((pots[0].match(/fishmeat_small/g)||[]).length,3)
    assert(pots[0].includes('monstermeat'))
    assert.equal(lines.filter(l=>l.includes('] LANDED_FISH')).length,3)
    record('dinner',await check('造钓竿、钓三条鱼，三份鱼加一怪物肉，四块冰保留，玩家收到海鲜牛排',s=>s.drops.surfnturf===1&&s.man.bag.fishingrod_uses===6&&s.man.bag.ice===4&&!s.man.bag.monstermeat,16))
    run('Q:order("stop");Q:load();TheSim:SetTimeScale(2)')
    await wait(/CF_TEST_LOAD/,9500)
    const begin=lines.length
    order('小满，上一锅是什么？')
    await wait(/\[Campfire\]\s+man\s+.*上一锅做的是海鲜牛排/,14000,begin)
    const follow=lines.length
    order('小满，你刚才把东西放哪了？')
    await wait(/\[Campfire\]\s+man\s+.*1份海鲜牛排放在你脚边了/,14000,follow)
    assert(!lines.slice(begin).some(l=>/\] (?:COOKPOT|DISPATCH|RECEIPT)\s+man/.test(l)))
    console.log('PASS 重载后小满仍能回答上一锅和放在哪里，追问没有再开锅或重复交货')
    return
  }
  if(suite==='mealspace'){
    run(`
      Q:order("lin");Q:order("stop");local a=Q.g.lin;local i=a.inst;local p=Q.pos
      local inv=i.components.inventory;local M=require("campfire_missions")
      i.Transform:SetPosition(p:Get())
      inv:Equip(Q:give(a,"armorwood"));Q:give(a,"spear").components.finiteuses:SetUses(57)
      Q:give(a,"heatrock");Q:give(a,"twigs",5);Q:give(a,"log",5);Q:give(a,"pickaxe");Q:give(a,"axe")
      Q:give(a,"cutgrass",1);Q:give(a,"flint",4);Q:give(a,"nightmarefuel",8);Q:give(a,"spidergland")
      Q:give(a,"torch");Q:give(a,"torch");Q:give(a,"armorwood");Q:give(a,"boards",3)
      while not inv:IsFull() do Q:give(a,"lantern") end
      M.start(a,{goal="boards",qty=20,directed=true,deliver=true})
      Q.serial=a.job.serial;Q:drop("carrot",4,-1,6)
      i.components.hunger:SetCurrent(17);a.paused=false;a.retryModel=math.huge
      print("CF_TEST_FULL_MEAL",inv:IsFull(),Q.vitals.count(i,"boards"),a.job.target)
      TheSim:SetTimeScale(3)
    `)
    await wait(/CF_TEST_FULL_MEAL\s+true\s+3\s+20/)
    await wait(/HAND_SPACE\s+lin\s+food\s+1\s+1/,12000)
    await wait(/ATE\s+campfire_lin\s+carrot/,15000)
    await wait(/RESUME\s+lin\s+boards/,20000)
    run('local a=Q.g.lin;local j=a.job or {};print("CF_TEST_RETAINED",j.serial==Q.serial,j.target,Q.vitals.count(a.inst,"nightmarefuel"),Q.vitals.count(a.inst,"spear"))')
    await wait(/CF_TEST_RETAINED\s+true\s+20\s+8\s+1/)
    assert.equal(lines.filter(l=>/INTERRUPT\s+lin\s+food/.test(l)).length,1)
    record('space',await check('满包饥饿时用空手拿矛，吃饱后回到同一张二十板委托，保留燃料',s=>s.lin.hunger>57&&s.lin.job==='boards'&&s.lin.bag.nightmarefuel===8,8))
    return
  }
  if(suite==='pondtrail'){
    run(`
      Q:order("man");Q:order("stop");local a=Q.g.man;local i=a.inst;local p=Q.pos
      TheWorld:PushEvent("ms_setseason","spring")
      local t=assert(Q.pondAngle,"CF_TEST_FAIL no isolated shore corridor")
      local spot=Vector3(math.cos(t*PI/24),0,math.sin(t*PI/24))*82
      Q.pond=Q:drop("pond",spot.x,spot.z)
      i.Transform:SetPosition((p+spot*.93):Get());a.waterAt=0;local F=require("campfire_fishing")
      F.note(a);i.Transform:SetPosition(p:Get());a.waterAt=0
      local S=require("campfire_survival");S.built(a,"pot",Q:drop("cookpot",-5,-3))
      Q:give(a,"fishingrod");Q:give(a,"ice",3);Q:give(a,"twigs",7);Q:give(a,"cutgrass",6)
      i.components.hunger:SetCurrent(43);a.retryModel=math.huge
      local q=F.describe(a);print("CF_TEST_POND_HISTORY",q and q.known,q and q.reachable,q and q.distance,q and q.left)
      assert(q and math.abs(q.distance-82)<=1,"CF_TEST_FAIL wrong pond distance")
      a.paused=false;local M=require("campfire_missions")
      M.start(a,{goal="food",qty=4});M.reconsider(a,"fish");TheSim:SetTimeScale(4)
    `)
    await wait(/CF_TEST_POND_HISTORY\s+true\s+true\s+\d+\s+10/,15000)
    await wait(/POND_RETURN\s+man\s+\d+/,10000)
    await wait(/LANDED_FISH\s+man\s+pondfish\s+9\s+8/,42000)
    await wait(/COOKPOT\s+man\s+.*fishmeat_small/,35000)
    record('fresh',await check('小满走回先前看见的池塘，实钓一条鱼并带回家用三冰煮饭',s=>s.man.hunger>63&&s.man.bag.fishingrod_uses===8&&!s.man.bag.ice,36))
    return
  }
  if(suite==='catchshare'){
    run(`
      Q:order("both");Q:order("stop");local g=Q.g;local a,b=g.man,g.lin
      local p=Q.pos;TheWorld:PushEvent("ms_setseason","spring")
      local S=require("campfire_survival");S.built(a,"pot",Q:drop("cookpot",-4,1))
      Q:give(a,"fishmeat_small",4);Q:give(a,"twigs",7);Q:give(a,"cutgrass",5)
      Q:drop("ice",3,-1,6)
      for _,w in ipairs({a,b}) do w.paused=false;w.action="stay";w.next=math.huge;w.retryModel=math.huge end
      a.inst.Transform:SetPosition(p:Get());b.inst.Transform:SetPosition(p.x-2,0,p.z)
      a.inst.components.hunger:SetCurrent(57);b.inst.components.hunger:SetCurrent(72)
      local f=S.inspect(g,true).pot
      local watch;watch=a.inst:DoPeriodicTask(2*FRAMES,function()
        if f.components.stewer:IsCooking() then
          b.inst.components.hunger:SetCurrent(17)
          print("CF_TEST_DINNER",f.components.stewer.product,b.inst:IsNear(a.inst,12))
          watch:Cancel()
        end
      end)
      TheSim:SetTimeScale(3)
    `)
    await wait(/FISH_SIDE\s+man\s+ice/,20000)
    await wait(/COOKPOT\s+man\s+fishmeat_small,ice,ice,ice/,26000)
    await wait(/CF_TEST_DINNER\s+bunnystew\s+true/,8000)
    await wait(/SHARE_WAIT\s+lin\s+man\s+bunnystew/,8000)
    await wait(/(?:FOOD_RESCUE\s+man\s+lin|HANDOFF\s+man\s+lin|FED\s+campfire_man\s+campfire_lin)/,25000)
    record('share',await check('用低成本配菜给搭档救急，自己也有第二锅',s=>s.man.hunger>75&&s.lin.hunger>36&&s.man.bag.fishmeat_small===2,58))
    const pots=lines.filter(l=>/COOKPOT\s+man/.test(l))
    assert.equal(pots.length,2)
    assert(pots.every(l=>/fishmeat_small,ice,ice,ice/.test(l)))
    return
  }
  throw Error('unknown forage case')
}
