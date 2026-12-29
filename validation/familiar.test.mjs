import {test} from 'node:test'
import assert from 'node:assert/strict'
import {mention,askedName,familiar} from '../familiar.mjs'
import {routeMessage} from '../orders.mjs'
import {unsupported,utterance} from '../conversation.mjs'
import {report} from '../reports.mjs'
import {Journal} from '../memory.mjs'

const who={role:'lin',requested:'chat',team:'both',canSpeak:true,branch:'surface',day:1}
const chat=(message,names,line)=>utterance('31-13:lin',{...who,message},{action:'continue',say:line},100,{names})
test('名字只从明确的玩家话里记，改口、忘记和队伍隔离都生效',()=>{
  assert.deepEqual(mention('小满，以后叫我小鱼吧。'),{kind:'friend',value:'小鱼'})
  assert.deepEqual(mention('咱们家以后就叫蘑菇棚吧。'),{kind:'camp',value:'蘑菇棚'})
  assert(!mention('还记得我叫什么吗？'))
  assert(!mention('叫我去打蜘蛛'))
  assert(!mention('林野，别叫我去挖矿了')?.value)
  assert.equal(askedName('小满，你还记得我叫什么吗？'),'friend')
  assert.equal(askedName('咱们营地叫什么呀'),'camp')
  assert.equal(askedName('咱们营地叫什么好'),undefined)
  assert.deepEqual(familiar([{kind:'亲历',story:'叫我小米'},{kind:'玩家说',story:'以后叫我小鱼'}]),{friend:'小鱼'})
  const db=new Journal(':memory:')
  try{
    let day=1
    const note=message=>{
      const event={...who,message,day:day++}
      db.record('32-23:lin',event,{mood:'平静'},db.recall('32-23:lin',event))
    }
    note('叫我大白')
    note('以后叫我小米吧')
    note('营地以后就叫蘑菇棚吧')
    const ask={...who,message:'我的名字还记得吗？',day}
    const remembered=db.recall('32-23:lin',ask)
    assert.deepEqual(remembered.names,{friend:'小米',camp:'蘑菇棚'})
    assert(!remembered.events.some(t=>t.includes('大白')))
    assert.deepEqual(db.recall('32-23:man',ask).names,{})
    assert.deepEqual(db.recall('32-23:lin',{...ask,day:1}).names,{friend:'大白'})
    note('别再叫我小米了')
    assert.deepEqual(db.recall('32-23:lin',{...ask,day}).names,{camp:'蘑菇棚'})
    assert.match(chat(ask.message,remembered.names,'好像是大白吧'),/小米/)
    assert(!chat('你记得我叫什么吗？',{},'你叫大白。').includes('大白'))
  }finally{db.close()}
})
test('讲自己的事情不会误派任务，明确接续下单仍然执行',()=>{
  const ask=q=>Object.values(routeMessage(q,{lin:true,man:true}).orders)[0]?.goal
  for(const q of ['我不想挖矿啦，我今天只想摸鱼','我刚才砍树累死了','我打算去打蜂后','我刚才钓鱼的时候被打了','我刚做了两个肉丸'])assert.equal(ask(q),'chat',q)
  for(const q of ['林野你打算干嘛','小满你有什么打算','你俩各自说说接下来准备干啥'])assert.equal(ask(q),'status',q)
  assert.equal(ask('我不想挖矿了，你去帮我弄20个金子'),'gold')
  assert.equal(ask('我刚砍完树，帮我做20块木板'),'boards')
  assert.equal(ask('林野，别再挖了'),'stay')
})
test('追问自主工作时使用当局目标和缺口，不用旧订单顶替',()=>{
  const s={requested:'status',message:'你有什么打算？',journey:{pursuit:{goal:'shadow',missing:'livinglog',short:2}}}
  assert.match(report(s),/四本.*2.*活木/)
  s.journey={unfinished:{goal:'magic'}}
  s.aim='回家找口粮'
  assert.match(report(s),/口粮.*三本/)
})
test('未建的科技、虚构胜利、错误天数和空口交货都不应播出',()=>{
  const s={role:'man',life:{health:100},day:14,step:'备料',campState:{have:['lab']}}
  for(const line of ['四本建好了！','我已经打死蜂后了','都装进箱子了。','第十五天了','以后再也不怕断粮。','终于满血了。'])assert(unsupported(line,s),line)
  assert(!unsupported('第十四天了',s))
  assert(!unsupported('我去打死那只蜘蛛。',s))
  assert(!unsupported('四本建好了！',{...s,milestone:'shadow'}))
})
