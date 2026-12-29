import assert from 'node:assert/strict'
export const ruinSuites=['webcorner','bones','boneday','forestduel','shadowboard','chessfight','webescape','torchheat']
export async function ruins(suite,{send,wait,check,record,inspect,lines}){
  const run=script=>send(script.trim().replace(/\s*\n\s*/g,' '))
  if(suite==='torchheat'){
    run(`
      Q:order("lin");Q:order("stop");local a=Q.g.lin;local i=a.inst;local v=Q.vitals;local inv=i.components.inventory
      Q.lamp=Q:give(a,"lantern");v.light(i);Q:give(a,"torch");while not inv:IsFull() do Q:give(a,"axe") end
      i.cf.temperature=5;local before=Q.lamp.components.fueled.currentfuel
      print("CF_HEAT_START",inv:IsFull(),i.cf.lampActive)
      v.light(i,true)
      print("CF_HEAT_END",inv:IsFull(),not i.cf.lampActive,i.cf.torch>45,v.count(i,"lantern"),v.count(i,"torch"),math.abs(Q.lamp.components.fueled.currentfuel-before)<1)
    `)
    await wait(/CF_HEAT_START\s+true\s+true/)
    await wait(/CF_HEAT_END\s+true\s+true\s+true\s+1\s+0\s+true/)
    record('warm',await inspect())
    console.log('PASS 满包时收起手中提灯换成火把，真实消耗一支火把，保留提灯剩余灯油')
    return
  }
  if(suite==='webcorner'){
    run(`
      Q:order("man");Q:order("stop");local a=Q.g.man;local i=a.inst;local inv=i.components.inventory
      i.Transform:SetPosition(Q.pos:Get());Q:give(a,"spear");Q:give(a,"carrot",5);Q:give(a,"torch")
      inv:Equip(Q:give(a,"armorwood"));a.retryModel=math.huge
      for k=-2,2 do Q:drop("wall_stone",k,-2);Q:drop("wall_stone",k,2) end
      for k=-1,1 do Q:drop("wall_stone",-2,k);Q:drop("wall_stone",2,k) end
      a.paused=false;require("campfire_missions").start(a,{goal="boards",qty=20,directed=true})
      local e=Q:animal("spider",.9,.5);e.components.combat:SetTarget(i)
      local c=require("campfire_combat");c.fallback(a,"spider");a.caution.enemy=e
      Q.spi=e;TheSim:SetTimeScale(3)
    `)
    await wait(/WEB_COUNTER\s+man\s+spider\s+0/,16000)
    record('defense',await check('实墙挡住退路时就近还击，保住原委托和血量',s=>s.man.hp>=90&&s.man.job==='boards'&&s.man.target===20&&s.man.bag.spear_uses<150,6))
    return
  }
  if(suite==='webescape'){
    run(`
      Q:order("man");Q:order("stop");local a=Q.g.man;local i=a.inst;local inv=i.components.inventory
      i.Transform:SetPosition(Q.pos:Get());Q:give(a,"spear");Q:give(a,"carrot",5);Q:give(a,"spidergland",5);Q:give(a,"torch")
      inv:Equip(Q:give(a,"armorwood"));Q:give(a,"armorwood")
      a.paused=false;a.retryModel=math.huge;a.action="wait";a.next=math.huge
      for k=1,4 do local e=Q:animal("spider",3+.5*k,(k-2.5)*1.35);e.components.combat:SetTarget(i) end
      TheSim:SetTimeScale(4)
    `)
    await wait(/WEB_ESCAPE\s+man/,12000)
    record('escape',await check('多只蜘蛛围攻时先跑出包围，保住药品和生命值',s=>s.man.distance>17&&s.man.hp>97&&s.man.bag.spidergland>=4,9))
    return
  }
  if(suite==='shadowboard'||suite==='chessfight'){
    const roster=suite==='shadowboard'?'lin':'both'
    run(`
      Q:order("${roster}");Q:order("stop");Q:walk(46,0);Q:order("here")
      TheWorld:PushEvent("ms_setmoonphase",{moonphase="new",iswaxing=true})
      TheWorld:PushEvent("ms_setclocksegs",{day=7,dusk=1,night=8});TheWorld:PushEvent("ms_setphase","day")
      Q:drop("sculpture_knightbody",5,-5);Q:drop("sculpture_bishopbody",6,0);Q:drop("sculpture_rookbody",5,6)
      Q:drop("sculpture_knighthead",-7,-5);Q:drop("sculpture_bishophead",-9,0);Q:drop("sculpture_rooknose",-8,6)
      for _,a in ipairs({Q.g.lin,Q.g.man}) do
        local i=a.inst;local inv=i.components.inventory
        inv:Equip(Q:give(a,"armormarble"));inv:Equip(Q:give(a,"footballhat"))
        Q:give(a,"hambat");Q:give(a,"lantern");Q:give(a,"armorwood");Q:give(a,"footballhat")
        Q:give(a,"perogies",7);Q:give(a,"cutgrass",6);Q:give(a,"twigs",6);Q:give(a,"carrot",6)
        Q:give(a,"flint",4);Q:give(a,"pickaxe");a.retryModel=math.huge;a.inspectDuel=true
      end
    `)
    await check('准备在白天凿开雕像、搬运重物',s=>s.phase==='day',10)
    run(`
      for _,a in ipairs({Q.g.lin,Q.g.man}) do
        a.paused=false
        require("campfire_missions").start(a,{goal="raid",boss="shadow_knight",trio=true,directed=true,method="kite"})
        a.inst:DoPeriodicTask(4,function(i)
          local v=i.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY)
          local k=a.job and a.job.boss or "-"
          print("CF_TEST_CHESS",a.key,k,a.stage,v and v.prefab or "-",a.job and a.job.done,math.floor(i.components.health.currenthealth))
        end)
      end
      TheSim:SetTimeScale(4)
    `)
    for(const id of ['shadow_knight','shadow_bishop','shadow_rook']){
      await wait(new RegExp('CHESS_REPAIR\\s+lin\\s+'+id),38000)
    }
    assert.equal(lines.filter(l=>l.includes('] CHESS_CARRY')).length,3)
    assert(!lines.some(l=>l.includes('] CHESS_AWAKE')))
    run('TheWorld:PushEvent("ms_setmoonphase",{moonphase="new",iswaxing=true});TheWorld:PushEvent("ms_setphase","night");TheWorld:DoTaskInTime(1,function() print("CF_TEST_LUNA",TheWorld.state.isnewmoon) end)')
    await wait(/CF_TEST_LUNA\s+true/)
    await wait(/CHESS_AWAKE/,15000)
    await wait(/BOSS_HIT\s+(lin|man)\s+shadow_/,16000)
    record('awake',await inspect())
    console.log('PASS 凿开三座雕像，亲手背回对应重物并修复，新月夜敲醒棋子后接战')
    if(suite==='chessfight'){
      for(const id of ['shadow_knight','shadow_bishop','shadow_rook']){
        await wait(new RegExp('BOSS_KILL\\s+(?:lin|man)\\s+'+id),88000)
      }
      await wait(/LOOT\s+(?:lin|man)\s+shadowheart/,16000)
      record('heart',await check('三只暗影棋子均由队伍击败，真实掉落一颗暗影心脏',s=>(s.lin.bag.shadowheart||0)+(s.man.bag.shadowheart||0)===1,7))
    }
    return
  }
  run(`
    Q:order("lin");Q:order("stop");Q:walk(45,0);Q:order("here")
    local a=Q.g.lin;local i=a.inst;local inv=i.components.inventory
    i.Transform:SetPosition(Q.pos:Get());inv:Equip(Q:give(a,"armorwood"));inv:Equip(Q:give(a,"footballhat"))
    Q:give(a,"hambat");Q:give(a,"lantern");Q:give(a,"armorwood");Q:give(a,"footballhat")
    Q:give(a,"perogies",4);Q:give(a,"cutgrass",6);Q:give(a,"twigs",6);Q:give(a,"carrot",6)
    Q:give(a,"flint",4);Q:give(a,"fossil_piece",8);Q:give(a,"shadowheart")
    a.retryModel=math.huge;TheWorld:PushEvent("ms_setclocksegs",{day=1,dusk=1,night=14})
    TheWorld:PushEvent("ms_setphase","${suite==='boneday'?'day':'night'}")
    local before=Q.vitals.bag(i);print("CF_TEST_BONES",before.fossil_piece,before.shadowheart,not i:IsNear(Q.owner,32))
  `)
  await wait(/CF_TEST_BONES\s+8\s+1\s+true/)
  await check('选择离开营地的空地',s=>s.phase===(suite==='boneday'?'day':'night'),11)
  run(`
    local a=Q.g.lin;a.paused=false
    require("campfire_missions").start(a,{goal="raid",boss="stalker_forest",directed=true,method="kite"})
    a.inst:DoPeriodicTask(3,function(i)
      local p=i:GetPosition();local j=a.job;local home=Q.g.home;local f=j and j.foundation
      print("CF_TEST_RITUAL",math.floor(p.x),math.floor(p.z),a.stage,a.action,j and j.boss,i.sg.currentstate.name,Q.vitals.count(i,"fossil_piece"),i.components.areaaware~=nil,f and math.sqrt(p:DistSq(Vector3(f.x,0,f.z))),home and math.sqrt((p.x-home.x)^2+(p.z-home.z)^2))
    end)
    TheSim:SetTimeScale(4)
  `)
  await wait(/FOSSIL_BASE\s+lin\s+1/,20000)
  await wait(/FOSSIL_BUILD\s+lin\s+8\s+0/,20000)
  assert.equal(lines.filter(l=>l.includes('] FOSSIL_BUILD')).length,7)
  if(suite==='boneday'){
    const s=await inspect()
    assert(s.lin.bag.shadowheart===1&&!s.lin.bag.fossil_piece&&!lines.some(l=>l.includes('] FOSSIL_HEART')))
    record('waiting',s)
    run('TheWorld:PushEvent("ms_setphase","night")')
  }
  await wait(/FOSSIL_HEART\s+lin\s+stalker_forest\s+0/,25000)
  const start=await wait(/BOSS_BEGIN\s+lin\s+stalker_forest\s+\d+\s+\d+/,18000)
  assert(Number(start.trim().split(/\s+/).at(-2))>1000)
  await wait(/BOSS_HIT\s+lin\s+stalker_forest/,18000)
  record('raised',await check('八块化石逐块拼装，夜间交出一颗暗影心脏，真正唤醒并接战森林骨架',s=>!s.lin.bag.shadowheart&&!s.lin.bag.fossil_piece&&!s.lin.down,7))
  if(suite==='forestduel'){
    await wait(/BOSS_KILL\s+lin\s+stalker_forest/,145000)
    record('won',await inspect())
    console.log('PASS 森林骨架原生击杀')
  }
}
