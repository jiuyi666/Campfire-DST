// Real Launcher -> TLS mock on loopback. No service credentials, stored
// keys or private database are used. The production port must be free.
import assert from 'node:assert/strict'
import {spawn,spawnSync} from 'node:child_process'
import {once} from 'node:events'
import {createServer} from 'node:https'
import {createServer as portTest} from 'node:net'
import {setTimeout as delay} from 'node:timers/promises'
import {mkdtempSync,writeFileSync,readFileSync,copyFileSync,readdirSync,mkdirSync,rmSync,existsSync} from 'node:fs'
import {join} from 'node:path'
import {tmpdir} from 'node:os'
import {fileURLToPath} from 'node:url'
import {childEnvironment} from '../model-config.mjs'

const root=fileURLToPath(new URL('../',import.meta.url))
const free=portTest()
free.listen(17846,'127.0.0.1')
await once(free,'listening')
await new Promise(r=>free.close(r))
const seed=spawnSync('pwsh.exe',['-NoProfile','-NonInteractive','-File',join(root,'validation/local-tls.ps1')],
  {encoding:'utf8',windowsHide:true,env:childEnvironment()})
if(seed.status!==0)throw Error('This development check requires PowerShell 7.4+ on Windows.')
const tls=JSON.parse(seed.stdout)
const folder=mkdtempSync(join(tmpdir(),'campfire-https-'))
const dir=join(folder,'runtime')
mkdirSync(dir)
const certFile=join(dir,'test-loopback-ca.pem')
writeFileSync(certFile,tls.cert)
const fake='CAMPFIRE-DEMO-TEST-ONLY'
const received=[]
let slowStarted,slowClosed
const waiting=new Promise(resolve=>{slowStarted=resolve})
const dropped=new Promise(resolve=>{slowClosed=resolve})
const srv=createServer(tls,async(req,res)=>{
  const all=[]
  for await(const x of req)all.push(x)
  const data=JSON.parse(Buffer.concat(all))
  const call={url:req.url,auth:req.headers.authorization==='Bearer '+fake,data}
  received.push(call)
  if(req.url!=='/prefix/v1/chat/completions'||!call.auth){res.writeHead(401);res.end('{}');return}
  if(data.model==='slow'){
    res.once('close',()=>slowClosed())
    slowStarted()
    return
  }
  if(data.model==='redirect'){
    res.writeHead(307,{location:'/other'});res.end();return
  }
  const content=data.messages.at(-1).content
  const answer=/起个名字/.test(content)?{say:'叫林间小屋吧。',mood:'开心'}:
      {action:'boards',method:'continue',qty:20,bearing:'auto',aim:'去做木板',mood:'平静',say:'我去砍木头。'}
  res.writeHead(200,{'content-type':'application/json'})
  res.end(JSON.stringify({choices:[{message:{content:JSON.stringify(answer)},finish_reason:'stop'}],usage:{prompt_tokens:121,completion_tokens:35}}))
})
let handle
try{
  srv.listen(0,'127.0.0.1')
  await once(srv,'listening')
  const base='https://127.0.0.1:'+srv.address().port+'/prefix/v1'
  const env={...childEnvironment(),NODE_EXTRA_CA_CERTS:certFile,NODE_USE_ENV_PROXY:'0',NO_PROXY:'127.0.0.1,localhost',
    CAMPFIRE_API_KEY:fake,CAMPFIRE_API_BASE:base,CAMPFIRE_QA:'0'}
  delete env.NODE_TLS_REJECT_UNAUTHORIZED
  delete env.NODE_OPTIONS
  for(const name of readdirSync(root).filter(n=>n.endsWith('.mjs')))copyFileSync(join(root,name),join(folder,name))
  const config={mode:'cloud',preset:'custom',base,model:'fixture',auth:'env',allowRemote:true,format:'json_schema',cap:4}
  const save=cfg=>writeFileSync(join(dir,'model-config.json'),JSON.stringify(cfg))
  function run(flags=[],overrides={}){
    const child=spawn(process.execPath,['--no-warnings','start.mjs','--no-panel',...flags],{
      cwd:folder,env:{...env,...overrides},windowsHide:true,stdio:['pipe','pipe','pipe']})
    let logs=''
    child.stdin.on('error',()=>{})
    for(const p of [child.stdout,child.stderr])p.on('data',buf=>{logs+=buf.toString()})
    child.output=()=>logs
    child.done=once(child,'close')
    child.guard=setTimeout(()=>child.kill(),30000)
    child.done.then(()=>clearTimeout(child.guard))
    return child
  }
  async function complete(child,code=0){
    const [exit]=await child.done
    const out=child.output()
    assert(!out.includes(fake),'test credential was not redacted')
    assert.equal(exit,code)
    return out
  }
  const ask=async(path,body)=>{
    const r=await fetch('http://127.0.0.1:17846/'+path,{redirect:'error',signal:AbortSignal.timeout(5000),
      ...(body?{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify(body)}:{})})
    return {status:r.status,...await r.json()}
  }
  const boot=async()=>{
    handle=run()
    for(let i=0;i<140&&!handle.output().includes('Campfire 127.0.0.1:17846')&&handle.exitCode===null;i++)await delay(60)
    assert(handle.output().includes('Campfire 127.0.0.1:17846'),'bridge did not start')
  }
  const finish=async()=>{
    handle.stdin.write('quit\n')
    await complete(handle);handle=null
  }
  save(config)
  await complete(run(['--probe'],{CAMPFIRE_API_BASE:base+'/other'}),1)
  assert.equal(received.length,0)
  console.log('PASS host · 密钥地址不匹配，零出站请求')
  const p=JSON.parse(await complete(run(['--probe'])))
  assert.equal(p.ok,true)
  assert.equal(received.length,2)
  assert.equal(p.usage.calls,2)
  assert.equal(p.usage.prompt,242)
  await boot()
  for(let i=0;i<8;i++){
    const health=await ask('health')
    assert(health.online&&health.mode==='cloud')
    assert.equal(health.calls,2)
    assert(!JSON.stringify(health).includes(fake))
  }
  assert.equal(received.length,2)
  console.log('PASS host · 空模型目录，HTTPS 两项测试通过，启动及八次健康查询不新增请求')
  const state={day:1,distance:2,role:'man',session:'400-200',team:'both',phase:'day',season:'autumn',
    current:'idle',requested:'boards',qty:20,message:'小满，做20个木板',partner:'OTHER_CHAT',result:'',canSpeak:true,
    task:'OLD_TEXT',bag:{grass:3,twigs:2,food:1},nearby:{grass:0,twigs:0,food:2},life:{options:['wood'],x:88111,z:88222},
    mate:{role:'lin',near:true,said:'OTHER_CHAT'},lastLines:['OLD_TEXT'],extra:'PRIVATE'}
  const first=await ask('decide',state)
  assert(first.action==='boards'&&first.qty===20)
  assert.equal(received.length,3)
  assert.equal(received[2].data.response_format.type,'json_schema')
  await finish()
  save({...config,format:'json_object'})
  await boot()
  const second=await ask('decide',{...state,session:'600-300'})
  assert(second.action==='boards'&&second.qty===20)
  assert.equal(received[3].data.response_format.type,'json_object')
  const stop=await ask('decide',state)
  assert.equal(stop.reason,'quota')
  assert.equal((await ask('health')).left,0)
  const bag=await ask('decide',{...state,requested:'inventory',message:'小满，你的背包里有啥？'})
  assert(bag.say&&bag.action==='continue')
  assert.equal(received.length,4)
  await finish()
  assert(received.every(e=>e.auth&&e.url==='/prefix/v1/chat/completions'))
  assert(!/88111|88222|OLD_TEXT|OTHER_CHAT|PRIVATE|CAMPFIRE-DEMO-TEST|400-200/.test(JSON.stringify(received)))
  console.log('PASS host · 两种格式、最少必要信息、重启后的累计额度、用完后背包查询')
  save({...config,model:'redirect',cap:5})
  await boot()
  const bounced=await ask('decide',state)
  assert.equal(bounced.reason,'unavailable')
  assert.equal(received.length,5)
  assert(received.every(e=>e.url==='/prefix/v1/chat/completions'))
  await finish()
  assert(!existsSync(join(dir,'models'))&&!existsSync(join(dir,'llama')))
  assert(!readFileSync(join(dir,'model-config.json'),'utf8').includes(fake))
  console.log('PASS host · 拒绝重定向，未启动本地推理与语音，临时配置无明文密钥')
  save({...config,model:'slow',cap:7})
  await boot()
  const aborted=new AbortController()
  const pending=fetch('http://127.0.0.1:17846/decide',{method:'POST',body:JSON.stringify(state),
    signal:aborted.signal,redirect:'error'}).catch(e=>e.name)
  const deadline=new Promise((_,reject)=>{const timer=setTimeout(()=>reject(Error('outgoing request was not cancelled')),4500);timer.unref()})
  await Promise.race([waiting,deadline])
  aborted.abort()
  assert.equal(await pending,'AbortError')
  await Promise.race([dropped,deadline])
  const usage=await ask('health')
  assert.equal(usage.calls,6)
  assert.equal(usage.left,1)
  assert.equal(received.length,6)
  await finish()
  console.log('PASS host · 游戏请求主动离开会取消上游等待，消耗计数一次，不自动追发')
}finally{
  if(handle&&handle.exitCode===null){
    handle.stdin.write('quit\n')
    await handle.done
  }
  srv.close();srv.closeAllConnections()
  rmSync(folder,{force:true,recursive:true,maxRetries:3,retryDelay:150})
}
