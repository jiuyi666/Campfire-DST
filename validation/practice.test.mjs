import {test} from 'node:test'
import assert from 'node:assert/strict'
import {practiceAction,makePracticeClient} from '../practice.mjs'
import {decisionSchema} from '../player.mjs'
import {reactionSchema} from '../reactions.mjs'
import {validateAnswer} from '../model-client.mjs'
import {LocalVoice} from '../voice-link.mjs'

test('点打开小队时复用已有面板并请求恢复到前台',()=>{
  const bus=new LocalVoice(),sent=[]
  bus.process={stdin:{writable:true,write:s=>sent.push(JSON.parse(s))}}
  bus.launch()
  assert.deepEqual(sent,[{kind:'show'}])
})

test('试玩只能在合法动作里挑选，保留明确的木板和采金委托',()=>{
  for(const requested of ['boards','gold','soup','pighouse']){
    assert.equal(practiceAction({requested,message:'帮我做一下'},['continue',requested]),requested)
  }
  assert.equal(practiceAction({requested:'boards',message:'去做木板'},['continue']),'continue')
  assert.throws(()=>practiceAction({},[]))
})
test('试玩优先避险、找照明、吃东西和等候',()=>{
  for(const [life,pick] of [[{enemy:'hound'},'flee'],[{dark:true},'torch'],[{temperature:1},'warm'],[{hunger:10},'eat']]){
    assert.equal(practiceAction({life},['wood','eat','torch','flee','warm']),pick)
  }
  assert.equal(practiceAction({current:'stay',review:true},['explore','continue']),'continue')
})
test('队长变为幽灵后，试玩同伴仍能分工发展',()=>{
  const s={role:'man',ghost:true,bag:{food:3,grass:5,twigs:7,flint:1},mate:{job:'science'}}
  assert.equal(practiceAction(s,['science','camp','chest','wood']),'camp')
  s.campState={have:['science','camp']}
  assert.equal(practiceAction(s,['science','camp','chest','wood']),'chest')
})
test('试玩不访问外部服务，不接受凭据，不预扣额度',async()=>{
  const c=makePracticeClient(),schema=decisionSchema(['boards'],['开心'],['continue'])
  const messages=[{role:'user',content:JSON.stringify({message:'做木板'})}]
  const a=await c.generate({schema,messages})
  assert.equal(validateAnswer(a,schema).action,'boards')
  assert.equal(a.mood,'开心')
  assert.equal(c.stats().calls,0)
  assert(!c.cfg.remote && !c.cfg.base && !c.cfg.auth)
  const ctl=new AbortController()
  ctl.abort()
  await assert.rejects(c.generate({schema,messages},{signal:ctl.signal}),{name:'AbortError'})
  c.close()
})
test('试玩遵守静音和命名约束，不虚报已完成',async()=>{
  const c=makePracticeClient(),schema=decisionSchema(['gold'],['平静'],['scout'])
  schema.properties.say={type:'string',enum:['']}
  const messages=[{role:'user',content:JSON.stringify({message:'帮我挖金',role:'lin'})}]
  const a=await c.generate({schema,messages})
  assert.equal(a.say,'')
  assert.equal(a.method,'scout')
  const naming=await c.generate({schema:reactionSchema(['好奇'],true),messages})
  assert(naming.place && naming.say.includes(naming.place))
})
test('小满和林野面对不同选项时始终返回游戏当前允许的动作',()=>{
  const items=['wood','continue','science','camp','chest','food','lab','flee','grass']
  for(const role of ['man','lin']){
    for(let mask=1;mask<512;mask++){
      const choices=items.filter((name,i)=>mask&(1<<i))
      const picked=practiceAction({role,mate:{job:'wood'},life:{enemy:mask%3?'':'hound'},bag:{food:mask%4}},choices)
      assert(choices.includes(picked))
    }
  }
})
