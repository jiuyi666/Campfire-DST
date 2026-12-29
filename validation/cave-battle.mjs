// Disposable two-shard cave drill, never part of an empty-pack campaign.
// The test controls the initial position, opponent and the expedition kit.
// All combat, knockbacks, armour damage and deaths belong to the game.
import assert from 'node:assert/strict'
import {setTimeout as delay} from 'node:timers/promises'
const allowed=['worm_boss','worm_boss_shadow','rocky_boss_shadow','bat_boss_shadow','shrouden','charlie_boss','vault_pillar_guard']
export async function caveBattle({master,caves,line,rate,task,entrance,cap}){
  assert(process.env.CAMPFIRE_QA==='1'&&process.env.CF_DEEP==='1'&&!process.env.CF_CAMPAIGN&&allowed.includes(task))
  const roster=process.env.CF_ROSTER||'both',kit=process.env.CF_KIT||'rift'
  assert(['lin','both'].includes(roster)&&['heavy','rift','ancient','field'].includes(kit))
  const [weapon,helm,armor]=({heavy:['hambat','footballhat','armormarble'],field:['spear','footballhat','armorwood'],
    ancient:['ruins_bat','ruinshat','armorruins'],rift:['sword_lunarplant','lunarplanthat','armor_lunarplant']})[kit]
  const start=Date.now()
  console.log('DRILL equipped cave battle',task,roster,kit,'excluded from campaign')
  master.send('TheSim:SetTimeScale('+rate+')')
  caves.send(line(`
    local exit
    for _,e in pairs(Ents) do
      if e:IsValid() and e.prefab=="cave_exit" and e.components.worldmigrator and tonumber(e.components.worldmigrator.id)==${entrance} then exit=e break end
    end
    assert(exit,"CF_TEST_FAIL cave exit")
    local p=exit:GetPosition();local d=FindWalkableOffset(p,0,16,36,true,true)
    assert(d,"CF_TEST_FAIL cave practice site")
    local place=p+d;local offset=FindWalkableOffset(place,0,10,36,true,true)
    assert(offset,"CF_TEST_FAIL no accessible spawn")
    local captain=TheWorld.cfanchor;assert(captain.prefab=="flint","CF_TEST_FAIL unexpected observer")
    captain:AddTag("NOCLICK");captain:AddTag("notarget")
    captain.Transform:SetPosition(place:Get())
    captain:ListenForEvent("onremove",function() print("CF_BATTLE_OBSERVER_REMOVED") end)
    local P=require("campfire_party");local g=P.command(captain,"${roster}");P.command(captain,"stop")
    local J=require("campfire_journey");local j=J.state(g)
    assert(not next(j.done) and g.shard=="caves","CF_TEST_FAIL initial state")
    local foe=SpawnPrefab("${task}");assert(foe and foe.components.health,"CF_TEST_FAIL missing combatant")
    foe.Transform:SetPosition((place+offset):Get())
    local test={g=g,foe=foe,begin=GetTime(),initial=foe.components.health.currenthealth,guid=foe.GUID,hits=0,deaths=0}
    TheWorld.cfBattle=test
    foe:ListenForEvent("attacked",function(e,data)
      if data and data.attacker and data.attacker:HasTag("campfire_friend") then test.hits=test.hits+1 end
    end)
    foe:ListenForEvent("death",function(e,data)
      test.deaths=test.deaths+1
      test.killer=data and data.afflicter and data.afflicter.prefab or "-"
      print("CF_BATTLE_DEATH",e.prefab,e.GUID,test.killer,test.hits)
    end)
    for _,a in ipairs({g.lin,g.man}) do
      local i=a.inst;local inv=i.components.inventory
      local function give(k,n)
        local o=SpawnPrefab(k);if n and n>1 then o.components.stackable:SetStackSize(n) end
        assert(inv:GiveItem(o),"CF_TEST_FAIL kit space");return o
      end
      inv:Equip(give("${armor}"));inv:Equip(give("${helm}"))
      give("${weapon}");give("${armor}");give("${helm}");give("hambat");give("armorwood");give("footballhat")
      give("lantern");give("lightbulb",8);give("cutgrass",6);give("twigs",6);give("perogies",14);give("meatballs",4)
      i:ListenForEvent("onremove",function(o)
        local p=o:GetPosition()
        local stack=debugstack and debugstack() or ""
        print("CF_BATTLE_REMOVED",o.prefab,o.sg and o.sg.currentstate.name,o.components.health and o.components.health.currenthealth,p.x,p.z)
        for file in string.gmatch(stack,"scripts/[^%s]+:%d+") do print("CF_BATTLE_SOURCE",file) end
      end)
      a.retryModel=math.huge;a.inspectDuel=true;a.paused=false
      require("campfire_missions").start(a,{goal="raid",boss="${task}",directed=true,method="kite"})
    end
    TheSim:SetTimeScale(${rate})
    print("CF_BATTLE_START",foe.prefab,test.guid,test.initial,g.session)
  `))
  await caves.wait('CF_BATTLE_START')
  let state
  const frames=[]
  while(Date.now()-start<(cap/rate+32)*1000){
    const offset=caves.lines.length
    caves.send(line(`
      local t=TheWorld.cfBattle;local g=t.g;local f=t.foe
      local living=f:IsValid() and not f.components.health:IsDead()
      local function actor(a)
        if not a then return end
        local i=a.inst;local b=require("campfire_vitals").bag(i)
        local p=i:GetPosition()
        local dirt=TheSim:FindEntities(p.x,0,p.z,40,{"worm_boss_dirt"},{"INLIMBO"})
        local target=0;local tip=dirt[1]
        for _,o in ipairs(dirt) do
          if o.worm==f and not o:HasTag("notarget") and o.components.combat:CanBeAttacked(i) then target=target+1 end
        end
        return {hp=math.floor(i.components.health.currenthealth),armor=b.armor_pct or 0,spirit=math.floor(i.cf.spirit),
          count=#dirt,exposed=target,wake=tip and tip.entity:IsAwake(),blocked=tip and tip:HasTag("notarget"),stage=a.stage,prey=a.prey and a.prey.prefab or "-",down=i.cf.down,off=a.paused}
      end
      print("CF_BATTLE_FRAME",json.encode({t=math.floor(GetTime()-t.begin),day=TheWorld.state.cycles+1,
        hp=living and math.floor(f.components.health.currenthealth) or -1,active=f:IsValid(),hits=t.hits,initial=t.initial,
        guid=t.guid,awake=living and f.entity:IsAwake(),state=living and f.sg and f.sg.currentstate.name,chunks=living and f.chunks and #f.chunks,
        deaths=t.deaths,killer=t.killer,lin=actor(g.lin),man=actor(g.man),victory=g.journey.done["${task}"],count=g.journey.counters["${task}"]}))
    `))
    state=JSON.parse((await caves.wait('CF_BATTLE_FRAME\t',12000,offset)).split('CF_BATTLE_FRAME\t')[1])
    frames.push(state)
    console.log('CAVE_BATTLE',state.t,state.hp,state.state||state.chunks,state.awake,state.hits,...[state.lin,state.man].filter(Boolean).map(a=>[a.hp,a.armor,a.count,a.exposed,a.wake?'on':'off',a.blocked?'x':'o',a.stage||'-'].join('/')))
    assert(state.lin&&(roster!=="both"||state.man),'a team member was removed')
    if(state.victory||state.t>=cap||!state.active||state.lin.down&&(!state.man||state.man.down)||state.lin.off)break
    await delay(1450)
  }
  assert(state)
  const trace=caves.lines.filter(l=>/\] (?:BOSS_BEGIN|BOSS_HIT|BOSS_KILL|TEAM_FINISH|WORM_MOVE|SWALLOWED|SPAT_OUT)\s|CF_BATTLE_(?:DEATH|START)\s/.test(l))
  for(const l of trace)console.log('Caves',l)
  console.log('BATTLE_END',JSON.stringify(state))
  assert(state.initial>=1&&state.hits>0&&state.victory?.via==='kill'&&state.victory.zone==='caves')
  assert.equal(state.count,1)
  assert.equal(state.deaths,1)
  assert.equal(state.killer,'campfire_'+state.victory.role)
  assert(trace.some(l=>l.includes('] BOSS_BEGIN\t')&&l.includes('\t'+task+'\t'+state.guid+'\t')))
  assert(trace.some(l=>l.includes('] BOSS_KILL\t'+state.victory.role+'\t'+task+'\t'+state.guid+'\t')))
  if(task.startsWith('worm_boss'))assert(trace.some(l=>l.includes('] BOSS_HIT\t')&&l.includes('\t'+task+'\t')))
  console.log('PASS cave battle',task,'day',state.day,state.t,'game seconds',Math.round((Date.now()-start)/1000),'real seconds',roster,kit)
}
