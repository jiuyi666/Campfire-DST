import {test} from 'node:test'
import assert from 'node:assert/strict'
import {bossIntent} from '../bosses.mjs'
import {routeMessage} from '../orders.mjs'
import {readJourney,projects} from '../journey.mjs'
import {unsupported,utterance,spokenCount} from '../conversation.mjs'
import {report} from '../reports.mjs'
import {situation,chatState} from '../reactions.mjs'

test('点名唤醒三棋与征询打法要分清',()=>{
  const r=routeMessage('小满，去敲醒暗影三棋',{lin:true,man:true},'')
  assert.equal(r.orders.man.goal,'raid')
  assert(r.orders.man.trio&&!r.orders.lin)
  assert.equal(bossIntent('先别敲醒暗影三棋').goal,'withdraw')
  assert.equal(bossIntent('你觉得怎么召唤森林骨架？').goal,'chat')
  assert.equal(bossIntent('帮我唤醒森林骨架').boss,'stalker_forest')
  assert.equal(bossIntent('能不能不打远古守护者？').goal,'chat')
})
test('新月已经修好的棋子可以进入模型候选，玩家命令优先',()=>{
  const s={role:'lin',season:'winter',phase:'night',bag:{spear:2,hambat:1,armor_pct:90},life:{health:135,hunger:82,temperature:21}}
  readJourney(s,{active:true,chessReady:true,newMoon:true,zone:'surface',nearby:['sculpture_knightbody']})
  assert(projects(s,['home']).options.includes('raid_shadow_knight'))
  s.message='别去';s.requested='stay'
  assert(!projects(s,['stay']))
})
test('刚到祭坛不能宣称已经做完装备，真实里程碑能被搭档听到',()=>{
  const s={milestone:'ancient',journey:{tech:5,required:42,items:0,kills:0}}
  assert(unsupported('终于做出铥矿皇冠啦！',s))
  assert(unsupported('我们已经毕业了！',s))
  assert(!unsupported('我可算见到它了。',s))
  assert(situation(s).cue.includes('远古伪科学站'))
  assert(situation({aside:'ruinshat',mate:{name:'林野'}}).cue.includes('铥矿皇冠'))
})
test('接住夸奖，不给玩家派活。朋友想安静时第二位不继续搭话',()=>{
  assert(unsupported('明天记得多捡点树枝，就当工钱结了。',{requested:'chat',message:'你真厉害，辛苦了'}))
  assert(unsupported('我去砍点柴，你们先把火坑边收拾收拾。',{requested:'strategy',message:'你俩自己分工生存'}))
  assert.equal(utterance('310-486:lin',{message:'让我安静一会',requested:'chat',canSpeak:true,nextSpeaker:true,mate:{said:'那就歇一会吧。'}},{say:'你累的话我在这里陪着。',action:'continue'}),'')
})
test('接单时不把素菜当肉值，不随口编战斗面板数值',()=>{
  const order={requested:'soup',current:'idle',message:'小满煮十份肉汤'}
  assert(unsupported('大肉尽量用浆果和橡果填。',order))
  assert(!unsupported('两块大肉和一块怪物肉，最后一格用冰。',order))
  assert(unsupported('150血木甲82，这就去。',{requested:'raid',message:'打棋子'}))
})
test('接木板单不把原木总量限制到四十，不派玩家去看锅',()=>{
  assert.equal(spokenCount('一百六十'),160)
  const s={role:'man',canSpeak:true,message:'帮我做20块木板',qty:20,requested:'boards',destination:'owner',bag:{log:4}}
  const wrong='二十块木板，五十根木头，我这就去砍。你看着锅别烧干了。'
  assert(unsupported(wrong,s))
  assert(unsupported('十五块木板，我去做。',s))
  assert(!unsupported('二十块木板要用八十根木头。',s))
  assert(!unsupported('每块木板要四根原木。',s))
  const line=utterance('964-502:man',s,{say:wrong,action:'boards'})
  assert(line.includes('80')&&!line.includes('看着锅'))
  assert(unsupported('十块金子送箱子。',{...s,requested:'gold'}))
})

test('回忆谁在第几天修好五本或击杀首领，保留真实归属，不把追问变成新一单',()=>{
  const s={day:17,role:'man',requested:'status'}
  readJourney(s,{active:true,checked:['ancient_altar','researchlab3'],verifiedBosses:['eyeofterror'],first:{
    ancient_altar:{role:'lin',zone:'caves',via:'visit',day:14},
    researchlab3:{role:'man',zone:'surface',via:'build',day:10},
    eyeofterror:{role:'man',zone:'surface',via:'kill',day:12}}})
  for(const [q,re] of [['五本第几天做的',/第14天.*林野.*远古伪科学站/],['四本是谁造的',/第10天.*我.*四本/],['谁击败了恐怖之眼',/第12天.*恐怖之眼.*我.*最后一击/]]){
    const answer=routeMessage('小满，'+q,{lin:true,man:true},'')
    assert.equal(answer.orders.man.goal,'status',q)
    assert.match(report({...s,message:q}),re)
  }
  assert.notEqual(routeMessage('小满，帮我去做个铥矿皇冠',{lin:true,man:true},'').orders.man.goal,'status')
})
test('同伴亲眼见过首领也不能抢功，损坏的日期和事件不进入回忆',()=>{
  const s={day:20,role:'lin',requested:'status',message:'还记得谁杀了蜂后吗'}
  readJourney(s,{active:true,ids:['beequeen'],checked:['researchlab4','ruinshat','ancient_altar'],verifiedBosses:['daywalker'],first:{
    beequeen:{role:'lin',zone:'surface',via:'kill',day:8},daywalker:{role:'lin',zone:'caves',via:'kill',day:8},
    ruinshat:{role:'lin',zone:'caves',via:'build',day:10},ancient_altar:{role:'player',via:'visit',zone:'caves',day:7},
    researchlab4:{role:'man',zone:'surface',via:'build',day:55}}})
  assert.deepEqual(s.journey.first,{})
  assert.match(report(s),/还没记下/)
})

test('同一只首领跨日接替能说清两人贡献，没有助攻证据不虚构',()=>{
  const original={role:'lin',zone:'surface',via:'kill',day:17,assistDay:7,elapsed:8113}
  const s={day:19,role:'man',requested:'status',message:'谁击败了恐怖之眼'}
  const read=()=>readJourney(s,{active:true,verifiedBosses:['eyeofterror'],first:{eyeofterror:original}})
  read()
  assert.match(report(s),/第7天我.*恐怖之眼.*第17天林野.*最后一击/)
  s.role='lin'
  assert.match(report(s),/第7天小满.*第17天我/)
  assert.match(report({...s,message:'恐怖之眼花了多久'}),/135分13秒/)
  original.assistDay=17;read()
  assert.match(report(s),/我们俩一起打/)
  original.assistDay=18;read()
  assert(!/一起打|小满/.test(report(s)))
})

test('玩家聊往事时，只从这局确实参加过的事接话，不假称亲手补刀，也不重启战斗',()=>{
  const q='还记得咱们那次打恐怖之眼吗，什么感觉'
  assert.equal(routeMessage('小满，'+q,{lin:true,man:true},'').orders.man.goal,'chat')
  const s={role:'man',day:19,here:'小满',requested:'chat',message:q}
  readJourney(s,{active:true,verifiedBosses:['eyeofterror','dragonfly'],first:{
    eyeofterror:{role:'lin',via:'kill',zone:'surface',day:17,assistDay:7},
    dragonfly:{role:'lin',via:'kill',zone:'surface',day:18}}})
  const m=chatState(s,{events:[]})
  assert.equal(m.stories.length,1)
  assert.match(m.stories[0].experience,/林野补了最后一击.*第7天我/)
  assert(unsupported('恐怖之眼是我补的最后一击。',s))
  assert(!unsupported('林野收尾那下，真是松了口气。',s))
  assert(unsupported('第19天打赢的恐怖之眼。',s))
  s.message='这局最难忘的是哪一战'
  assert.equal(chatState(s,{events:[]}).stories.length,1)
  assert(unsupported('我记得咱们一起打败了蜂后。',s))
  assert.equal(routeMessage('小满，帮我再打一次恐怖之眼',{lin:true,man:true},'').orders.man.goal,'raid')
})

test('分工有回应，省料不反说大肉优先，扎筏前不说已经出海',()=>{
  const s={role:'man',message:'小满你自己想办法，把家建起来',requested:'strategy',canSpeak:true}
  assert(utterance('8965-1975:man',s,{action:'mine',say:''}).includes('矿'))
  const dinner={...s,requested:'soup',message:'十份肉汤，省着做',cheap:true,qty:10}
  const line=utterance('8965-1976:man',dinner,{action:'soup',say:'十锅肉汤，大肉优先，行。'})
  assert(!line.includes('大肉优先')&&/一格|省/.test(line))
  assert(unsupported('我先囤草，你专心搞锅就行。',{...s,requested:'winterstock'}))
  assert(unsupported('天亮了下水了，沿岸走走看。',{...s,requested:'sail'}))
})
