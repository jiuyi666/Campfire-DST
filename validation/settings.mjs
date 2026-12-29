// Real controls and pipes, all inputs synthetic, no network, microphone or speakers.
import assert from 'node:assert/strict'
import {spawn} from 'node:child_process'
import http from 'node:http'
import {mkdtempSync,readFileSync,rmSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {createInterface} from 'node:readline'
import {once} from 'node:events'
import {fileURLToPath} from 'node:url'
import {setTimeout as delay} from 'node:timers/promises'
import {uiBinary,offline,childEnvironment} from '../model-config.mjs'
import {settingsSnapshot,connectSettings} from '../model-settings.mjs'
import {Usage} from '../model-usage.mjs'
const cwd=fileURLToPath(new URL('../',import.meta.url))
const meter=new Usage(':memory:')
const initial=settingsSnapshot({active:'offline',profiles:{offline}},meter,{initial:true})
initial.available=true
initial.totals.cloud={calls:14,ok:13,metered:13,prompt:16240,completion:981,lastMs:642}
const panel=spawn(uiBinary,['--check-settings'],{cwd,stdio:['pipe','pipe','pipe'],windowsHide:true,env:childEnvironment()})
const exited=once(panel,'close')
const rows=[]
panel.stderr.resume()
panel.stdin.on('error',()=>{})
createInterface({input:panel.stdout}).on('line',line=>rows.push(JSON.parse(line)))
function send(data){panel.stdin.write(JSON.stringify(data)+'\n')}
async function next(){
  for(let i=0;i<250&&panel.exitCode===null&&rows.length===0;i++)await delay(30)
  assert(rows.length>0,'settings response missing, exit '+panel.exitCode)
  return rows.shift()
}
const fixture=async (name,extra={})=>{
  send({kind:'fixture',fixture:name,...extra})
  return next()
}
const preview=process.argv.includes('--preview')
try{
  send(initial)
  let state=await next()
  assert(state.mode==='offline'&&state.save&&!state.test&&!state.settingsVisible)
  await fixture('view',{preview})
  console.log('PASS settings · 一键离线')
  state=await fixture('switch',{active:'local',preview})
  assert(state.mode==='local'&&state.test&&!state.showsPrivacy&&state.limit===0)
  assert(state.hasList)
  assert.equal((await fixture('list')).command,'models')
  await next()
  send({kind:'models',models:['local-1','local-2']})
  state=await next()
  assert.equal(state.selectedModel,'local-1')
  console.log('PASS settings · 已有本地服务读取模型列表')
  state=await fixture('gateway')
  assert.equal(state.limit,150)
  assert(state.showsPrivacy&&!state.hasList&&!state.confirmed&&!state.remember&&!state.affectsTeam)
  console.log('PASS settings · 本机转发云端启用远程限制和授权')
  state=await fixture('switch',{active:'cloud'})
  assert(!state.hasList&&state.settingsVisible&&state.showsPrivacy&&!state.confirmed&&state.protectedEntry)
  assert(!state.remember&&!state.affectsTeam&&state.limit===150)
  assert.match(state.header,/14 \/ 150/)
  console.log('PASS settings · 云端默认最少上下文与用量')
  const profile={mode:'cloud',preset:'custom',base:'https://provider.example/v1',model:'example-chat',
    format:'json_schema',auth:'env',allowRemote:false,maxTokens:512,timeout:15,cap:150,economy:true}
  await fixture('values',{example:profile})
  state=await fixture('test')
  assert.equal(state.tip,'需要确认发送范围')
  await fixture('values',{example:{...profile,allowRemote:true}})
  const req=await fixture('test')
  assert.equal(req.command,'test')
  assert.equal(req.profile.base,profile.base)
  assert.equal(req.newKey,'')
  assert.equal((await next()).save,false)
  send({kind:'test',chat:true,decision:false,ok:false,attempts:2,chatMs:321,decisionMs:702,errors:[{message:'动作不合法'}]})
  state=await next()
  assert.match(state.tip,/仅聊天/)
  assert(!state.save)
  console.log('PASS settings · 确认范围，只有聊天通过时不冒充可用')
  const retry=await fixture('test')
  assert.equal(retry.command,'test')
  await next()
  send({kind:'test',chat:true,decision:true,attempts:3,chatMs:562,decisionMs:812,ok:true,downgraded:true})
  state=await next()
  assert(state.save&&state.output===1)
  console.log('PASS settings · 格式降级后可保存')
  state=await fixture('readdress',{example:{...profile,base:'https://new.example/v1'}})
  assert(!state.confirmed)
  await fixture('values',{example:{...profile,base:'https://provider.example/v1',auth:'protected',allowRemote:true},preview})
  const saved=await fixture('submit')
  assert.equal(saved.command,'save')
  assert(saved.profile.allowRemote&&saved.profile.auth==='protected'&&saved.profile.cap===150)
  assert.equal((await next()).save,false)
  send({kind:'saved'})
  console.log('PASS settings · 地址变化重新确认，保存走独立管道')
}finally{
  meter.close()
  if(panel.stdin.writable)panel.stdin.end('{"kind":"exit"}\n')
  const timer=setTimeout(()=>panel.kill(),6000)
  const [exit]=await exited
  clearTimeout(timer)
  assert.equal(exit,0)
}

// Run the real pipes in both directions, including an actual local model listing,
// compatibility re-probe, atomic profile save, reload and host shutdown.
const temporary=mkdtempSync(join(tmpdir(),'campfire-ui-'))
const file=join(temporary,'model-config.json')
const transcript=[]
const api=http.createServer(async(req,res)=>{
  const all=[]
  for await(const chunk of req)all.push(chunk)
  const reply=(obj,code=200)=>{res.writeHead(code,{'content-type':'application/json'});res.end(JSON.stringify(obj))}
  if(req.url==='/dev/v1/models'){transcript.push('list');reply({data:[{id:'fresh-model'}]});return}
  const input=JSON.parse(Buffer.concat(all))
  transcript.push(input.response_format.type)
  if(input.response_format.type==='json_schema')return reply({error:{param:'response_format',code:'unsupported_value'}},400)
  const a=transcript.length===3?{mood:'开心',say:'小松林怎么样？'}:{action:'boards',method:'continue',qty:20,bearing:'auto',aim:'准备开工',mood:'平静',say:'我去砍树。'}
  reply({choices:[{message:{content:JSON.stringify(a)},finish_reason:'stop'}]})
})
try{
  api.listen(0,'127.0.0.1')
  await once(api,'listening')
  for(const initial of [true,false]){
    const p=spawn(uiBinary,['--check-settings'],{cwd,stdio:['pipe','pipe','pipe'],windowsHide:true,env:childEnvironment()})
    const responses=[]
    createInterface({input:p.stdout}).on('line',line=>{
      const row=JSON.parse(line)
      if(row.action==='state')responses.push(row)
    })
    const abort=new AbortController()
    const status=connectSettings(p,new Usage(join(temporary,'usage.sqlite')),{initial,file,signal:abort.signal})
    async function read(){
      for(let i=0;i<250&&!responses.length&&p.exitCode===null;i++)await delay(30)
      assert(responses.length,'no frame received')
      return responses.shift()
    }
    const send=frame=>p.stdin.write(JSON.stringify({kind:'fixture',...frame})+'\n')
    try{
      const first=await read()
      if(!initial){
        assert.equal(first.mode,'local')
        assert.equal(first.selectedModel,'fresh-model')
        assert.equal(first.output,1)
        assert.match(first.header,/3\s*\/\s*20/)
        abort.abort()
        assert.equal(await status,undefined)
        console.log('PASS settings · 重开恢复所选模型与实际用量，退出时关闭窗口')
        continue
      }
      if(first.mode!=='local'){send({fixture:'switch',active:'local'});await read()}
      const example={mode:'local',preset:'local',base:'http://127.0.0.1:'+api.address().port+'/dev/v1',model:'',
        auth:'none',format:'json_schema',limitField:'max_tokens',cap:20,maxTokens:512,timeout:6}
      send({fixture:'values',example});await read()
      send({fixture:'list'});await read()
      assert.equal((await read()).selectedModel,'fresh-model')
      send({fixture:'test'});await read()
      const tested=await read()
      assert.equal(tested.output,1)
      assert(tested.save)
      send({fixture:'submit'})
      const saved=await status
      assert.equal(saved.format,'json_object')
      assert.equal(saved.model,'fresh-model')
      assert.equal(JSON.parse(readFileSync(file,'utf8')).active,'local')
      assert.deepEqual(transcript,['list','json_schema','json_object','json_object'])
      console.log('PASS settings · 真实窗口与桥接往返、读取列表、识别兼容格式、原子保存')
    }finally{abort.abort();await status}
  }
}finally{
  api.close();api.closeAllConnections()
  rmSync(temporary,{recursive:true,force:true,maxRetries:3,retryDelay:100})
}
