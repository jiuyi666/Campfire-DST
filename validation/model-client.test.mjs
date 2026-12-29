// No real endpoints. Every mock transport is injected into a separate QA process.
import test from 'node:test'
import assert from 'node:assert/strict'
import {setTimeout as wait} from 'node:timers/promises'
import {once} from 'node:events'
import http from 'node:http'
import {decisionSchema} from '../player.mjs'
import {Usage} from '../model-usage.mjs'
import {outgoingFacts} from '../model-context.mjs'
import {normalizeConfig} from '../model-config.mjs'

process.env.CAMPFIRE_QA='1'
const {makeClient,ModelFault,probeModel,payload,testing}=await import('../model-client.mjs')
const {decide}=await import('../bridge.mjs')
assert(testing)
const cloud={mode:'cloud',base:'https://fixture.invalid/api/v1',model:'fixture',auth:'env',allowRemote:true,economy:false}
const local={mode:'local',base:'http://localhost:1234/v1',model:'fixture'}
const key='not-a-real-credential'
const board={action:'boards',method:'continue',qty:20,aim:'准备做木板',bearing:'auto',mood:'平静',say:'我先去找树。'}
const chat={mood:'平静',say:'叫枫叶湾怎么样？'}
const request={messages:[{role:'system',content:'按要求制作。'},{role:'user',content:'二十块木板。'}],
  schema:decisionSchema(['boards'],['平静'],['continue']),temperature:.7,topK:32,topP:.9,maxTokens:180}
const respond=(body,status=200,headers={})=>new Response(JSON.stringify(body),{status,headers:{'content-type':'application/json',...headers}})
const completion=(body=board,reason='stop')=>respond({
  choices:[{finish_reason:reason,message:{content:typeof body==='string'?body:JSON.stringify(body)}}],
  usage:{prompt_tokens:180,completion_tokens:45}
})
function scripted(...steps){
  const calls=[]
  const fetcher=async(address,params)=>{
    calls.push({address,params,body:JSON.parse(params.body)})
    const step=steps.shift()
    if(!step)throw Error('Unexpected test call')
    return typeof step==='function'?step(params):step
  }
  return {calls,fetcher}
}
const noFormat=()=>respond({error:{message:'Unsupported response_format json_schema',param:'response_format',code:'unsupported_value'}},400)
const kind=code=>e=>e instanceof ModelFault&&e.code===code
let n=0
const fixture=(more={})=>({session:'99900-'+(++n),role:'man',day:2,team:'both',distance:5,phase:'day',season:'autumn',result:'刚入队',
  current:'wood',message:'小满，帮我做20个木板',requested:'boards',qty:20,canSpeak:true,partner:'OTHER_TEXT',
  task:'HIDDEN_TASK',lastLines:['CHAT_HISTORY'],mate:{role:'lin',near:true,job:'mine',said:'MATE_TEXT'},
  bag:{food:2,grass:4,twigs:3,flint:1,axe:1,log:3},nearby:{food:3,wood:4,grass:3,twigs:4,flint:2},
  campState:{distance:6,have:['camp','science','chest'],fire:56},
  life:{options:['home','explore','rest','plant'],hunger:88,health:145,temperature:23,spirit:140,torch:0,fire:'firepit',enemy:'',injured:'',x:88111,z:88222},
  ...more})
function harness(t,cfg,...steps){
  const mock=scripted(...steps)
  const client=makeClient(cfg,{key,fetcher:mock.fetcher})
  t.after(()=>client.close())
  return {client,calls:mock.calls,ask:body=>decide(body,undefined,client)}
}
test('真实本机 HTTP 服务可不使用密钥，API 前缀保留',async t=>{
  let got
  const server=http.createServer(async(req,res)=>{
    const chunks=[]
    for await(const c of req)chunks.push(c)
    got={body:JSON.parse(Buffer.concat(chunks)),path:req.url,auth:req.headers.authorization}
    res.writeHead(200,{'content-type':'application/json'})
    res.end(await completion().text())
  })
  server.listen(0,'127.0.0.1');await once(server,'listening')
  t.after(()=>{server.close();server.closeAllConnections()})
  const client=makeClient({...local,base:'http://127.0.0.1:'+server.address().port+'/model/v1/chat/completions'})
  t.after(()=>client.close())
  const out=await decide(fixture(),undefined,client)
  assert.equal(out.qty,20)
  assert.equal(got.path,'/model/v1/chat/completions')
  assert.equal(got.auth,undefined)
  assert(!('chat_template_kwargs' in got.body)&&!('top_k' in got.body))
  assert.equal(client.stats().metered,1)
})
for(const fmt of ['json_schema','json_object']){
  test(fmt+' · 木板保留数量与合法做法，金子保留入箱意图',async t=>{
    const {client,ask,calls}=harness(t,{...cloud,format:fmt},
      completion({...board,qty:1,method:'scout'}),completion({...board,action:'gold',say:'我去找金矿。',aim:'去挖金子'}))
    const a=await ask(fixture())
    assert.equal(a.qty,20)
    assert.equal(a.method,'scout')
    const g=await ask(fixture({role:'lin',requested:'gold',destination:'chest',message:'林野，挖20个金子放进箱子里'}))
    assert.equal(g.qty,20)
    assert.match(g.aim,/箱/)
    assert.equal(calls.length,2)
    for(const {body,params,address} of calls){
      assert.equal(address,cloud.base+'/chat/completions')
      assert.equal(params.headers.authorization,'Bearer '+key)
      assert.equal(params.redirect,'error')
      assert.equal(body.response_format.type,fmt)
      assert(!JSON.stringify(body).includes(key))
      assert(!/88111|88222|CHAT_HISTORY|MATE_TEXT|HIDDEN_TASK|OTHER_TEXT/.test(params.body))
      if(fmt==='json_schema')assert(body.response_format.json_schema.strict)
      else assert.match(body.messages[0].content,/JSON.*required/s)
    }
    assert.equal(client.stats().prompt,360)
  })
  test(fmt+' · 聊天和营地命名按角色隔离',async t=>{
    const {ask,calls}=harness(t,{...cloud,format:fmt},completion({...chat,say:'我喜欢雨打树叶的声音。'}),completion({mood:'开心',place:'枫叶湾',say:'叫枫叶湾好不好？'}))
    const first=fixture({role:'lin',requested:'chat',message:'你喜欢听雨吗？'})
    const second=fixture({session:first.session,requested:'chat',message:'小满，给营地起个名字吧'})
    const [a,b]=await Promise.all([ask(first),ask(second)])
    assert.equal(a.action,'continue')
    assert.match(b.say,/枫叶湾/)
    assert.equal(calls.length,2)
    assert.notEqual(calls[0].body.messages[0].content,calls[1].body.messages[0].content)
  })
}
test('收到上游格式明确不支持才可在探针切换一次，上限三次',async()=>{
  const {fetcher,calls}=scripted(noFormat(),completion(chat),completion())
  const usage=new Usage(':memory:')
  try{
    const probe=await probeModel(cloud,{key,usage,fetcher})
    assert.equal(probe.ok,true)
    assert.equal(probe.attempts,3)
    assert.equal(probe.format,'json_object')
    assert.deepEqual(calls.map(x=>x.body.response_format.type),['json_schema','json_object','json_object'])
    assert.equal(probe.usage.calls,3)
    assert.equal(probe.usage.ok,2)
    assert.equal(probe.usage.metered,2)
  }finally{usage.close()}
})
test('能聊天但把木板改为别的任务不会通过连接检查',async()=>{
  const mock=scripted(completion(chat),completion({...board,action:'food'}))
  const r=await probeModel(cloud,{key,fetcher:mock.fetcher})
  assert(r.chat&&!r.ok&&!r.decision)
})
test('游戏过程中遇到格式错误不会未经授权切换协议',async t=>{
  const {client,calls}=harness(t,cloud,noFormat())
  await assert.rejects(client.generate(request),kind('format'))
  assert.equal(calls.length,1)
})
test('命名格式和纯聊天改写走同一服务，删除旧对话和坐标',async t=>{
  const {ask,calls}=harness(t,{...cloud,format:'json_object'},completion({...chat,say:''}),completion({say:'雨后的松林很香。'}))
  const result=await ask(fixture({requested:'chat',message:'你觉得雨后怎么样？'}))
  assert.match(result.say,/雨后/)
  assert.equal(calls.length,2)
  assert(calls.every(x=>x.body.response_format.type==='json_object'&&!/OTHER_TEXT|MATE_TEXT|CHAT_HISTORY/.test(x.params.body)))
  assert.equal(calls[1].body.messages.length,4)
})
test('云端默认不发送旧对话或精确坐标，可分别同意共享记忆和队友发言',()=>{
  const f={message:'当前指令',session:'S1',memory:{events:['玩家说 A1','搭档说 B1'],names:{self:'X1'},places:['P1']},
    mate:{name:'小满',said:'C1'},lastLines:['D1'],life:{x:88111,z:88222,health:120},unknown:'U1',audio:'W1'}
  const out=toggle=>JSON.stringify(outgoingFacts(f,normalizeConfig({...cloud,...toggle})))
  assert(!/S1|A1|B1|C1|D1|P1|X1|U1|W1|88111|88222/.test(out({})))
  assert.match(out({}),/当前指令/)
  const memory=out({shareMemory:true}),team=out({shareTeam:true})
  assert(memory.includes('A1')&&!/B1|C1|D1|P1/.test(memory))
  assert(team.includes('C1')&&!team.includes('A1'))
  assert(!/S1|P1|88111|88222/.test(out({shareTeam:true,shareMemory:true})))
})
test('同一角色的新请求会取消先前尚在等待的回答',async t=>{
  let entered
  const ready=new Promise(r=>{entered=r})
  const {ask,calls}=harness(t,cloud,async p=>{entered();await wait(800,null,{signal:p.signal});return completion()},completion())
  const input=fixture()
  const old=assert.rejects(ask(input),e=>e.name==='AbortError')
  await ready
  const result=await ask(input)
  await old
  assert.equal(calls.length,2)
  assert.equal(result.action,'boards')
})
test('预算耗尽仍可查背包，重述与两名队员共享额度',async t=>{
  const {ask,calls}=harness(t,{...cloud,cap:1},completion({...chat,say:''}))
  const r=await ask(fixture({requested:'chat',message:'雨停了，感觉怎么样？'}))
  assert.equal(r.say,'')
  await assert.rejects(ask(fixture({role:'lin'})),kind('quota'))
  const info=await ask(fixture({requested:'inventory',message:'背包里有什么？'}))
  assert.match(info.say,/斧头/)
  assert.equal(calls.length,1)
})
test('探针格式降级无法越过每日上限',async()=>{
  const {calls,fetcher}=scripted(noFormat())
  const usage=new Usage(':memory:')
  try{
    const r=await probeModel({...cloud,cap:1},{key,usage,fetcher})
    assert(!r.ok&&r.errors[0].code==='quota')
    assert.equal(calls.length,1)
  }finally{usage.close()}
})
test('省费只略过安全且没有其他做法的复查，明确任务仍交给模型',async t=>{
  const {client,ask,calls}=harness(t,{...cloud,economy:true},completion())
  const state=fixture({review:true,project:true,message:'',requested:'',canSpeak:false})
  const result=await ask(state)
  assert.equal(result.action,'continue')
  assert.equal(result.say,'')
  assert.equal(client.stats().skipped,1)
  assert.equal(calls.length,0)
  await ask(fixture())
  assert.equal(calls.length,1)
})
test('上游延迟超出截止时间时停止等待，记录已发出的请求',async t=>{
  const {client,calls}=harness(t,cloud,async p=>{await wait(300,null,{signal:p.signal});return completion()})
  await assert.rejects(client.generate(request,{timeoutMs:50}),kind('timeout'))
  assert.equal(calls.length,1)
  assert.equal(client.stats().calls,1)
  assert.equal(client.stats().ok,0)
})
for(const [code,name] of [[400,'parameters'],[401,'auth'],[402,'billing'],[403,'auth'],[404,'model'],[429,'limited'],[500,'unavailable'],[503,'unavailable']]){
  test('HTTP '+code+' 不反射服务端原文，不在冷却期重发',async t=>{
    const {client,calls}=harness(t,cloud,respond({error:{message:'sensitive fixture '+key,param:'model'}},code,{'retry-after':'25'}))
    for(let i=0;i<2;i++)await assert.rejects(client.generate(request),e=>kind(name)(e)&&!e.message.includes(key))
    assert.equal(calls.length,1)
  })
}
for(const [label,create,issue='invalid'] of [
  ['空内容',()=>completion(''),'empty'],
  ['拒绝作答',()=>respond({choices:[{message:{refusal:true}}]}),'empty'],
  ['非 JSON',()=>completion('让我再考虑一下。')],
  ['说明文字',()=>completion('注释 '+JSON.stringify(board))],
  ['截断',()=>completion(board,'length'),'truncated'],
  ['错误响应结构',()=>respond({output:'wrong protocol'}),'protocol'],
  ['返回数组',()=>completion([board])],
  ['额外字段',()=>completion({...board,bonus:1})],
  ['超出动作清单',()=>completion({...board,action:'raid'})],
  ['非法方法',()=>completion({...board,method:'takeOffer'})],
  ['非法方向',()=>completion({...board,bearing:'left'})],
  ['越界数量',()=>completion({...board,qty:99})],
  ['小数数量',()=>completion({...board,qty:1.5})],
  ['漏填情绪',()=>completion({...board,mood:undefined})],
  ['超长中文',()=>completion({...board,say:'木'.repeat(43)})],
  ['超大响应',()=>completion('a'.repeat(262145)),'protocol']]){
  test('严查 JSON 对象模式 · '+label,async t=>{
    const {client,calls}=harness(t,{...cloud,format:'json_object'},create())
    await assert.rejects(client.generate(request),kind(issue))
    assert.equal(calls.length,1)
  })
}
test('各家请求只添加所选预设需要的参数',()=>{
  const body=(preset,base)=>payload(normalizeConfig({...cloud,preset,base}),request)
  const a=body('openai','https://api.openai.com/v1')
  const b=body('bailian','https://dashscope.aliyuncs.com/compatible-mode/v1')
  const d=body('deepseek','https://api.deepseek.com')
  assert('max_completion_tokens' in a&&!('max_tokens'in a))
  assert.equal(b.enable_thinking,false)
  assert.equal(d.thinking.type,'disabled')
  assert.equal(d.response_format.type,'json_object')
  for(const req of [a,b,d])assert(!('top_k' in req)&&!('chat_template_kwargs' in req))
})

test('只从本机明确读取模型名，不生成回复，不跟随重定向',async()=>{
  const {listLocalModels}=await import('../model-client.mjs')
  const mock={calls:[]}
  mock.fetcher=async(address,params)=>{
    mock.calls.push({address,params})
    return respond({data:[{id:'local-one'},{id:''},{id:'one\ntwo'},{id:'local-one'},{id:'local-two'}]})
  }
  assert.deepEqual(await listLocalModels(local,mock),['local-one','local-two'])
  assert.equal(mock.calls[0].address,local.base+'/models')
  assert.equal(mock.calls[0].params.method,'GET')
  assert.equal(mock.calls[0].params.redirect,'error')
  assert.equal(mock.calls[0].params.headers.authorization,undefined)
  await assert.rejects(listLocalModels(cloud,mock),/本机/)
  await assert.rejects(listLocalModels({...local,preset:'gateway',allowRemote:true},mock),/本机/)
  await assert.rejects(listLocalModels({...local,base:'http://192.168.1.8/v1',allowRemote:true},mock),/本机/)
  assert.equal(mock.calls.length,1)
})
test('两人、设置窗口和多个并行请求共享最后三次额度',async t=>{
  const meter=new Usage(':memory:')
  t.after(()=>meter.close())
  const mock=scripted(...Array.from({length:3},()=>async()=>{await wait(50);return completion()}))
  const config={...cloud,cap:3}
  const players=['man','lin'].map(()=>makeClient(config,{key,usage:meter,fetcher:mock.fetcher}))
  const tasks=Array.from({length:12},(_,i)=>players[i%2].generate(request))
  const testPromise=probeModel(config,{key,usage:meter,fetcher:mock.fetcher})
  const results=await Promise.allSettled(tasks)
  assert.equal(results.filter(t=>t.status==='fulfilled').length,3)
  assert.equal(results.filter(t=>t.reason?.code==='quota').length,9)
  assert.equal((await testPromise).errors[0].code,'quota')
  assert.equal(mock.calls.length,3)
  assert.equal(players[0].stats().left,0)
  assert.equal(players[1].stats().ok,3)
})
test('限流冷却结束后只执行最新调用，没有后台自动重放',async t=>{
  let time=90000
  const mock=scripted(respond({error:{code:'rate_limit_exceeded'}},429,{'retry-after':'7'}),completion())
  const client=makeClient(cloud,{key,now:()=>time,fetcher:mock.fetcher})
  t.after(()=>client.close())
  await assert.rejects(client.generate(request),kind('limited'))
  assert.equal(client.stats().pausedFor,7)
  time+=6999
  await assert.rejects(client.generate(request),kind('limited'))
  assert.equal(mock.calls.length,1)
  time++
  assert.equal((await client.generate(request)).action,'boards')
  assert.equal(client.stats().status,'ready')
  assert.equal(client.stats().calls,2)
  assert.equal(mock.calls.length,2)
})
test('只有危险真正解除才可略过安静复查，不跳过紧急情况',async()=>{
  const {quietReview}=await import('../model-context.mjs')
  const cfg=normalizeConfig({...cloud,economy:true})
  const s=fixture({message:'',requested:'',canSpeak:false,review:true})
  const one=['continue']
  assert(quietReview(s,one,one,cfg))
  assert(!quietReview(s,one,['continue','scout'],cfg))
  assert(!quietReview(s,['continue','flee'],one,cfg))
  for(const extra of [{canSpeak:true},{milestone:'camp'},{message:'回来'},{offerSeen:true},{emergency:true},{mate:{down:true}},{commitment:{problem:'找不到金矿'}}]){
    assert(!quietReview({...s,...extra},one,one,cfg))
  }
  for(const extra of [{enemy:'hound'},{dark:true},{temperature:0},{temperature:63},{health:20},{hunger:12},{spirit:2}]){
    assert(!quietReview({...s,life:{...s.life,...extra}},one,one,cfg))
  }
})
test('远程默认不把同伴主动接话当作玩家指令上传',async t=>{
  const {client,calls,ask}=harness(t,cloud)
  const line='我把科学机器搭好了。'
  const state=fixture({message:line,aside:'science',requested:'chat',nextSpeaker:true,
    mate:{role:'lin',job:'science',near:true,said:line}})
  const result=await ask(state)
  assert.equal(result.say,'')
  assert.equal(result.action,'continue')
  assert.equal(client.stats().skipped,1)
  assert.equal(calls.length,0)
})
