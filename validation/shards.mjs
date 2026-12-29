import {copyCave,deep} from './deep.mjs'
import {independent} from './independent.mjs'
import {caveBird} from './canary.mjs'
import {spawn} from 'node:child_process'
import {randomBytes} from 'node:crypto'
import {passage,lighting} from './passage.mjs'
import {campaign,setupPair,sealPair} from './campaign.mjs'
import {cpSync,mkdirSync,readFileSync,writeFileSync} from 'node:fs'
import {join} from 'node:path'
import {fileURLToPath} from 'node:url'
import {createInterface} from 'node:readline'
import {setTimeout as delay} from 'node:timers/promises'
import assert from 'node:assert/strict'

const root=fileURLToPath(new URL('../',import.meta.url))
if(!process.env.DST_ROOT)throw Error('Set DST_ROOT to your isolated test installation. See DEVELOPMENT.md.')
const cwd=join(process.env.DST_ROOT,'bin64')
const storage=join(root,'runtime','worlds')
const below=process.env.CF_DEEP==='1'
if(process.env.CAMPFIRE_QA!=='1'){
  const state=await fetch('http://127.0.0.1:17846/health',{redirect:'error',signal:AbortSignal.timeout(2500)}).then(r=>r.json()).catch(()=>null)
  if(['cloud','local'].includes(state?.mode))throw Error('请启用 CAMPFIRE_QA=1 和隔离服务，避免测试使用玩家的 API 额度。')
}
assert(!below||!process.env.CF_CAMPAIGN)
const trial=process.env.CF_CAMPAIGN?setupPair(root,storage):null
const cluster=below?'EquippedCave_'+Date.now():trial?.cluster||(process.env.CF_SOLO_GATE==='1'?'Independent_'+Date.now():process.env.CF_CANARY==='1'?'Canary_'+Date.now():process.env.CF_CAVE_LIGHT==='1'?'LightTrip_'+Date.now():process.env.CF_CAVE_ABORT==='1'?'Bailout_'+Date.now():process.env.CF_OTHER_EXIT==='1'?'OtherGate_'+Date.now():process.env.CF_OBSERVER_GHOST==='1'?'Observer_ghost':process.env.CF_OBSERVER==='1'?'Observer_passage':'Pair')
const pair=trial?.pair||join(storage,'CampfireQA',cluster)
mkdirSync(storage,{recursive:true})
if(below)copyCave(storage,pair)
else if(!trial)cpSync(join(root,'validation','cluster'),pair,{recursive:true})
// Generate a loopback shard key in the QA copy only.
const ini=join(pair,'cluster.ini')
const template=readFileSync(ini,'utf8')
if(template.includes('__GENERATE_FOR_LOCAL_TEST__')){
  writeFileSync(ini,template.replace('__GENERATE_FOR_LOCAL_TEST__',randomBytes(24).toString('hex')))
}
// Keep development exercises off both ports used by the timed comparison.
if(process.env.CF_SIDEPORT==='1'){
  assert(!trial&&process.env.CAMPFIRE_QA==='1'&&/^(?:Independent|EquippedCave|Canary|LightTrip)_\d+$/.test(cluster))
  for(const part of ['cluster.ini','Master/server.ini','Caves/server.ini']){
    const path=join(pair,part)
    const original=readFileSync(path,'utf8')
    const edited=original.replace(/^(master_port|server_port|master_server_port|authentication_port)(\s*=\s*)(\d+)/gm,
      (all,k,eq,port)=>k+eq+String(Number(port)+(k==='server_port'?-12:176)))
    assert.notEqual(original,edited,'no isolated ports in '+part)
    writeFileSync(path,edited)
  }
}
const servers=[]
function launch(shard) {
  cpSync(join(root,'test','Master','modoverrides.lua'),join(pair,shard,'modoverrides.lua'))
  const child=spawn(join(cwd,'dontstarve_dedicated_server_nullrenderer_x64.exe'),[
    '-persistent_storage_root',storage,'-conf_dir','CampfireQA','-cluster',cluster,
    '-shard',shard,'-offline','-bind_ip','127.0.0.1','-skip_update_server_mods'
  ],{cwd,windowsHide:true,stdio:['pipe','pipe','pipe']})
  const lines=[]
  const closed=new Promise(resolve=>child.once('close',resolve))
  const server={child,shard,lines,closed,
    send(command) {
      if (child.exitCode!=null || child.stdin.destroyed) throw Error(shard+' stopped')
      child.stdin.write(command+'\n')
    },
    async wait(marker,timeout=15000,offset=0) {
      const until=Date.now()+timeout
      while (Date.now()<until) {
        const found=lines.slice(offset).find(line=>line.includes(marker))
        if(found) return found
        if(child.exitCode!=null || lines.some(line=>/LUA ERROR|CF_FAULT|CF_TEST_FAIL|SOCKET_PORT_ALREADY_IN_USE|Server failed to start/.test(line))) break
        await delay(150)
      }
      throw Error(shard+' waiting for '+marker+'\n'+lines.slice(-14).filter(l=>!/CF_(?:MOVE_BYTES|PACKET|WITNESS_RECORD)/.test(l)).slice(-9).join('\n'))
    }
  }
  for(const stream of [child.stdout,child.stderr]) {
    createInterface({input:stream}).on('line',line=>{
      if (line.includes('RemoteCommandInput:')) return
      lines.push(line)
      if (/TRIP_(?:BEGIN|ACK|IN|OUT|REUNION|RELOAD|VISIT|STANDBY|RETURN|ERROR|ABORT)|CF_TRIP_|CF_RESULT|CF_RELIC|ACHIEVED|REPAIR_ALTAR|CF_READY|CF_ENTER|Telling Client our new session|LUA ERROR|CF_FAULT|Shard [Cc]onnect|[Cc]onnected to master|WORLD_TIMER|WORLD_WATCH|WORLD_FORWARD|WORLD_REMOTE|CF_GHOST_STATE/.test(line)) console.log(shard,line)
    })
  }
  child.stdin.on('error',error=>console.warn(shard,error.message))
  servers.push(server)
  return server
}

async function setup(server) {
  await server.wait('Telling Client our new session',180000)
  if(process.env.CAMPFIRE_QA==='1')server.send('require("campfire_party").testServer=true')
  const offset=server.lines.length
  server.send('if TheWorld.cfanchor and TheWorld.cfanchor:IsValid() then print("CF_READY",TheWorld:HasTag("cave"),TheShard:GetShardId()) else for _,obj in pairs(Ents) do if obj.Transform and obj:IsOnValidGround() and obj.components.pickable then local owner=SpawnPrefab("flint");owner.persists=false;owner.Transform:SetPosition(obj.Transform:GetWorldPosition());owner:AddComponent("campfirebond");TheWorld.cfanchor=owner;print("CF_READY",TheWorld:HasTag("cave"),TheShard:GetShardId());break end end end')
  const status=await server.wait('CF_READY',12000,offset)
  assert(status.includes(server.shard==='Caves'?'true':'false'))
}

async function migrate(source,destination,serial) {
  const start=source.lines.length
  source.send('local owner=TheWorld.cfanchor;local record=owner.components.campfirebond:OnSave();local encoded=json.encode(record);local hex=string.gsub(encoded,".",function(char) return string.format("%02x",string.byte(char))end);for pos=1,#hex,160 do print("CF_PACKET",string.sub(hex,pos,pos+159)) end;require("campfire_party").detach(owner);print("CF_SENT",#encoded)')
  const done=await source.wait('CF_SENT',15000,start)
  const hex=source.lines.slice(start).filter(line=>line.includes('CF_PACKET')).map(line=>line.split('CF_PACKET')[1].trim()).join('')
  const encoded=Buffer.from(hex,'hex').toString('utf8')
  assert.equal(Buffer.byteLength(encoded),Number(done.trim().split(/\s+/).at(-1)))
  const data=JSON.parse(encoded)
  assert.equal(data.session,serial)
  const bytes=Buffer.from(encoded)
  const mark=destination.lines.length
  destination.send('TheWorld.cfpacket=""')
  for (let cursor=0;cursor<bytes.length;cursor+=100) {
    const piece=[...bytes.subarray(cursor,cursor+100)].map(value=>'\\'+String(value).padStart(3,'0')).join('')
    destination.send('TheWorld.cfpacket=TheWorld.cfpacket.."' + piece + '"')
  }
  destination.send('local owner=TheWorld.cfanchor;owner.migrationpets={};owner.components.campfirebond:OnLoad(json.decode(TheWorld.cfpacket));local team=require("campfire_party").save(owner);print("CF_ENTER",team.session,#owner.migrationpets);TheWorld.cfpacket=nil')
  const entered=await destination.wait('CF_ENTER',15000,mark)
  assert(entered.includes(serial))
  assert.equal(Number(entered.trim().split(/\s+/).at(-1)),2)
  destination.send('local owner=TheWorld.cfanchor;local crew=require("campfire_party").command(owner,"stop");local vitals=require("campfire_vitals");print("CF_RESULT",vitals.count(crew.lin.inst,"twigs"),vitals.count(crew.man.inst,"flint"),crew.lin.inst.components.health.currenthealth,crew.man.inst.components.health.currenthealth,crew.shard,crew.home~=nil);owner.migrationpets=nil')
  const outcome=await destination.wait('CF_RESULT',15000,mark)
  assert.match(outcome,/CF_RESULT\s+7\s+4\s+105\s+150/)
  assert.match(outcome,destination.shard==='Caves'?/caves\s+false/:/surface\s+true/)
}

async function connect() {
  const master=launch('Master')
  const caves=launch('Caves')
  await Promise.all([setup(master),setup(caves)])
  let connected=false
  for(let attempt=0;attempt<10 && !connected;attempt++) {
    const offset=master.lines.length
    master.send('print("CF_LINK",Shard_IsWorldAvailable("2"))')
    const ready=await master.wait('CF_LINK',4000,offset)
    connected=ready.includes('true')
    if(!connected) await delay(1100)
  }
  assert(connected,'Cave shard did not connect')
  // The secondary world may replace its first world object when syncing with Master.
  await caves.wait('secondary shard LUA is now ready',25000)
  await Promise.all([setup(master),setup(caves)])
  return {master,caves}
}
async function restartTestPair(master,caves){
  assert(!trial&&cluster.startsWith('Independent_')&&process.env.CF_TRIP_REBOOT==='1')
  for(const s of [caves,master]){
    if(s.child.exitCode==null)s.send('c_shutdown(true)')
    assert.equal(await Promise.race([s.closed,delay(45000,null,{ref:false})]),0,'未能保存并关闭专项服务器 '+s.shard)
    assert(s.lines.some(l=>l.includes('Serializing world:')),'分片未写入快照 '+s.shard)
  }
  console.log('CF_TRIP_RESTART',cluster)
  return connect()
}
try {
  const {master,caves}=await connect()
  if(trial){
    await campaign(root,pair,master,caves)
  }else if(below){
    await deep(caves,master)
  }else if(process.env.CF_SOLO_GATE==='1'){
    await independent(master,caves,restartTestPair)
  }else if(process.env.CF_CANARY==='1'){
    await caveBird(master,caves)
  }else if(process.env.CF_CAVE_LIGHT==='1'){
    await lighting(master,caves)
  }else if(process.env.CF_PASSAGE==='1'){
    await passage(master,caves)
  }else{
  master.send('local owner=TheWorld.cfanchor;local party=require("campfire_party");local crew=party.command(owner,"both");party.command(owner,"stop");party.command(owner,"here");crew.lin.inst.components.health:SetPercent(.6);local function grant(inst,name,amount)local item=SpawnPrefab(name);item.components.stackable:SetStackSize(amount);inst.components.inventory:GiveItem(item)end;grant(crew.lin.inst,"twigs",7);grant(crew.man.inst,"flint",4);print("CF_CREATED",crew.session)')
  const session=(await master.wait('CF_CREATED')).trim().split(/\s+/).at(-1)
  await migrate(master,caves,session)
  const watch=master.lines.length
  caves.send('local o=TheWorld.cfanchor;o:AddTag("playerghost");o:PushEvent("ms_becameghost");print("CF_GHOST_STATE",o:HasTag("playerghost"),Shard_IsWorldAvailable(SHARDID.MASTER))')
  await master.wait('WORLD_TIMER\thold',14000,watch)
  caves.send('local o=TheWorld.cfanchor;o:RemoveTag("playerghost");o:PushEvent("ms_respawnedfromghost")')
  await master.wait('WORLD_TIMER\trestore',14000,watch)
  await migrate(caves,master,session)
  console.log('PASS · 地面和洞穴已相连，队伍记录双向导入通过')
  if(process.env.CF_RELICS==='1'){
    await migrate(master,caves,session)
    caves.send('local p=TheWorld.cfanchor;local party=require("campfire_party");party.command(p,"lin");local g=party.command(p,"stop");local a=g.lin;local i=a.inst;local function give(k,n)local v=SpawnPrefab(k);if n>1 then v.components.stackable:SetStackSize(n) end;assert(i.components.inventory:GiveItem(v)) end;give("thulecite",17);give("nightmarefuel",12);give("flint",4);give("livinglog",3);give("cutgrass",8);give("twigs",4);give("carrot",5);local pos=i:GetPosition();local offset=FindWalkableOffset(pos,1,3.5,15,true,true);assert(offset);local broken=SpawnPrefab("ancient_altar_broken");broken.Transform:SetPosition((pos+offset):Get());TheWorld.cfcrew=g;TheSim:SetTimeScale(3);print("CF_RELIC_BEGIN",g.shard,i.components.health.currenthealth)')
    await caves.wait('CF_RELIC_BEGIN')
    caves.send('local p=TheWorld.cfcrew.lin.inst:GetPosition();for n=1,4 do local off=FindWalkableOffset(p,n*1.5,4+n,36,true,true);if off then local st=SpawnPrefab("ruins_statue_head_nogem");st.Transform:SetPosition((p+off):Get());print("CF_RELIC_STATUE",st.GUID) end end;local i=TheWorld.cfcrew.lin.inst;local b=i.components.inventory;local pay=b.ConsumeByName;TheWorld.paid={};b.ConsumeByName=function(self,k,n,...) local before=require("campfire_vitals").count(i,k);local r=pay(self,k,n,...);local delta=before-require("campfire_vitals").count(i,k);TheWorld.paid[k]=(TheWorld.paid[k] or 0)+delta;print("CF_RELIC_SPENT",k,n,delta);return r end')
    for(const [step,id] of [['ancient','ancient_altar'],['crown','ruinshat'],['mail','armorruins'],['club','ruins_bat']]){
      const start=caves.lines.length
      caves.send('local a=TheWorld.cfcrew.lin;a.paused=false;require("campfire_missions").start(a,{goal="'+step+'",directed=true})')
      await caves.wait('ACHIEVED\tlin\t'+id,55000,start)
    }
    caves.send('local g=TheWorld.cfcrew;local i=g.lin.inst;local v=require("campfire_vitals");local result=require("campfire_journey").summary(g);print("CF_RELIC_END",g.shard,result.items,v.count(i,"ruinshat"),v.count(i,"armorruins"),v.count(i,"ruins_bat"),v.count(i,"nightmarefuel"),v.count(i,"livinglog"),v.count(i,"thulecite"),TheWorld.paid.thulecite,TheWorld.paid.nightmarefuel,TheWorld.paid.livinglog)')
    const final=await caves.wait('CF_RELIC_END')
    console.log(final)
    assert.match(final,/CF_RELIC_END\s+caves\s+3\s+1\s+1\s+1\s+\d+\s+0\s+\d+\s+14\s+12\s+3/)
    assert(caves.lines.some(l=>/WORK_LOOT\s+lin\s+ruins_statue/.test(l)),'缺铥矿时必须开采雕像')
    assert(caves.lines.some(l=>/MADE\s+lin\s+pickaxe/.test(l)))
    assert(caves.lines.some(l=>l.includes('REPAIR_ALTAR')))
    console.log('PASS · 洞穴破损祭坛实物修复，三件装备入包，已扣材料')
  }
  }
} finally {
  for(const server of servers.reverse()) {
    if (server.child.exitCode==null) {
      if(server.lines.some(line=>line.includes('Telling Client our new session'))) server.send('c_shutdown(false)')
      else server.child.kill()
      const timeout=setTimeout(()=>{if(server.child.exitCode==null) server.child.kill()},10000)
      timeout.unref()
      await delay(600)
    }
  }
  const exit=await Promise.all(servers.map(s=>s.closed))
  if(trial&&process.env.CF_CAMPAIGN==='seed'){
    assert(exit.every(n=>n===0),'世界退出时保存失败')
    sealPair(pair)
  }
}
