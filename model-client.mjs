import {randomUUID} from 'node:crypto'
import {decisionSchema} from './player.mjs'
import {reactionSchema} from './reactions.mjs'
import {offline,normalizeConfig} from './model-config.mjs'
import {Usage} from './model-usage.mjs'

export const testing=process.env.CAMPFIRE_QA==='1'
export const bridgePort=testing?17848:17846
export const url='http://127.0.0.1:'+(testing?17847:17845)
export const localKey=randomUUID()

const hints={
  auth:'密钥无效或没有该模型的访问权限，请检查服务地址、账号和密钥。',
  unavailable:'模型服务暂时不可用，请检查服务是否运行、地址和网络。',
  model:'接口或模型不存在，请核对 API 根地址和模型 ID。',
  parameters:'服务拒绝了请求参数，请检查模型、输出格式与输出上限参数。',
  format:'此服务不支持当前输出格式。请在模型设置中测试另一种格式。',
  invalid:'模型未按游戏要求返回有效内容，请检查输出格式或换用其他模型。',
  empty:'模型返回空内容或拒答。可检查推理模式或提高输出上限。',
  truncated:'回复未完整生成，请提高输出上限或关闭长思考。',
  quota:'今天的请求额度已用完，次日恢复。也可以在设置里调整上限后重启。',
  billing:'服务方提示额度不足，请向服务商核对用量。',
  limited:'模型请求受限，已暂停重试。请稍后再试。',
  timeout:'模型响应超时，请检查服务负载或使用响应更快的模型。',
  meter:'无法记录请求用量，已停止发送。请检查运行目录的写入权限。',
  protocol:'模型接口没有返回有效的聊天结果，请确认地址和接口类型。'
}

export class ModelFault extends Error {
  constructor(code,retryAfter=0){
    super(hints[code]||hints.unavailable)
    this.name='ModelFault'
    this.code=Object.hasOwn(hints,code)?code:'unavailable'
    this.retryAfter=retryAfter
  }
}
function bad(code='invalid'){throw new ModelFault(code)}
const parseText=text=>{try{return JSON.parse(text)}catch{bad()}}
export function validateAnswer(value,schema){
  if(!value||typeof value!=='object'||Array.isArray(value))bad()
  const {required,properties}=schema
  for(const k of required)if(!Object.hasOwn(value,k))bad()
  for(const [k,v] of Object.entries(value)){
    if(!Object.hasOwn(properties,k))bad()
    const f=properties[k]
    if(f.type==='integer'){
      if(!Number.isSafeInteger(v)||v<f.minimum||v>f.maximum)bad()
    }else if(f.type==='string'){
      if(typeof v!=='string'||[...v].length>(f.maxLength??Infinity)||[...v].length<(f.minLength??0))bad()
    }else bad()
    if(f.enum&&!f.enum.includes(v))bad()
  }
  return value
}
function jsonGuide(schema) {
  // Always describe the actual in-game options, including one-option choices.
  const sample=Object.fromEntries(Object.entries(schema.properties).map(([name,rule])=>
    [name,rule.enum?.[0]??(rule.type==='integer'?rule.minimum??0:name==='place'?'松林':'')]))
  return '\n只输出一个 JSON 对象，按当前情境选择内容，不要添加解释、代码框或字段。规则 '+
    JSON.stringify(schema)+'\n示例只说明格式，不能照抄选项 '+JSON.stringify(sample)
}
export function payload(cfg,request) {
  const {messages,schema,name='decision',temperature,topP,topK,maxTokens}=request
  const response_format={type:'json_schema',json_schema:{name,strict:true,schema}}
  if(cfg.mode==='offline')return {
    model:'campfire',messages,temperature,top_p:topP,top_k:topK,max_tokens:maxTokens,
    stream:false,response_format,chat_template_kwargs:{enable_thinking:false}
  }
  const body={model:cfg.model,messages,stream:false,[cfg.limitField]:cfg.maxTokens,response_format}
  if(cfg.format==='json_object'){
    body.response_format={type:'json_object'}
    body.messages=[{...messages[0],content:messages[0].content+jsonGuide(schema)},...messages.slice(1)]
  }
  if(cfg.preset==='bailian')body.enable_thinking=false
  if(cfg.preset==='deepseek')body.thinking={type:'disabled'}
  return body
}
async function readBounded(response) {
  const limit=256*1024
  if(Number(response.headers.get('content-length'))>limit){await response.body?.cancel();bad('protocol')}
  if(!response.body)return null
  const chunks=[]
  let size=0
  for await(const chunk of response.body){
    size+=chunk.length
    if(size>limit)bad('protocol')
    chunks.push(chunk)
  }
  try{return JSON.parse(Buffer.concat(chunks).toString('utf8'))}catch{return null}
}
// Only on a deliberate request from the picker and only for the player's
// loopback server. Cloud endpoints are never queried to populate the list.
export async function listLocalModels(input,{key='',signal,fetcher=(...a)=>fetch(...a)}={}){
  const cfg=normalizeConfig({...input,model:'local-model-picker'})
  if(cfg.mode!=='local'||cfg.remote)throw Error('仅可读取本机模型列表，其他服务请手动填写 ID。')
  const headers={accept:'application/json'}
  if(cfg.auth!=='none'){
    if(!key||!/^[\x21-\x7e]+$/.test(key))bad('auth')
    headers.authorization='Bearer '+key
  }
  const timer=AbortSignal.timeout(6000)
  try{
    const res=await fetcher(cfg.base+'/models',{method:'GET',headers,redirect:'error',signal:signal?AbortSignal.any([timer,signal]):timer})
    const envelope=await readBounded(res)
    if(!res.ok)throw classify(res,envelope)
    if(!Array.isArray(envelope?.data))bad('protocol')
    return [...new Set(envelope.data.map(row=>row?.id).filter(v=>typeof v==='string'&&v.trim()===v&&v.length>0&&v.length<=170&&!/[\x00-\x1f\x7f]/.test(v)&&!/^sk-|^Bearer\s/i.test(v)))].slice(0,200)
  }catch(error){throw bySignal(error,signal,timer)}
}

function classify(res,envelope){
  const {status}=res
  if(status===401||status===403)return new ModelFault('auth',120)
  if(status===402)return new ModelFault('billing',120)
  if(status===404)return new ModelFault('model',120)
  if(status===408||status===504)return new ModelFault('timeout',8)
  if(status===429){
    if(['insufficient_quota','billing_hard_limit_reached'].includes(envelope?.error?.code))return new ModelFault('billing',120)
    const header=res.headers.get('retry-after')
    const wait=header&&/^\d+$/.test(header.trim())?Number(header):Math.ceil((Date.parse(header)-Date.now())/1000)
    return new ModelFault('limited',Math.min(3600,Math.max(5,wait||30)))
  }
  if(status===400||status===422){
    const e=envelope?.error
    const param=String(e?.param??'')
    const msg=String(e?.message??'')
    const format=/^(?:response_format|json_schema)(?:\.|$)/i.test(param)||/response_format|json_schema/i.test(msg)
    const rejected=/^(?:unsupported_value|unsupported_parameter|invalid_json_schema|not_supported)$/.test(e?.code)||
      /not supported|unsupported|does not support|not available|不支持|unknown parameter/i.test(msg)
    if(format&&rejected)return new ModelFault('format')
    return new ModelFault('parameters',60)
  }
  return new ModelFault('unavailable',12)
}
function bySignal(error,signal,timer) {
  if(signal?.aborted)return signal.reason
  if(timer.aborted||error?.name==='TimeoutError')return new ModelFault('timeout',8)
  return error instanceof ModelFault?error:new ModelFault('unavailable',12)
}
export function makeClient(config=offline,{key='',fetcher=(...args)=>fetch(...args),usage,now=Date.now}={}) {
  const cfg=normalizeConfig(config)
  const bundled=cfg.mode==='offline'
  if(!bundled&&cfg.auth!=='none'&&(!key||!/^[\x21-\x7e]+$/.test(key)))throw new ModelFault('auth')
  const api=(bundled?url+'/v1':cfg.base)+'/chat/completions'
  const bearer=bundled?localKey:cfg.auth==='none'?'':key
  const counts=usage??new Usage(bundled||testing?':memory:':undefined)
  let pausedUntil=0,lastError='',seen=false,skipped=0
  const stats=()=>{
    const data=counts.view(cfg)
    const left=Math.max(0,Math.ceil((pausedUntil-now())/1000))
    const status=data.left===0?'quota':left>0?lastError:!seen?'untested':lastError&&lastError!=='quota'?lastError:'ready'
    return {...data,mode:cfg.mode,status,detail:hints[status]||'',pausedFor:left,skipped}
  }
  async function generate(request,{signal,timeoutMs=cfg.timeout*1000}={}){
    signal?.throwIfAborted()
    if(pausedUntil>now())throw new ModelFault(lastError,Math.ceil((pausedUntil-now())/1000))
    if(timeoutMs<=0)bad('timeout')
    const timer=AbortSignal.timeout(Math.max(1,Math.trunc(Math.min(cfg.timeout*1000,timeoutMs))))
    const headers={'content-type':'application/json'}
    if(bearer)headers.authorization='Bearer '+bearer
    const body=JSON.stringify(payload(cfg,request))
    let finish
    try{finish=counts.reserve(cfg)}catch{bad('meter')}
    if(!finish){lastError='quota';bad('quota')}
    let success=false,reported
    try{
      const res=await fetcher(api,{method:'POST',headers,redirect:'error',
        signal:signal?AbortSignal.any([signal,timer]):timer,body})
      const parsed=await readBounded(res)
      signal?.throwIfAborted()
      if(!res.ok)throw classify(res,parsed)
      reported=parsed?.usage
      const choice=parsed?.choices?.[0]
      if(!choice?.message)bad('protocol')
      if(choice.finish_reason==='length'||choice.finish_reason==='max_tokens')bad('truncated')
      const content=choice.message.content
      if(choice.message.refusal||typeof content!=='string'||!content.trim())bad('empty')
      if(choice.finish_reason&&choice.finish_reason!=='stop')bad()
      const value=validateAnswer(parseText(content),request.schema)
      if(timer.aborted)bad('timeout')
      success=true;seen=true
      if(pausedUntil<=now()){lastError='';pausedUntil=0}
      return value
    }catch(error){
      const fault=bySignal(error,signal,timer)
      if(fault instanceof ModelFault){
        seen=true
        const until=now()+(bundled?0:fault.retryAfter*1000)
        if(until>=pausedUntil){lastError=fault.code;pausedUntil=until}
      }
      throw fault
    }finally{
      try{finish(success,reported)}catch{if(!signal?.aborted)bad('meter')}
    }
  }
  return {cfg,stats,generate,skip:()=>{skipped++},close:()=>{if(!usage)counts.close()}}
}

const decisionProbe={
  name:'decision',schema:decisionSchema(['boards','food','continue'],['平静','开心'],['continue','scout']),
  messages:[
    {role:'system',content:'你是小满，游戏队友。按玩家要求选择合法动作和合适做法。action 用 boards 表示制作木板，food 表示摘果。qty 填玩家要求的数量，bearing 用 auto。aim 和 say 各用一句简短中文。'},
    {role:'user',content:'请先做 20 块木板。你有斧头，附近有树。'}],
  temperature:.3,maxTokens:200
}
const chatProbe={
  name:'reaction',schema:reactionSchema(['平静','开心','好奇']),
  messages:[
    {role:'system',content:'你是林野，正在朋友的营地中。用简短中文闲聊，say 留一句话，mood 填心情。'},
    {role:'user',content:'雨停了，咱们给营地起个名字怎么样？'}],
  temperature:.65,maxTokens:100
}

// This function is only reached via an explicit connection test. Never use it
// as an automatic start-up check for remote servers.
export async function probeModel(input,{signal,allowDowngrade=true,now=Date.now,...deps}={}){
  let config=normalizeConfig(input),client=makeClient(config,{...deps,now})
  const begin=now(),result={chat:false,decision:false,attempts:0,format:config.format,errors:[]}
  try{
    for(const [name,req] of [['chat',chatProbe],['decision',decisionProbe]]){
      const start=now()
      for(;;){
        signal?.throwIfAborted()
        try{
          const before=client.stats()
          if(before.left===0)bad('quota')
          if(before.pausedFor)bad(before.status)
          result.attempts++
          const answer=await client.generate(req,{signal})
          if(name==='chat'){
            if(!/[\p{Script=Han}]/u.test(answer.say))bad('invalid')
          }else if(answer.action!=='boards'||answer.qty!==20)bad('invalid')
          result[name]=true
          break
        }catch(error){
          signal?.throwIfAborted()
          if(!(error instanceof ModelFault))throw error
          if(allowDowngrade&&!result.downgraded&&config.mode!=='offline'&&config.format==='json_schema'&&error.code==='format'){
            client.close()
            config={...config,format:'json_object'}
            client=makeClient(config,{...deps,now})
            result.downgraded=true
            result.format=config.format
            continue
          }
          result.errors.push({step:name,code:error.code,message:error.message})
          break
        }
      }
      result[name+'Ms']=now()-start
      if(result.errors.some(e=>!['invalid','empty','truncated'].includes(e.code)))break
    }
    result.elapsedMs=now()-begin
    result.usage=client.stats()
    result.ok=result.chat&&result.decision
    return result
  }finally{client.close()}
}
