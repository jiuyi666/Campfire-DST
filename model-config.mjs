// Host-only configuration. The game protocol never carries an endpoint or a key.
import {existsSync,readFileSync,writeFileSync,renameSync,unlinkSync,mkdirSync} from 'node:fs'
import {dirname,join} from 'node:path'
import {fileURLToPath} from 'node:url'
import {isIP} from 'node:net'
import {spawnSync} from 'node:child_process'
import {randomUUID} from 'node:crypto'

export const runtime=fileURLToPath(new URL('runtime/',import.meta.url))
export const configFile=join(runtime,'model-config.json')
export const uiBinary=join(runtime,'CampfireModels.exe')
export const bundledModel=join(runtime,'models/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf')
export const bundledServer=join(runtime,'llama/llama-server.exe')
export const bundledReady=()=>existsSync(bundledServer)&&existsSync(bundledModel)&&existsSync(bundledModel.replace('00001-','00002-'))
export const offline=Object.freeze({mode:'offline',preset:'offline',model:'campfire',format:'json_schema',
  timeout:18,cap:0,economy:false,remote:false,shareMemory:true,auth:'none',shareTeam:true})
export const presets=[
  {id:'ollama',mode:'local',label:'Ollama',base:'http://127.0.0.1:11434/v1',format:'json_schema'},
  {id:'lmstudio',mode:'local',label:'LM Studio',base:'http://127.0.0.1:1234/v1',format:'json_schema'},
  {id:'local',mode:'local',label:'其他本地服务',base:'http://127.0.0.1:8080/v1',format:'json_schema'},
  {id:'gateway',mode:'local',label:'本机代理 · 转发到云端',base:'http://127.0.0.1:8080/v1',format:'json_schema'},
  {id:'bailian',mode:'cloud',label:'阿里云百炼 · 北京',base:'https://dashscope.aliyuncs.com/compatible-mode/v1',format:'json_schema'},
  {id:'deepseek',mode:'cloud',label:'DeepSeek',base:'https://api.deepseek.com',format:'json_object'},
  {id:'openai',mode:'cloud',label:'OpenAI',base:'https://api.openai.com/v1',format:'json_schema'},
  {id:'custom',mode:'cloud',label:'其他兼容 API',base:'',format:'json_schema'}
]
export const isLoopback=host=>['localhost','127.0.0.1','[::1]'].includes(host)
function isPrivateIPv4(host) {
  if(isIP(host)!==4)return false
  const [a,b]=host.split('.').map(Number)
  return a===10||a===192&&b===168||a===172&&b>=16&&b<=31
}
export function apiBase(input) {
  if(typeof input!=='string'||input.length>400||!/^https?:\/\/[^/]/i.test(input.trim())||
      /[\\?#@\s\x00-\x1f]/.test(input.trim())||/(?:^|\/)\.{1,2}(?:\/|$)/.test(input)||/%/i.test(input))throw Error('请填写完整的 API 根地址，不能带密钥、查询参数或片段。')
  let u
  try{u=new URL(input.trim())}catch{throw Error('API 地址格式有误，请检查协议、主机和端口。')}
  if(!u.hostname||u.username||u.password||!/^[/a-z0-9_.~:+-]*$/i.test(u.pathname))throw Error('API 地址包含不支持的字符。')
  const path=u.pathname.replace(/\/+$/,'').replace(/\/chat\/completions$/i,'')
  if(/\/(?:responses|messages|completions|models|api\/chat)$/i.test(path))throw Error('请使用 Chat Completions 兼容地址，其他接口暂不支持。')
  return u.origin+path
}
function number(raw,initial,min,max,what) {
  const n=raw??initial
  if(!Number.isSafeInteger(n)||n<min||n>max)throw Error(what+'需在 '+min+' 到 '+max+' 之间。')
  return n
}
export function normalizeConfig(input) {
  if(!input||typeof input!=='object'||Array.isArray(input))throw Error('模型设置不是有效的配置对象。')
  if(['apiKey','key','token','authorization','password'].some(k=>Object.hasOwn(input,k)))throw Error('配置文件不能包含明文密钥。请在模型设置中保存，或使用环境变量。')
  const {mode}=input
  if(mode==='offline')return {...offline}
  if(!['local','cloud'].includes(mode))throw Error('请选择一键离线、已有本地服务或云端 API。')
  const preset=presets.find(p=>p.mode===mode&&p.id===(input.preset??(mode==='local'?'local':'custom')))
  if(!preset)throw Error('服务类型与所选接入方式不匹配。')
  const base=apiBase(input.base??preset.base)
  const {hostname,protocol,port}=new URL(base)
  const loopback=isLoopback(hostname)
  if(loopback&&['17846','17848'].includes(port))throw Error('这是游戏桥接端口，请改用模型服务的地址。')
  if(mode==='local'&&!loopback&&!isPrivateIPv4(hostname))throw Error('本地服务仅支持本机或内网 IPv4 地址。公网地址请选云端 API。')
  if(mode==='cloud'&&protocol!=='https:')throw Error('云端 API 必须使用 HTTPS。')
  if(preset.id==='gateway'&&!loopback)throw Error('本机代理只允许本机地址。其他服务请选择对应的接入方式。')
  const remote=mode==='cloud'||!loopback||preset.id==='gateway'
  if(remote&&input.allowRemote!==true)throw Error('请先确认允许将指令文字与必要游戏状态发给所选服务。')
  if(['openai','deepseek','bailian'].includes(preset.id)&&base!==preset.base)throw Error('服务地址已更改，请选择其他兼容 API 并重新确认。')
  const auth=input.auth??'none'
  if(!['none','env','protected'].includes(auth))throw Error('请选择密钥保存方式。')
  if(mode==='cloud'&&auth==='none')throw Error('云端服务需要密钥。')
  if(!loopback&&protocol==='http:'&&auth!=='none')throw Error('携带密钥访问其他电脑必须使用 HTTPS。')
  const model=typeof input.model==='string'?input.model.trim():''
  if(!model||model.length>170||/[\x00-\x1f\x7f]/.test(model)||/^(sk-|Bearer\s)/i.test(model))throw Error('请填写服务端实际使用的模型 ID。')
  const format=input.format??preset.format
  if(!['json_object','json_schema'].includes(format))throw Error('输出格式仅支持 JSON Schema 或 JSON 对象。')
  const limitField=input.limitField??(preset.id==='openai'?'max_completion_tokens':'max_tokens')
  if(!['max_tokens','max_completion_tokens'].includes(limitField))throw Error('请选择输出上限参数。')
  const cfg={mode,preset:preset.id,base,model,auth,format,limitField,remote,allowRemote:remote,economy:input.economy??remote,
    timeout:number(input.timeout,15,3,18,'超时秒数'),cap:number(input.cap,remote?150:0,remote?1:0,999999,'每日请求上限'),
    maxTokens:number(input.maxTokens,512,128,4096,'输出上限'),shareMemory:!remote||input.shareMemory===true,shareTeam:!remote||input.shareTeam===true}
  if(typeof cfg.economy!=='boolean')throw Error('请检查省费选项。')
  if(auth==='protected'&&input.protectedKey!==undefined){
    if(typeof input.protectedKey!=='string'||input.protectedKey.length>16384||!/^[a-z0-9+/]+=*$/i.test(input.protectedKey))throw Error('本机密钥记录不可用，请重新输入。')
    cfg.protectedKey=input.protectedKey
  }
  return cfg
}

export function readProfiles(file=configFile) {
  if(!existsSync(file))return {active:'offline',profiles:{offline:{...offline}}}
  let data
  try {data=JSON.parse(readFileSync(file,'utf8').replace(/^\uFEFF/,''))}
  catch {throw Error('模型设置读取失败，请用「模型设置」重新配置。')}
  if(!data||typeof data!=='object')throw Error('模型设置文件格式有误。')
  const active=data.active??data.mode
  const entries=data.profiles??{[data.mode]:data}
  const profiles={offline:{...offline}}
  for(const mode of ['local','cloud']){
    if(!Object.hasOwn(entries,mode))continue
    if(entries[mode]?.mode!==mode)throw Error('配置类型和分组不匹配。')
    profiles[mode]=normalizeConfig(entries[mode])
  }
  if(!Object.hasOwn(profiles,active))throw Error('缺少已选模型的设置。')
  return {active,profiles}
}
export function saveProfile(config,file=configFile,{reset=false}={}) {
  const cfg=normalizeConfig(config)
  if(cfg.auth==='protected'&&!cfg.protectedKey)throw Error('请先输入当前服务的密钥。')
  const document=reset?{profiles:{offline:{...offline}}}:readProfiles(file)
  document.active=cfg.mode
  document.profiles[cfg.mode]=cfg
  mkdirSync(dirname(file),{recursive:true})
  const tmp=file+'.'+randomUUID()+'.tmp'
  try{
    writeFileSync(tmp,JSON.stringify(document,null,2)+'\n',{flag:'wx',mode:0o600})
    renameSync(tmp,file)
  }finally{if(existsSync(tmp))unlinkSync(tmp)}
  return cfg
}
export function publicProfile(cfg){
  const {protectedKey,...normal}=cfg
  return {...normal,hasKey:Boolean(protectedKey)}
}
export function childEnvironment(env=process.env){
  // Child programs never need the host's model credentials.
  return Object.fromEntries(Object.entries(env).filter(([k])=>!/^(?:CAMPFIRE_API_KEY|LLAMA_API_KEY|OPENAI_API_KEY|DEEPSEEK_API_KEY|DASHSCOPE_API_KEY)$/i.test(k)))
}
function checkedKey(raw){
  if(typeof raw!=='string'||!raw.trim()||raw.trim().length>4096||!/^[\x21-\x7e]+$/.test(raw.trim()))throw Error('密钥格式无效，请检查是否为空或包含换行。')
  return raw.trim()
}
function vault(command,base,value) {
  if(process.platform!=='win32'||!existsSync(uiBinary))throw Error('本机密钥保护组件不可用，请改用环境变量。')
  const result=spawnSync(uiBinary,[command],{input:JSON.stringify({base,value})+'\n',encoding:'utf8',
    env:childEnvironment(),windowsHide:true,timeout:10000,maxBuffer:32768})
  if(result.status!==0||!result.stdout?.trim())throw Error('无法读取此地址的本机密钥，请在当前 Windows 用户下重新填写。')
  return result.stdout.trim()
}
export function sealKey(base,value){return vault('--seal',apiBase(base),checkedKey(value))}
export function resolveKey(cfg,env=process.env) {
  if(cfg.auth==='none')return ''
  if(cfg.auth==='env'){
    if(!env.CAMPFIRE_API_BASE||apiBase(env.CAMPFIRE_API_BASE)!==cfg.base)
      throw Error('环境变量 CAMPFIRE_API_BASE 必须等于当前 API 根地址，换地址后需要重新设置。')
    if(!env.CAMPFIRE_API_KEY)throw Error('请配置 CAMPFIRE_API_KEY 环境变量。')
    return checkedKey(env.CAMPFIRE_API_KEY)
  }
  if(!cfg.protectedKey)throw Error('当前地址尚未保存密钥。')
  return checkedKey(vault('--open',cfg.base,cfg.protectedKey))
}
