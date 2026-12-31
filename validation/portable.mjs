// Exercise only a clean extracted release in this repository's runtime staging area.
// A local synthetic server stands in for the model. No cloud calls or microphone.
import assert from 'node:assert/strict'
import {existsSync,readFileSync,writeFileSync,realpathSync} from 'node:fs'
import {spawn} from 'node:child_process'
import {createServer} from 'node:http'
import {createServer as freePort} from 'node:net'
import {join,sep,resolve} from 'node:path'
import {fileURLToPath} from 'node:url'
import {once} from 'node:events'
import {setTimeout as delay} from 'node:timers/promises'
import {childEnvironment} from '../model-config.mjs'
const root=realpathSync(fileURLToPath(new URL('../runtime/',import.meta.url)))
const pkg=realpathSync(resolve(process.argv[2]))
assert(pkg.startsWith(root+sep),'Use an unpacked portable ZIP in runtime/')
const app=join(pkg,'Campfire'),run=join(app,'runtime')
const config=join(run,'model-config.json')
assert(!existsSync(config)&&!existsSync(join(run,'campfire.sqlite')),'Require clean extraction')
for(const f of ['Campfire.exe','Campfire/runtime/node.exe','Campfire/runtime/NODE-LICENSE.txt','Campfire/runtime/CampfireVoiceWindows.exe','Campfire/runtime/CampfireModels.exe','Campfire/HELP.html'])assert(existsSync(join(pkg,f)),f)
const port=freePort()
port.listen(17846,'127.0.0.1');await once(port,'listening')
await new Promise(r=>port.close(r))
const endpoint='http://127.0.0.1:17846'
const env=childEnvironment()
for(const key of ['CAMPFIRE_QA','NODE_OPTIONS','NODE_EXTRA_CA_CERTS'])delete env[key]
env.NO_PROXY='127.0.0.1,localhost'
env.NODE_USE_ENV_PROXY='0'
env.Path=env.SystemRoot+'\\System32'
let handle,requests=0
const mock=createServer(async(req,res)=>{
  let text=''
  for await(const part of req)text+=part
  requests++
  const payload=JSON.parse(text)
  assert.equal(req.url,'/v1/chat/completions')
  assert.equal(req.headers.authorization,undefined)
  assert.equal(payload.model,'fixture')
  const content=JSON.stringify({action:'boards',method:'continue',qty:20,bearing:'auto',aim:'做木板',say:'先去砍树。',mood:'平静'})
  res.writeHead(200,{'Content-Type':'application/json'});res.end(JSON.stringify({choices:[{message:{content},finish_reason:'stop'}]}))
})
mock.listen(0,'127.0.0.1');await once(mock,'listening')
const ask=async(path,body)=>{
  const r=await fetch(endpoint+'/'+path,{redirect:'error',signal:AbortSignal.timeout(4500),...(body?{method:'POST',body:JSON.stringify(body)}:{})})
  assert.equal(r.status,200)
  return r.json()
}
function runApp(mode){
  const child=spawn(join(run,'node.exe'),['--no-warnings','start.mjs','--launcher','--no-panel',...mode],{
    windowsHide:true,stdio:['pipe','pipe','pipe'],cwd:app,env})
  child.done=once(child,'close');child.out=''
  for(const stream of [child.stdout,child.stderr])stream.on('data',b=>child.out+=b.toString('utf8'))
  child.stdin.on('error',()=>{})
  const timeout=setTimeout(()=>child.kill(),20000)
  child.done.then(()=>clearTimeout(timeout))
  return child
}
const start=async(mode)=>{
  handle=runApp(mode==='practice'?['--practice']:[])
  for(let i=0;i<140&&handle.exitCode===null&&!handle.out.includes('Campfire 127.0.0.1:17846');i++)await delay(60)
  assert(handle.out.includes('Campfire 127.0.0.1:17846'),'failed to start')
  const status=await ask('health')
  assert.equal(status.mode,mode);assert(status.online)
}
async function shutdown(drop=false){
  if(drop)handle.stdin.end()
  else handle.stdin.write('quit\r\n')
  const [code]=await handle.done
  handle=null
  assert.equal(code,0)
}
const state={session:'101-47',role:'man',day:1,phase:'day',season:'autumn',distance:2,partner:'',current:'idle',result:'',
  team:'both',requested:'boards',message:'小满，做20块木板',qty:20,canSpeak:true,bag:{grass:3,twigs:3,food:1},
  nearby:{food:1,grass:3,twigs:3},life:{options:['wood','grass'],hunger:95,health:120}}
try{
  await start('practice')
  const reply=await ask('decide',state)
  assert.equal(reply.action,'boards');assert.equal(reply.qty,20)
  assert.equal((await ask('health')).calls,0)
  assert.equal(requests,0)
  assert(!existsSync(config));assert(!existsSync(join(run,'model-usage.sqlite')))
  const duplicate=runApp([])
  assert.equal((await duplicate.done)[0],1)
  assert.equal((await ask('health')).mode,'practice')
  const same=runApp(['--practice'])
  assert.equal((await same.done)[0],1)
  assert.equal((await ask('health')).mode,'practice')
  await shutdown()
  console.log('PASS portable · no system Node, no key, no usage, duplicate start blocked, clean shutdown')
  const cfg=JSON.parse(readFileSync(join(app,'settings/model.example.json')))
  cfg.base='http://127.0.0.1:'+mock.address().port+'/v1';cfg.model='fixture';cfg.preset='local'
  writeFileSync(config,JSON.stringify(cfg))
  await start('practice')
  await ask('decide',state)
  assert.equal(requests,0)
  await shutdown(true)
  console.log('PASS portable · saved configuration ignored in practice mode, closed pipe stops bridge')
  await start('local')
  assert.equal(requests,0)
  const wrong=runApp(['--practice'])
  assert.equal((await wrong.done)[0],1)
  assert.equal((await ask('health')).mode,'local')
  assert.equal(requests,0)
  assert.equal((await ask('decide',state)).qty,20)
  assert.equal(requests,1)
  const bag=await ask('decide',{...state,requested:'inventory',message:'小满，包里有什么？'})
  assert(bag.say&&bag.action==='continue');assert.equal(requests,1)
  await shutdown()
  console.log('PASS portable · model path, one request, local inventory query, quit')
} finally {
  if(handle&&handle.exitCode===null){handle.stdin.end('quit\n');await handle.done}
  mock.closeAllConnections();mock.close()
}
