import {bossAdvice,bossNames} from '../bosses.mjs'
import {situation} from '../reactions.mjs'
import {routeMessage} from '../orders.mjs'
import {tactics,readCommitment,strategyCue} from '../strategy.mjs'
import {moveInfo} from '../player.mjs'
import {routesFor} from '../routes.mjs'
import test from 'node:test'
import {projects,readJourney} from '../journey.mjs'
import assert from 'node:assert/strict'
import {availableActions} from '../player.mjs'
import {groundPlan,unsupported,utterance} from '../conversation.mjs'
const s={role:'man',team:'both',message:'你们自己分工把家建起来',requested:'strategy',nextSpeaker:true,canSpeak:true,
  life:{hunger:98,temperature:26,options:['home']},campState:{have:[]},bag:{twigs:3,food:2},mate:{job:'mine',said:'我去找石头'}}
test('自由分工时不重复搭档的采集，指定同一任务仍按要求执行',()=>{
  assert(!availableActions(s).includes('mine'))
  assert(availableActions({...s,message:'你们一起挖矿'}).includes('mine'))
  assert.deepEqual(availableActions({...s,requested:'mine'}),['mine'])
  const r=groundPlan(s,{action:'wood',aim:'找石头补二本',say:'我去挖矿。'})
  assert.equal(r.action,'wood')
  assert.match(r.aim,/木/)
  assert.match(r.say,/木/)
  const valid={action:'mine',aim:'凿点石头砌火坑',say:'我到那边山脚瞧瞧。'}
  assert.deepEqual(groundPlan(s,valid),valid)
})
test('区分同锅混用两样填料和二选一，肉汤不会误套肉丸的配方',()=>{
  const dinner={...s,requested:'soup',message:'十份肉汤，省着做',cheap:true,qty:10,nextSpeaker:false}
  const bad='怪物肉配浆果能省大肉，最后一格用冰补满，省着用够了。'
  assert(unsupported(bad,dinner))
  assert(unsupported('先放两颗浆果，再加肉。',dinner))
  assert(!unsupported('凑三份肉值，最后一格用冰或者浆果。',dinner))
  assert(!unsupported('一块怪物肉和三颗浆果。',{...dinner,requested:'meatballs',message:'省着点做肉丸'}))
  const reply=utterance('9911-2233:man',dinner,{action:'soup',say:bad})
  assert(reply&&!unsupported(reply,dinner)&&/肉|一格/.test(reply))
})

test('四本后出发前能邀请搭档一起备粮，聊天、危险和玩家的任务有优先权',()=>{
  const a={...s,message:'',requested:'',phase:'day',day:11,branch:'surface',season:'autumn',life:{...s.life,health:145},review:true,current:'wood'}
  readJourney(a,{zone:'surface',active:true,checked:['researchlab3'],team:{role:'lin',job:'descend'},
    travel:{light:102,spare:0,food:73,invited:true,companion:{rations:true,food:159,light:210,stone:true,slots:3}}})
  const plan=projects(a,['continue'])
  assert(plan.options.includes('continue')&&plan.options.includes('descend')&&plan.options.includes('food'))
  assert.match(plan.stage,/159/)
  for(const fields of [{message:'在吗',requested:'chat'},{locked:true},{commitment:{goal:'boards'}},{life:{...a.life,enemy:'spider'}},{emergency:true}]){
    assert(!projects({...a,...fields},['continue'])?.options.includes('descend'))
  }
  a.journey.travel.companion.directed=true
  assert(!projects(a,['continue'])?.options.includes('descend'))
})

test('换金计划只提供给真的见过猪王且有可交换物品的同伴',()=>{
  const a={...s,message:'',requested:'',phase:'day',branch:'surface',current:'gold',review:true,life:{...s.life,health:135}}
  const info={zone:'surface',known:['pigking'],canBarter:true,pursuit:{goal:'gold',idle:100}}
  readJourney(a,info)
  assert(routesFor(a)?.tradeGold)
  for(const changed of [{canBarter:false},{known:[]},{zone:'caves'}]){
    readJourney(a,{...info,...changed})
    assert(!routesFor(a)?.tradeGold)
  }
  readJourney(a,info)
  assert(!routesFor({...a,phase:'night'})?.tradeGold)
  assert(!routesFor({...a,life:{...a.life,hunger:17}})?.tradeGold)
})

test('临时改变优先顺序时说法与动作相符，建箱子和备战要依据当前实物',()=>{
  assert(unsupported('箱子需要木板和干草，我先去凑材料。',{requested:'chest',message:'造个箱子'}))
  assert(!unsupported('三块木板就够造箱子了。',{requested:'chest',message:'造个箱子'}))
  assert(unsupported('东西都带齐了，走。',{requested:'raid',message:'去敲三棋'}))
  assert(!unsupported('东西都带齐了，走。',{requested:'raid',message:'去敲三棋',encounter:{prepared:true}}))
  const fresh=groundPlan({...s,nextSpeaker:false},{action:'wood',say:'先把二本木头凑齐，金块我来找。',aim:'砍树'})
  assert(!/金块/.test(fresh.say))
  assert.equal(moveInfo({...s,current:'magic',bag:{silk:6}},{action:'continue',aim:'等帽壳冷却'}).aim,'找科技台做高礼帽')
  assert.doesNotMatch(moveInfo({...s,current:'pot',bag:{charcoal:6}},{action:'continue',aim:'再找焦树拿木炭'}).aim,/木炭/)
})

test('图鉴中每个首领都有单独的提示，讨论掉落不会误接战',()=>{
  for(const k of Object.keys(bossNames))assert(bossAdvice(k)?.length>=12,k)
  for(const message of ['林野，帮我分析一下树精守卫怎么打？','林野，打树精守卫会掉铥矿吗？','林野，冰洞的大霜鲨怎么引出来？']){
    assert.equal(routeMessage(message,{lin:true}).orders.lin.goal,'chat',message)
  }
  const a={role:'lin',requested:'chat',message:'树精守卫能掉什么？'}
  assert.match(situation(a).cue,/活木/)
  assert(unsupported('树精守卫能掉铥矿，打完就有。',a))
  assert(!unsupported('它会掉活木，铥矿得去废墟找。',a))
  const r=groundPlan({},{action:'raid_leif',aim:'打树精守卫拿铥矿',say:''})
  assert.match(r.aim,/活木/)
  assert.equal(r.say,'')
  assert.equal(r.action,'raid_leif')
})

test('地面记住过去深入过的洞口，提供有来由的选路，不靠种子或服务器传送',()=>{
  const a={...s,message:'',requested:'',phase:'day',branch:'surface',current:'descend',review:true}
  readJourney(a,{zone:'surface',active:true,gates:{seen:3,shortest:117,stale:2,best:5,toClue:180,fresh:230}})
  const paths=routesFor(a)
  assert.match(paths.ruinsGate,/远古地砖.*180/)
  assert.match(paths.closeGate,/117.*2次/)
  assert.match(paths.otherGate,/230/)
  assert(!routesFor({...a,locked:true})?.otherGate)
  readJourney(a,{zone:'caves',active:true,gates:{seen:8,stale:22}})
  assert(!routesFor(a)?.otherGate)
})
test('掌握四本、有火把和退路时可先短途采灯料，不抢玩家的委托',()=>{
  const a={...s,message:'',requested:'',phase:'day',season:'autumn',winterIn:11,day:8,branch:'surface',considerDay:true,
    life:{...s.life,health:150,spirit:90},campState:{have:['camp','lab','magic','shadow','pot']},freeSlots:4,
    bag:{spear:1,armor_pct:82,food:3,grass:6,twigs:4}}
  readJourney(a,{zone:'surface',active:true,checked:['researchlab','researchlab2','researchlab4','researchlab3'],known:['down'],
    tech:4,travel:{light:150,spare:150,food:135,rations:true}})
  const before=projects(a,availableActions(a))
  assert(before.options.includes('rod'))
  a.campState.have.push('rod','chest')
  const p=projects(a,availableActions(a))
  assert(p.options.includes('lantern'))
  assert.match(p.stage,/荧光果/)
  assert(!projects({...a,message:'给我做木板',requested:'boards'},['boards'])?.options.includes('lantern'))
})

test('negated ingredients and trade constrain only the intended order',()=>{
  const get=(q,k='man')=>routeMessage(q,{man:true,lin:true}).orders[k]
  for(const q of ['小满，做十碗肉汤给我，但是不要放怪物肉','小满，怪物肉不要用，做10份肉汤','小满，别用怪物肉做十份肉汤']){
    const o=get(q)
    assert.deepEqual([o.goal,o.qty,o.noMonster],['soup',10,true],q)
  }
  const g=get('林野，先建一个储物箱，再去挖20个金子放到箱子里，不要跟猪王换金','lin')
  assert.equal(g.goal,'chest')
  assert.deepEqual([g.thenOrder.goal,g.thenOrder.qty,g.thenOrder.noTrade,g.thenOrder.destination],['gold',20,true,'chest'])
  assert.equal(get('林野去弄20金子，只许挖矿，不许交易','lin').noTrade,true)
  assert.equal(get('小满，别放怪物肉').goal,'chat')
  assert.equal(get('林野，别去挖金子了','lin').goal,'stay')
  assert.equal(get('小满，帮我做10碗肉汤，用怪物肉省点材料').noMonster,undefined)
  assert.equal(get('小满，去帮我弄10金放进箱子里').noTrade,undefined)
  assert.equal(unsupported('我加一块怪物肉，能省点。',{...s,requested:'soup',noMonster:true}),true)
})

test('a spoken restriction on a second delivery gets a distinct confirmation',()=>{
  const order={...s,role:'lin',message:'去弄20个金子放到箱里',requested:'gold',qty:20,destination:'chest',nextSpeaker:false,canSpeak:true}
  const answer={action:'gold',say:'去找点矿。'}
  const first=utterance('ack-test:lin',order,answer,40000)
  const second=utterance('ack-test:lin',{...order,message:order.message+'，别跟猪王换',noTrade:true},answer,41000)
  assert.ok(first&&second)
  assert.notEqual(first,second)
  assert.match(second,/挖|镐/)
})

test('foraging reviews use a real available alternative without suppressing local food or a rescue',()=>{
  const actor={review:true,current:'food',message:'',life:{health:125,hunger:37,temperature:25},bag:{food:0,fishingrod:1},nearby:{food:0},
    pond:{distance:112,reachable:true,known:true,left:6},mate:{near:true},hunt:{ready:0}}
  const options=['continue','gather','scout','fish','trap']
  readCommitment(actor,{emergency:true,survivalMethods:options,provisions:{drySeconds:62,safeMeals:0}})
  assert.deepEqual(tactics(actor),['fish','scout'])
  assert.match(strategyCue(actor),/112/)
  assert.deepEqual(tactics({...actor,pond:{...actor.pond,reachable:false}}),options)
  assert.deepEqual(tactics({...actor,nearby:{food:2}}),options)
  assert.deepEqual(tactics({...actor,life:{...actor.life,enemy:'hound'}}),options)
  assert.deepEqual(tactics({...actor,current:'rescuecrew'}),options)
  assert.deepEqual(tactics({...actor,hunt:{ready:1}}),['trap','fish','scout'])
})
test('freshwater food is counted for both mouths and recipe advice never uses pigskin as meat',()=>{
  const actor={...s,season:'spring',requested:'',mate:{near:true},bag:{food:0},life:{hunger:65},pond:{near:true,left:8,reachable:true}}
  assert.equal(moveInfo(actor,{action:'fish',qty:2,aim:'钓点鱼'}).qty,4)
  assert.equal(moveInfo({...actor,requested:'fish',qty:2},{action:'fish',qty:6}).qty,2)
  assert(unsupported('我去搞大肉，肉不够再找猪皮凑。',{...s,requested:'soup',noMonster:true}))
  assert(!unsupported('猪皮不能入锅，我去打点大肉。',{...s,requested:'soup',noMonster:true}))
})

test('spoken sources do not turn a real gem run into graveyard living logs',()=>{
  const s={current:'shadow',review:true,journey:{pursuit:{source:'graves',missing:'purplegem'}}}
  const a={action:'continue',method:'graves',aim:'挖坟找活木'}
  assert.match(moveInfo(s,a).aim,/宝石/)
  assert(unsupported('我去坟地找活木。',s))
  assert(!unsupported('挖坟挖不出活木。',{...s,message:'挖坟能出活木吗？',requested:'chat'}))
  assert.equal(moveInfo(s,{...a,aim:'挖坟找红蓝宝石'}).aim,'挖坟找红蓝宝石')
  assert.match(moveInfo(s,{...a,method:'flowers',aim:'摘恶魔花换紫宝石'}).aim,/燃料/)
})

test('灭火器能问材料、直接委托，也能商量，犹豫时不取消玩家原单',()=>{
  const ask=q=>Object.values(routeMessage(q,{man:true,lin:true}).orders)[0]
  assert.equal(ask('林野，帮我在家里造个灭火器').goal,'flinger')
  assert.equal(ask('小满，搭个雪球发射器吧').goal,'flinger')
  assert.equal(ask('小满，雪球发射器需要什么材料').recipeKey,'firesuppressor')
  assert.equal(ask('林野，别做雪球机').goal,'stay')
  assert.equal(ask('小满，你觉得要不要造灭火器').goal,'chat')
  assert.equal(ask('小满，你觉得要不要挖点金子').goal,'chat')
  const actor={...s,message:'',requested:'',season:'summer',phase:'day',life:{...s.life,temperature:43},
    campState:{have:['lab','camp'],storage:{gears:2,ice:15}},mate:{job:'wood'}}
  assert(availableActions(actor).includes('flinger'))
  assert(!availableActions({...actor,campState:{have:['lab','camp'],storage:{ice:15}}}).includes('flinger'))
})

test('内部游戏物品名转成自然中文，当前采集种类不跟长期目标混淆',()=>{
  assert.equal(moveInfo({},{action:'home',aim:'回家烤 monstermeat 吃'}).aim,'回家烤怪物肉吃')
  assert.match(moveInfo({},{action:'wood',aim:'砍树补活木缺口'}).aim,/原木/)
  assert.match(moveInfo({},{action:'food',aim:'回营地做冷火坑防中暑'}).aim,/找吃/)
  assert.match(moveInfo({},{action:'football',aim:'找座狼打腿甲材料'}).aim,/猪皮/)
})

test('问能不能煮要看背包，不能乱加树枝，远古装备必须去伪科学站',()=>{
  const soup=routeMessage('林野，手头能不能煮肉汤？',{lin:true}).orders.lin
  assert.deepEqual([soup.goal,soup.recipeKey],['recipe','soup'])
  assert(unsupported('肉汤要三个肉加一个树枝。',{...s,message:'林野，手头能不能煮肉汤？',requested:'chat'}))
  assert.match(moveInfo({},{action:'club',aim:'铥矿棒需3活木回营地做'}).aim,/远古伪科学站/)
})

test('点海鲜牛排按菜名分工，问配方和不要怪物肉都要识别',()=>{
  const all=q=>routeMessage(q,{lin:true,man:true}).orders
  const single=all('小满，帮我做两份海鲜牛排给我，别放怪物肉').man
  assert.deepEqual([single.goal,single.qty,single.noMonster,single.destination],['surfnturf',2,true,'owner'])
  assert.equal(all('小满，海鲜牛排怎么做').man.recipeKey,'surfnturf')
  assert.equal(all('林野，给我做1份海陆大餐').lin.goal,'surfnturf')
  const both=all('你们一起给我做五份海鲜牛排')
  assert.equal(both.man.qty+both.lin.qty,5)
})

test('给了新分工要回应，同时不能把朋友的不安当成多余的问题',()=>{
  const actor={...s,message:'你们觉得我是不是拖累大家了？',requested:'chat'}
  assert(unsupported('你这问题多余了，跟上就好。',actor))
  assert(unsupported('别担心，地上有蜘蛛。',actor))
  const a={...s,role:'lin',team:'both',nextSpeaker:false,requested:'strategy',canSpeak:true,message:'你们自己分工，把家建起来吧'}
  const ans={action:'wood',aim:'收木头',say:'我去砍点木头。'}
  const old=utterance('woodwork:lin',{...a,requested:'wood',message:'砍点木头'},ans,21000)
  const plan=utterance('woodwork:lin',a,ans,24500)
  assert(old&&plan)
  assert.notEqual(old,plan)
})
