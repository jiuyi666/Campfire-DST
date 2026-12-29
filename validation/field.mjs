import {lateSuites,checkLate} from './field-late.mjs'
import {seaSuites,seaCheck} from './field-sea.mjs'
import {ruinSuites,ruins} from './field-ruins.mjs'
import {expeditionSuites,tripCheck} from './field-expedition.mjs'
import {pointAtHerd,roamHerd} from './field-herd.mjs'
import {surfaceBird} from './canary.mjs'
import {openSuites,commission} from './field-open.mjs'
import {defenseSuites,defense} from './field-defense.mjs'
import {planSuites,checkPlans} from './field-plans.mjs'
import {incident,scenarios} from './field-survival.mjs'
import {checkSupplies,supplySuites} from './field-supplies.mjs'
// Use the shipped Lua in an offline, unsaved test world. No Steam client or player save is required.
import {spawn} from 'node:child_process'
import {cpSync,mkdirSync,writeFileSync,readFileSync,readdirSync,createWriteStream} from 'node:fs'
import {join} from 'node:path'
import {fileURLToPath} from 'node:url'
import {createInterface} from 'node:readline'
import {setTimeout as delay} from 'node:timers/promises'
import assert from 'node:assert/strict'
import {once} from 'node:events'
const root=fileURLToPath(new URL('../',import.meta.url))
const game=process.env.DST_ROOT
if(!game)throw Error('Set DST_ROOT to your isolated test installation. See DEVELOPMENT.md.')
const cwd=join(game,'bin64')
const storage=join(root,'runtime','worlds')
const staged=process.env.CF_STAGE
if(staged&&!/^stage-[a-z0-9]+$/.test(staged))throw Error('Invalid local stage')
const mods=join(game,'mods')
const source=staged?join(root,'runtime',staged,'mod'):join(root,'mod')
const suite=process.argv[2]??'orders'
const roster=process.env.CF_ROSTER??(suite==='solo'?'man':'both')
assert(['lin','man','both'].includes(roster))
if(!/^[a-z]+$/.test(suite))throw Error('invalid suite')
const qa=process.env.CAMPFIRE_QA==='1'
const id=process.env.CF_RUN||suite
if(!/^[A-Za-z0-9_-]+$/.test(id)) throw Error('invalid run id')
const clusterName=process.env.CF_WILD_WORLD||('Trial_'+id+'_'+Date.now())
if(!/^[A-Za-z0-9_-]+$/.test(clusterName)) throw Error('invalid cluster')
const cluster=join(storage,'CampfireQA',clusterName)
// The HUD case uses a paused party and local widget events only.
if(!qa||suite!=='hud'){
  const ready=await fetch('http://127.0.0.1:'+(qa?17848:17846)+'/health',{signal:AbortSignal.timeout(2000),redirect:'error'}).catch(()=>null)
  if(!ready?.ok) throw Error('请先启动篝火服务。')
  if(!qa&&['local','cloud'].includes((await ready.json()).mode))throw Error('为了不消耗玩家的 API 额度，请在隔离 QA 服务上运行游戏测试。')
}
mkdirSync(cluster,{recursive:true})
cpSync(join(root,'test'),cluster,{recursive:true})
if(ruinSuites.includes(suite)||['openherd','nativebell'].includes(suite)||openSuites.includes(suite)||['lightmeter','campmind','watchnight','lifelight','torchsupply','firesiege','lowfire','giantpath','giantfire','wild','light','lantern','hearth','observerlife','workshop','orb','twins','bedroll','duskreturn'].includes(suite)) {
  const map=join(cluster,'Master','worldgenoverride.lua')
  writeFileSync(map,readFileSync(map,'utf8').replace('day = "onlyday"','day = "default"'))
}
function modFiles(rel=''){
  return readdirSync(join(source,rel),{withFileTypes:true}).flatMap(e=>{
    const path=rel?rel+'/'+e.name:e.name
    return e.isFile()?[path]:e.isDirectory()&&!e.isSymbolicLink()?modFiles(path):[]
  })
}
const checkedFiles=modFiles()
assert(checkedFiles.includes('modmain.lua')&&checkedFiles.includes('modinfo.lua')&&checkedFiles.includes('scripts/campfire_party.lua'),'模组源码不完整')
for(const name of checkedFiles){
  assert(readFileSync(join(source,name)).equals(readFileSync(join(mods,'campfire_local',name))),name+' 未同步到游戏，请先运行 install.ps1')
}
const serverFile=join(cluster,'Master','server.ini')
const lane=Number(process.env.CF_LANE||0)
assert(Number.isInteger(lane)&&lane>=0&&lane<=5)
writeFileSync(serverFile,readFileSync(serverFile,'utf8').replace('11016',String(11008+lane)).replace('27987',String(28007+lane)).replace('8798',String(8908+lane)))
const log=createWriteStream(join(root,'runtime','field-'+id+'.log'))
const lines=[]
const server=spawn(join(cwd,'dontstarve_dedicated_server_nullrenderer_x64.exe'),[
  '-persistent_storage_root',storage,'-conf_dir','CampfireQA','-cluster',clusterName,'-shard','Master',
  '-offline','-bind_ip','127.0.0.1','-skip_update_server_mods'
],{cwd,windowsHide:true,stdio:['pipe','pipe','pipe']})
const closed=once(server,'close')
for(const stream of [server.stdout,server.stderr]) createInterface({input:stream}).on('line',line=>{
  if(line.includes('RemoteCommandInput:'))return
  lines.push(line)
  log.write(line+'\n')
  if(!line.includes('CF_TEST_MOVES')&&/CF_TEST|CF_FAULT|LUA ERROR|error calling|Telling Client our new session|Campfire\] (ORDER|MADE|DONE|HANDOFF|INTERRUPT|RESUME)|Campfire\]\s+(lin|man)\s/.test(line))console.log(line.trimEnd())
})
server.stdin.on('error',()=>{})
const send=lua=>server.stdin.write(lua+'\n')
const escape=str=>[...Buffer.from(str)].map(n=>'\\'+String(n).padStart(3,'0')).join('')
const input=text=>'Q:order("'+escape(text)+'")'
const order=text=>send(input(text))
async function wait(expr,timeout=45000,offset=0){
  const until=Date.now()+timeout
  while(Date.now()<until){
    if(server.exitCode!=null || lines.some(line=>/LUA ERROR|CF_FAULT|Error executing|error calling|CF_TEST_FAIL|stack traceback|Server failed to start|SOCKET_PORT_ALREADY_IN_USE/.test(line)))break
    const line=lines.slice(offset).find(s=>expr.test(s))
    if(line)return line
    await delay(130)
  }
  throw Error('等待 '+expr+' 失败\n'+lines.slice(-12).join('\n'))
}
let number=0
async function inspect(){
  const marker='CF_CHECK_'+(++number)+'_'
  const extra=(openSuites.includes(suite)||suite==='mineonly'||suite==='plainstew'||suite==='linkloss')?'s.ledger=Q:ledger();':suite==='drill'?'if Q.enemy then s.raid=Q:raid() end;':['arcane','relics','dig','webs','arsenal'].includes(suite)?'s.journey=require("campfire_journey").summary(Q.g);':suite==='charcoal'?'s.grove=Q:grove();':['duel','sequence','withdraw','wildmeal','sleepmeal','amend','boards','gold','house','meals','fallback','herd','tasks','factory'].includes(suite)?'s.ledger=Q:ledger();s.cattle=Q:cattle();':''
  send('local s=Q:state();s.camp=Q:camp();if s.lin or s.man then s.garden=Q:garden() end;'+extra+'s.ghost=Q.owner:HasTag("playerghost");s.day=TheWorld.state.cycles+1;s.phase=TheWorld.state.phase;print("'+marker+'",json.encode(s))')
  const row=await wait(new RegExp(marker),6500)
  return JSON.parse(row.split(marker)[1].trim())
}
async function check(name,predicate,seconds=40){
  let state
  const until=Date.now()+seconds*1000
  while(Date.now()<until){
    state=await inspect()
    if(predicate(state)){console.log('PASS',name,JSON.stringify([state.lin?.label,state.man?.label]));return state}
    await delay(580)
  }
  throw Error(name+' 超时 '+JSON.stringify(state))
}
const evidence=[]
function record(name,state){evidence.push({name,...state})}
try{
  await wait(/Telling Client our new session identifier/,105000)
  if(staged){
    send('print("CF_TEST_STAGED",MODS_ROOT,type(require("campfire_craft").onGround))')
    await wait(/CF_TEST_STAGED.*function/,9000)
  }
  if(qa)send('require("campfire_party").testServer=true')
  if(suite==='wild'||suite==='observerlife'||suite==='workshop'||['openherd','nativebell'].includes(suite)||openSuites.includes(suite))send('TheWorld.cfstartportal=true')
  if(['herd','duel','withdraw'].includes(suite))send('TheWorld.cfTestIsolateHerd=true')
  for(const line of readFileSync(join(root,'validation','field.lua'),'utf8').split(/\r?\n/)){
    if (line.trim()==='Q:setup()'&&['openherd','nativebell'].includes(suite))send(pointAtHerd)
    if (line.trim()&&!line.startsWith('--')) send(line)
    if(suite==='pondtrail'&&line.startsWith('function Q:safe(pos)')){
      // The fixture tests remembering the pond 82 units away. A world-generated
      // pond within the 39-unit observation radius correctly wins in actual play.
      send('local safe=Q.safe;local function dry(p) for _,e in ipairs(TheSim:FindEntities(p.x,0,p.z,41,nil,{"INLIMBO","FX"})) do if e.prefab=="pond" or e.prefab=="pond_mos" or e.prefab=="pond_cave" then return false end end return true end;function Q:safe(p) if not safe(self,p) or not dry(p) then return false end;for t=0,47 do local v=Vector3(math.cos(t*PI/24),0,math.sin(t*PI/24));local clear=true;for k=0,87,3 do if not TheWorld.Map:IsPassableAtPoint((p+v*k):Get()) then clear=false break end end;if clear and dry(p+v*76) then self.pondAngle=t return true end end;return false end')
    }
  }
  await wait(/CF_TEST_READY/)
  send('TheSim:SetTimeScale(2)')
  const initial=await inspect()
  record('start',initial)
  if(suite==='linkloss'){
    if(!qa||process.env.CF_MODEL_FIXTURE!=='offline-recovery')throw Error('请从 validation/linkloss.mjs 启动隔离演练。')
    const {linkLoss}=await import('./field-linkloss.mjs')
    await linkLoss({send,wait,check,record,inspect,order,lines})
  }else if(seaSuites.includes(suite)){
    await seaCheck(suite,{send,wait,check,record,inspect,lines})
  }else if(ruinSuites.includes(suite)){
    await ruins(suite,{send,wait,check,record,inspect,lines})
  }else if(expeditionSuites.includes(suite)){
    await tripCheck(suite,{send,wait,order,check,record,lines,inspect})
  }else if(['openherd','nativebell'].includes(suite)){
    await roamHerd({send,order,wait,record,inspect,lines,kit:suite==='nativebell'})
  }else if(suite==='canary'){
    await surfaceBird({send,wait,record,inspect,lines})
  }else if(openSuites.includes(suite)){
    await commission(suite,{send,wait,order,check,record,lines,inspect})
  }else if(defenseSuites.includes(suite)){
    await defense(suite,{send,wait,order,check,record,lines,inspect})
  }else if(planSuites.includes(suite)){
    await checkPlans(suite,{send,wait,order,check,record,lines,inspect})
  }else if(scenarios.includes(suite)){
    await incident(suite,{send,wait,order,check,record,lines,inspect})
  }else if(suite==='gates'||suite==='gecko'){
    const {fieldGrowth}=await import('./field-growth.mjs')
    await fieldGrowth(suite,{send,wait,check,record,lines,inspect})
  }else if(['bulbkit','frozenfire','winterbox','warmkit','twobenches'].includes(suite)){
    const {snowChecks}=await import('./field-snow.mjs')
    await snowChecks(suite,{send,wait,check,record,lines,inspect})
  }else if(['kinggold','chainore','mineonly','plainstew'].includes(suite)){
    const {verifyGold}=await import('./field-gold.mjs')
    await verifyGold(suite,{send,order,wait,check,record,lines,inspect})
  }else if(['embers','flinger'].includes(suite)){
    const {fireCheck}=await import('./field-firewatch.mjs')
    await fireCheck(suite,{send,order,wait,check,record,inspect,lines})
  }else if(['mealspace','pondtrail','catchshare','surfmeal'].includes(suite)){
    const {forageCheck}=await import('./field-forage.mjs')
    await forageCheck(suite,{send,order,wait,check,record,lines})
  }else if(suite==='machine'){
    const {machine}=await import('./field-postgame.mjs')
    await machine({send,wait,inspect,record,lines})
  }else if(lateSuites.includes(suite)){
    await checkLate(suite,{send,wait,order,check,record,lines,inspect})
  }else if(supplySuites.includes(suite)){
    await checkSupplies(suite,{send,wait,order,check,record,lines,inspect})
  }else if(suite==='observerlife'){
    send('Q:order("stop");Q:order("leave");TheWorld:ListenForEvent("ms_playerjoined",function(_,p) print("CF_TEST_PRESENT",p.prefab,p:HasTag("player")) end);local p=Q.pos;Q.avatar=SpawnPrefab("wilson");Q.avatar.persists=false;Q.avatar.entity:SetCanSleep(false);Q.avatar.Transform:SetPosition(p:Get());print("CF_TEST_AVATAR",#AllPlayers,Q.avatar:HasTag("player"),Q.avatar.components.campfirebond~=nil)')
    await wait(/CF_TEST_PRESENT/,9000)
    send('Q.owner:Remove();Q.owner=Q.avatar;local P=require("campfire_party");Q.g=P.command(Q.owner,"lin");local a=Q.g.lin;a.action="stay";a.next=math.huge;a.automatic=false;TheSim:SetTimeScale(9);Q.owner:DoPeriodicTask(28,function(o)print("CF_TEST_OBSERVER",math.floor(GetTime()),math.floor(o.components.health.currenthealth),o:HasTag("playerghost"),a.inst.cf.down,a.action)end)')
    record('waiting',await inspect())
    record('lost',await check('原生玩家角色不操作，观察它自然进入幽灵状态',s=>s.ghost&&!s.lin.down,180))
    record('independent',await check('队长真的变鬼后，脱离留守并继续在世界中自主选择',s=>s.ghost&&s.lin.action!=='stay'&&!s.lin.down&&lines.some(l=>/CHOICE\s+lin\s+auto/.test(l)),31))
    assert(lines.some(l=>/WORLD_TIMER\s+hold/.test(l)))
  }else if(suite==='workshop'){
    assert(roster==='both')
    const level=process.env.CF_FOCUS==='shadow'?'shadow':'magic'
    const target=level==='shadow'?'四本':'三本'
    send('TheSim:SetTimeScale(7);Q:order("stop")')
    assert(!initial.lin.bag.axe&&!initial.man.bag.axe&&!initial.camp.science&&!initial.camp.magic&&!initial.camp.shadow)
    order('林野，你负责建'+target+'，小满自己把营地建起来')
    await wait(new RegExp('ORDER\\s+lin\\s+'+level),15000)
    await wait(/ORDER\s+man\s+strategy/,13000)
    let ghost=false,last=0
    while(true){
      const s=await inspect()
      if(!ghost&&s.time-initial.time>55){send('Q:ghost()');ghost=true}
      if(s.time>=last||s.camp[level]){
        record('workshop',s)
        console.log('FIELD_TECH',s.day,Math.floor(s.time),s.lin.hp,Math.floor(s.lin.hunger),s.lin.job,s.lin.label,Object.keys(s.camp).join('/'),s.lin.bag.silk||0,s.lin.bag.rabbit||0,s.lin.bag.livinglog||0,s.lin.bag.nightmarefuel||0)
        last=s.time+75
      }
      assert(!s.lin.down&&!s.man.down,'开荒队员倒下')
      if(s.camp[level]){
        // This exercise requests the magic bench only. Its actual recipe
        // requires SCIENCE_ONE. The five-step campaign still checks every bench.
        assert(s.camp.science&&s.camp.magic)
        assert(lines.some(l=>/MADE\s+\w+\s+tophat/.test(l)))
        const costs=lines.find(l=>/TECH_COST\s+lin\s+researchlab4\s/.test(l))?.trim().split(/\s+/).at(-1)
        assert(costs,'缺少三本实物消耗记录')
        const paid=Object.fromEntries(costs.split(',').map(pair=>pair.split('=')))
        assert.equal(+paid.rabbit,4)
        assert.equal(+paid.tophat,1)
        assert.equal(4*Number(paid.boards||0)+Number(paid.log||0),16)
        assert(lines.some(l=>/ACHIEVED\s+lin\s+researchlab4/.test(l)))
        if(level==='shadow')assert(lines.some(l=>/ACHIEVED\s+lin\s+researchlab3/.test(l)))
        console.log('PASS natural goal',level,'with lab',!!s.camp.lab,'paid',costs)
        assert(!lines.some(l=>/JOURNEY\s+begin/.test(l)))
        break
      }
      assert(s.day<=Number(process.env.CF_WORK_DAYS||18),'本轮试验的秋季备料时间用完')
      await delay(1250)
    }
  }else if(suite==='observer'){
    send('Q:order("stop");Q:order("leave");TheWorld:ListenForEvent("ms_playerjoined",function(_,p) print("CF_TEST_PRESENT",p.prefab,p:HasTag("player")) end);local p=Q.pos;Q.avatar=SpawnPrefab("wilson");Q.avatar.persists=false;Q.avatar.entity:SetCanSleep(false);Q.avatar.Transform:SetPosition(p:Get());print("CF_TEST_AVATAR",#AllPlayers,Q.avatar:HasTag("player"),Q.avatar.components.campfirebond~=nil)')
    await wait(/CF_TEST_AVATAR/,12000)
    await delay(4800)
    send('local o=Q.avatar;print("CF_TEST_SIMULATED",o:IsValid(),o:IsAsleep(),o.components.areaaware:GetCurrentArea()~=nil,o.components.health.currenthealth,o.components.hunger.current,#AllPlayers)')
    await wait(/CF_TEST_SIMULATED/,9000)
    assert(lines.some(l=>/CF_TEST_PRESENT\s+wilson\s+true/.test(l)),'原生观察角色没有触发正常进世界事件')
    assert(lines.some(l=>/CF_TEST_SIMULATED\s+true\s+false\s+true/.test(l)))
  }else if(suite==='orders'){
    send(input('林野原地等我')+';'+input('小满跟着我'))
    const still=await check('连续点名互不丢单',s=>s.lin.action==='stay'&&s.man.action==='escort',10)
    send('Q:walk(14,0)')
    const moved=await check('移动十四单位，只有小满随行',s=>s.man.distance<4.5&&s.lin.distance>9)
    assert(Math.abs(moved.lin.x-still.lin.x)<1.5)
    record('escort',moved)
    send('Q:walk(0,0);Q:drop("twigs",-5,1);Q:drop("flint",-5,2)')
    order('林野原地等我，小满给林野做把斧头')
    const transfer=await check('小满从地面备料，制斧交给林野',s=>s.lin.bag.axe===1&&!s.man.bag.axe&&s.lin.action==='stay')
    assert(lines.some(line=>/HANDOFF\s+man\s+lin\s+axe\s+1/.test(line)))
    assert(lines.some(line=>/MADE\s+man\s+axe/.test(line)))
    record('tool',transfer)
    send('Q:tree(6,0);Q:tree(8,-2);Q:drop("rock2",-9,0);Q:drop("twigs",-5,1,2);Q:drop("flint",-5,3,2)')
    order('林野砍两棵树，小满挖一块石头，木头和矿都送给我')
    await check('两人进入不同任务',s=>s.lin.job==='wood'&&s.lin.target===2&&s.man.job==='mine',10)
    order('林野你做出斧头了吗 开始砍树了吗')
    await wait(/(?:MODEL|Qwen4)\s+lin\s+continue/,12000)
    const working=await inspect()
    record('progress',working)
    assert.equal(working.lin.job,'wood')
    const result=await check('两棵树与矿石都放在队长脚边',s=>s.drops.log>=2 && s.drops.rocks>=1 && s.lin.bag.axe_uses<100 && s.man.bag.pickaxe_uses>0,75)
    record('delivery',result)
    assert(lines.some(line=>/MADE\s+man\s+pickaxe/.test(line)))
    assert(lines.some(line=>/DONE\s+lin\s+wood/.test(line)))
    assert(lines.some(line=>/DONE\s+man\s+mine/.test(line)))
    order('林野跟着我，小满原地等我')
    const base=await check('反向点名',s=>s.lin.action==='escort'&&s.man.action==='stay')
    send(base.man.x>=0?'Q:walk(-14,0)':'Q:walk(14,0)')
    const reverse=await check('交换跟随人',s=>s.lin.distance<4.5&&s.man.distance>9)
    assert(Math.hypot(reverse.man.x-base.man.x,reverse.man.z-base.man.z)<1.6,'小满必须留在原位')
    record('reverse',reverse)
  } else if(['boards','gold','house','fallback'].includes(suite)){
    const lin=suite==='house'||suite==='gold'
    const key=lin?'lin':'man'
    send('TheSim:SetTimeScale(6);Q:order("'+key+'");Q:order("stop");Q:resources();Q:sites(36);Q:veins(24);for k=1,12 do Q:drop("flint",-13+2*k,3) end')
    if(suite==='boards'){
      order('小满去弄20个木板')
      const started=await check('空手从一本做起',s=>s.man.job==='boards'&&s.man.target===20&&s.man.bag.axe&&s.camp.science,70)
      record('started',started)
      order('小满，我今天有点累，陪我聊聊好吗')
      await wait(/(?:MODEL|Qwen4)\s+man\s+continue/,19000)
      record('talk',await check('中途聊完仍在做原订单',s=>s.man.job==='boards'&&s.man.target===20,8))
      await check('已加工首批木板',s=>s.man.bag.boards>=3,65)
      send('Q:load()')
      record('reload',await check('存读档后继续原数量',s=>s.man.job==='boards'&&s.man.target===20&&s.man.bag.boards>=3,7))
      order('小满木板做了几块了')
      const done=await check('准确交付二十块木板',s=>s.ledger.boards.floor===20&&!s.man.bag.boards,220)
      record('delivered',done)
      assert.equal(lines.filter(l=>/BATCH\s+man\s+boards/.test(l)).length,20)
      assert(lines.filter(l=>/MADE\s+man\s+axe/.test(l)).length>=2,'需观察到补做斧头')
    }else if(suite==='house'){
      order('林野帮我建个猪人小屋')
      await check('先做两级科技，确保未凭空产生猪皮',s=>s.camp.lab&&s.camp.science&&!s.camp.pighouse,160)
      send('Q:drop("pigskin",1,1,2)')
      record('half',await check('自己捡起玩家丢的两张猪皮',s=>s.lin.bag.pigskin===2&&!s.camp.pighouse,140))
      send('Q:drop("pigskin",0,1,2)')
      order('林野，猪皮我丢在脚下了，来捡一下')
      record('home',await check('接到余下猪皮后完成猪人房',s=>s.camp.pighouse&&!s.lin.bag.pigskin,90))
      assert(lines.some(l=>/BUILT\s+lin\s+pighouse/.test(l)))
    }else{
      if(suite==='gold')send('Q:drop("treasurechest",3,-2);Q:drop("firepit",1,-2);Q:give(Q.g.lin,"goldnugget",3)')
      if(suite==='fallback')send('local box=Q:drop("treasurechest",3,-2).components.container;for i=1,box:GetNumSlots() do box:GiveItem(SpawnPrefab("axe"),i) end')
      order((lin?'林野':'小满')+'去弄20个金子，放到篝火旁的箱子里')
      const mode=lin?'box':'floor'
      record('gold',await check(lin?'凿金矿、返家、20块入箱且保留原有三块':'箱满时改为只交付二十块金子',s=>s.ledger.goldnugget[mode]===20&&(s[key].bag.goldnugget||0)>=(lin?3:0),150))
      assert(lines.some(l=>new RegExp('MADE\\s+'+key+'\\s+pickaxe').test(l)))
      assert(lines.some(l=>l.includes('RECEIPT')&&l.includes('goldnugget')))
    }
  } else if(suite==='input'){
    send('Q.input={};function Q.input:AddKeyDownHandler(k,f) assert(k==KEY_V);self.press=f end;function Q.input:AddKeyUpHandler(k,f) assert(k==KEY_V);self.release=f end;function Q.input:IsKeyDown(k) return self.modifier==k end')
    send('Q.hud={};function Q.hud:IsConsoleScreenOpen() return self.console end;function Q.hud:IsChatInputScreenOpen() return self.chat end;Q.screen={name="HUD"};Q.ui={};Q.keytrace=""')
    send('local p=require("campfire_ptt");p.bind(Q.input,KEY_V,function() return p.allowed({HUD=Q.hud},Q.screen,Q.ui,Q.input) end,function(down) Q.keytrace=Q.keytrace..(down and "D" or "U") end)')
    send('local k=Q.input;k.press();k.press();Q.hud.chat=true;k.release();k.release();k.press();k.release();Q.hud.chat=false;Q.hud.console=true;k.press();k.release();Q.hud.console=false;Q.ui.textProcessorWidget=true;k.press();k.release();Q.ui.textProcessorWidget=nil')
    send('local k=Q.input;Q.screen.name="PauseScreen";k.press();k.release();Q.screen.name="HUD";k.modifier=KEY_CTRL;k.press();k.release();k.modifier=KEY_ALT;k.press();k.release();k.modifier=nil;k.press();k.release();print("CF_TEST_PTT",KEY_V,Q.keytrace)')
    await wait(/CF_TEST_PTT\s+118\s+DUDU\s*$/,5500)
    console.log('PASS 模拟 V 按下、长按自动重复、跨界面松开与输入保护')
    send('Q:order("lin");Q:order("stop");local a=Q.g.lin;Q:give(a,"carrot",4);a.paused=false;a.action="share";a.next=math.huge;a.automatic=false')
    await wait(/\] SHARE\s+lin\s+carrot/,8000)
    record('shared',await check('分一份口粮后留三份',s=>s.lin.bag.carrot===3,6))
    send('local n=0;for _,e in ipairs(TheSim:FindEntities(Q.pos.x,0,Q.pos.z,3,{"_inventoryitem"},{"INLIMBO"})) do if e.prefab=="carrot" and e.cf_delivered then n=n+e.components.stackable:StackSize() end end;print("CF_TEST_PORTION",n)')
    await wait(/CF_TEST_PORTION\s+1/,5000)
  } else if(suite==='ghost'){
    send('Q.reset=TheWorld.components.worldsettings:GetSetting("reset_time");assert(Q.reset and Q.reset.time and Q.reset.time>40,"CF_TEST_FAIL not timed world");Q.watch=0;TheWorld:ListenForEvent("showworldreset",function() Q.watch=Q.watch+1;print("CF_TEST_DIALOG",Q.watch) end);print("CF_TEST_LIMIT",Q.reset.time)')
    await wait(/CF_TEST_LIMIT/)
    const simulate=(ghosts)=>send('TheWorld:PushEvent("ms_playercounts",{ghosts='+ghosts+',total=1,alive='+(1-ghosts)+'})')
    simulate(1)
    await wait(/CF_TEST_DIALOG\s+1/,8000)
    send('Q:ghost()')
    await wait(/WORLD_TIMER\s+hold/,6000)
    simulate(1)
    send('Q.owner:DoTaskInTime(3,function() print("CF_TEST_HELD",Q.watch,TheWorld.components.worldsettings:GetSetting("reset_time")==Q.reset) end)')
    await wait(/CF_TEST_HELD\s+1\s+true/,8000)
    send('Q.owner:RemoveTag("playerghost");Q.owner:PushEvent("ms_respawnedfromghost")')
    await wait(/WORLD_TIMER\s+restore/,6000)
    simulate(0)
    simulate(1)
    await wait(/CF_TEST_DIALOG\s+2/,8000)
    simulate(0)
    record('restored',await inspect())
    console.log('PASS 计时世界全员变鬼，存活同伴暂停倒计时，玩家复活后恢复')
  } else if(suite==='roster'){
    send('Q:give(Q.g.lin,"twigs",7);Q:give(Q.g.man,"flint",4);Q:order("lin");Q:order("stop")')
    record('lin',await check('林野单人，背包正确',s=>s.lin?.bag.twigs===7&&!s.man,6))
    send('Q:load();Q:order("man");Q:order("stop")')
    record('man',await check('存读档再换小满，背包正确',s=>s.man?.bag.flint===4&&!s.lin,6))
    send('Q:order("both");Q:order("stop");Q:load()')
    record('both',await check('还原双人，没有丢物或串包',s=>s.man?.bag.flint===4&&s.lin?.bag.twigs===7&&!s.lin.bag.flint&&!s.man.bag.twigs,6))
    order('你们俩原地等我')
    await check('共同留守',s=>s.lin.action==='stay'&&s.man.action==='stay',12)
    send('Q:ghost()')
    record('ghost',await check('队长变鬼，两人恢复自主决策',s=>s.ghost&&s.lin.action!=='stay'&&s.man.action!=='stay'&&['lin','man'].every(k=>lines.some(r=>r.includes('CHOICE\t'+k+'\tauto'))),20))
  } else if(suite==='ice'){
    send('Q:order("lin");Q:order("stop");TheWorld:PushEvent("ms_setseason","winter");Q:give(Q.g.lin,"flint",4);Q:give(Q.g.lin,"twigs",6);Q:give(Q.g.lin,"cutgrass",6);Q.glacier=Q:drop("rock_ice",4,2)')
    order('林野挖冰')
    record('ice',await check('制作镐并开采真实冰矿，背包出现冰块',s=>s.lin.bag.ice>0&&s.lin.bag.pickaxe_uses<33,40))
    assert(lines.some(row=>/MADE\s+lin\s+pickaxe/.test(row)))
  } else if(suite==='fridge'){
    send('Q:order("stop");TheSim:SetTimeScale(4);local a=Q.g.lin;Q:give(a,"gears",1);Q:give(a,"goldnugget",2);Q:give(a,"rocks",3);local S=require("campfire_survival");S.built(a,"lab",Q:drop("researchlab2",-4,2));S.built(a,"pot",Q:drop("cookpot",3,2));a.paused=false;require("campfire_missions").start(a,{goal="fridge",directed=true})')
    await wait(/MADE\s+lin\s+icebox/,15000)
    record('built',await check('二本旁用齿轮、两金和一石砖建本队冰箱',s=>s.camp.fridge&&!s.lin.bag.gears&&!s.lin.bag.goldnugget&&!s.lin.bag.rocks,12))
    send('Q:order("stop");local a=Q.g.lin;Q:give(a,"ice",14);a.paused=false;a.automatic=true;a.action="rest";a.next=math.huge')
    await wait(/CHILL\s+lin\s+ice\s+9\s+9/,13000)
    record('reserve',await check('随身保留五块冰，另外九块入冰箱',s=>s.lin.bag.ice===5,6))
    send('Q:order("stop");Q:load();local f=require("campfire_survival").fridge(Q.g);local _,n=f.components.container:Has("ice",1);print("CF_TEST_COLDSTORE",n);local a=Q.g.man;Q:give(a,"smallmeat");a.inst.components.hunger:SetPercent(.31);a.paused=false;a.action="stay";a.next=math.huge')
    await wait(/CF_TEST_COLDSTORE\s+9/,5000)
    await wait(/WITHDRAW\s+man\s+ice\s+3/,16000)
    await wait(/COOKPOT\s+man\s+smallmeat,ice,ice,ice\s+bunnystew/,18000)
    record('dinner',await check('小满读档后取三冰煮饭，吃完原地等候',s=>s.man.hunger>70&&s.man.action==='stay'&&!s.man.bag.ice&&s.lin.bag.ice===5,18))
    send('local f=require("campfire_survival").fridge(Q.g);local _,n=f.components.container:Has("ice",1);print("CF_TEST_ICE_LEFT",n)')
    await wait(/CF_TEST_ICE_LEFT\s+6/,5500)
  } else if(suite==='assist'){
    send('Q:order("stop");local g=Q.g;local M=require("campfire_missions");local l,m=g.lin,g.man;Q:give(m,"cutgrass",9);Q:give(m,"twigs",6);Q:give(l,"twigs",6);local p=Q.pos;m.inst.Transform:SetPosition(p.x+12,0,p.z);l.paused=false;m.paused=false;M.start(l,{goal="spear",directed=true});l.need="cutgrass";l.deficit=3;l.retry=GetTime()+9;M.start(m,{goal="assist"});print("CF_TEST_HELP",m.job.offer and m.job.offer.name or "missing")')
    await wait(/CF_TEST_HELP\s+cutgrass/)
    await wait(/ASSIST_GIVEN\s+man\s+lin\s+cutgrass\s+3/,12000)
    record('lend',await check('走到搭档身边交足缺料，原任务不换，支援者留有自己的材料',s=>s.lin.bag.grass===3&&s.man.bag.grass===6&&s.lin.job==='spear',7))
    send('Q:order("stop");local l,m=Q.g.lin,Q.g.man;local M=require("campfire_missions");l.paused=false;m.paused=false;m.assistAfter=0;M.start(l,{goal="armor",directed=true});l.need="twigs";l.deficit=2;l.retry=GetTime()+8;M.start(m,{goal="assist"});M.start(l,{goal="mine",directed=true});l.retry=GetTime()+8')
    record('cancel',await check('需求变了及时停止送旧料，不消耗枝条',s=>s.man.job===''&&s.man.bag.twigs===6&&s.lin.bag.twigs===6&&s.lin.job==='mine',8))
    assert.equal(lines.filter(l=>l.includes('] ASSIST_GIVEN')).length,1)
  } else if(suite==='amend'){
    send('Q:order("man");Q:order("stop");TheSim:SetTimeScale(4);Q:resources();Q:sites(30);Q:veins(6);Q:drop("treasurechest",3,0);for k=1,8 do Q:drop("flint",-12+2*k,2) end')
    order('小满，帮我弄十块木板，拿回来给我')
    record('before',await check('先做两块以上，再改委托',s=>s.man.job==='boards'&&s.man.target===10&&s.man.bag.boards>=2,95))
    order('小满，刚才的木板改成六块，剩下的放到箱子里')
    await wait(/AMENDED\s+man\s+boards\s+6\s+0\s+chest/,10000)
    send('Q:load()')
    record('after',await check('改数量和去向后存读档，按新总量入箱，不重做',s=>s.ledger.boards.box===6,120))
    assert.equal(lines.filter(l=>/BATCH\s+man\s+boards/.test(l)).length,6)
    assert(!lines.some(l=>/RECEIPT\s+man\s+boards\s+10/.test(l)))
  } else if(suite==='joint'){
    send('TheSim:SetTimeScale(5);Q:order("stop");Q:resources();Q:sites(26);Q:veins(8);for k=1,12 do Q:drop("flint",-13+2*k,3) end')
    order('你们两个一起帮我做九块木板，做完给我')
    record('split',await check('总量九块，林野五块，小满四块',s=>s.lin.job==='boards'&&s.man.job==='boards'&&s.lin.target===5&&s.man.target===4,25))
    const done=await check('共用一本，分头备料，交付总量不翻倍',s=>s.drops.boards===9,155)
    record('joint',done)
    await wait(/JOINT_RECEIPT\s+boards\s+9\s+9/,12000)
    assert.equal(lines.filter(l=>/BUILT\s+(?:lin|man)\s+science/.test(l)).length,1)
    assert.equal(lines.filter(l=>/BATCH\s+(?:lin|man)\s+boards/.test(l)).length,9)
  } else if(['orb','twins','sack','hive'].includes(suite)){
    const enemy={orb:'eyeofterror',twins:'twinofterror1',sack:'klaus',hive:'beequeen'}[suite]
    send('Q:order("stop");TheSim:SetTimeScale(3)')
    if(suite==='hive'){
      send('Q.site=Q:animal("beequeenhivegrown",10,0);Q:frontline("beequeen")')
      await wait(/HIVE_HIT/,50000)
      assert(lines.some(l=>/MADE\s+\w+\s+hammer/.test(l)))
    }else if(suite==='sack'){
      send('TheWorld:PushEvent("ms_setseason","winter")')
      await check('设置克劳斯出现的季节',s=>s.season==='winter',10)
      send('Q.site=Q:animal("klaus_sack",10,0);Q:frontline("klaus")')
      await wait(/DEER_KEY/,35000)
    }else{
      if(suite==='twins')send('TheWorld:PushEvent("ms_setseason","winter");TheWorld:PushEvent("ms_setclocksegs",{day=5,dusk=4,night=7});print("CF_TEST_LONGNIGHT",TheWorld.state.season)')
      send('Q:order("leave");Q.owner:Remove();TheWorld:ListenForEvent("ms_playerjoined",function(_,p)print("CF_TEST_PRESENT",p.prefab)end);local p=Q.pos;Q.avatar=SpawnPrefab("wilson");Q.avatar.persists=false;Q.avatar.entity:SetCanSleep(false);Q.avatar.Transform:SetPosition(p:Get());Q.owner=Q.avatar;Q.g=Q.party.command(Q.owner,"both");Q.party.command(Q.owner,"stop");Q:drop("firepit",1,0);Q.site=Q:drop("terrarium",7,0);TheWorld:PushEvent("ms_nextphase")')
      await wait(/CF_TEST_PRESENT/,9000)
      await check('傍晚查看盒子',s=>s.phase==='dusk',9)
      send('Q:frontline("'+enemy+'")')
      await wait(/TERRARIUM_ON/,30000)
      if(suite==='twins')assert(lines.some(l=>l.includes('] CRIMSON')))
      send('TheWorld:PushEvent("ms_nextphase")')
    }
    send('TheSim:SetTimeScale(6)')
    await wait(new RegExp('BOSS_BEGIN\\s+\\w+\\s+'+enemy),72000)
    send('Q.owner:DoPeriodicTask(3,function()local e=Q.g.lin.prey or Q.g.man.prey;if e and e:IsValid() and e.components.health then local t={};for _,a in ipairs({Q.g.lin,Q.g.man}) do local i=a.inst;local p=i:GetPosition()-Q.pos;local c=i.components.combat;table.insert(t,table.concat({a.key,math.floor(p.x*10),math.floor(p.z*10),math.floor(math.sqrt(i:GetDistanceSqToInst(e))*10),math.floor(math.sqrt(c:CalcAttackRangeSq(e))*10),i.sg.currentstate.name,a.duel and a.duel.hits or 0,tostring(c:CanAttack(e)),tostring(c:IsValidTarget(e))},"/"))end;print("CF_TEST_ARENA",math.floor(e.components.health.currenthealth),e.sg.currentstate.name,table.concat(t,", "))end end)')
    record('started',await inspect())
    assert(!lines.some(l=>l.includes('CF_TEST_ENEMY')))
    await wait(new RegExp('BOSS_KILL\\s+\\w+\\s+'+enemy),suite==='twins'?375000:205000)
    if(suite==='twins'){
      await wait(/BOSS_KILL\s+\w+\s+twinofterror2/,250000)
      assert(lines.some(l=>l.includes('] TWIN_SWITCH')))
      console.log('PASS 原生盒子变红后实际击败两只，分别有战果凭证')
    }
    const result=await inspect()
    assert(!result.lin.down&&!result.man.down)
    record('victory',result)
  } else if(suite==='lion'){
    send('Q:order("stop");TheWorld:PushEvent("ms_setseason","summer");TheSim:SetTimeScale(4)')
    await check('实际切到夏季',s=>s.season==='summer',10)
    send('function Q:dry()if TheWorld.components.sandstorms and TheWorld.components.sandstorms:IsSandstormActive() then print("CF_TEST_SANDSTORM") else self.owner:DoTaskInTime(1,function() Q:dry() end)end end;Q:dry()')
    await wait(/CF_TEST_SANDSTORM/,25000)
    send('local a=Q.g.lin;Q.lion=Q:animal("antlion",10,-1);require("campfire_survival").built(a,"lab",Q:drop("researchlab2",-4,1));for _,c in ipairs({Q.g.lin,Q.g.man}) do Q:give(c,"hambat");c.inst.components.inventory:Equip(Q:give(c,"armorwood"));Q:give(c,"carrot",4);Q:give(c,"twigs",9);Q:give(c,"flint",7);Q:give(c,"cutgrass",12);Q:give(c,"log",6);Q:give(c,"rocks",15);c.paused=false;require("campfire_missions").start(c,{goal="raid",boss="antlion",directed=true}) end;print("CF_TEST_LION",Q.lion.components.combat==nil,Q.lion.components.trader~=nil)')
    await wait(/CF_TEST_LION\s+true\s+true/)
    send('Q.lion:DoPeriodicTask(4,function(e)local a=Q.g.lin;local s=Q.vitals.find(a.inst,"heatrock");if s then print("CF_TEST_STONE",math.floor(s.components.temperature:GetCurrent()),s.currentTempRange,math.floor(TheWorld.state.temperature),math.floor(math.sqrt(a.inst:GetDistanceSqToInst(e))),e.sg.currentstate.name) end end)')
    await wait(/TRIBUTE\s+\w+\s+[145]/,60000)
    assert(lines.some(l=>/MADE\s+\w+\s+heatrock/.test(l)))
    record('fight',await check('真实暖石供奉使中立蚁狮进入战斗',s=>lines.some(l=>/BOSS_BEGIN\s+\w+\s+antlion/.test(l)),30))
    await wait(/BOSS_KILL\s+\w+\s+antlion/,85000)
    record('victory',await inspect())
    assert(!evidence.at(-1).lin.down&&!evidence.at(-1).man.down)
  } else if(suite==='outfit'){
    send('Q:order("lin");Q:order("stop");TheSim:SetTimeScale(6);local a=Q.g.lin;local S=require("campfire_survival");S.built(a,"lab",Q:drop("researchlab2",3,4));S.built(a,"pot",Q:drop("cookpot",4,1));S.built(a,"chest",Q:drop("treasurechest",4,-3));a.inst.components.inventory:Equip(Q:give(a,"armorwood"));Q:give(a,"spear");Q:give(a,"cutgrass",40);Q:give(a,"twigs",8);Q:give(a,"flint",4);Q:give(a,"marble",24);Q:give(a,"pigskin",4);Q:give(a,"meat",2);Q:drop("acorn",-5,-1,8);Q:drop("berries",-4,-5,16);Q:drop("ice",2,-6,8);a.paused=false;require("campfire_missions").start(a,{goal="raid",boss="beequeen",directed=true})')
    record('weapon',await check('用两块肉和一张猪皮做火腿棒',s=>s.lin.bag.hambat&&!s.lin.bag.meat,36))
    record('body',await check('为蜂王战备四件大理石甲并穿上一件',s=>s.lin.bag.armormarble===3&&s.lin.bag.wearing_marble===1,60))
    await wait(/PACKED\s+lin\s+beequeen/,85000)
    const armed=await inspect()
    assert.equal(armed.lin.bag.footballhat,3)
    assert(armed.lin.bag.trailmix>=8)
    assert.equal(lines.filter(l=>/MADE\s+lin\s+armormarble/.test(l)).length,4)
    assert.equal(lines.filter(l=>/RAID_MEAL\s+lin\s+trailmix/.test(l)).length,8)
    assert(!lines.some(l=>/BOSS_KILL/.test(l)))
    record('packed',armed)
  } else if(suite==='drill'){
    const name=process.env.CF_BOSS||'deerclops',kit=process.env.CF_KIT||'field'
    assert(/^[a-z0-9_]+$/.test(name)&&['field','basic','ancient','siege','heavy','rift','reserve','surf'].includes(kit))
    const speed=Number(process.env.CF_SPEED||5)
    assert(speed>=1&&speed<=9)
    const season=({moose:'spring',antlion:'summer',deerclops:'winter',mutateddeerclops:'winter',klaus:'winter',bearger:'autumn'})[name]
    if(season){
      send('TheWorld:PushEvent("ms_setseason","'+season+'")')
      await check('在首领出现的季节演练',s=>s.season===season,8)
    }
    if(name==='minotaur'&&process.env.CF_PILLARS==='1')send('for _,q in ipairs({{0,0},{8,6},{8,-6},{-9,5},{-10,-6},{-4,10},{-4,-11}}) do Q:drop("pillar_ruins",q[1],q[2]) end')
    if(name==='daywalker'&&process.env.CF_PRISON==='1')send('TheWorld.cfPrisonTest=true')
    send('Q:order("'+roster+'");Q:order("stop");TheSim:SetTimeScale('+speed+');Q:drill("'+name+'","'+kit+'");for _,a in ipairs({Q.g.lin or false,Q.g.man or false}) do if a then a.inspectDuel=true '+(staged?'a.retryModel=math.huge':'')+' end end')
    await wait(/CF_TEST_ENEMY/,16000)
    if(name.startsWith('toadstool'))send('Q.enemy:DoPeriodicTask(2,function(e) local i=Q.g.lin.inst;local c=e.components.combat;local test=FindEntity(e,15,function(v) return v==i end,{"_combat"},{"INLIMBO","prey","companion"});print("CF_TEST_TARGETABLE",i.entity:IsVisible(),test~=nil,c.retargettask~=nil,c.retargetperiod,e:IsAsleep(),i:HasTag("notarget"),i:HasTag("prey"),e.sg.currentstate.name) end)')
    send('Q.enemy:DoPeriodicTask(1,function(e) if e:IsValid() and e.components.combat and e.sg then local c=e.components.combat;local a=(Q.g.lin or Q.g.man).inst;local home=e.components.knownlocations and e.components.knownlocations:GetLocation("spawnpoint");print("CF_TEST_AGGRO",e.prefab,e.sg.currentstate.name,c.target and c.target.prefab or "-",c:CanTarget(a),a:HasTag("companion"),a:HasTag("_combat"),home and math.floor(math.sqrt(e:GetDistanceSqToPoint(home))) or -1,math.floor(math.sqrt(a:GetDistanceSqToInst(e)))) end end)')
    let last=0,unmoved=0,lowest=1e9,minLeech=Infinity,minMind=Infinity
    const until=Date.now()+Number(process.env.CF_DRILL_WALL||(name.startsWith('toadstool')?265:120))*1000
    while(Date.now()<until){
      const s=await inspect()
      const r=s.raid
      assert(r&&r.initial>0)
      const alive=['lin','man'].filter(k=>s[k]&&!s[k].down)
      if(r.hp<lowest-1||name==='daywalker'&&lowest<5&&r.hp>10){lowest=r.hp;unmoved=s.time}
      // Freed Daywalker stays at one HP while the leeches are still alive.
      // Count progress through the native sanity gate and real parasite damage.
      if(name==='daywalker'&&r.leeches>0&&!r.unbound){
        const mind=Math.min(...alive.map(k=>s[k].mind??Infinity))
        if(mind<minMind-8||r.leechHP<minLeech-1){
          minLeech=Math.min(minLeech,r.leechHP)
          minMind=Math.min(minMind,mind)
          unmoved=s.time
        }
      }
      if(s.time>=last||r.credit||!alive.length){
        record('drill',s);last=s.time+10
        console.log('DRILL',Math.floor(s.time),name,Math.floor(r.hp),r.sg,r.hits,r.leeches?[r.leeches,Math.ceil(r.leechHP),minMind].join('/'):'',alive.map(k=>[k,Math.floor(s[k].hp),s[k].bag.armor_pct||0,s[k].bag.footballhat_pct||s[k].bag.lunarplanthat_pct||s[k].bag.ruinshat_pct||0,s[k].label].join('/')).join(' '))
      }
      if(r.credit){
        assert(r.hits>0,'缺少同伴造成的真实伤害')
        if(r.credit.via==='defeat'){
          assert(['daywalker','daywalker2','sharkboi'].includes(name)&&r.defeated&&r.hp<=1)
          assert(lines.some(l=>l.includes('] BOSS_DEFEAT')&&l.includes(name)))
        }else assert(r.credit.via==='kill'&&(r.hp<=0||!r.awake),'缺少真实击杀事件')
        if(process.env.CF_PRISON==='1')assert(lines.some(l=>/PILLAR\s+\w+\s+\d+\s+[1-9]\d*\s+true/.test(l)),'没有敲响囚禁石柱')
        if(name==='minotaur'&&process.env.CF_GUARD_PRIZE==='1'){
          await wait(/GUARD_CHEST\s+(?:man|lin)\s+true/,19000)
          send('local a=Q.g[Q.g.journey.guardPrize.owner];local E=require("campfire_encounters");local R=require("campfire_research");local V=Q.vitals;local function test(n) if not V.find(a.inst,"atrium_key") and n>0 then E.prize(a,R,true);a.inst:DoTaskInTime(.35,function()test(n-1)end) else print("CF_TEST_ATRIUM_KEY",V.count(a.inst,"atrium_key"),Q.g.journey.guardPrize.taken) end end;test(20)')
          await wait(/CF_TEST_ATRIUM_KEY\s+1\s+true/,18000)
          console.log('PASS 由原生守护者掉落宝箱，近身查验，实际拿到唯一钥匙')
        }
        console.log('PASS drill',name,roster,kit,Math.round(s.time-initial.time),r.hits)
        break
      }
      assert(r.sg!=='removed','首领已离开，没有击杀事件')
      assert(alive.length,'所有成员重伤')
      const stuckLimit=name==='daywalker'&&lowest<=1?175:130
      assert(s.time-unmoved<stuckLimit,'超过'+stuckLimit+'个游戏秒未见生命或阶段变化')
      await delay(440)
    }
    assert(evidence.at(-1)?.raid?.credit,'演练没有完成击杀')
  } else if(suite==='fish'||suite==='fishmeal'){
    send('Q:order("man");Q:order("stop");TheSim:SetTimeScale(4);TheWorld:PushEvent("ms_setseason","spring");local a=Q.g.man;local S=require("campfire_survival");S.built(a,"science",Q:drop("researchlab",-5,1));S.built(a,"pot",Q:drop("cookpot",-5,-3));Q.pond=Q:drop("pond",7,0);Q:give(a,"silk",2);Q:give(a,"twigs",7);Q:give(a,"cutgrass",6);Q:give(a,"ice",3);print("CF_TEST_FISH",Q.pond.components.fishable.fishleft)')
    if(suite==='fish')order('小满，帮我去池塘钓两条鱼，送给我')
    else send('local a=Q.g.man;a.paused=false;a.inst.components.hunger:SetPercent(.3);require("campfire_missions").start(a,{goal="food",qty=3,method="fish"})')
    await wait(/LANDED_FISH\s+man\s+pondfish/,42000)
    if(suite==='fish'){
      record('catch',await check('制作钓竿，两次真实咬钩、收线和交付，钓竿耐久减二',s=>s.drops.pondfish===2&&s.man.bag.fishingrod_uses===7,55))
    }else{
      await wait(/CLEAN_FISH\s+man\s+pondfish/,12000)
      await wait(/COOKPOT\s+man\s+.*fishmeat_small/,40000)
      record('supper',await check('一个人靠池塘补小肉，配三冰入锅再吃掉',s=>s.man.hunger>62&&!s.man.bag.ice,34))
    }
    send('print("CF_TEST_FISH_LEFT",Q.pond.components.fishable.fishleft)')
    await wait(suite==='fish'?/CF_TEST_FISH_LEFT\s+8/:/CF_TEST_FISH_LEFT\s+9/)
  } else if(suite==='replace'){
    send('Q:order("lin");Q:order("stop");TheSim:SetTimeScale(4);local a=Q.g.lin;Q:give(a,"cutgrass",16);Q:give(a,"twigs",8);Q:give(a,"berries",5);Q.hole=Q:drop("rabbithole",4,0);a.paused=false;require("campfire_missions").start(a,{goal="trapstock",qty=2,directed=true})')
    await wait(/TRAP_STOCK\s+lin\s+2/,24000)
    send('Q:order("stop");local a=Q.g.lin;a.paused=false;require("campfire_missions").start(a,{goal="hunt",directed=true})')
    await wait(/\] TRAP\s+lin/,22000)
    send('Q:order("stop");for _,v in pairs(Q.g.traps) do for _,e in ipairs(TheSim:FindEntities(v.x,0,v.z,1.75,nil,{"INLIMBO"})) do if e.prefab=="trap" and e.cf_trap==Q.g.session and not e.components.inventoryitem:IsHeld() and not Q.old then e.components.finiteuses:SetUses(1);Q.old=e;local b=SpawnPrefab("rabbit");b.Transform:SetPosition(v.x,0,v.z) end end end;Q.nextNet=Q.vitals.find(Q.g.lin.inst,"trap");assert(Q.old and Q.nextNet and Q.old~=Q.nextNet and Q.nextNet.components.finiteuses:GetUses()==8,"CF_TEST_FAIL missing intact spare");print("CF_TEST_NET_IDS",Q.old.GUID,Q.nextNet.GUID)')
    send('function Q:checkRabbit() if self.old.components.trap:IsSprung() then print("CF_TEST_CAUGHT") else self.owner:DoTaskInTime(.6,function() Q:checkRabbit() end) end end;Q:checkRabbit()')
    await wait(/CF_TEST_CAUGHT/,15000)
    send('local a=Q.g.lin;a.paused=false;require("campfire_missions").start(a,{goal="hunt",directed=true})')
    await wait(/TRAP_REPLACED\s+lin/,15000)
    record('replacement',await check('预先备两个陷阱，用坏第一个时原地换新并收肉',s=>s.lin.bag.smallmeat===1&&!s.lin.bag.trap&&s.lin.bag.grass===4&&s.lin.bag.twigs===4,12))
    send('Q:order("stop");Q.owner:DoTaskInTime(2,function()local s=require("campfire_hunt").observe(Q.g.lin);print("CF_TEST_NEWNET",s.traps,s.uses,Q.nextNet:IsValid(),Q.nextNet.GUID);for _,v in ipairs(TheSim:FindEntities(Q.pos.x,0,Q.pos.z,55)) do if v.prefab=="trap" then print("CF_TEST_REPLACEMENT",v.GUID,v.cf_trap,v.components.inventoryitem:IsHeld(),v.components.finiteuses:GetUses()) end end end)')
    await wait(/CF_TEST_NEWNET\s+1\s+8/,6000)
  } else if(suite==='activity'){
    send('Q:order("lin");Q:order("stop");Q.critter=Q:drop("spider",12,0);function Q:activity(tag) local e=Q.critter;print("CF_TEST_AWAKE",tag,e:IsValid(),e:IsAsleep(),e.brain~=nil,Q.g.lin.inst.components.combat:IsValidTarget(e)) end')
    await delay(2000)
    send('Q:activity("before");local a=Q.g.lin;a.paused=false;a.action="stay";a.next=math.huge')
    await delay(1400)
    send('Q:activity("near");Q:order("stop")')
    await delay(2200)
    send('Q:activity("after")')
    await wait(/CF_TEST_AWAKE\s+after/)
    assert(lines.some(l=>/CF_TEST_AWAKE\s+before\s+true\s+true/.test(l)))
    assert(lines.some(l=>/CF_TEST_AWAKE\s+near\s+true\s+false\s+true\s+true/.test(l)))
    assert(lines.some(l=>/CF_TEST_AWAKE\s+after\s+true\s+true\s+false/.test(l)))
  } else if(suite==='webs'){
    send('Q:order("lin");Q:order("stop");TheSim:SetTimeScale(4);local a=Q.g.lin;Q:gear(a);for n=1,3 do Q:animal("spider",n*9-18,-9) end;for n=1,3 do local d=FindWalkableOffset(Q.pos,n*2,31,20,true,true);if d then Q:drop("spiderden",d.x,d.z) end end;a.paused=false;require("campfire_missions").start(a,{goal="silk",qty=1,directed=true})')
    record('picked',await check('打野生蜘蛛，捡到真实蛛丝',s=>s.lin.bag.silk>=1&&!s.lin.down,95))
    assert(lines.some(l=>/PREY\s+lin\s+spider/.test(l)))
  } else if(suite==='arcane'){
    send('Q:order("lin");Q:order("stop");TheSim:SetTimeScale(4);local a=Q.g.lin;Q:give(a,"rocks",19);Q:give(a,"goldnugget",6);Q:give(a,"log",20);Q:give(a,"twigs",5);Q:give(a,"cutgrass",4);a.paused=false;require("campfire_missions").start(a,{goal="lab",directed=true})')
    record('science',await check('一本和二本实际建成并入记录',s=>s.camp.lab&&s.camp.science&&s.journey.tech===2,60))
    send('Q:order("stop");local a=Q.g.lin;Q:give(a,"silk",6);Q:give(a,"log",16);for n=1,4 do Q:give(a,"rabbit") end;a.paused=false;require("campfire_missions").start(a,{goal="magic",directed=true})')
    record('magic',await check('消耗四只活兔、丝和木料立起灵子分解器',s=>s.camp.magic&&s.journey.tech===3&&!s.lin.bag.tophat&&!s.lin.bag.silk&&!s.lin.bag.rabbit,55))
    assert(lines.some(l=>/MADE\s+lin\s+tophat/.test(l)))
    send('Q:order("stop");Q:load();local a=Q.g.lin;Q:give(a,"redgem");Q:give(a,"bluegem");Q:give(a,"nightmarefuel",6);Q:give(a,"petals_evil",4);Q:give(a,"flint",6);Q:give(a,"twigs",6);Q:give(a,"carrot",5);Q:drop("livingtree",-9,3);a.paused=false;require("campfire_missions").start(a,{goal="shadow",directed=true})')
    record('shadow',await check('采集活木和挖树桩，在三本旁合成紫宝石与最后一份燃料，做出四本',s=>s.camp.shadow&&s.journey.tech===4&&!s.lin.bag.livinglog&&!s.lin.bag.redgem&&!s.lin.bag.bluegem&&!s.lin.bag.nightmarefuel&&!s.lin.bag.petals_evil,120))
    for(const key of ['shovel','purplegem','nightmarefuel','researchlab3'])assert(lines.some(l=>l.includes('MADE\tlin\t'+key)),key)
    send('Q:order("stop");Q:load()')
    record('restored',await check('队伍读档保留科技记录且不会把预置物品算作远古成就',s=>s.journey.tech===4&&s.journey.items===0&&s.journey.kills===0,9))
  } else if(suite==='existing'){
    send('Q:order("stop");Q:give(Q.g.lin,"pigskin",3);Q:give(Q.g.man,"boards",5);Q:give(Q.g.man,"goldnugget",2)')
    order('小满给我看看你包里有多少木板')
    await wait(/man\s+.*5块木板/,15000)
    record('count',await inspect())
    order('林野原地等我，小满把你包里的两块木板给林野')
    record('mate',await check('送两块现货给队友且自己留下三块',s=>s.man.bag.boards===3&&s.lin.bag.boards===2&&s.man.bag.goldnugget===2,25))
    order('林野把你身上的猪皮都丢给我')
    record('given',await check('交出背包里全部三张猪皮，木板不动',s=>s.drops.pigskin===3&&s.lin.bag.boards===2&&!s.lin.bag.pigskin,25))
    order('小满，把你身上的五块金子给我')
    record('partial',await check('指定现货超过所带数量时，按实物交付并说明缺口',s=>s.drops.goldnugget===2&&/只带了2份/.test(s.man.last),25))
    assert(!lines.some(l=>/MADE\s+man\s+boards/.test(l)))
  } else if(suite==='hud'){
    const {checkHud}=await import('./field-hud.mjs')
    await checkHud({send,wait,record,inspect,lines})
  } else if(suite==='lend'){
    send('Q:order("stop");TheWorld:PushEvent("ms_setseason","winter");local l,m=Q.g.lin,Q.g.man;Q:give(l,"twigs",5);Q:give(m,"cutgrass",2);local t=Q:give(m,"torch");t.components.fueled:SetPercent(.6);for _,a in ipairs({l,m}) do a.paused=false;a.action="stay";a.next=math.huge end')
    record('sharing',await check('冬天队友靠近时补齐做火把缺的草',s=>s.lin.bag.grass===2&&!s.man.bag.grass&&s.man.bag.torch===1,18))
    send('local m=Q.g.man.inst;local n=Q.vitals.count(m,"torch");assert(n==1 and Q.vitals.light(m),"CF_TEST_FAIL relight");print("CF_TEST_FUEL",m.cf.torch,TUNING.TORCH_FUEL)')
    const fuel=await wait(/CF_TEST_FUEL/,5000)
    const [left,total]=fuel.trim().split(/\s+/).slice(-2).map(Number)
    assert(left>0&&left<=Math.ceil(total*.6))
    record('leftover',await check('沿用旧火把的剩余时间，没有重复扣料或保留物品',s=>s.man.torch>0&&!s.man.bag.torch&&s.lin.bag.twigs===5,10))
  } else if(suite==='aid'){
    send('Q:order("stop");TheSim:SetTimeScale(3);local m,l=Q.g.man,Q.g.lin;Q:give(m,"carrot",3);Q:give(m,"twigs",4);Q:give(m,"cutgrass",4);l.inst.components.hunger:SetPercent(.05);m.inst.components.hunger:SetPercent(.65);l.inst.Transform:SetPosition(Q.pos.x-13,0,Q.pos.z);m.inst.Transform:SetPosition(Q.pos.x+13,0,Q.pos.z);l.paused=false;l.action="stay";l.next=math.huge;m.paused=false;m.action="home";m.next=math.huge')
    await wait(/FOOD_RESCUE\s+man\s+lin\s+food/,18000)
    record('helped',await check('让有余粮的队友走来送饭，避免低血空腹长途奔跑',s=>s.lin.hp===175&&s.lin.hunger>18&&s.lin.x<-10&&s.man.x<-9&&s.man.bag.carrot>=1,12))
  } else if(suite==='pantry'){
    send('Q:order("stop");TheSim:SetTimeScale(3);local l,m=Q.g.lin,Q.g.man;Q:give(l,"smallmeat",1);Q:give(m,"acorn",5);local pot=Q:drop("cookpot",4,1);require("campfire_survival").built(l,"pot",pot);l.inst.components.hunger:SetPercent(.37);for _,a in ipairs({l,m}) do a.paused=false;a.action="stay";a.next=math.huge end')
    await wait(/SHARED_POT\s+man\s+lin\s+3\s+acorn/,18000)
    await wait(/COOKPOT\s+lin\s+smallmeat,acorn,acorn,acorn\s+meatballs/,18000)
    record('meal',await check('没有冰时用队友多余桦栗果配肉丸，实物吃掉后恢复',s=>s.lin.hunger>95&&s.lin.action==='stay'&&s.man.bag.acorn===2&&!s.lin.bag.smallmeat,30))
    assert(lines.some(l=>/ATE\s+campfire_lin\s+meatballs/.test(l)))
  } else if(suite==='ration'){
    send('Q:order("lin");Q:order("stop");local a=Q.g.lin;Q:give(a,"ice",3);a.inst.components.health:SetCurrentHealth(25);a.inst.components.hunger:SetPercent(.01);a.inst.cf.temperature=21;a.paused=false;a.action="stay";a.next=math.huge')
    await wait(/RATION\s+campfire_lin\s+ice/,12000)
    record('lastmeal',await check('低血量濒饿时消耗冰，无瞬间负四十度的体温突变',s=>(s.lin.bag.ice||0)<3&&s.lin.hunger>1.6&&s.lin.hp>=25&&s.lin.temp>13,8))
    await delay(2500)
    const stabilised=await inspect()
    assert(stabilised.lin.temp>=12&&stabilised.lin.hp>=25)
    send('Q:order("stop");local a=Q.g.lin;a.inst.components.inventory:ConsumeByName("ice",Q.vitals.count(a.inst,"ice"));Q:give(a,"spidergland");a.inst.components.hunger:SetPercent(.65);a.paused=false;a.action="stay";a.next=math.huge')
    record('heal',await check('受伤时用真实腺体治疗，扣掉物品',s=>s.lin.hp>31&&!s.lin.bag.spidergland,8))
  } else if(suite==='springpot'||suite==='springveg'){
    const veg=suite==='springveg'
    const food=veg?'carrot':'berries'
    const dish=veg?'ratatouille':'jammypreserves'
    send('Q:order("lin");Q:order("stop");TheSim:SetTimeScale(5);TheWorld:PushEvent("ms_setseason","spring");local a=Q.g.lin;local pot=Q:drop("cookpot",4,5);require("campfire_survival").built(a,"pot",pot);Q:give(a,"ice",3);Q:give(a,"'+food+'");Q:give(a,"twigs",5);Q:give(a,"cutgrass",4);a.inst.components.hunger:SetPercent(.32);a.paused=false;a.action="stay";a.next=math.huge')
    await wait(new RegExp('COOKPOT\\s+lin.*'+dish),23000)
    await wait(new RegExp('ATE\\s+campfire_lin\\s+'+dish),20000)
    record('meal',await check('春季一份蔬果搭三冰，吃完自制热食继续原地等候',s=>s.season==='spring'&&s.lin.hunger>=60&&s.lin.action==='stay'&&!s.lin.bag.ice&&!s.lin.bag[food],12))
  } else if(suite==='hotmeal'){
    const early=process.env.CF_EARLY_FORAGE==='1'
    const advance=early?'require("campfire_missions").protect(m);print("CF_TEST_STARTED_FORAGE",m.job and m.job.goal,m.suspended and m.suspended.action);':''
    send('Q:order("stop");local l,m=Q.g.lin,Q.g.man;Q:give(l,"bunnystew");Q:give(m,"ice",6);l.inst.components.hunger:SetPercent(.28);m.inst.components.hunger:SetPercent(.08);m.inst.cf.temperature=19;local p=Q.pos;m.inst.Transform:SetPosition(p.x+9,0,p.z);m.paused=false;m.action="stay";m.next=math.huge;'+advance+'l.paused=false;l.action="home";l.next=math.huge')
    if(early)await wait(/CF_TEST_STARTED_FORAGE\s+food\s+stay/,6000)
    await wait(/FOOD_RESCUE\s+lin\s+man\s+bunnystew/,13000)
    record('delivered',await check('自己还够撑一会儿，优先把一碗热饭送给只有冰的队友',s=>s.man.hunger>45&&s.lin.hunger>30&&s.man.bag.ice===6&&!s.lin.bag.bunnystew&&!s.man.bag.bunnystew&&s.man.action==='stay',3))
    // Do not accept a transient stay in the single tick between eating and the next protection check.
    await delay(2600)
    const held=await inspect()
    assert(held.man.action==='stay'&&!held.man.job&&held.man.bag.ice===6&&held.man.hunger>42,'收下饭后又丢掉了原地等候的指令')
    record('held',held)
    console.log('PASS 收下热饭并保持等候，六块冰没有当作临时口粮')
    if(early){
      send('Q.g.man.inst.components.hunger:SetCurrent(22)')
      await check('再次明显挨饿仍会启动自救',s=>s.man.job==='food'||s.man.hunger>35,8)
    }
    assert(lines.some(l=>/FOOD_RESCUE\s+lin\s+man\s+bunnystew/.test(l)))
    assert(!lines.some(l=>/RATION.*ice/.test(l)))
  } else if(suite==='sharepot'){
    send('Q:order("stop");TheSim:SetTimeScale(3);local l,m=Q.g.lin,Q.g.man;Q:give(l,"smallmeat",1);Q:give(m,"ice",7);local pot=Q:drop("cookpot",4,1);require("campfire_survival").built(l,"pot",pot);l.inst.components.hunger:SetPercent(.37);for _,a in ipairs({l,m}) do a.paused=false;a.action="stay";a.next=math.huge end')
    await wait(/SHARED_POT\s+man\s+lin\s+3/,18000)
    await wait(/COOKPOT\s+lin\s+smallmeat,ice,ice,ice\s+bunnystew/,18000)
    record('served',await check('两人的原料凑一锅，多余的冰还在小满包里',s=>s.lin.hunger>80&&s.lin.action==='stay'&&s.man.bag.ice===4&&!s.lin.bag.smallmeat,35))
    assert(lines.some(l=>/ATE\s+campfire_lin\s+bunnystew/.test(l)))
  } else if(suite==='wintermeal'){
    send('Q:order("lin");Q:order("stop");TheSim:SetTimeScale(4);local a=Q.g.lin;Q:give(a,"twigs",6);Q:give(a,"cutgrass",7);Q:give(a,"flint",4);Q:give(a,"rabbit");Q:give(a,"rabbit");a.paused=false;require("campfire_missions").start(a,{goal="earmuffs",directed=true})')
    record('hat',await check('两只活兔及一根树枝制成耳罩并穿戴',s=>s.lin.bag.earmuffshat&&s.lin.bag.twigs===5&&!s.lin.bag.rabbit,12))
    send('Q:order("stop");Q:load();local a=Q.g.lin;Q:give(a,"smallmeat",1);TheWorld:PushEvent("ms_setseason","winter");Q:drop("rock_ice",-4,2);Q:drop("rock_ice",-6,-1);Q:drop("rock_ice",2,6);local p=Q:drop("cookpot",3,-4);require("campfire_survival").built(a,"pot",p);a.inst.components.hunger:SetPercent(.31);a.paused=false;a.action="stay";a.next=math.huge')
    await wait(/INTERRUPT\s+lin\s+food/,16000)
    await wait(/COOKPOT\s+lin\s+smallmeat,ice,ice,ice\s+bunnystew/,45000)
    record('fed',await check('主动凿冰入锅，吃完兔肉炖菜后继续原任务',s=>s.lin.hunger>80&&s.lin.action==='stay'&&!s.lin.bag.smallmeat&&!s.lin.bag.bunnystew&&s.lin.bag.earmuffshat,25))
    assert(lines.some(l=>/ATE\s+campfire_lin\s+bunnystew/.test(l)))
    assert(lines.some(l=>/MADE\s+lin\s+pickaxe/.test(l)))
  } else if(suite==='charcoal'){
    send('Q:order("man");Q:order("stop");TheSim:SetTimeScale(8);local a=Q.g.man;Q:give(a,"log",5);Q:give(a,"twigs",15);Q:give(a,"cutgrass",9);Q:give(a,"rocks",15);Q:give(a,"flint",6);Q:give(a,"goldnugget",2);Q:give(a,"pinecone",9);Q:give(a,"carrot",10);Q:give(a,"monstermeat",1);Q:give(a,"berries",3);Q:fireWatch();Q:watchCoal(a)')
    order('小满，做一份肉丸给我')
    record('first',await check('无锅无木炭，找隔离地种自家树',s=>s.grove.seeds>=1,70))
    send('Q:guardGrove()')
    await wait(/CF_TEST_GUARD/,6000)
    record('lit',await check('等自然生长后点燃自己种的树，绕开新增宝箱',s=>s.grove.lit>0&&s.grove.safe,135))
    record('complete',await check('收取真实木炭、做锅、煮肉丸，旁边的箱子完好',s=>s.grove.safe&&s.camp.pot&&s.drops.meatballs===1,300))
    const fires=lines.filter(l=>/FUEL_LIGHT\s+man/.test(l)).map(l=>l.trim().split(/\s+/).at(-1))
    assert(fires.length>0&&fires.length<=6)
    assert.equal(new Set(fires).size,fires.length,'每棵树只点一次')
    assert(lines.some(l=>/CF_TEST_COAL_PAID\s+\d+\s+6\s+\d+/.test(l)),'从真实背包扣六块木炭')
    const drops=lines.filter(l=>/COAL_DROP\s+man/.test(l)).map(l=>l.trim().split(/\s+/).at(-1))
    assert(drops.length>0)
    assert.equal(new Set(drops).size,drops.length,'不重复计算掉落')
    console.log('PASS 生火与收炭',fires.length,'棵唯一目标',drops.length,'个砍伐掉落事件')
    assert(lines.some(l=>l.includes('FIREBREAK_CHANGED')))
    assert(lines.some(l=>/BUILT\s+man\s+pot/.test(l)))
  } else if(suite==='tasks'){
    send('TheSim:SetTimeScale(4);Q:order("stop");Q:give(Q.g.lin,"pigskin",1);local a=Q.g.man;Q:give(a,"boards",2);Q:give(a,"log",20);Q:give(a,"goldnugget",1);Q:give(a,"rocks",4);Q:give(a,"log",5);Q:order("bag")')
    await wait(/BAG\s+lin\s+.*猪皮/,8000)
    await wait(/BAG\s+man\s+.*木板/,8000)
    order('林野原地等我，小满做5块木板交给林野')
    record('peer',await check('小满交齐五块木板给林野，保留原有两块',s=>s.lin.bag.boards===5&&s.man.bag.boards===2&&s.lin.action==='stay',75))
    order('林野，你包里有几张猪皮？')
    await wait(/lin\s+.*1张猪皮/,17000)
    order('林野，你身上有多少木板？')
    await wait(/lin\s+.*5块木板/,17000)
    order('林野，肉汤怎么做才省？')
    await wait(/lin\s+.*大肉.*怪物肉.*浆果/,17000)
    record('answers',await check('查询背包、食谱不打断原地等候',s=>s.lin.action==='stay'&&s.lin.bag.boards===5&&s.lin.bag.pigskin===1,9))
    order('林野，那边牛群好可爱，你打得过吗？')
    await wait(/ORDER\s+lin\s+chat/,9000)
    assert(!lines.some(l=>l.includes('] HERD')))
  } else if(suite==='kitchenstock'){
    send('Q:order("lin");Q:order("stop");Q:give(Q.g.lin,"twigs",5);Q:give(Q.g.lin,"cutgrass",5);local a=Q.g.lin;local chest=Q:drop("treasurechest",5,-3);require("campfire_survival").built(a,"chest",chest);local stack=SpawnPrefab("carrot");stack.components.stackable:SetStackSize(6);chest.components.container:GiveItem(stack);a.inst.components.hunger:SetPercent(.25);a.paused=false;a.action="stay";a.next=math.huge')
    await wait(/WITHDRAW\s+lin\s+carrot/,11000)
    record('resupply',await check('短暂离开原地取自家食物，吃饱后回到原任务',s=>s.lin.action==='stay'&&s.lin.hunger>=59,45))
    send('Q:order("stop");local a=Q.g.lin;local inv=a.inst.components.inventory;inv:ConsumeByName("carrot",Q.vitals.count(a.inst,"carrot"));Q:give(a,"meat",1);a.inst.components.hunger:SetPercent(.07);a.paused=false;a.action="stay";a.next=math.huge')
    await wait(/RATION\s+campfire_lin\s+meat/,12000)
    record('ration',await check('紧急食用生肉按真实食物代价恢复',s=>!s.lin.bag.meat&&s.lin.hunger>22&&s.lin.mind<150,8))
  } else if(['duel','herd','withdraw'].includes(suite)){
    const group=suite==='herd'
    send('Q:order("lin");Q:order("stop");TheSim:SetTimeScale(4);Q:gear(Q.g.lin);Q:herd('+(group?'3,true':'1,false')+')')
    const before=await inspect()
    assert.equal(before.cattle.cows[0].hp,1000)
    if(group)assert(before.cattle.pet.bound&&before.cattle.pet.hp===1000)
    record('herd',before)
    order(group?'林野，那边有个牛群，你去帮我全杀了':'林野，去帮我杀一头野牛')
    const engaged=await check('装备木甲和长矛再接战',s=>s.lin.job==='herd'&&s.lin.bag.spear_uses&&s.lin.bag.armor_pct&&s.cattle.cows.some(c=>c.hp<1000),100)
    record('first',engaged)
    assert(lines.some(l=>/MADE\s+lin\s+spear/.test(l)))
    assert(lines.some(l=>/MADE\s+lin\s+armorwood/.test(l)))
    if(suite==='withdraw'){
      order('林野，别打了，快撤退')
      await wait(/ORDER\s+lin\s+withdraw/,15000)
      const saved=await check('听到停手后安全撤离',s=>s.lin.job!=='herd'&&!s.lin.down&&s.cattle.cows[0].hp>0&&Math.hypot(s.lin.x-s.cattle.cows[0].x,s.lin.z-s.cattle.cows[0].z)>9,23)
      await delay(2200)
      const late=await inspect()
      assert(late.cattle.cows[0].hp>=saved.cattle.cows[0].hp,'停手后允许野牛自然回血')
      assert(saved.cattle.hits>=1)
      assert.equal(late.cattle.hits,saved.cattle.hits,'撤退后没有新增攻击')
      assert.equal(late.lin.bag.spear_uses,saved.lin.bag.spear_uses,'撤退后没有损耗长矛')
      record('withdraw',late)
    }else{
      if(group){
        assert(lines.some(l=>/LURE\s+lin/.test(l)))
        assert(lines.some(l=>/UNBELL\s+lin/.test(l)))
        assert.equal(engaged.lin.target,3)
      }
      const done=await check('独立战斗、走位、清点真实战利品',s=>s.cattle.dead===(group?3:1)&&!s.lin.down&&s.lin.last.includes('野牛')&&s.lin.bag.meat>0,group?225:95)
      assert(done.lin.hp>90&&done.lin.bag.spear_uses<150)
      if(group)assert(done.cattle.pet.hp===1000&&done.cattle.pet.bound,'保留有主牛')
      assert.equal(lines.filter(l=>/\] KILL\s+lin\s+beefalo/.test(l)).length,group?3:1)
      record('complete',done)
    }
  } else if(['birdfarm','birdfeed','trailmix','pies'].includes(suite)){
    send('Q:order("man");Q:order("stop");TheSim:SetTimeScale(5);local a=Q.g.man;local S=require("campfire_survival");Q.pot=Q:drop("cookpot",4,5);S.built(a,"pot",Q.pot);Q:give(a,"ice",4);Q:give(a,"twigs",6);Q:give(a,"cutgrass",5)')
    if(suite==='trailmix'){
      send('local a=Q.g.man;Q:give(a,"acorn",2);Q:drop("berries",-5,-2,4);a.paused=false;require("campfire_missions").start(a,{goal="trailmix",qty=2,directed=true,destination="owner"})')
      record('heal',await check('两锅什锦干果实际出锅、保留、交付',s=>s.drops.trailmix===2&&!s.man.bag.trailmix,50))
      assert.equal(lines.filter(l=>/COOKPOT\s+man.*trailmix/.test(l)).length,2)
    }else{
      send('local a=Q.g.man;local S=require("campfire_survival");Q.lab=Q:drop("researchlab2",4,-4);S.built(a,"lab",Q.lab);Q:give(a,"monstermeat",4);Q:give(a,"carrot",2);Q:give(a,"cutreeds",8);Q:give(a,"goldnugget",6);Q:give(a,"seeds",8);Q:give(a,"silk",4)')
      if(suite==='birdfeed')send('Q:give(Q.g.man,"crow")')
      if(suite==='pies')order('小满，你去做两份饺子，送给我')
      else send('local a=Q.g.man;a.paused=false;require("campfire_missions").start(a,{goal="dumplings",qty=2,directed=true,destination="owner"})')
      record('cage',await check('缺蛋时花六金、八芦苇和两粒种子做鸟笼',s=>s.camp.birdcage&&!s.man.bag.cutreeds&&!s.man.bag.goldnugget,40))
      if(suite!=='birdfeed'){
        await wait(/BIRD_BAIT\s+man/,35000)
        assert(lines.some(l=>/MADE\s+man\s+birdtrap/.test(l)))
        if(suite==='pies')send('for _,e in ipairs(TheSim:FindEntities(Q.pos.x,0,Q.pos.z,20)) do if e.prefab=="birdtrap" and e.cf_trap==Q.g.session and not e.components.trap:IsSprung() then local t=e:GetPosition();Q:animal("crow",t.x-Q.pos.x,t.z-Q.pos.z) end end')
      }
      record('eggs',await check('向笼中鸟喂肉，捡蛋，配菜，煮出两份饺子交给队长',s=>s.drops.perogies===2&&!s.man.bag.perogies,116))
      assert.equal(lines.filter(l=>/BIRD_FEED\s+man/.test(l)).length,2)
      assert.equal(lines.filter(l=>/COOKPOT\s+man.*perogies/.test(l)).length,2)
      assert(lines.some(l=>/BIRD_HOUSED\s+man/.test(l)))
    }
  } else if(suite==='effigy'){
    send('Q:order("lin");Q:order("stop");TheSim:SetTimeScale(5);local a=Q.g.lin;Q:give(a,"twigs",7);Q:give(a,"cutgrass",7);Q:give(a,"rocks",8);Q:give(a,"carrot",4);Q.shield=Q:drop("pighead",4,2);local p=Q.pos;local t=FindWalkableOffset(p,.25,28,36,true,true);assert(t,"CF_TEST_FAIL need land");Q.head=Q:drop("pighead",t.x,t.z)')
    order('林野，去帮我弄两张猪皮，送回来给我')
    record('skin',await check('不拆家门口的猪头，现制锤子取得野外猪皮并交给玩家',s=>s.drops.pigskin===2&&s.lin.bag.hammer_uses>0,60))
    send('print("CF_TEST_HEAD",Q.shield:IsValid(),Q.head:IsValid())')
    await wait(/CF_TEST_HEAD\s+true\s+false/)
    assert(lines.some(l=>/WORK_LOOT\s+lin\s+pighead/.test(l)))
  } else if(suite==='wildmeal'||suite==='sleepmeal'){
    send('Q:order("man");Q:order("stop");TheSim:SetTimeScale(4);local a=Q.g.man;Q:gear(a);Q:give(a,"meat",2);Q:drop("monstermeat",-5,0,2);Q:give(a,"berries",5);local pot=Q:drop("cookpot",4,5);require("campfire_survival").built(a,"pot",pot);Q:herd(1,true)')
    order('小满，给我弄两碗肉汤')
    record('one',await check('先用已有食材做第一碗肉汤',s=>s.man.bag.bonestew===1||s.ledger.bonestew.floor===1,50))
    const add=suite==='sleepmeal'?'drop':'animal'
    send('local p=Q.g.man.inst:GetPosition();Q.bird=Q:'+add+'("tallbird",p.x-Q.pos.x-10,p.z-Q.pos.z);print("CF_TEST_BIRD",Q.bird.GUID);Q.bird:ListenForEvent("attacked",function(e)print("CF_TEST_FOUGHT",e.brain~=nil,e.sg~=nil,not e.entity:IsAwake())end);Q.bird:ListenForEvent("doattack",function(e) print("CF_TEST_BIRD_ATTACK",e.sg.currentstate.name,e.components.combat.target==Q.g.man.inst) end)')
    if(suite==='sleepmeal')send('Q.bird:DoPeriodicTask(.65,function(e) if not e:IsValid() then return end;local i=Q.g.man.inst;print("CF_TEST_MOVES",math.floor(GetTime()*10),e.sg.currentstate.name,math.floor(e.AnimState:GetCurrentAnimationTime()*30),e.components.combat.target==i,e.brain~=nil,e:IsAsleep(),math.floor(math.sqrt(e:GetDistanceSqToInst(i))*10),math.floor(e.components.combat:GetCooldown()*10),i.sg.currentstate.name) end)')
    record('done',await check('大肉不足时独立打猎补料，做完第二碗',s=>s.ledger.bonestew.floor===2,110))
    const done=await inspect()
    assert(done.cattle.pet.hp===1000&&done.cattle.cows[0].hp===1000)
    assert(lines.some(l=>/PREY\s+man\s+tallbird/.test(l)))
    assert(lines.some(l=>/LOOT\s+man\s+meat/.test(l)))
    if(suite==='sleepmeal'){
      assert(lines.some(l=>/CF_TEST_FOUGHT\s+true\s+true\s+true/.test(l)))
      assert(lines.some(l=>/CF_TEST_BIRD_ATTACK\s+\S+\s+true/.test(l)))
    }
  } else if(suite==='meals'){
    send('TheSim:SetTimeScale(6);Q:order("man");Q:order("stop");local a=Q.g.man;Q:give(a,"log",4);Q:give(a,"rocks",13);Q:give(a,"goldnugget",1);Q:give(a,"cutgrass",5);Q:give(a,"twigs",12);Q:give(a,"flint",6);Q:drop("charcoal",-4,2,6);Q:drop("monstermeat",6,0,11);Q:drop("meat",-10,5,19);Q:drop("smallmeat",-8,-3,2);Q:drop("berries",-2,6,10);Q:drop("treasurechest",3,1)')
    order('小满去帮我做10个肉汤，用怪物肉省点材料，放进营地箱子里')
    record('pot',await check('为肉汤收炭、建科学机器和锅',s=>s.man.job==='soup'&&s.man.target===10&&s.camp.pot&&s.camp.science,70))
    await wait(/COOKPOT\s+man\s+.*bonestew/,45000)
    record('first',await check('第一批实物入箱，仍保留十碗承诺',s=>s.ledger.bonestew.box>=1&&s.man.job==='soup'&&s.man.target===10,90))
    send('Q:load()')
    order('小满，肉汤还差几碗呀')
    await wait(/ORDER\s+man\s+status/,17000)
    record('done',await check('跨读档及进度问答交付十碗，留一块怪物肉',s=>s.ledger.bonestew.box===10&&!s.man.bag.bonestew,190))
    const pots=lines.filter(l=>l.includes('] COOKPOT'))
    assert.equal(pots.length,10)
    assert(pots.every(l=>l.includes('bonestew')&&(l.match(/monstermeat/g)||[]).length===1),'每锅只用一份怪物肉')
    assert(pots.some(l=>l.includes('smallmeat')),'至少用一次小肉替代')
    assert(pots.some(l=>l.includes('berries')),'至少一次用浆果填充')
    assert(lines.some(l=>/RECEIPT\s+man\s+bonestew\s+10\s+10/.test(l)))
  } else if(suite==='kitchen'){
    send('Q:order("man");Q:order("stop");local a=Q.g.man;Q:give(a,"log",4);Q:give(a,"rocks",13);Q:give(a,"goldnugget",1);Q:give(a,"cutgrass",5);Q:give(a,"twigs",12);Q:give(a,"flint",6);Q:give(a,"smallmeat",1);Q:give(a,"acorn",2);Q:drop("charcoal",-4,2,6)')
    order('小满建科学机器')
    await check('做锅前先建一本',s=>!!s.camp.science)
    order('小满做个烹饪锅')
    record('pot',await check('从地面收六木炭，建锅后扣料',s=>s.camp.pot&&!s.man.bag.charcoal&&s.man.bag.twigs===6,25))
    send('Q:order("stop");Q:load();local a=Q.g.man;Q:give(a,"ice",3);Q.pot=require("campfire_survival").inspect(Q.g,true).pot;assert(Q.pot.cf_kitchen==Q.g.session,"CF_TEST_FAIL pot owner")')
    order('小满煮一锅兔肉炖菜，自己留着')
    await wait(/COOKPOT\s+man\s+smallmeat,ice,ice,ice/,16000)
    const food=await check('一份小肉和三份冰煮成兔肉炖菜',s=>s.man.bag.bunnystew===1&&!s.man.bag.ice&&!s.man.bag.smallmeat,40)
    record('hotmeal',food)
    send('Q:order("stop");Q:give(Q.g.man,"smallmeat",1);Q:give(Q.g.man,"berries",3)')
    order('小满再煮一锅肉丸，自己留着')
    await wait(/COOKPOT\s+man\s+smallmeat,acorn,acorn,berries\s+meatballs/,16000)
    record('meatballs',await check('小肉配橡果和浆果煮肉丸',s=>s.man.bag.meatballs===1&&!s.man.bag.smallmeat,40))
    send('Q:order("stop");local c=Q.pot.components.container;c:GiveItem(SpawnPrefab("carrot"),1);Q:give(Q.g.man,"smallmeat",1);Q:give(Q.g.man,"ice",3)')
    order('小满再煮一锅肉丸')
    await wait(/锅里有东西/,15000)
    send('Q:order("stop");print("CF_TEST_RESERVED",Q.pot.components.container:GetItemInSlot(1).prefab)')
    await wait(/CF_TEST_RESERVED\s+carrot/)
    const unchanged=await inspect()
    assert.equal(unchanged.man.bag.smallmeat,1)
    assert.equal(unchanged.man.bag.ice,3)
    record('protected',unchanged)
  } else if(suite==='branches'){
    send('Q:order("lin");Q:order("stop");TheSim:SetTimeScale(5);local a=Q.g.lin;Q:give(a,"axe");for _,e in ipairs(TheSim:FindEntities(Q.pos.x,0,Q.pos.z,55,nil,{"INLIMBO"})) do if e.prefab=="sapling" or e.prefab=="twigs" then a.blocked=a.blocked or {};e.cf_skip=GetTime()+240 end end;for n=1,3 do local t=Q:drop("twiggytree",n*4,2);t.components.growable:SetStage(3);t.components.growable:StopGrowing() end;a.paused=false;require("campfire_missions").start(a,{goal="twigs",qty=3,directed=true})')
    record('twigs',await check('附近树苗耗尽后改砍多枝树，扣除真实斧头次数',s=>s.lin.bag.twigs>=3&&s.lin.bag.axe_uses<100,32))
    assert(lines.some(l=>/BRANCH_SOURCE\s+lin\s+twiggytree/.test(l)))
  } else if(suite==='lantern'){
    send('Q:order("lin");Q:order("stop");local a=Q.g.lin;local l=Q:give(a,"lantern");l.components.fueled:SetPercent(.05);Q:give(a,"lightbulb",2);Q:give(a,"twigs",2);Q:give(a,"cutgrass",2);TheWorld:PushEvent("ms_nextphase")')
    await check('傍晚到来',s=>s.phase==='dusk',8)
    send('TheWorld:PushEvent("ms_nextphase");local a=Q.g.lin;a.paused=false;a.action="stay";a.next=math.huge')
    const lit=await check('入夜装上真实提灯，耗一颗荧光果补能，不浪费火把',s=>s.lin.bag.wearing_lantern===1&&s.lin.bag.lightbulb===1&&s.lin.torch>45&&s.lin.bag.grass===2&&s.lin.bag.twigs===2,12)
    record('lit',lit)
    record('burning',await check('持续照明按提灯原生速率扣燃料',s=>s.lin.torch+7<lit.lin.torch&&s.lin.torch>1&&s.lin.hp===175,12))
    send('TheWorld:PushEvent("ms_nextphase")')
    record('dawn',await check('天亮收灯，实物和剩余燃料保留',s=>s.phase==='day'&&s.lin.torch===0&&s.lin.bag.lantern===1&&!s.lin.bag.wearing_lantern&&s.lin.bag.lantern_pct>5,12))
    assert(!lines.some(l=>/DARK_DAMAGE|CF_FAULT|LUA ERROR/.test(l)))
  } else if(suite==='hearth'){
    send('Q:order("lin");Q:order("stop");local a=Q.g.lin;Q:give(a,"rocks",12);Q:give(a,"log",2);a.paused=false;require("campfire_missions").start(a,{goal="camp",directed=true})')
    await wait(/已做好火坑/,15000)
    send('Q:order("stop");Q.pit=require("campfire_survival").inspect(Q.g,true).camp;Q.pit.components.fueled:DoDelta(-10000);local p=Q.pit:GetPosition();local a=Q.g.lin;a.inst.Transform:SetPosition(p.x+1.5,0,p.z);Q:give(a,"charcoal",1);Q:give(a,"cutgrass",1);TheWorld:PushEvent("ms_nextphase")')
    await check('天将黑',s=>s.phase==='dusk',8)
    send('TheWorld:PushEvent("ms_nextphase");local a=Q.g.lin;a.paused=false;a.action="stay";a.next=math.huge')
    await wait(/STOKE\s+lin\s+charcoal/,6500)
    record('stoked',await check('无木柴时用现有木炭重燃火坑，保留最后一份草',s=>s.phase==='night'&&s.lin.bag.grass===1&&!s.lin.bag.charcoal&&s.lin.torch===0&&s.lin.hp===175,8))
    send('TheSim:SetTimeScale(5)')
    record('dawn',await check('守在火旁至天亮，没摸黑离营，没丢留守命令',s=>s.phase==='day'&&s.lin.hp===175&&s.lin.action==='stay',24))
    assert(!lines.some(l=>/DARK_DAMAGE|CF_FAULT|LUA ERROR/.test(l)))
  } else if(suite==='light'){
    send('Q:order("lin");Q:order("stop");local a=Q.g.lin;Q:give(a,"rocks",12);Q:give(a,"log",2);a.paused=false;require("campfire_missions").start(a,{goal="camp",directed=true})')
    await wait(/已做好火坑/,15000)
    send('Q:order("stop");Q.pit=require("campfire_survival").inspect(Q.g,true).camp;local p=Q.pit:GetPosition();local a=Q.g.lin;a.inst.Transform:SetPosition(p.x+1.6,0,p.z);a.inst.cf.torch=0;TheWorld:PushEvent("ms_nextphase");print("CF_TEST_PHASE",TheWorld.state.phase)')
    await wait(/CF_TEST_PHASE/)
    send('if TheWorld.state.isdusk then TheWorld:PushEvent("ms_nextphase") end;TheWorld:DoTaskInTime(2,function() local a=Q.g.lin;print("CF_TEST_LIGHT",TheWorld.state.phase,Q.pit.components.burnable:IsBurning(),Q.vitals.dark(a.inst),a.inst.LightWatcher:GetLightValue()) end)')
    await wait(/CF_TEST_LIGHT\s+night\s+true\s+false/,6000)
    send('TheWorld:DoTaskInTime(21,function() local a=Q.g.lin;print("CF_TEST_HPLIT",a.inst.components.health.currenthealth,a.inst.cf.torch);Q.pit.components.fueled:DoDelta(-10000) end)')
    await wait(/CF_TEST_HPLIT\s+175\s+0/,17000)
    send('TheWorld:DoTaskInTime(3,function() local a=Q.g.lin;print("CF_TEST_DARK",Q.pit.components.fueled:IsEmpty(),Q.vitals.dark(a.inst),a.inst.LightWatcher:GetLightValue());Q:give(a,"cutgrass",2);Q:give(a,"twigs",2);a.paused=false;a.action="stay";a.next=math.huge end)')
    await wait(/CF_TEST_DARK\s+true\s+true/,6000)
    record('torch',await check('熄火后真实消耗材料点亮火把',s=>s.lin.torch>0&&s.lin.bag.twigs===0&&s.lin.bag.grass===0,8))
  } else if(suite==='cold'){
    send('Q:order("lin");Q:order("stop");local a=Q.g.lin;Q:give(a,"heatrock");Q:give(a,"acorn",3);Q:give(a,"rocks",15);Q:give(a,"log",6);Q:give(a,"cutgrass",6);Q:give(a,"twigs",5);a.paused=false;require("campfire_missions").start(a,{goal="camp",directed=true})')
    await wait(/已做好火坑/,12000)
    send('Q:order("stop");local a=Q.g.lin;local f=Q:drop("treasurechest",4,4);require("campfire_survival").built(a,"chest",f);Q:give(a,"log",13);a.paused=false;a.automatic=true;a.action="cache";a.next=math.huge')
    record('stored',await check('留下随身燃料，余料进自家箱子',s=>s.lin.bag.log===4,10))
    send('Q:order("stop");local a=Q.g.lin;local pit=require("campfire_survival").inspect(Q.g,true).camp;pit.components.fueled:DoDelta(-10000);a.inst.components.inventory:ConsumeByName("log",4);a.inst.components.hunger:SetPercent(.39);a.inst.cf.temperature=3;Q.vitals.find(a.inst,"heatrock").components.temperature:SetTemperature(-5);a.paused=false;a.action="stay";a.next=math.huge')
    const low=await inspect()
    record('cold',low)
    await wait(/FUEL_STOCK\s+lin/,12000)
    await wait(/STOKE\s+lin/,12000)
    await wait(/ROAST\s+lin\s+acorn_cooked/,12000)
    record('warming',await check('实际体温和暖石温度升高',s=>s.lin.temp>=18&&s.lin.stone>=15&&s.lin.hp>=165,35))
    assert(lines.some(r=>/ATE\s+campfire_lin\s+acorn_cooked/.test(r)))
    send('Q:order("stop");Q:load();local chest=require("campfire_survival").store(Q.g);assert(chest,"CF_TEST_FAIL missing store");local _,n=chest.components.container:Has("log",1);print("CF_TEST_STOCK",n)')
    await wait(/CF_TEST_STOCK\s+10/,6000)
  } else if(suite==='hunt'){
    send('Q:order("lin");Q:order("stop");Q:give(Q.g.lin,"cutgrass",12);Q:give(Q.g.lin,"twigs",8);Q:give(Q.g.lin,"log",3);Q:give(Q.g.lin,"berries",3);Q.hole=Q:drop("rabbithole",4,0);Q:drop("trap",0,2)')
    const attempt=()=>send('local a=Q.g.lin;Q:order("stop");a.paused=false;require("campfire_missions").start(a,{goal="hunt",directed=true})')
    attempt()
    await wait(/\] TRAP\s+lin/,18000)
    send('Q:order("stop");Q:load();local n=0;for k,v in pairs(Q.g.traps) do n=n+1;local b=SpawnPrefab("rabbit");b.Transform:SetPosition(v.x,0,v.z) end;print("CF_TEST_TRAPS",n)')
    await wait(/CF_TEST_TRAPS\s+1/)
    send('function Q:traptest() if require("campfire_hunt").observe(self.g.lin).ready>0 then print("CF_TEST_CAUGHT") else self.owner:DoTaskInTime(.6,function() Q:traptest() end) end end;Q:traptest()')
    await wait(/CF_TEST_CAUGHT/,12000)
    attempt()
    record('meat',await check('检查自家陷阱取得小肉',s=>s.lin.bag.smallmeat>0,16))
    send('Q:order("stop");local a=Q.g.lin;Q:give(a,"rocks",12);Q:give(a,"log",3);a.paused=false;require("campfire_missions").start(a,{goal="camp",directed=true})')
    await wait(/已做好火坑/,12000)
    order('林野烤一下肉')
    record('cooked',await check('用火坑烤熟小肉',s=>s.lin.bag.cookedsmallmeat>0,16))
    assert(lines.some(r=>/MADE\s+lin\s+trap/.test(r)))
    assert(lines.some(r=>/CHECKTRAP\s+lin/.test(r)))
  } else if(suite==='garden'||suite==='gardenhoe'){
    send('Q:order("man");Q:order("stop");local a=Q.g.man;Q:give(a,"log",16);Q:give(a,"rocks",6);Q:give(a,"goldnugget",1);Q:give(a,"cutgrass",10);Q:give(a,"twigs",9);Q:give(a,"flint",7);Q:give(a,"carrot_seeds",4)')
    order('小满建科学机器')
    await check('一本完成',s=>!!s.camp.science)
    order('小满在家种菜')
    if(suite==='gardenhoe')send('Q.limit=TheWorld:DoPeriodicTask(2*FRAMES,function() local pt=Q.g.gardens[Q.g.shard];if pt and not Q:garden().busy and Q:garden().soil>0 then local holes=0;for _,o in ipairs(TheSim:FindEntities(pt.x,0,pt.z,3,{"soil"},{"INLIMBO"})) do if o.prefab=="farm_soil" then holes=holes+1;if holes>2 then o:Remove() end end end;Q.limit:Cancel();print("CF_TEST_SOIL",holes,Q:garden().soil) end end)')
    record('sown',await check('真实开田播种',s=>s.garden.growing>=2,60))
    await check('四粒种子全部播下，包括需要补锄的地块',s=>s.garden.growing>=4&&s.garden.seeds===0,42)
    assert(lines.some(l=>/SOW\s+man\s+4/.test(l)))
    if(suite==='gardenhoe'){
      assert(lines.some(l=>/TILL\s+man/.test(l)),'缺种植位时必须实际补锄')
      assert(lines.some(l=>/MADE\s+man\s+farm_hoe/.test(l)))
    }
    send('Q:order("stop");Q:load();Q:mature()')
    record('ripe',await check('读档后菜地归属仍在，推进成熟阶段',s=>s.garden.ripe>=1,10))
    order('小满收菜')
    record('harvest',await check('收获真实胡萝卜',s=>s.man.bag.carrot>=1,20))
    assert(lines.some(s=>/MADE\s+man\s+farm_plow_item/.test(s)))
    assert(lines.some(s=>/PLOW\s+man/.test(s)))
    assert(lines.some(s=>/HARVEST\s+man/.test(s)))
  } else if(['village','wild','solo'].includes(suite)){
    if(suite!=='wild')send('Q:resources();Q:materials()')
    if(suite==='wild'&&process.env.CF_OBSERVER==='1'){
      send('Q:order("leave");Q.owner:Remove();local o=SpawnPrefab("wilson");o.persists=false;o.entity:SetCanSleep(false);o.Transform:SetPosition(Q.pos:Get());Q.owner=o;Q.g=Q.party.command(o,"'+roster+'");Q.party.command(o,"stop");o:DoTaskInTime(.5,function(i)print("CF_TEST_OBSERVER_WORLD",#AllPlayers,i.components.campfirebond~=nil,i:IsAsleep())end)')
      await wait(/CF_TEST_OBSERVER_WORLD\s+1\s+true\s+false/,13000)
    }
    if(roster!=='both')send('Q.party.command(Q.owner,"'+roster+'")')
    const speed=Number(process.env.CF_SPEED||4)
    assert(speed>=1 && speed<=12)
    send('TheSim:SetTimeScale('+speed+');Q:order("resume")')
    const start=initial.time
    const elapsed=Number(process.env.CF_TEST_DURATION||1100)
    const wallDeadline=Date.now()+elapsed*1100+120000
    let ghost=false,stage=0,changedSeason=false
    const actors=roster==='both'?['lin','man']:[roster]
    const minima={lin:150,man:150}
    const eaten=new Set()
    while(Date.now()<wallDeadline){
      const s=await inspect()
      const dt=s.time-start
      for(const key of actors) {
        assert(!s[key].down,key+' 重伤倒地')
        minima[key]=Math.min(minima[key],s[key].hunger)
        if(lines.some(row=>row.includes('ATE\tcampfire_'+key))) eaten.add(key)
      }
      if(!ghost && dt>50 && !process.env.CF_ALIVE&&!process.env.CF_OBSERVER){send('Q:ghost()');ghost=true}
      if(!changedSeason && process.env.CF_WINTER_AT && dt>=Number(process.env.CF_WINTER_AT)){
        send('TheWorld:PushEvent("ms_setseason","winter");print("CF_TEST_WINTER",TheWorld.state.season)')
        changedSeason=true
      }
      if(dt>=stage){
        console.log('OBS',Math.round(dt),s.day,s.phase,s.season,s.ambient,s.ghost,Object.keys(s.camp),actors.map(k=>s[k].label+' 饥'+Math.floor(s[k].hunger)+' 血'+Math.floor(s[k].hp)+' 温'+s[k].temp))
        record('sample',s)
        stage+=30
      }
      if(dt>=elapsed){
        record('final',s)
        console.log('END',Math.floor(dt),JSON.stringify(s.camp),minima,[...eaten])
        if(!process.env.CF_OBSERVER)assert.equal(s.ghost,!process.env.CF_ALIVE)
        if(process.env.CF_WINTER_AT)assert(evidence.some(e=>e.season==='winter'),'应实际经历冬季')
        if(qa)for(const key of actors){
          const choices=lines.map(l=>l.match(/CHOICE\s+(lin|man)\s+auto\s+(\d+)/)).filter(m=>m?.[1]===key)
          assert(choices.length>=3&&choices.every(m=>Number(m[2])>=2),key+' 需有多选项自主决策')
        }
        if (roster!=='both')assert(!s[roster==='lin'?'man':'lin'])
        if (process.env.CF_LAB)assert(s.camp.lab,'需要建造二本')
        assert(s.camp.science&&s.camp.camp&&s.camp.chest,'必须建好科学机器、火坑和储物箱')
        if (elapsed>850) assert.equal(eaten.size,actors.length,'需要观察到每个人进食')
        break
      }
      await delay(speed>=7?1000:1600)
    }
    assert.equal(evidence.at(-1).name,'final')
  } else throw Error('Unknown suite '+suite)
  console.log('PASS field',suite)
} finally {
  writeFileSync(join(root,'runtime','field-'+id+'.json'),JSON.stringify(evidence,null,2))
  if(server.exitCode==null){
    send('c_shutdown(false)')
    const timer=setTimeout(()=>server.kill(),7500)
    await closed
    clearTimeout(timer)
  }
  log.end()
}
