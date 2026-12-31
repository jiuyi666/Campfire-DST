import {spawn,execFile} from 'node:child_process'
import {existsSync,openSync,statSync,closeSync,mkdirSync} from 'node:fs'
import {fileURLToPath} from 'node:url'
import {resolve,join} from 'node:path'
import {setTimeout as delay} from 'node:timers/promises'
import {startBridge,decide} from './bridge.mjs'
import {makeClient,probeModel,url,localKey,bridgePort,testing} from './model-client.mjs'
import {offline,readProfiles,resolveKey,bundledModel as model,bundledServer as binary,bundledReady,
  configFile,childEnvironment,runtime} from './model-config.mjs'
import {openSettings} from './model-settings.mjs'
import {LocalVoice} from './voice-link.mjs'
import {makePracticeClient} from './practice.mjs'

process.chdir(fileURLToPath(new URL('.', import.meta.url)))
const flags=process.argv.slice(2)
const endpoint='http://127.0.0.1:'+bridgePort
const noPanel=flags.includes('--no-panel')
const practice=flags.includes('--practice')
const supervised=flags.includes('--launcher')
let child,bridge,client,settings
const voice=new LocalVoice()
const lifetime=new AbortController()
let stopping=false

function stop(code) {
  if (stopping) return
  stopping=true
  if(supervised)process.stdin.pause()
  lifetime.abort()
  if(bridge){
    bridge.close(()=>client?.close())
    bridge.closeAllConnections()
  }else client?.close()
  voice.stop()
  if (child && child.exitCode===null) child.kill()
  process.exitCode=code
}

async function healthy(address) {
  return fetch(address+'/health',{signal:AbortSignal.timeout(1600),redirect:'error'}).then(response=>response.ok).catch(()=>false)
}
async function existing(){
  try{
    const response=await fetch(endpoint+'/health',{signal:AbortSignal.timeout(2800),redirect:'error'})
    const status=await response.json()
    if(status.service==='campfire')return status
  }catch{}
}
function summary(stats) {
  if(stats?.mode==='practice')return '规则试玩 · 不使用大模型，不发送远程请求。'
  if(!stats?.mode)return '服务已在运行。'
  const mode={cloud:'云端 API',local:stats.pool==='remote'?'远程转发':'已有服务',offline:'一键离线'}[stats.mode]||'未知'
  const limit=stats.cap?' / '+stats.cap:''
  const tokens=stats.metered?' · 已报告用量的 '+stats.metered+' 次合计输入 '+stats.prompt+'、输出 '+stats.completion+' tokens':''
  const detail=stats.detail||({ready:'最近调用正常',untested:'尚未调用模型'}[stats.status]||'')
  return mode+' · '+detail+' · 今日请求 '+stats.calls+limit+tokens
}
function picker(options){
  if(!settings)settings=openSettings({...options,signal:lifetime.signal}).finally(()=>{settings=null})
  return settings
}
function showSettings(){
  if(testing||stopping)return
  picker({running:true,currentStats:()=>client.stats()}).then(saved=>{
    if(saved)console.log('模型设置已保存，重新启动篝火后生效。')
  }).catch(error=>console.error(error.message))
}
async function bootOffline(){
  if (!existsSync(binary)) throw Error('未找到本地推理程序 ' + binary)
  if (!existsSync(model) || statSync(model).size !== 20516282464 ||
      statSync(model.replace('00001-', '00002-'), {throwIfNoEntry:false})?.size !== 11520258240) {
    throw Error('模型尚未下载并校验完成，请等待 download.mjs 结束。')
  }
  if (await healthy(url)) throw Error('本机模型端口已在使用，请先关闭先前启动的推理服务。')
  const log = openSync(testing?'runtime/llama-qa.log':'runtime/llama.log','w')
  console.log('正在加载本机 Qwen4，首次启动可能需要几分钟。')
  child = spawn(binary, [
    '-m', model, '--alias','campfire', '--host','127.0.0.1', '--port',new URL(url).port,
    '--offline','--no-webui','--no-mmproj','--load-mode','mmap','--lazy-mode','on',
    '-ot','per_layer_token_embd=CPU','--fit','off','-ngl','all','--n-cpu-moe','4','--no-repack',
    '-c','12288','-np','2','-b','512','-ub','128','--cache-ram','0','--reasoning','off','--jinja','--threads','8',
    '--cors-origins','http://127.0.0.1:'+bridgePort,'--no-cors-credentials',
    '--temp','0.7','--top-p','0.8','--top-k','20','--min-p','0'
  ], {stdio:['ignore',log,log],windowsHide:true,env:{...childEnvironment(),LLAMA_API_KEY:localKey}})
  closeSync(log)
  child.on('error',error => { console.error(error.message); stop(1) })
  child.on('exit',code => {
    if (!stopping) {
      console.error('推理进程退出，代码',code,'。请查看 runtime/llama.log。')
      stop(1)
    }
  })
  const deadline = Date.now() + 240000
  while (!stopping && !(await healthy(url))) {
    if (Date.now() > deadline) throw Error('模型加载超时，请查看 runtime/llama.log')
    await delay(1200)
  }
  if (stopping) return
  if (process.platform === 'win32') {
    await new Promise(resolve => {
      execFile('powershell.exe',['-NoProfile','-NonInteractive','-ExecutionPolicy','RemoteSigned','-File','trim-model.ps1','-ModelProcessId',String(child.pid)],
        {windowsHide:true,timeout:10000,env:childEnvironment()},error => {
          if (error) console.warn('本次未能释放文件缓存，Windows 会按需回收。')
          resolve()
        })
    })
  }
  if (stopping) return
  console.log('模型已加载，正在检查两个角色能否正常生成决策。')
  const state = {
    session:'0-0',day:1,distance:2,phase:'day',season:'autumn',result:'刚入队',current:'idle',
    message:'林野采草，小满摘浆果，简单回应一下。',partner:'',
    bag:{food:0,grass:0,twigs:0},nearby:{food:4,grass:3,twigs:1}
  }
  for (const role of ['lin','man']) {
    const result = await decide({...state,role},undefined,client)
    console.log(role === 'lin' ? '林野' : '小满', result)
  }
  if (stopping) return
}
function configuration() {
  if(testing){
    const index=flags.indexOf('--qa-local')
    if(index<0)return offline
    if(!flags[index+1])throw Error('缺少本地测试配置。')
    const doc=readProfiles(resolve(flags[index+1])),cfg=doc.profiles[doc.active]
    if(cfg.mode!=='local'||cfg.remote||cfg.auth!=='none')throw Error('QA 仅允许本机无密钥服务。')
    return cfg
  }
  const doc=readProfiles()
  return doc.profiles[doc.active]
}

async function start() {
  if(supervised){
    // Listen while the first-run picker is still open. If the launcher exits,
    // its pipe closes and the bridge also shuts down.
    process.stdin.setEncoding('utf8')
    let pending=''
    process.stdin.on('data',chunk=>{
      pending+=chunk
      const lines=pending.split(/\r?\n/)
      pending=lines.pop()
      for(const line of lines)command(line.trim())
    })
    process.stdin.once('end',()=>stop(0))
    process.stdin.resume()
    process.stdin.unref?.()
  }
  const active=await existing()
  if(stopping)return
  if(flags.includes('--status')){
    console.log(active?summary(active):'篝火服务未运行。')
    return
  }
  if(flags.includes('--settings')){
    if(testing)throw Error('隔离测试不打开配置窗口。')
    const saved=await picker({running:Boolean(active),currentStats:()=>active??null})
    if(saved)console.log(active?'设置已保存，重启篝火服务生效。':'设置已保存，请运行启动篝火。')
    return
  }
  if(active&&!flags.includes('--probe')){
    if((active.mode==='practice')!==practice){
      throw Error('另一种模式的篝火服务已在运行。请先停止原服务再切换，避免使用错误的模型或额度。')
    }
    if(supervised)throw Error('篝火服务已在运行，请先停止原来的服务。')
    console.log('篝火服务已在运行，可以进入游戏。',summary(active))
    return
  }
  let cfg
  if(practice){
    if(flags.includes('--probe'))throw Error('规则试玩无需探测模型。')
    mkdirSync(runtime,{recursive:true})
    client=makePracticeClient()
    cfg=client.cfg
  }else if(!testing&&!existsSync(configFile)&&!bundledReady()&&!noPanel&&!flags.includes('--probe')){
    console.log('首次使用，请在模型设置里选择接入方式。')
    cfg=await picker({initial:true})
    if(!cfg){console.log('已取消，未连接任何模型。');return}
  }else cfg=configuration()
  if(stopping)return
  const key=practice?'':resolveKey(cfg)
  if(flags.includes('--probe')){
    if(cfg.mode==='offline')throw Error('离线模型会在启动篝火时检查，无需另行探测。')
    const result=await probeModel(cfg,{key,allowDowngrade:false})
    console.log(JSON.stringify(result))
    if(!result.ok)process.exitCode=1
    return
  }
  if(!practice)client=makeClient(cfg,{key})
  if(cfg.mode==='offline')await bootOffline()
  else if(practice)console.log(summary(client.stats()))
  else{
    console.log('使用'+(cfg.mode==='cloud'?'云端 API':'已有模型服务')+'。不会自动发送测试请求或启动本地模型。')
    console.log(summary(client.stats()))
    if(cfg.remote)console.log('将向已确认的服务发送指令文本和必要游戏状态。音频和存档保留在本机。')
  }
  if (stopping) return
  voice.stats=()=>client.stats()
  voice.settings=showSettings
  bridge=startBridge(voice,client)
  bridge.on('error',error=>{console.error(error.message);stop(1)})
  bridge.on('listening',()=>{
    const panel=!testing&&!noPanel&&voice.available()
    if(panel)voice.launch()
    console.log(testing?'隔离测试服务就绪。':panel?'篝火已就绪。进入游戏启用模组，在面板选林野、小满或两人。按住 V 说话，松开发送。':'篝火文字服务已就绪。在游戏里使用 /cf lin、/cf man 或 /cf both 邀请同伴。')
    console.log('输入 status 查看用量，model 打开设置，quit 或 Ctrl+C 退出。')
    if(!supervised){
      process.stdin.resume()
      process.stdin.on('data',data=>command(data.toString().trim()))
      process.stdin.unref?.()
    }
  })
}
function command(line){
  if(line==='quit'){stop(0);return}
  if(stopping||!bridge?.listening)return
  if(line==='panel'&&!testing&&!noPanel&&voice.available())voice.launch()
  if(line==='status')console.log(summary(client.stats()))
  if(line==='model')showSettings()
}
process.on('SIGINT',()=>stop(0))
process.on('SIGTERM',()=>stop(0))
process.on('SIGHUP',()=>stop(0))
start().catch(error=>{console.error(error.message);stop(1)})
