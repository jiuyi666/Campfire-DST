import test from 'node:test'
import assert from 'node:assert/strict'
import {routeMessage} from '../orders.mjs'
import {experienceQuestion,readExperience} from '../experience.mjs'
import {report} from '../reports.mjs'
import {unsupported,utterance} from '../conversation.mjs'
const roster={lin:true,man:true}
const role='man'
const order=q=>routeMessage('小满，'+q,roster).orders
function scene(message,items){
  const state={role,message,day:9,team:'both',canSpeak:true,requested:'status',current:'boards',
    commitment:{goal:'boards',target:20,made:11,delivered:9}}
  readExperience(state,{experiences:items.map(row=>({day:9,zone:'surface',...row}))})
  return state
}
test('问刚才的经历不会误发新委托，转成指令时听完后半句',()=>{
  for(const [q,kind] of [
    ['你刚才怎么不砍了？','break'],['刚才为什么不钓鱼了','break'],['怎么又停了？','break'],
    ['你刚才怎么跑去找吃的','break'],['刚才怎么撤退了','retreat'],['为什么回地面','return'],
    ['你上一锅做了什么','meal'],['上次救火怎么样','fire'],
    ['你刚才给了林野什么','give'],['刚才林野给了你什么','receive'],
    ['你刚才给了我什么','dispatch'],['你刚才把东西放哪了','dispatch']
  ]){
    assert.equal(experienceQuestion(q),kind,q)
    const r=order(q)
    assert.deepEqual(Object.keys(r),['man'],q)
    assert.equal(r.man.goal,'status',q)
  }
  assert.equal(order('怎么又停了，你接着砍树吧').man.goal,'wood')
  assert.equal(order('怎么又停了你继续做20块木板').man.qty,20)
  assert.equal(order('你为什么不继续砍树了？').man.goal,'status')
  assert.equal(order('你怎么不砍树了，改去帮我弄20个金子放箱子里').man.goal,'gold')
  assert.equal(order('你先别砍了').man.goal,'stay')
  assert.equal(order('赶紧撤退').man.goal,'withdraw')
})
test('按同一件委托解释暂停，不能用旧的觅食原因或其他工作搪塞',()=>{
  const note={kind:'break',what:'手里没现成的饭，得先找吃的',subject:'boards'}
  const state=scene('你刚才怎么不砍了？',[note])
  assert.match(report(state),/找吃的.*接着做/)
  const said=utterance('910:man',state,{action:'continue',say:'20块已经都做好了。'})
  assert.match(said,/找吃的/)
  assert.doesNotMatch(said,/已经都做好/)
  assert.match(report({...state,emergency:true}),/还记着/)
  assert.doesNotMatch(report(scene('刚才怎么不挖金子了？',[note])),/找吃的/)
  assert.doesNotMatch(report(scene('刚才怎么停了？',[{...note,day:8,age:318}])),/找吃的/)
  assert.match(report(scene('你昨天为什么停了？',[{...note,day:8,age:318}])),/昨天.*找吃的/)
})
test('说清哪一锅、谁给谁、放到哪，照实说出下洞折返原因',()=>{
  const events=[
    {kind:'meal',day:7,what:'肉丸'},{kind:'meal',day:9,what:'海鲜牛排'},
    {kind:'return',day:8,zone:'caves',what:'路粮不够往返，先回地面补给'},
    {kind:'receive',what:'猪皮',amount:4,subject:'lin'},{kind:'give',what:'斧头',amount:1,subject:'lin'},
    {kind:'dispatch',what:'金块',amount:6,subject:'chest'}]
  const ask=q=>report(scene(q,events))
  assert.match(ask('上一锅煮的啥'),/海鲜牛排/)
  assert.match(ask('昨天为什么回地面'),/昨天.*路粮不够/)
  assert.match(ask('你刚才收到什么'),/林野给了我4张猪皮/)
  assert.match(ask('你刚才给了林野什么'),/我给了林野1把斧头/)
  assert.match(ask('你刚才把东西放哪了'),/6块金块.*营地.*箱子/)
  assert.doesNotMatch(ask('你刚才给了我什么'),/6块金块/)
  assert.match(ask('上次为什么撤退'),/没记到/)
})
test('只接收近期有效的游戏记录',()=>{
  const note={kind:'give',day:8,what:'斧头',amount:1,subject:'lin'}
  const entries=[null,{...note,kind:'cheat'}, {...note,day:10},{...note,amount:0},{...note,subject:'man'},
    {...note,subject:'__proto__'},{...note,what:'<script>'},{...note,age:-3}]
  assert.equal(scene('你刚才给了林野什么',entries).experiences,undefined)
})
test('先接下分工，安慰玩家时不嫌人家多问',()=>{
  const s={role:'lin',team:'both',canSpeak:true,message:'你们自己分工，把家建起来吧',requested:'strategy',bag:{},life:{},current:'wood'}
  for(const text of ['','行。','我去砍木头。']){
    const line=utterance('339:lin',s,{action:'wood',aim:'砍树攒木料',say:text},1000)
    if(!text)assert.match(line,/树|木/)
  }
  assert.equal(unsupported('你这问题多余了，跟上就好，不急。',{...s,requested:'chat',message:'你们觉得我是不是拖累大家了？'}),true)
})

test('第一人回答过的感受，第二人换个说法重复时让位，有新话可以接',()=>{
  const s={role:'man',team:'both',canSpeak:true,requested:'chat',nextSpeaker:true,
    message:'你们说，看到我变成幽灵是不是慌了？',ghost:true,
    mate:{name:'林野',said:'慌倒没慌，就是看到你倒下的时候，心里空了一下。'}}
  assert.equal(utterance('931:man',s,{action:'continue',say:'慌不至于，但看到你飘在那儿，我手里就停了一下。'}),'')
  assert(utterance('931:man',s,{action:'continue',say:'那会儿你自己害怕吗？'}))
})

test('双人分工允许各认领一个不同的活，换个说法重复同一感受只留下新想法',()=>{
  const plan=routeMessage('你们自己分工，把家建起来吧',roster).orders
  assert(plan.lin.reply&&plan.man.reply&&plan.man.nextSpeaker&&plan.man.after==='lin')
  const work={role:'man',team:'both',canSpeak:true,message:'你们自己分工，把家建起来吧',
    requested:'strategy',nextSpeaker:true,bag:{},life:{},mate:{name:'林野',job:'wood',said:'我去砍木头。'}}
  assert.match(utterance('937:man',work,{action:'flint',say:''}),/燧石/)
  assert.equal(utterance('938:man',work,{action:'wood',say:''}),'')
  const ghost={...work,requested:'chat',message:'我刚才变成幽灵你俩慌不慌？',ghost:true,
    mate:{name:'林野',said:'慌倒没有，就是心里一下空了一块。'}}
  assert.equal(utterance('939:man',ghost,{action:'continue',say:'我没慌，就是手停了一下。你飘着的时候我有点不知道怎么好。'}),
    '你飘着的时候我有点不知道怎么好。')
})
