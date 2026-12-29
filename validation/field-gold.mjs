import assert from 'node:assert/strict'
export async function verifyGold(suite,{send,order,wait,inspect,record,check,lines}){
  const run=s=>send(s.trim().replace(/\s*\n\s*/g,' '))
  const setup=`
    Q:order("lin");Q:order("stop");local g=Q.g;local a=g.lin;local i=a.inst
    local p=Q.pos;g.home={x=p.x,z=p.z};i.Transform:SetPosition(p:Get())
    local S=require("campfire_survival");local M=require("campfire_missions")
    S.built(a,"science",Q:drop("researchlab",-4,0))
    Q:give(a,"carrot",6);Q:give(a,"goldnugget",4);Q:give(a,"torch");a.paused=false
    TheSim:SetTimeScale(3)
  `
  if(suite==='mineonly'){
    run(setup+`
      local king=Q:drop("pigking",7,0);Q.gift=Q:give(a,"trinket_1")
      Q.box=Q:drop("treasurechest",-1,2);S.built(a,"chest",Q.box)
      Q:give(a,"twigs",6);Q:give(a,"cutgrass",6);Q:give(a,"flint",5)
      for _,r in ipairs({Q:drop("rock2",-11,1),Q:drop("rock2",-8,-5)}) do
        r:ListenForEvent("worked",function(o,d) if d and d.worker==i then print("CF_TEST_MINED",o.GUID) end end)
      end
      a.paused=true
    `)
    order('林野，去帮我弄两块金子放进箱子，只许挖矿，不要跟猪王交易')
    await wait(/ORDER\s+lin\s+gold/,17000)
    await wait(/RECEIPT\s+lin\s+goldnugget\s+2\s+2\s+0/,46000)
    run('print("CF_TEST_KEPT_TOY",Q.gift:IsValid(),Q.g.lin.inst.components.inventory:IsHolding(Q.gift),Q.vitals.count(Q.g.lin.inst,"goldnugget"))')
    await wait(/CF_TEST_KEPT_TOY\s+true\s+true\s+[4-9]/)
    assert(!lines.some(l=>l.includes('] GOLD_TRADE')))
    assert(lines.some(l=>l.includes('CF_TEST_MINED')))
    assert(lines.some(l=>/MADE\s+lin\s+pickaxe/.test(l)))
    record('mined',await check('猪王在身边，保留玩具，制作镐子，挖出两金并入箱',s=>s.ledger.goldnugget.box===2,6))
    return
  }
  if(suite==='plainstew'){
    run('Q:order("man");Q:order("stop");TheSim:SetTimeScale(5);local a=Q.g.man;Q:gear(a);Q:give(a,"meat",6);Q:give(a,"monstermeat",2);Q:give(a,"berries",3);local pot=Q:drop("cookpot",4,5);require("campfire_survival").built(a,"pot",pot)')
    order('小满，帮我做两碗肉汤拿回来，省一点，但不要放怪物肉')
    await wait(/COOKPOT\s+man\s+.*bonestew/,30000)
    run('Q:load();local j=Q.g.man.job;print("CF_TEST_STEW_LIMIT",j.goal,j.noMonster)')
    await wait(/CF_TEST_STEW_LIMIT\s+soup\s+true/,10000)
    record('stew',await check('读档后仍遵守不用怪物肉的委托，两份肉汤交到脚边',s=>s.ledger.bonestew.floor===2&&s.man.bag.monstermeat===2,55))
    const pots=lines.filter(l=>l.includes('] COOKPOT'))
    assert.equal(pots.length,2)
    assert(pots.every(l=>!l.includes('monster')&&l.includes('bonestew')&&l.includes('berries')))
    return
  }
  if(suite==='chainore'){
    run(setup+`
      Q:give(a,"boards",3)
      M.start(a,{goal="chest",directed=true,thenOrder={goal="gold",destination="chest",deliver=true,qty=2,text="再收两块金子放到箱子里"}})
      a.drops={Q:drop("goldnugget",.8,.2,2)};a.pickuptime=GetTime()+.7;a.pickupdeadline=GetTime()+8
      print("CF_TEST_ORE_START",Q.vitals.count(i,"goldnugget"),a.job.oreOrder and a.job.oreOrder.before)
    `)
    await wait(/CF_TEST_ORE_START\s+4\s+4/)
    await wait(/CHAIN_ORE\s+lin\s+chest\s+2\s+6\s+4/,19000)
    await wait(/RECEIPT\s+lin\s+goldnugget\s+2\s+2\s+0/,25000)
    record('saved',await check('建箱阶段真实拾取2金，入箱后4个旧金仍留在包里',s=>s.camp.chest&&s.lin.bag.goldnugget===4,6))
    assert(!lines.some(l=>l.includes('] MADE\tlin\tpickaxe')))
    return
  }
  if(suite==='kinggold'){
    run(setup+`
      local king=Q:drop("pigking",7,1);Q.king=king;Q:give(a,"twigs",4);Q:give(a,"cutgrass",6)
      local toy=Q:give(a,"trinket_1");local n=toy.components.tradable.goldvalue;assert(n and n>0 and n<15)
      Q.gift=toy;Q.wanted=n;Q.box=Q:drop("treasurechest",-1,1);S.built(a,"chest",Q.box)
      a.retryModel=math.huge;M.start(a,{goal="gold",directed=true,qty=n,destination="chest",deliver=true})
      local view={};require("campfire_research").describe(a,view)
      print("CF_TEST_PIGKING",n,king.GUID,view.journey.canBarter,view.journey.pursuit.goal)
      M.reconsider(a,"tradeGold")
    `)
    const view=await wait(/CF_TEST_PIGKING\s+\d+\s+\d+\s+true\s+gold/)
    const n=Number(view.match(/CF_TEST_PIGKING\s+(\d+)/)[1])
    await wait(/GOLD_TRADE\s+lin\s+trinket_1\s+1\s+/,14000)
    await wait(new RegExp('RECEIPT\\s+lin\\s+goldnugget\\s+'+n+'\\s+'+n+'\\s+0'),24000)
    run(`
      local _,n=Q.box.components.container:Has("goldnugget",1)
      print("CF_TEST_KING_COINS",not Q.gift:IsValid(),n==Q.wanted,Q.vitals.count(Q.g.lin.inst,"goldnugget"))
    `)
    await wait(/CF_TEST_KING_COINS\s+true\s+true\s+4/)
    record('barter',await inspect())
    assert(!lines.some(l=>l.includes('] MADE\tlin\tpickaxe')))
    console.log('PASS 实际付出玩具，捡起猪王抛出的金块，全部送到队伍箱子，原有库存未动')
    return
  }
  throw Error('Unknown gold scenario')
}
