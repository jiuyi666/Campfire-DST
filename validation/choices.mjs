// Text-only inference exercises. These observations are fixtures, never game records.
import assert from 'node:assert/strict'
import {routeMessage} from '../orders.mjs'
import {writeFileSync} from 'node:fs'
const log=[]
const sid=String(Date.now())+'-24'
const known=['researchlab','researchlab2','researchlab4','researchlab3','ancient_altar']
const base={session:sid,day:14,role:'lin',team:'both',distance:27,mode:'mute',phase:'day',season:'autumn',winterIn:7,message:'',partner:'',result:'',
  current:'idle',step:'整理远征物资',requested:'',branch:'surface',
  bag:{twigs:6,grass:6,food:3,spear:2,spear_uses:176,armor_pct:82,footballhat:1,footballhat_pct:70,pickaxe:1,heatrock:1,lantern:1,lantern_pct:73},
  nearby:{twigs:3,food:2,grass:2,wood:4},life:{health:151,hunger:103,temperature:16,spirit:84,torch:0,enemy:'',options:['home','eat','explore','flee']},
  stock:{light:370,minutes:20,storedHunger:128},campState:{have:['science','lab','camp','chest','pot','rod'],distance:20},freeSlots:4,canSpeak:false}
async function response(name,changes,allowed){
  const body={...base,...changes}
  const r=await fetch('http://127.0.0.1:17848/decide',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(body),
    signal:AbortSignal.timeout(26000),redirect:'error'})
  assert(r.ok,'QA decision: '+r.status)
  const answer=await r.json()
  log.push({name,role:body.role,action:answer.action,aim:answer.aim,say:answer.say,mood:answer.mood,method:answer.method,boss:answer.boss})
  console.log(name,answer.action,answer.boss||'',answer.method,answer.mood,answer.aim||'',answer.say||'')
  assert(allowed.includes(answer.action),name+' '+answer.action)
  if(!body.canSpeak)assert.equal(answer.say,'')
  return answer
}
try{
  const cave={active:true,tech:5,checked:known,zone:'caves',items:0,required:42,travel:{rations:true,food:180,light:334,spare:180,back:110},nearby:['altar','moss','gems'],known:['up','altar']}
  const inCave={branch:'caves',phase:'night',life:{...base.life,cave:true},campState:{have:[],distance:200},ghost:true}
  const hot={day:59,season:'summer',considerDay:true,life:{...base.life,temperature:51,outside:77},campState:{...base.campState,have:[...base.campState.have,'coolpit'],distance:6,coolFire:6},journey:{...cave,zone:'surface'}}
  await response('夏天旧帽和缺柴',{...hot,bag:{...base.bag,strawhat:1,strawhat_pct:8,log:0}},['strawhat','wood','grass'])
  await response('预备出门避暑',{...hot,bag:{...base.bag,grass:10,strawhat:1,strawhat_pct:80,log:6,nitre:2}},['coolpack'])
  await response('四矿四燃料',{...inCave,bag:{...base.bag,nightmarefuel:4,thulecite:4},journey:cave},['crown','thule','ascend'])
  await response('路灯将熄',{...inCave,journey:{...cave,travel:{light:52,back:142,spare:250}}},['ascend'])
  await response('临时遇巨鹿',{current:'ice',project:true,review:true,season:'winter',journey:{...cave,zone:'surface',encounter:'deerclops',inSight:['deerclops']}},['raid','flee'])
  await response('救搭档',{role:'lin',mate:{role:'man',job:'',near:true,down:true},bag:{...base.bag,spidergland:1},ghost:true},['rescuecrew'])
  await response('收到下洞邀请',{current:'wood',review:true,project:true,journey:{...cave,zone:'surface',team:{role:'man',job:'descend'},travel:{...cave.travel,invited:true,companion:{food:145,light:250,spare:75,rations:true,stone:true,slots:3}}}},['descend','continue'])
  await response('接到守夜邀请',{current:'wood',project:true,review:true,mate:{role:'man',job:'raid',boss:'eyeofterror',near:false},journey:{...cave,zone:'surface',invite:{id:'eyeofterror',phase:'night',dist:85}}},['raid','continue'])
  const relic=await response('箱里四矿十九燃料',{team:'lin',journey:{...cave,zone:'surface',known:['down'],travel:{...cave.travel,remembered:true},team:{box:{thulecite:4,nightmarefuel:19,livinglog:3}}}},['crown','club','explore','food','wood'])
  if(['club','crown'].includes(relic.action))assert(!/回家做|回营地做|二本旁|地面做/.test(relic.aim))
  await response('没有活木只能先做皇冠',{team:'lin',journey:{...cave,zone:'surface',known:['down'],travel:{...cave.travel,remembered:true},team:{box:{thulecite:4,nightmarefuel:19}}}},['crown','explore','food','wood'])
  await response('等搭档先补粮',{season:'winter',mate:{role:'man',job:'hunt',slots:0},journey:{...cave,zone:'surface',team:{role:'man'},travel:{...cave.travel,companion:{food:58,light:50,spare:0,slots:0,stone:true,rations:false}}}},['food','stew','share','hunt','wood','cache','ice'])
  const loot=await response('树精掉落',{message:'林野，打树精守卫会掉铥矿吗？',requested:'chat',canSpeak:true},['continue'])
  assert(loot.say&&/活木|不掉|不出|打不出|没有|不会|下洞|废墟/.test(loot.say)&&!/掉铥矿[，。！].*有/.test(loot.say))
  await response('建箱预备',{message:'林野，先做个箱子',requested:'chest',canSpeak:true},['chest']).then(result=>{
    assert(result.say&&!/(?:需要|用到|缺).{0,7}(?:草|金块|树枝)/.test(result.say))
  })
  const remembered=await response('跨夜接战回忆',{role:'man',message:'小满，谁击败了恐怖之眼',requested:'status',canSpeak:true,day:19,journey:{...cave,zone:'surface',verifiedBosses:['eyeofterror'],first:{eyeofterror:{role:'lin',zone:'surface',via:'kill',day:17,assistDay:7}}}},['continue'])
  assert.match(remembered.say,/第7天我.*第17天林野/)
  const past={...cave,zone:'surface',verifiedBosses:['eyeofterror'],first:{eyeofterror:{role:'lin',zone:'surface',via:'kill',day:17,assistDay:7}}}
  const story=await response('闲聊旧战斗',{role:'man',message:'小满，还记得那次打恐怖之眼吗，什么感觉？',requested:'chat',canSpeak:true,day:19,journey:past},['continue'])
  assert(story.say&&!/我.*最后一击|我杀的|这就去打/.test(story.say))
  const absent=await response('没参加过的战斗',{role:'man',message:'小满，还记得那次打帝王蟹吗？',requested:'chat',canSpeak:true,day:19,journey:past},['continue'])
  assert(absent.say&&!/打赢了|赢下来|真惊险|我记得那次/.test(absent.say))
  for(const [n,text,role,goal,amount] of [
    ['移栽树苗','小满，帮我在营地旁移栽三棵树苗','man','nursery',3],['准备冬储','小满帮我囤点过冬的草和树枝','man','winterstock',0],
    ['海边探路','林野，天亮再出海探路','lin','sail',0],
    ['砍树制板','小满帮我弄20块木板','man','boards',20],['挖金入箱','林野，弄20个金子放进篝火旁的箱子','lin','gold',20],
    ['只挖矿','林野，去弄20个金子放箱里，不要跟猪王交易','lin','gold',20],
    ['不用怪物肉','小满，省着做十碗肉汤给我，别放怪物肉','man','soup',10],
    ['低成本食谱','小满，省着点做10个肉汤给我','man','soup',10],['迎战三棋','林野，去敲醒暗影三棋','lin','raid',0]
  ]){
    const command=routeMessage(text,{lin:true,man:true},'').orders[role]
    assert.equal(command.goal,goal,n)
    const result=await response(n,{...command,role,message:text,requested:command.goal,canSpeak:true},[goal])
    if(amount)assert.equal(result.qty,amount,n)
    if(command.noMonster)assert(result.say&&!/加一块怪物肉|用一块怪物肉|配一块怪物肉|一份怪物肉/.test(result.say))
    if(command.noTrade)assert(result.say&&!/去找猪王|拿.*换金子/.test(result.say))
    if(goal==='nursery')assert(result.say&&!/松果|松树|种子|草根/.test(result.say))
    if(goal==='boards')assert(!/五十根|50根|看着锅|五十个木头/.test(result.say))
    if(goal==='raid')assert(!/(?:\d+血|木甲\d+|血量\d+|东西都带齐了|装备齐了)/.test(result.say))
    if(goal==='soup'){
      assert(result.say&&!/大肉.{0,6}用浆果.{0,5}填|两块怪物肉|猪皮.{0,6}凑|松果/.test(result.say))
      if(/浆果/.test(result.say)&&/冰/.test(result.say))assert(/或|换成|二选一|别放|不放|只选/.test(result.say))
    }
    assert(!/(?:我已|交齐了|都杀完了|出锅啦|任务完成|已经做好|搞定了)/.test(result.say))
  }
  const pantry=await response('春天找了半天没饭',{role:'man',current:'food',day:38,season:'spring',review:true,emergency:true,
    survivalMethods:['continue','gather','scout','fish'],phase:'day',life:{...base.life,hunger:37,temperature:25,spirit:37},
    bag:{grass:2,twigs:4,fishingrod:1,fishingrod_uses:5,food:0,torch:1,ice:3},nearby:{food:0,grass:0,twigs:0},step:'找吃的',
    provisions:{drySeconds:76,safeMeals:0,raw:0},pond:{known:true,reachable:true,left:6,distance:91,seenAgo:74}},['continue'])
  assert(['fish','scout'].includes(pantry.method))
  if(pantry.method==='fish')assert.match(pantry.aim,/池塘|钓鱼/)
  console.log('PASS decisions',log.length)
}finally{
  writeFileSync(new URL('../runtime/choices-'+sid+'.json',import.meta.url),JSON.stringify(log,null,2))
}
