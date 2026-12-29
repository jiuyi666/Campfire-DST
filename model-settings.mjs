// The Windows picker talks over inherited pipes, never through an open settings port.
import {spawn} from 'node:child_process'
import {existsSync} from 'node:fs'
import {createInterface} from 'node:readline'
import {bundledReady,childEnvironment,configFile,normalizeConfig,offline,presets,
  publicProfile,readProfiles,resolveKey,saveProfile,sealKey,uiBinary} from './model-config.mjs'
import {ModelFault,probeModel,listLocalModels} from './model-client.mjs'
import {Usage} from './model-usage.mjs'

function failure(error){
  if(error instanceof ModelFault)return error.message
  // Only explicitly worded configuration errors are safe for the user interface.
  if(error instanceof Error&&/^[\u3400-\u9fff]/.test(error.message)&&error.message.length<=145)return error.message
  return '设置操作失败，请检查运行目录权限和本机组件。'
}
export function resolveCandidate(input,document,{persist=false}={}){
  const cfg=normalizeConfig(input.profile)
  const previous=document.profiles[cfg.mode]
  if(cfg.auth==='protected'){
    delete cfg.protectedKey
    if(input.newKey){
      const key=String(input.newKey).trim()
      if(!/^[\x21-\x7e]{1,4096}$/.test(key))throw Error('密钥格式不正确。')
      if(persist)cfg.protectedKey=sealKey(cfg.base,key)
      return {cfg,key}
    }
    if(!previous?.protectedKey||previous.base!==cfg.base)throw Error('请为当前 API 地址输入密钥。切换地址时不会复用其他服务的密钥。')
    cfg.protectedKey=previous.protectedKey
  }
  return {cfg,key:resolveKey(cfg)}
}

export function settingsSnapshot(document,usage,{running=false,activeStats=null,reset=false}={}){
  const profiles={}
  for(const [mode,cfg] of Object.entries(document.profiles))profiles[mode]=publicProfile(cfg)
  const totals={}
  for(const mode of ['local','cloud'])totals[mode]=usage.view({mode,remote:mode==='cloud',cap:0})
  return {kind:'init',available:bundledReady(),profiles,presets,active:document.active,running,activeStats,reset,totals}
}
export function openSettings(options={}){
  if(!existsSync(uiBinary))throw Error('找不到模型设置程序。请使用完整的房主包或运行 settings/build.ps1。')
  const meter=new Usage()
  const child=spawn(uiBinary,['--settings'],{stdio:['pipe','pipe','pipe'],windowsHide:false,env:childEnvironment()})
  return connectSettings(child,meter,options)
}

// No network listener for the picker. The offscreen test uses the same host end of the pipe.
export function connectSettings(child,meter,{running=false,currentStats=()=>null,file=configFile,initial=false,signal}={}){
  const controller=new AbortController()
  let saved,reset=false,document,busy=false
  try {document=readProfiles(file)}
  catch {document={active:'offline',profiles:{offline}};reset=true}
  const send=body=>{
    if(child.stdin.writable&&!child.stdin.destroyed)child.stdin.write(JSON.stringify(body)+'\n')
  }
  let closingTimer
  const cancel=()=>{
    controller.abort()
    if(child.stdin.writable)child.stdin.end('{"kind":"exit"}\n')
    closingTimer=setTimeout(()=>{if(child.exitCode===null)child.kill()},3500)
    closingTimer.unref()
  }
  const input=createInterface({input:child.stdout})
  child.stderr.resume()
  child.stdin.on('error',()=>{})
  input.on('line',async line=>{
    if(busy||controller.signal.aborted||line.length>32768)return
    busy=true
    try{
      const input=JSON.parse(line)
      if(input.command==='refresh'){
        send({kind:'usage',activeStats:currentStats(),totals:settingsSnapshot(document,meter).totals})
        return
      }
      if(input.command==='models'){
        const {cfg,key}=resolveCandidate({...input,profile:{...input.profile,model:'local-model-picker'}},document)
        const models=await listLocalModels(cfg,{key,signal:controller.signal})
        send({kind:'models',models})
        return
      }
      if(!['test','save'].includes(input.command))return
      const {cfg,key}=resolveCandidate(input,document,{persist:input.command==='save'})
      if(cfg.mode==='offline'&&!bundledReady())throw Error('未安装离线推理程序或模型，请选择已有服务或云端 API。')
      if(input.command==='test'){
        if(cfg.mode==='offline')throw Error('离线模型会在正常启动时完成检查。')
        const result=await probeModel(cfg,{key,signal:controller.signal,usage:meter,allowDowngrade:input.compatible===true})
        send({kind:'test',...result})
      }else{
        if(reset&&!input.reset)throw Error('原设置损坏。请确认重置后再保存。')
        saved=saveProfile(cfg,file,{reset})
        send({kind:'saved',running})
      }
    }catch(error){send({kind:'error',message:failure(error)})}
    finally{busy=false}
  })
  return new Promise((resolve,reject)=>{
    child.once('error',()=>reject(Error('无法启动模型设置，请检查 Windows 组件。')))
    child.once('close',code=>{
      signal?.removeEventListener('abort',cancel)
      clearTimeout(closingTimer)
      controller.abort()
      input.close()
      // A cancelled network request may still need to settle its usage entry.
      const end=()=>{if(busy)setTimeout(end,40);else meter.close()}
      end()
      if(code!==0&&!signal?.aborted)return reject(Error('模型设置窗口异常退出，请重新打开。'))
      resolve(saved)
    })
    if(signal?.aborted){cancel();return}
    signal?.addEventListener('abort',cancel,{once:true})
    try{send({...settingsSnapshot(document,meter,{running,activeStats:currentStats(),reset}),initial})}
    catch{child.stdin.end();reject(Error('无法加载模型用量记录。'))}
  })
}
