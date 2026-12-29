import {test} from 'node:test'
import assert from 'node:assert/strict'
import {routeMessage} from '../orders.mjs'
import {utterance,fact,unsupported} from '../conversation.mjs'
import {readScene,moveInfo,availableActions} from '../player.mjs'
import {LocalVoice} from '../voice-link.mjs'
import {situation,chatState} from '../reactions.mjs'
const both={lin:true,man:true}
const base={life:{options:['home','explore'],hunger:99,temperature:22},bag:{food:2,twigs:3,grass:3},phase:'day',day:3,nearby:{food:2,twigs:0,grass:2},team:'both'}
const command=(s,party=both)=>routeMessage(s,party).orders

test('局势、感情和开黑闲聊分开，闲聊不把别人的采集成绩写成玩家经历',()=>{
  assert(!situation({milestone:'lab'}).moods.includes('平静'))
  assert(situation({milestone:'reunion'}).moods.includes('感激'))
  assert(situation({life:{enemy:'hound'}}).moods.includes('紧张'))
  assert(situation({message:'我今天心情不好'}).moods.includes('担心'))
  const chat=chatState({...base,message:'谢谢你们'}, {events:['亲历 砍树','玩家说 叫我小鱼']})
  assert.deepEqual(chat.memory.events,['玩家说 叫我小鱼'])
  assert(!chat.options && !chat.result)
})

test('仅在近处看见饥饿的真人时提供分食，明确要食物时不交空背包',()=>{
  const s={...base,distance:5,bag:{...base.bag,food:4}}
  const scene={captain:{hp:60,satiety:22},role:'lin'}
  readScene(s,scene)
  assert(availableActions(s).includes('share'))
  assert(!availableActions({...s,ghost:true}).includes('share'))
  const far={...base,distance:25}
  readScene(far,scene)
  assert.equal(far.captain,undefined)
  assert(!availableActions(far).includes('share'))
  assert.equal(command('林野我饿了').lin.goal,'share')
  assert.equal(command('小满分我点吃的').man.goal,'share')
  assert.equal(command('林野不用管我').lin.goal,'solo')
  assert.equal(command('小满用锅做饭').man.goal,'stew')
  assert.equal(command('小满煮一锅兔肉炖菜').man.goal,'bunnystew')
  assert.equal(command('林野做个烹饪锅').lin.goal,'pot')
  assert.equal(command('小满给我摘三个浆果送回来').man.goal,'food')
  assert.deepEqual(availableActions({...s,requested:'share',message:'我饿了',bag:{food:0}}),['food'])
})

test('不把同伴或模型编出的经历算在队长身上',()=>{
  const state={...base,requested:'chat',message:'你们觉得我拖累大家了吗？',result:'我刚砍了一棵树'}
  assert(unsupported('你第一天就敢一个人下矿，我到现在还记得。',state))
  assert(unsupported('你之前还嫌树砍太慢。',state))
  assert(unsupported('你才来第三天就帮我把树全秃了。',state))
  assert(unsupported('你才来三天就砍了一堆木头。',state))
  assert(!unsupported('你愿意跟我说说吗？',state))
  assert(!unsupported('你上次说过喜欢松树',state,{events:['第2天·玩家说 上次说过喜欢松树']}))
})
test('营地储物受实际可用空间限制，矫正箱子满了还尝试存放的行为',()=>{
  const state={...base,life:{options:['cache']},campState:{have:['lab','rod','chest'],full:true,canStore:false},bag:{...base.bag,log:12,flint:5}}
  assert(!availableActions(state).includes('cache'))
  assert(!availableActions(state).includes('gold'))
  state.campState.canStore=true
  assert(availableActions(state).includes('cache'))
})
test('锅有归属，煮菜的回复不提前报成品，炖菜和肉丸分开',()=>{
  const s={...base,canSpeak:true,current:'idle',kitchen:{meat:true,fill:3,owned:true,available:true,dish:'兔肉炖菜'}}
  assert(availableActions(s).includes('stew'))
  assert(!availableActions({...s,kitchen:{...s.kitchen,owned:false}}).includes('stew'))
  for(const say of ['肉丸出锅了！','煮一锅肉丸吧。']){
    const line=utterance('k'+say.length+':man',{...s,requested:'stew',message:'小满煮一锅兔肉炖菜'},{action:'stew',say})
    assert.doesNotMatch(line,/出锅|肉丸/)
  }
})

test('自然语言目标与明确指令分开，谁可以行动由实际队伍决定',()=>{
  for(const phrase of ['咱们在这安家吧，你们自己分工','自己想办法活下去','你们看着办，建家吧','咱们开局怎么活']){
    const orders=command(phrase)
    for (const key of Object.keys(both)) assert.equal(orders[key]?.goal,'strategy',phrase)
  }
  for (const [word,goal] of [['林野开田','garden'],['小满收菜','garden'],['林野做暖石','heatrock'],['小满做草帽','strawhat'],['你俩觉得这个家怎么样','chat']]) {
    assert.equal(Object.values(command(word))[0].goal,goal)
  }
  assert.deepEqual(command('小满跟着我',{lin:true}),{})
  assert(command('小满给林野做把斧头',{man:true}).man.missing)
})
test('分工的共同交付、进度追问和人物交接',()=>{
  const orders=command('林野砍两棵树，小满挖一块石头，木头和矿都送给我')
  assert.deepEqual(Object.values(orders).map(o=>[o.goal,o.qty,o.deliver]),[['wood',2,true],['mine',1,true]])
  assert.equal(command('林野你做出斧头了吗 开始砍树了吗').lin.goal,'status')
  assert.match(fact({message:'开砍了吗',current:'wood',step:'找燧石',bag:{}}),/没开砍/)
  const transfer=command('小满给林野做把斧头')
  assert.equal(transfer.man.recipient,'lin')
  assert.equal(transfer.man.goal,'axe')
  assert.equal(transfer.man.makeNew,true)
  assert.equal(transfer.lin,undefined)
})
test('数量、优先目标、交付地点、战斗范围和补料不会被次要词覆盖',()=>{
  for(const [text,who,goal,qty,dest] of [
    ['小满，去弄20个木板','man','boards',20,'owner'],
    ['小满，你先做斧头，砍树合成二十块木板，放进营地箱子','man','boards',20,'chest'],
    ['林野那边有个牛群，你去帮我全杀了','lin','herd',0,''],
    ['林野去弄20个金子放到篝火旁的箱子里','lin','gold',20,'chest'],
    ['小满帮我做十碗肉汤，怪物肉能用就用','man','soup',10,'owner'],
    ['林野建猪人小屋，猪皮我给你','lin','pighouse',0,''],
    ['我把猪皮扔地上了，林野来捡一下','lin','supply',0,''],
    ['小满给我来十份肉丸','man','meatballs',10,'owner'],
    ['林野别打了，快撤','lin','withdraw',0,''],
  ]){
    const result=command(text)[who]
    assert.deepEqual([result.goal,result.qty,result.destination],[goal,qty,dest],text)
  }
  assert(command('林野，把那边的牛群都杀了').lin.herdAll)
  assert(!command('林野杀一头牛').lin.herdAll)
  assert.equal(command('林野猪皮在这儿').lin.supply,'pigskin')
  assert.equal(command('林野打完牛群了没').lin.goal,'status')
  assert.equal(command('小满你背包里有什么').man.goal,'inventory')
  assert.equal(command('小满肉汤怎么做').man.goal,'recipe')
})
test('模型有多种选择，能结合真实营地进度、搭档与换方向需求调整目标',()=>{
  const state={...base,plan:'camp'}
  readScene(state,{role:'lin',team:'both',ghost:true,mate:{role:'man',job:'camp',bag:{goldnugget:10},near:false}})
  const initial=availableActions(state)
  assert(state.ghost&&initial.length>4&&initial.includes('science')&&initial.includes('wood')&&!initial.includes('camp'))
  assert(!state.mate.bag)
  readScene(state,{role:'lin',garden:{allowed:true},campState:{have:['camp','science']},review:true,mate:{role:'man',job:'lab',near:true,bag:{log:3}}})
  const next=availableActions(state)
  assert(next.includes('garden')&&next.includes('continue')&&next.includes('chest')&&!next.includes('lab')&&!next.includes('science'))
  assert(next.includes('armor')&&state.mate.bag.log===3)
  assert.deepEqual(moveInfo(state,{action:'wood',qty:5,aim:'开荒',bearing:'NW'}),{qty:5,aim:'开荒',bearing:'NW'})
  assert.equal(moveInfo({...state,requested:'wood',qty:2},{action:'wood',qty:20}).qty,2)
  assert.deepEqual(availableActions({...state,message:'请跟着我',requested:'escort'}),['escort'])
  assert.deepEqual(availableActions({...state,message:'到哪了',requested:'status'}),['continue'])
})
test('聊天轮流接话，点名跟随保留符合事实的原话',()=>{
  const one=routeMessage('你们喜欢什么季节？',both)
  const two=routeMessage('你们想给家取什么名字？',both,one.focus)
  assert(one.orders.man.nextSpeaker && two.orders.lin.nextSpeaker)
  const s={...base,requested:'escort',message:'跟我来',canSpeak:true}
  assert.equal(utterance('52:lin',s,{action:'escort',say:'带路吧，别把我甩了。'}),'带路吧，别把我甩了。')
  assert.doesNotMatch(utterance('54:man',s,{action:'escort',say:'我去砍木头！'}),/砍/)
  const chat={...s,requested:'chat',nextSpeaker:true,mate:{said:'这个家叫松果镇吧！'}}
  assert.equal(utterance('56:lin',chat,{action:'continue',say:'这个家叫松果镇吧！'}),'')
  assert.equal(utterance('56:man',{...chat,canSpeak:false},{action:'continue',say:'往东走'}),'')
})
test('空队面板能组队，V 键按下和松开分开传递，不把远处小队接入',()=>{
  const bus=new LocalVoice(), output=[]
  bus.process={stdin:{writable:true,writableLength:0,write(line){output.push(JSON.parse(line))}}}
  const lobby={session:'77',mode:'radio',actors:{},lobby:true}
  bus.key(true)
  assert.equal(output.length,0)
  bus.pulse(lobby)
  for(const action of ['lin','man','both']){
    bus.receive({session:'77',action})
    assert.equal(bus.pulse(lobby).command,action)
  }
  bus.pulse({...lobby,actors:{lin:{aim:'去营地开田'}}})
  assert.equal(output.at(-1).actors.lin.aim,'去营地开田')
  bus.key(true)
  bus.key(false)
  assert.deepEqual(output.slice(-2).map(f=>f.kind),['press','release'])
  bus.updated=0
  bus.key(true)
  assert.equal(output.at(-1).kind,'release')
})
