// Equipped drill only. Travel, altar discovery/repair, cache withdrawals,
// recipe consumption and item ownership use the release mod on both shards.
// At each surface stop we provide a basic expedition kit and an explicitly
// marked test cache. No XP, achievements, waypoints or ingredients are injected
// into the cave. The drill never contributes to the empty-inventory score.
import assert from 'node:assert/strict'
import {setTimeout as delay} from 'node:timers/promises'
export async function revisitForge({caves,master,started,cap,rate,line,row}) {
  const sid=(await caves.wait('CF_DEEP_START')).trim().split(/\s+/).at(-1)
  assert.match(sid,/^\d+-\d+$/)
  const tag='TheWorld.cfSid="'+sid+'";'
  const group=server=>server===caves?'local g=require("campfire_party").at(TheWorld.cfanchor);':'local g=require("campfire_trip").lookup(TheWorld.cfSid);'
  const send=(server,s)=>server.send(line(s))
  const watch=async(server,key,s)=>{
    const at=server.lines.length
    send(server,s)
    return (await server.wait(key+'\t',13000,at)).split(key+'\t')[1].trim()
  }
  for(const srv of [caves,master])send(srv,tag+`
    TheWorld:DoPeriodicTask(FRAMES,function()
      ${group(srv)}
      if g and g.session==TheWorld.cfSid and g.lin then g.lin.retryModel=math.huge end
    end)
  `)
  assert(row.done.ancient_altar)
  const wallLimit=started+(cap/rate+120)*1000
  const state=async(srv)=>JSON.parse(await watch(srv,'CF_DRILL_WALK',group(srv)+`
    local r={lost=true}
    if g and g.lin and g.lin.inst:IsValid() then
      local a=g.lin;local i=a.inst;local V=require("campfire_vitals");local b=V.bag(i);local entry=g.entry
      local q=i:GetPosition();local m=g.caveTrail and g.caveTrail.complete
      r={zone=g.shard,t=math.floor(GetTime()),job=a.job and a.job.goal,stage=a.stage,bag=b,down=i.cf.down,paused=a.paused,
        hp=math.floor(i.components.health.currenthealth),h=math.floor(i.components.hunger.current),temp=math.floor(i.cf.temperature),
        exit=entry and math.floor(math.sqrt((q.x-entry.x)^2+(q.z-entry.z)^2)),m=m and math.floor(math.sqrt((q.x-m.x)^2+(q.z-m.z)^2)),
        here=g.passage~=nil,done=g.journey.done,ore=b.thulecite,fuel=b.nightmarefuel,wood=b.livinglog,light=require("campfire_research").lightBudget(i,b)}
    end
    print("CF_DRILL_WALK",json.encode(r))
  `))
  const step=async(from,to,goal)=>{
    let last
    const went=from.lines.length,arrived=to.lines.length
    if(goal==='ascend'){
      send(from,group(from)+`
        assert(g and g.lin and g.journey.done.ancient_altar,"CF_TEST_FAIL lost altar")
        g.independent=true;g.gateChoice=true
        if not g.passage and (not g.lin.job or g.lin.job.goal~="ascend") then
          require("campfire_missions").start(g.lin,{goal="ascend",directed=true})
        end
      `)
    }
    const tripCap=Math.min(wallLimit,Date.now()+210000)
    while(Date.now()<tripCap){
      const out=from.lines.slice(went).find(l=>l.includes('] TRIP_OUT\t'))
      if(out){
        const entered=await to.wait('] TRIP_IN\t',28000,arrived)
        assert(entered.includes(out.trim().split(/\s+/).at(-1)),'unmatched real shard trip')
        console.log('DRILL_TRAVEL',from.shard,to.shard,goal)
        return
      }
      last=await state(from)
      const {bag,done,...summary}=last
      console.log('DRILL_WALK',goal,JSON.stringify(summary))
      assert(!last.down&&!last.paused,'crew cannot walk')
      await delay(1850)
    }
    throw Error('crossing did not complete '+goal+' '+JSON.stringify(last))
  }
  const fixture=async(goal,product,ore,wood)=>watch(master,'CF_TEST_PACK',group(master)+`
    assert(g and g.session==TheWorld.cfSid and g.shard=="surface","CF_TEST_FAIL surface actor")
    local a=g.lin;local i=a.inst;local inv=i.components.inventory;local S=require("campfire_survival")
    local v=require("campfire_vitals");local p=i:GetPosition()
    local function chest(radius)
      local d=FindWalkableOffset(p,1.1,radius,30,true,true);assert(d,"CF_TEST_FAIL no place for cache")
      local box=SpawnPrefab("treasurechest");box.Transform:SetPosition((p+d):Get());return box
    end
    if not g.home then g.home={x=p.x,z=p.z} end
    local box=chest(5);S.built(a,"chest",box)
    local function supply(k,n,storage)
      local e=SpawnPrefab(k);if n>1 then e.components.stackable:SetStackSize(n) end
      assert(storage:GiveItem(e),"CF_TEST_FAIL no space for "..k);return e
    end
    local retired=chest(9);local leftovers={}
    for _,e in pairs(inv.itemslots) do
      if e.prefab~="ruinshat" and e.prefab~="armorruins" and e.prefab~="ruins_bat" then table.insert(leftovers,e) end
    end
    for _,slot in ipairs({EQUIPSLOTS.BODY,EQUIPSLOTS.HEAD,EQUIPSLOTS.HANDS}) do
      local e=inv:GetEquippedItem(slot);if e and e.prefab~="ruinshat" and e.prefab~="armorruins" then table.insert(leftovers,e) end
    end
    for _,e in ipairs(leftovers) do
      local piece=inv:RemoveItem(e,true)
      if piece then
        if retired.components.container:IsFull() then retired=chest(12) end
        assert(retired.components.container:GiveItem(piece),"CF_TEST_FAIL retired kit")
      end
    end
    if not inv:GetEquippedItem(EQUIPSLOTS.BODY) then inv:Equip(supply("armorwood",1,inv)) end
    if not inv:GetEquippedItem(EQUIPSLOTS.HEAD) then inv:Equip(supply("footballhat",1,inv)) end
    supply("pickaxe",1,inv);supply("spear",1,inv);supply("lantern",1,inv);supply("cutgrass",10,inv)
    supply("twigs",12,inv);supply("meatballs",4,inv);supply("armorwood",1,inv);supply("flint",5,inv)
    supply("lightbulb",6,inv);supply("log",3,inv)
    local c=box.components.container
    supply("thulecite",${ore},c);supply("nightmarefuel",4,c)
    if ${wood}>0 then supply("livinglog",${wood},c) end
    assert(not v.find(i,"${product}") and not v.find(i,"thulecite") and not v.find(i,"nightmarefuel"),"CF_TEST_FAIL ingredient source")
    a.paused=false;a.suspended=nil;a.retryModel=math.huge
    require("campfire_missions").start(a,{goal="${goal}",directed=true})
    print("CF_TEST_PACK","${goal}",g.shard,S.available(box,"thulecite"),S.available(box,"nightmarefuel"),v.count(i,"thulecite"))
  `)
  const products=[['crown','ruinshat',4,0],['mail','armorruins',6,0],['club','ruins_bat',4,3]]
  let finished=0
  for(const [goal,product,ore,wood] of products){
    await step(caves,master,'ascend')
    const offset=master.lines.length
    const set=await fixture(goal,product,ore,wood)
    console.log('DRILL_CACHE',set)
    assert.equal(set.split(/\s+/).join('/'),[goal,'surface',ore,4,0].join('/'))
    await step(master,caves,goal)
    const landed=await state(caves)
    const ingredients=[['thulecite',ore],['nightmarefuel',4],['livinglog',wood]].filter(([,n])=>n)
    for(const [k,n] of ingredients){
      const logs=master.lines.slice(offset).filter(l=>l.includes('] WITHDRAW\tlin\t'+k+'\t'))
      assert.equal(logs.reduce((sum,l)=>sum+Number(l.trim().split(/\s+/).at(-1)),0),n,'wrong cache withdrawal '+k)
      assert.equal(landed.bag[k],n,'wrong arrival inventory '+k)
    }
    console.log('DRILL_CARGO',goal,landed.ore,landed.fuel,landed.wood||0)
    let observed=false
    while(Date.now()<wallLimit){
      const x=await state(caves)
      const {bag,done,...summary}=x
      console.log('DRILL_FORGE',goal,JSON.stringify(summary))
      assert(!x.lost&&!x.down&&!x.paused&&done?.ancient_altar,'no actor or station')
      if(done[product]){
        assert.equal(done[product].via,'equip')
        assert.equal(done[product].zone,'caves')
        assert(caves.lines.some(l=>l.includes('] ACHIEVED\tlin\t'+product+'\tequip')))
        const costs=caves.lines.find(l=>l.includes('] TECH_COST\tlin\t'+product+'\t'))
        assert(costs,'no recipe charge')
        for(const [k,n] of ingredients)assert(costs.trim().split('\t').at(-1).split(',').includes(k+'='+n),'wrong recipe '+k)
        assert.equal(bag[product],1)
        observed=true;finished++
        console.log('PASS physical forge',goal,finished,x.hp,Math.round((Date.now()-started)/1000))
        break
      }
      assert(!x.here&&x.job!=='ascend','retreated before forging '+goal)
      await delay(1400)
    }
    assert(observed,'time limit '+goal)
  }
  assert.equal(finished,3)
  console.log('PASS returnkit three surface resupplies, six crossings and three ancient recipes',Math.round((Date.now()-started)/1000),'real seconds')
}
