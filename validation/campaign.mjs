// One player instruction only. Both attempts are copied from the same clean
// pair of survival worlds. No equipment, food, portals, seasons or bosses are supplied.
import assert from 'node:assert/strict'
import {cpSync,existsSync,mkdirSync,readFileSync,readdirSync,writeFileSync,appendFileSync} from 'node:fs'
import {createHash} from 'node:crypto'
import {join} from 'node:path'
import {setTimeout as delay} from 'node:timers/promises'
import {cross} from './passage.mjs'
import {spawnObserver} from './observer.mjs'
const run=process.env.CF_CAMPAIGN
const id=process.env.CF_RUN||''
const label=process.env.CF_BASELINE||'base01'
const keys=['Master','Caves']
const safe=s=>/^[a-z0-9_-]{1,36}$/.test(s)
const clean=s=>s.trim().split(/\s+/)
function files(dir,relative=''){
  const out=[]
  for(const entry of readdirSync(join(dir,relative),{withFileTypes:true})){
    const key=join(relative,entry.name)
    if(entry.isDirectory())out.push(...files(dir,key))
    else if(entry.isFile())out.push(key)
  }
  return out
}
function hash(folder){
  const h=createHash('sha256')
  for(const k of keys){
    const start=join(folder,k,'save','session')
    const paths=files(start).sort()
    assert(paths.length>0,'缺少起始世界快照 '+k)
    for(const f of paths){h.update(k+'/'+f);h.update(readFileSync(join(start,f)))}
  }
  return h.digest('hex')
}
function versionDigest(root){
  const hash=createHash('sha256')
  const lua=files(join(root,'mod')).filter(k=>k.endsWith('.lua')).map(k=>join('mod',k))
  const js=readdirSync(root).filter(k=>k.endsWith('.mjs')&&!['download.mjs','test-server.mjs'].includes(k))
  for(const k of [...lua,...js].sort()){hash.update(k);hash.update(readFileSync(join(root,k)))}
  return hash.digest('hex')
}
export function setupPair(root,storage){
  assert.equal(process.env.CAMPFIRE_QA,'1')
  assert(safe(label)&&safe(id)&&['seed','verify','lin','both'].includes(run))
  for(const name of ['CF_RELICS','CF_PASSAGE','CF_CAVE_ABORT','CF_CAVE_LIGHT','CF_OTHER_EXIT','CF_PRISON','CF_TRACKS','CF_WINTER_AT','CF_WILD_WORLD','CF_BOSS','CF_KIT'])assert(!process.env[name])
  const folder=join(storage,'CampfireQA')
  const original=join(folder,'Base_'+label)
  const cluster=run==='seed'?'Base_'+label:'Campaign_'+id
  const pair=join(folder,cluster)
  assert(!existsSync(pair),'拒绝覆盖已有测试存档 '+cluster)
  mkdirSync(folder,{recursive:true})
  if(run==='seed')cpSync(join(root,'validation','cluster'),pair,{recursive:true})
  else{
    const baseline=JSON.parse(readFileSync(join(original,'record.json'),'utf8'))
    assert.equal(baseline.role,'seed')
    assert.equal(hash(original),baseline.digest,'起始世界快照已被改动')
    cpSync(original,pair,{recursive:true})
    assert.equal(hash(pair),baseline.digest)
  }
  return {cluster,pair}
}
export function sealPair(pair){
  if(run!=='seed'||!existsSync(join(pair,'pending.json')))return
  const draft=JSON.parse(readFileSync(join(pair,'pending.json'),'utf8'))
  const digest=hash(pair)
  writeFileSync(join(pair,'record.json'),JSON.stringify({role:'seed',maps:draft.maps,digest},null,2)+'\n',{flag:'wx'})
  console.log('PASS clean baseline',label,digest,JSON.stringify(draft.maps))
}
const worldInfo='local p;for _,e in pairs(Ents) do if e.prefab=="multiplayer_portal" or e.prefab=="multiplayer_portal_moonrock" then p=e:GetPosition();break end end;local w,h=TheWorld.Map:GetSize();print("CAMP_MAP",json.encode({day=TheWorld.state.cycles+1,season=TheWorld.state.season,seed=TheWorld.meta and TheWorld.meta.seed or 0,w=w,h=h,x=p and p.x or 0,z=p and p.z or 0}))'
const probe='function CampReport() local g=TheWorld.cfcrew;if TheWorld.cfWatch then local p=TheWorld.cfanchor;g=p and require("campfire_party").at(p) or nil;if not g or g.departed or g.session~=TheWorld.cfWatch then g=require("campfire_trip").lookup(TheWorld.cfWatch) end end;if not g or g.departed or not (g.lin or g.man) then print("CAMP_PROGRESS",json.encode({empty=true})) return end;local J=require("campfire_journey");local j=J.state(g);local s=J.summary(g);s.day=TheWorld.state.cycles+1;s.season=TheWorld.state.season;s.phase=TheWorld.state.phase;s.time=math.floor((TheWorld.state.cycles+TheWorld.state.time)*TUNING.TOTAL_DAY_TIME);s.zone=g.shard;s.independent=g.independent==true;s.remote=g.guestTrip~=nil;s.ghost=g.owner:HasTag("playerghost");s.done=j.done;s.turn=g.turn;s.camp={};for name,o in pairs(require("campfire_survival").inspect(g)) do if o:IsValid() then s.camp[name]=true end end;s.actors={};for _,k in ipairs({"lin","man"}) do local a=g[k];if a then local i=a.inst;local p=i:GetPosition();s.actors[k]={missing=a.need or "",deficit=a.deficit or 0,slots=i.components.inventory:GetNumSlots()-i.components.inventory:NumItems(),station=a.job and a.job.boss or "",home=g.home and math.floor(math.sqrt((p.x-g.home.x)^2+(p.z-g.home.z)^2)) or nil,torch=math.floor(i.cf.torch),lux=math.floor(i.LightWatcher:GetLightValue()*1000),sanityRate=math.floor(i.components.sanity.rate*1000),hp=math.floor(i.components.health.currenthealth),hunger=math.floor(i.components.hunger.current),temp=math.floor(i.cf.temperature),spirit=math.floor(i.cf.spirit),x=math.floor(p.x),z=math.floor(p.z),bag=require("campfire_vitals").bag(i),down=i.cf.down,job=a.job and a.job.goal or a.action or "",stage=a.stage or "",aim=a.aim or "",problem=a.problem or "",fault=a.fault==true} end end;print("CAMP_PROGRESS",json.encode(s)) end'
const parse=(line,tag)=>JSON.parse(line.split(tag)[1].trim())
const escape=s=>[...Buffer.from(s)].map(b=>'\\'+String(b).padStart(3,'0')).join('')
export async function campaign(root,pair,master,caves){
  const both=[master,caves]
  const maps=await Promise.all(both.map(async server=>{
    const at=server.lines.length
    server.send(worldInfo)
    const map=parse(await server.wait('CAMP_MAP',15000,at),'CAMP_MAP')
    assert.equal(map.day,1)
    assert.equal(map.season,'autumn')
    return map
  }))
  if(run==='seed'){
    writeFileSync(join(pair,'pending.json'),JSON.stringify({maps},null,2)+'\n',{flag:'wx'})
    console.log('Both shards ready to save',label)
    return
  }
  const baseline=JSON.parse(readFileSync(join(pair,'record.json'),'utf8'))
  assert.deepEqual(maps,baseline.maps,'起始世界不一致')
  if(run==='verify'){
    console.log('PASS restored copies',label,baseline.digest,JSON.stringify(maps))
    return
  }
  const speed=Number(process.env.CF_SPEED||8)
  const days=Number(process.env.CF_DAY_LIMIT||0)
  assert(Number.isInteger(speed)&&speed>=1&&speed<=12)
  assert(Number.isInteger(days)&&days>=0)
  const dir=join(root,'runtime','campaigns',id)
  mkdirSync(dir,{recursive:true})
  const record=join(dir,'observations.jsonl')
  assert(!existsSync(record))
  const command='你自己从零生存、通关毕业，从一本做到五本科技，做出远古装备，挑战所有首领。'
  if(process.env.CF_OBSERVER==='1')await spawnObserver(master)
  const started=Date.now()
  const build=versionDigest(root)
  const summary={id,group:run,map:label,initial:baseline.digest,build,maps,speed,dayLimit:days,command,started:new Date(started).toISOString(),transitions:[],facts:{},complete:false,
    orders:0,decisions:{},errors:0,firstGhost:null,firstDown:null}
  const save=()=>writeFileSync(join(dir,'result.json'),JSON.stringify(summary,null,2)+'\n')
  summary.observer=process.env.CF_OBSERVER==='1'?'idle-native':'marker'
  const independent=process.env.CF_PARTY_TRAVEL!=='manual'
  summary.travelMode=independent?'native-party':'captain'
  // A dedicated server has no speech panel. Leave ambient conversation
  // enabled for the text observation pair. Never open a voice device here.
  const hearTeam=process.env.CF_CAMPAIGN_CHAT==='1'&&process.env.CAMPFIRE_QA==='1'
  summary.dialogue=hearTeam?'team-text':'default'
  summary.tripEvents=[]
  const elapsed=()=>Math.floor((Date.now()-started)/1000)
  const report=(type,s)=>appendFileSync(record,JSON.stringify({type,wall:elapsed(),...s})+'\n')
  for(const srv of both){
    srv.send(probe)
    srv.send('TheSim:SetTimeScale('+speed+')')
  }
  let active=master
  const cursors=new Map(both.map(s=>[s,s.lines.length]))
  const ask='local p;for _,e in pairs(Ents)do if e.prefab=="multiplayer_portal" or e.prefab=="multiplayer_portal_moonrock" then p=e:GetPosition();break end end;assert(p,"CF_TEST_FAIL start portal");local o=TheWorld.cfanchor;o.Transform:SetPosition(p:Get());local P=require("campfire_party");local g=P.command(o,"'+run+'");TheWorld.cfcrew=g;'+(hearTeam?'assert(P.testServer);g.mode="radio";print("CF_TEAM_TEXT",g.mode);':'')+'for _,k in ipairs({"lin","man"})do local a=g[k];if a then assert(a.inst.components.inventory:NumItems()==0 and not a.inst.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY),"CF_TEST_FAIL inventory not empty") end end;print("CAMP_START",g.session,g.shard);CampReport();P.command(o,"'+escape(command)+'")'
  master.send(ask)
  const session=clean(await master.wait('CAMP_START')).at(-2)
  if(hearTeam)assert(master.lines.some(l=>/CF_TEAM_TEXT\s+radio/.test(l)))
  assert(/^\d+-\d+$/.test(session))
  if(independent)for(const srv of both)srv.send('TheWorld.cfWatch="'+session+'"')
  else master.send('local g=TheWorld.cfcrew;g.independent=false;g.gateChoice=false')
  const initial=parse(await master.wait('CAMP_PROGRESS'),'CAMP_PROGRESS')
  assert.equal(initial.tech+initial.items+initial.kills+initial.down,0)
  assert.deepEqual(Object.keys(initial.actors).sort(),run==='both'?['lin','man']:['lin'])
  report('start',initial)
  console.log('CAMPAIGN',id,run,label,session,'empty',initial.time)
  let next=0,lastTime=initial.time,lastWall=0
  const requested=new Set()
  let enrolled=false
  let last,reason=''
  try{
    while(!reason){
      let s
      if(independent){
        // Both probes are read-only. Observe the team wherever it actually
        // exists. The runner never serialises the crew or moves the captain.
        for(let attempt=0;attempt<40;++attempt){
          const readings=await Promise.all(both.map(async srv=>{
            const at=srv.lines.length
            srv.send('CampReport()')
            return parse(await srv.wait('CAMP_PROGRESS',15000,at),'CAMP_PROGRESS')
          }))
          const live=readings.filter(v=>!v.empty)
          if(live.length===1){
            s=live[0]
            const current=s.zone==='surface'?master:caves
            assert.equal(s.remote,current===caves,'队长仍在地面，洞内必须是独立队伍')
            if(active!==current){
              summary.transitions.push({from:active===master?'surface':'caves',day:s.day,elapsed:s.time-initial.time,wall:elapsed(),via:'mod'})
              console.log('PASS autonomous party',active.shard,current.shard,Object.keys(s.actors).length)
              active=current
            }
            break
          }
          if(live.length===2&&attempt>=2)throw Error('独立过洞后两边同时出现队伍')
          await delay(300)
        }
        assert(s,'独立过洞等待期内未见队伍')
      }else{
        const at=active.lines.length
        active.send('CampReport()')
        s=parse(await active.wait('CAMP_PROGRESS',15000,at),'CAMP_PROGRESS')
      }
      assert.deepEqual(Object.keys(s.actors).sort(),Object.keys(initial.actors).sort())
      if(s.active)enrolled=true
      if(!enrolled&&elapsed()>25)throw Error('毕业目标未被接收')
      if(s.ghost&&!summary.firstGhost)summary.firstGhost={day:s.day,wall:elapsed(),seconds:s.time-initial.time}
      if(s.down>0&&!summary.firstDown)summary.firstDown={day:s.day,wall:elapsed(),seconds:s.time-initial.time,who:Object.keys(s.actors).filter(k=>s.actors[k].down)}
      const fresh=(independent?both:[active]).flatMap(server=>{
        const delta=server.lines.slice(cursors.get(server))
        cursors.set(server,server.lines.length)
        return delta
      })
      for(const row of fresh){
        if(/CF_FAULT|LUA ERROR|CF_TEST_FAIL|TRIP_ERROR/.test(row))throw Error(row.slice(0,220))
        if(/\] TRIP_(?:BEGIN|IN|OUT|ABORT|ACK|STANDBY|VISIT|RETURN)\s/.test(row))summary.tripEvents.push({wall:elapsed(),day:s.day,event:row.split('] ').at(-1).slice(0,100)})
        const routed=row.match(/\[Campfire\] ORDER\s+(lin|man)\s+(\w+)/)
        if(routed){
          assert.equal(routed[2],'strategy','只接受最初的毕业指令')
          assert(!requested.has(routed[1]),'同一角色不能在对照中接受第二份指令')
          requested.add(routed[1])
          summary.orders=requested.size>0?1:0
        }
        const choice=row.match(/\[Campfire\] CHOICE\s+(lin|man)\s+(\w+)\s+(\d+)\s+(\w+)/)
        if(choice){
          const choices=summary.decisions[choice[1]]??={}
          choices[choice[4]]=(choices[choice[4]]||0)+1
        }
        if(row.includes('] request failed'))summary.errors++
        if(/\[Campfire\] (?:MADE|BUILT|ESCAPE_HOME|SIDEARM|PACK_WEAPON|SPARE_SPEAR|GEM_ROUTE|CHANGE_HUNT|PACK_HEART|USE_SHORT_TORCH|INDEPENDENT_JOURNEY|TRIP_BEGIN|TRIP_IN|TRIP_OUT|TRIP_ACK|TRIP_ABORT|TRIP_VISIT|TRIP_STANDBY|TRIP_RETURN|SECURE_LIGHT|NIGHT_STOCK|CANARY_CAGED|CANARY_READY|CANARY_DROP|CAP_CHANGED|LURE_DISTANCE|BIRD_CAUGHT|CAGE_PACKED|CAGE_PLACED|SAVE_MEAT|NIGHT_PLAN|LAMP_LINK|WEB_COUNTER|ICE_CAST|ICE_FISH|TEAM_FINISH|PACK_LUNCH|WATCH_DAY|LAMP_CACHE|HAT_RESERVE|COOL_PACKED|HOLD_LIGHT|NIGHT_DATE|TEAM_INVITE|CAMP_FIRE|CRAB_SHORT|CRAB_CRAFT|DISPATCH|WARM_PACKED|WARM_PLACED|ALTAR_PAID|TRIP_CATCH|TRIP_TRAP|TRIP_ICE|FORGE_LOAD|FORGE_READY|TRAVEL_SPACE|ROAD_FOOD|FOOD_CACHE|TRIP_INVITE|TRIP_MEAL|PACK_MEAL|ROOT_BUNDLE|CRAB_FREEZE|CRAB_STAFF|PATCH_LEAK|HULL_MEND|DECK_THROW|SHADOW_IN|GAME|CHECKTRAP|PAIR_BULB|SEA_REASON|FIRE_SEEN|FIRE_OUT|PUMP_FUEL|WEAR_RELIC|LABYRINTH_LOOT|CRAB_GEM|CRAB_CLEAR|CRAB_READY|SEA_REUSE|SEA_HOME|SEA_HARVEST|SHARE_WAIT|SEA_LAUNCH|SEA_HOP|SEA_ON|POND_PLAN|POND_RETURN|FISH_SIDE|WIELD|FOOD_SPACE|NOVA_RUN|PREY_TRAIL|GOT|SHARED_POT|SEA_BEACH|SEA_REALIGN|BOARD_SHIP|KEEL_LAUNCH|ROW_BACK|GEAR_CHECK|SLAM_STEP|MISSED_LIGHT|WEB_RESERVE|SWALLOWED|SPAT_OUT|CHAIN_ORE|GOLD_TRADE|GECKO_SHED|SOUP_SIDE|AVOID_BEAM|SCION_WATCH|THAW_BEGIN|THAWED|DECK_DUEL|GATE_ENTRY|GATE_RETURN|GATE_ROUTE|BULB_TRIP|SOUP_WAIT|SEA_MADE|SEA_LAND|SEA_SINK|SEA_ASHORE|LEND_BULB|GIANT_SEEN|RITUAL_SHARE|HEAT_SWAP|TRIP_VITALS|TRAVEL_LIGHT|CAVE_RETURN_PATH|FIELD_FUEL|WARMED|GUARD_KEY|GIANT_SPACE|RUINS_MINE|LAMP_SAFE|ICE_FOR_CATCH|ICE_STOP|ICE_CACHE|TRAVEL_MEAL|WINTER_WEB|HAND_SPACE|REPACK|GEM_PIVOT|SECOND_LAMP|RETURN_BULBS|WORM_MOVE|LUNAR_CAPTURE|LUNAR_CAGE|ABOARD_WAIT|NIGHT_READY|DETOUR_DONE|REST_PREP|FED|DIVIDE_LOAD|CARE|COVER_MATE|PACK_SUIT|COVER_RESCUE|LOST_AGGRO|HUNT_TRAIL|HUNT_NEAR|FIELD_TRACK|RETRY_CHEST|CHEST_BLOCKED|WEAR_TOPHAT|PLAN_PAUSE|PLAN_RETURN|PLAN_ROUTE|INTERCEPT|PROTOTYPE|ARMOR_RESERVE|SANITY_ENCOUNTER|SANITY_SWAP|SANITY_LOW|DARK_DAMAGE|WEATHER_DAMAGE|RETREAT|ENGAGE|DUEL|CALM_FOOD|REARM|LOST_BOSS|BOSS_BEGIN|BOSS_KILL|ACHIEVED|REPAIR_ALTAR|PORTAL_READY|DOWN|GATHER|JOURNEY|FOOD_RESCUE|DAY_PLAN|TACTIC|PROJECT|PACKED|TECH_COST|TOOL_READY|FUEL_STOCK|WINTER_STORE|FOOD_RESCUE|ASSIST_BEGIN|ASSIST_GIVEN|CAST|LANDED_FISH|TRAP_STOCK|TRAP_REPLACED|TRAP_WORN|RUINS_ROUTE|CAVE_PACK|PREY|CHANGE_AREA|BACKSTEP|STOKE|ATE|REPLANT|RATION|SERVE|LOOT|COOKPOT|TRAP|HANDOFF|PRESERVE_FUEL|USE_CATCH|RECEIPT|WITHDRAW|INTERRUPT|RESUME|LANDED_FISH|CLEAN_FISH|HEALED|LANTERN_FUEL|LANTERN_OFF|LANTERN_ON|CHILL|PACK_LIGHT|BOSS_HIT|STOW|PUT_ASIDE|FREE_SLOT|BACK_SAFE|RETURN_SAFELY|HEART_COST|RESCUE_OK|RESCUE_PLAN|MEET|BOSS_DEFEAT|PILLAR|TOUGH_TOOL|TWIN_SWITCH|SUN_HAT|COOL|COOLED|COOL_SNACK|COOL_FIRE|HEAL_READY|HEAL_BEGIN|REST_START|REST_END|WEB_STEP|WEB_GUARD|WEB_EMPTY|WEB_ENTER|WEB_OUT|LIGHT_ROUTE|LEECH_HIT|FISH_RESERVE|BREAK_AWAY|REBUILD|BANTER|SNACK_SLOT|SUPPLY_STOP|FIELD_FOOD|CAVE_TRAIL|CAVE_EDGE|TRACK_RISK|TRACK_LOST|TRACK_PRINT|FOCUS|REFRESH|EXPEDITION|NEXT_STAGE|ICE_HOME|WORK_LOOT|RALLY|LANDED|ORDER|HURT|CHOICE|request failed)\s/.test(row))report('event',{day:s.day,zone:s.zone,text:row.trim().slice(0,300)})
      }
      if(s.time>lastTime){lastTime=s.time;lastWall=elapsed()}
      assert(elapsed()-lastWall<75,'服务器游戏时间没有继续前进')
      last=s
      for(const [key,value] of Object.entries(s.done||{})){
        if(!summary.facts[key]){
          summary.facts[key]={...value,wall:elapsed()}
          console.log('MILESTONE',id,key,value.role,value.day,value.elapsed,elapsed())
        }
      }
      const actors=Object.values(s.actors)
      if(actors.some(a=>a.fault))throw Error('出现动作异常')
      if(actors.every(a=>a.down))reason='全队倒地'
      if(days>0&&s.day>days)reason='已达到本轮观察天数'
      if(s.tech===5&&s.items===3&&s.required>0&&s.kills===s.required){
        assert(Object.keys(summary.facts).length===8+s.required)
        reason='全目标达成'
        summary.complete=true
      }
      if(s.time>=next||reason){
        report('sample',s)
        next=s.time+30
        summary.last=s; summary.wallSeconds=elapsed(); summary.gameSeconds=s.time-initial.time
        save()
        console.log('RUN',id,s.day,s.phase,s.season,s.time,s.zone,s.tech,s.items,s.kills,s.down,actors.map(a=>[a.hp,a.hunger,a.temp,a.job,a.stage].join('/')).join(' | '))
      }
      const gate=fresh.find(l=>l.includes('[Campfire] PORTAL_READY'))
      if(gate&&!reason&&!independent){
        const to=active===master?caves:master
        cursors.set(to,to.lines.length)
        const sent=await cross(active,to,gate,session)
        assert.equal(sent.journey?.active,true)
        summary.transitions.push({from:s.zone,day:s.day,elapsed:s.time-initial.time,wall:elapsed()})
        active=to
        continue
      }
      if(!reason)await delay(1450)
    }
  }catch(error){summary.error=String(error.message).split(/\r?\n/)[0].replace(/CF_(?:MOVE_BYTES|PACKET|WITNESS_RECORD).*/,'[传输数据已略]').slice(0,180);reason='引擎或测试连接异常';throw error}
  finally{
    summary.stopped=reason;summary.last=last;summary.wallSeconds=elapsed();summary.gameSeconds=(last?.time||lastTime)-initial.time
    summary.ended=new Date().toISOString()
    summary.sameCodeAtExit=build===versionDigest(root)
    summary.participants=[...requested].sort()
    summary.goalReceived=enrolled
    save()
    console.log('RESULT',id,reason,summary.gameSeconds,elapsed(),Object.keys(summary.facts).join(','))
  }
}
