import {routesFor} from './routes.mjs'
import {readGuide} from './guide.mjs'
import {readEncounter} from './bosses.mjs'
import {projects,journeyCue} from './journey.mjs'
import http from 'node:http'
import {makeClient,ModelFault,testing,bridgePort,url} from './model-client.mjs'
import {outgoingFacts,quietReview} from './model-context.mjs'
import {pathToFileURL} from 'node:url'
import {Journal} from './memory.mjs'
import {routeMessage} from './orders.mjs'
import {utterance,unsupported,groundPlan} from './conversation.mjs'
import {availableActions,playerPrompt,readScene,decisionSchema,moveInfo} from './player.mjs'
import {situation,asidePrompt,chatPrompt,chatState,reactionSchema,namingRequest,nameReply} from './reactions.mjs'
import {readCommitment,tactics,strategyCue} from './strategy.mjs'
import {outlook,dawnPrompt} from './outlook.mjs'
import {report} from './reports.mjs'
export {availableActions} from './player.mjs'

export {testing,bridgePort,url,localKey} from './model-client.mjs'
let defaultClient
const fallbackClient=()=>defaultClient??=makeClient()
let journal
const extraActions = new Set(['wood','mine','stock','forage','eat','cook','camp','torch','fire','fight','flee','explore','home','guard','warm','wave','rest','rescue','plant','cache','armor','spear','science','chest','refuel','findwood','findmine','findfood'])
const feelings = ['平静','开心','担心','紧张','好奇','得意','疲惫','感激','调皮']
const memories = new Map()
const busy = new Map()

function normalize(body) {
  if (!['lin','man'].includes(body.role) || typeof body.role !== 'string' ||
      typeof body.session !== 'string' || !/^[0-9-]{1,40}$/.test(body.session)) throw Error('Invalid role or session')
  const state = {role:body.role}
  for (const field of ['day', 'distance']) {
    if (!Number.isFinite(body[field])) throw Error('Invalid ' + field)
    state[field] = body[field]
  }
  for (const field of ['phase','season','result','message','partner','current']) {
    if (typeof body[field] !== 'string' || body[field].length > 512) throw Error('Invalid ' + field)
    state[field] = body[field]
  }
  for (const field of ['bag', 'nearby']) {
    state[field] = {}
    for (const key of ['food', 'grass', 'twigs']) {
      const count = body[field]?.[key]
      if (!Number.isSafeInteger(count) || count < 0) throw Error('Invalid count')
      state[field][key] = count
    }
  }
  const source = body.life
  state.team = ['lin','man','both'].includes(body.team) ? body.team : body.role
  state.branch = body.branch === 'caves' ? 'caves' : 'surface'
  for (const name of ['task','event','requested','step','last','done','recipient','unit','trade','doneGoal','plan']) state[name] = typeof body[name]==='string'?body[name].slice(0,200):''
  for (const name of ['qty','worked']) state[name]=Number.isSafeInteger(body[name])?Math.max(0,Math.min(100,body[name])):0
  state.deliver=body.deliver===true
  state.free=body.free===true
  state.canSpeak=body.canSpeak===true || body.session==='0-0'
  state.dawn=body.dawn===true
  if (body.session==='0-0') state.requested=body.role==='lin'?'grass':'food'
  if (source && Array.isArray(source.options)) {
    const life={options:source.options.filter(option=>extraActions.has(option)).slice(0,24)}
    for(const key of ['health','hunger','spirit','temperature','wet','torch','x','z','stone','outside']) {
      if(Number.isFinite(source[key])) life[key]=Math.round(source[key])
    }
    for(const key of ['dark','cave']) life[key]=Boolean(source[key])
    for(const key of ['fire','enemy','injured','injury']) life[key]=typeof source[key]==='string'?source[key].slice(0,60):''
    for(const field of ['bag','nearby']) {
      for (const [key,value] of Object.entries(body[field]).slice(0,50)) {
        if (/^[a-z][a-z_0-9]{0,38}$/.test(key) && Number.isSafeInteger(value) && value>=0) state[field][key]=value
      }
    }
    state.life=life
  }
  readScene(state,body)
  if(state.requested==='chat'&&state.nextSpeaker&&state.mate?.said&&state.message===state.mate.said&&
     ['camp','lab','pot','science','magic','shadow','aid','trade','victory','rescued','reunion','meal','ancient','ruinshat','armorruins','ruins_bat'].includes(body.aside))state.aside=body.aside
  readCommitment(state,body)
  readGuide(state,body)
  readEncounter(state,body)
  return state
}

export async function decide(body,state=normalize(body),client=fallbackClient()) {
  const cfg=client.cfg
  const key = body.session + ':' + body.role
  // A factual question has an authoritative answer in this inventory tick.
  // Avoid a stale count, e.g. while the next batch is already being delivered.
  const transfer=state.fromBag&&['boards','gold','soup','meatballs','bunnystew','dumplings','trailmix','surfnturf','fishsticks','pigskin','charcoal'].includes(state.requested)
  if((transfer||['status','inventory','supply','recipe'].includes(state.requested)) && report(state)){
    busy.get(key)?.abort()
    journal ??= new Journal(testing?':memory:':undefined)
    const memory=journal.recall(key,state)
    const answer={action:transfer?state.requested:'continue',method:transfer?'handover':'continue',qty:transfer?state.qty:0,bearing:'auto',
      aim:transfer?(state.destination==='chest'?'把随身物品放进箱子':'从背包里交接现货'):state.aim||'',
      mood:state.requested==='supply'&&state.offerSeen?'感激':state.requested==='recipe'?'得意':'平静'}
    answer.say=utterance(key,state,answer,Date.now(),memory)
    answer.bond=journal.record(key,state,answer,memory)??50
    if(testing)answer.choices=1
    return answer
  }
  if (!busy.has(key) && busy.size >= 4) throw Error('Busy')
  busy.get(key)?.abort()
  const controller = new AbortController()
  busy.set(key,controller)
  const start = Date.now()
  try {
    const history = memories.get(key) ?? []
    const legal = availableActions(state)
    const dayPlan=projects(state,legal)??outlook(state,legal)
    const options=dayPlan?.options??legal
    journal ??= new Journal(process.env.CAMPFIRE_QA==='1'?':memory:':undefined)
    const memory=journal.recall(key,state)
    const life=state.life ? {...state.life,options:undefined} : undefined
    const chatting=state.requested==='chat'
    if(state.aside&&cfg.remote&&!cfg.shareTeam){
      client.skip()
      return {action:'continue',method:'continue',bearing:'auto',qty:0,aim:state.aim||'',say:'',mood:'平静',bond:memory.bond??50,...(testing?{choices:1}:{})}
    }
    const scene=situation(state)
    if(!chatting&&!dayPlan)state.routes=routesFor(state)
    const system=state.aside?asidePrompt(state):chatting?chatPrompt(body.role,state.team!=='both'):(dayPlan?dawnPrompt(body.role):playerPrompt(body.role)+strategyCue(state))+journeyCue(state)
    const methods=dayPlan?['continue','scout']:[...new Set([...tactics(state),...Object.keys(state.routes||{})])]
    if(!chatting&&!dayPlan&&quietReview(state,options,methods,cfg)){
      client.skip()
      return {action:'continue',method:'continue',bearing:'auto',qty:0,aim:state.aim||'',say:'',mood:'平静',bond:memory.bond??50,...(testing?{choices:1}:{})}
    }
    const naming=chatting&&namingRequest(state.message)
    const schema=chatting?reactionSchema(scene.moods,naming):decisionSchema(options,scene.moods,methods)
    if(state.aside)schema.properties.say={type:'string',maxLength:20}
    if(!state.canSpeak)schema.properties.say={type:'string',enum:['']}
    const shortMemory={...memory,events:memory.events.slice(0,3),places:memory.places.slice(0,3)}
    const facts=chatting?chatState(state,shortMemory):dayPlan?{...dayPlan,journey:state.journey,day:state.day,season:state.season,
      winterIn:state.winterIn,life,canSpeak:state.canSpeak,ghost:state.ghost,bag:state.bag,provisions:state.provisions,land:state.land,
      mate:state.mate,hunt:state.hunt,pond:state.pond,help:state.help,stock:state.stock,freeSlots:state.freeSlots,camp:state.campState,goal:state.wish,last:state.recent,experiences:state.experiences?.slice(0,3),lastOrder:state.lastOrder,milestone:state.milestone,
      ...(state.canSpeak?{cue:scene.cue,event:state.event,lastLines:state.lastLines}:{}),summerIn:state.summerIn}:
      {...state,life,memory:shortMemory,options,cue:scene.cue}
    const request = {role:'user',content:JSON.stringify(outgoingFacts(facts,cfg),(key,value)=>
      value==='' || Array.isArray(value)&&!value.length?undefined:value)}
    const timeLeft=()=>cfg.timeout*1000-(Date.now()-start)
    const complete=async(brief=false)=>{
      const recall=chatting&&!brief&&!state.aside&&cfg.shareMemory?history.slice(-4):[]
      try{
        return await client.generate({messages:[{role:'system',content:system+(brief?' 只给合规的极简答案，中文短句，不要解释。':'')},
          ...recall,request],temperature:brief?.22:chatting?.79:.66,topP:.9,topK:32,maxTokens:chatting?135:215,schema},
          {signal:controller.signal,timeoutMs:timeLeft()})
      }catch(error){
        if(!brief&&!cfg.remote&&error.code==='invalid'&&timeLeft()>5700)return complete(true)
        throw error
      }
    }
    const answer=groundPlan(state,await complete())
    controller.signal.throwIfAborted()
    if(state.aside&&answer.say?.length>21)answer.say=answer.say.split(/(?<=[。！？])/u).find(line=>line.length<=20)||''
    if(chatting){answer.action='continue';answer.aim=state.aim}
    const heard=state.nextSpeaker?state.mate?.said||'':''
    if(naming)answer.say=nameReply(body.role,answer.place,answer.say,heard)
    if (!options.includes(answer.action) || !feelings.includes(answer.mood) || typeof answer.say !== 'string') throw Error('Invalid decision')
    let say=utterance(key,state,answer,Date.now(),shortMemory)
    const askBoth=naming||/各自|每个人|一人一个|一人说|分别|都说|你们.{0,10}(?:起|取).{0,2}名/.test(state.message)
    if(!say && state.canSpeak && state.requested==='chat' && (!state.nextSpeaker||askBoth)&&timeLeft()>450&&!cfg.economy) {
      // Rephrase a dropped reply without restarting the action or inventing new game events.
      const correction={role:'user',content:naming?'另起一个两到五字的中文营地名，和搭档提的名字不同。place 只写名字，say 顺口说个理由。':scene.cue+' 换个角度，直接回答朋友，二十字以内。不编经历、不批评对方。'}
      const second=await client.generate({name:'reaction',messages:[{role:'system',content:system},request,
        {role:'assistant',content:JSON.stringify({say:answer.say,mood:answer.mood})},correction],temperature:.84,maxTokens:75,
        schema:naming?schema:{type:'object',properties:{say:{type:'string',maxLength:44}},required:['say'],additionalProperties:false}},
        {signal:controller.signal,timeoutMs:Math.min(5200,timeLeft())}).catch(()=>null)
      controller.signal.throwIfAborted()
      if(second){
        const line=naming?nameReply(body.role,second.place,second.say,heard):second.say
        if(!unsupported(line,state,shortMemory))say=utterance(key,state,{...answer,say:line},Date.now(),shortMemory)
      }
    }
    const use=answer.action==='continue'||!Object.hasOwn(state.routes||{},answer.method)
    const result = {action:answer.action,method:use&&methods.includes(answer.method)?answer.method:'continue',...moveInfo(state,answer),say,mood:answer.mood}
    if(dayPlan)result.project=true
    if(options.includes(result.action)&&result.action.startsWith('raid_')){
      result.boss=result.action.slice(5)
      result.action='raid'
    }
    if(!state.message&&state.review&&state.current&&result.action==='continue'&&state.aim&&
        /^(?:在|先|回|去|继续)?(?:回家|回营|回到营地|去锅边|回火边|回锅|到锅边).{0,6}(?:吃|补粮|做饭|烤|炖)/.test(result.aim)&&
        ['ancient','descend','ascend','magic','shadow','researchlab4','thule','crown','mail','club'].includes(state.current)&&
        !/食|粮|吃|饭|锅|肉|烤/.test(state.step||'')) result.aim=state.aim
    if(state.fromBag)result.aim=state.destination==='chest'?'把随身物品放进箱子':'从背包里交接现货'
    if (state.requested==='escort') result.aim='跟着队长走'
    if (state.requested==='stay') result.aim='留在原地等你'
    if(testing) {
      result.choices=Math.max(options.length,methods.length)
      console.log('DECISION',JSON.stringify({key,options,review:state.review,mate:state.mate?.job,ghost:state.ghost,...result}))
    }
    const bond=journal.record(key,state,result,memory) ?? 50
    const context={message:state.message.slice(0,110)}
    if (chatting && !state.aside && state.canSpeak && say) history.push({role:'user',content:JSON.stringify(context)}, {role:'assistant',content:JSON.stringify({mood:result.mood,say})})
    if (memories.size >= 32 && !memories.has(key)) memories.delete(memories.keys().next().value)
    memories.set(key,history.slice(-6))
    console.log(new Date().toISOString(), key, result.action, (Date.now() - start) + 'ms')
    return {...result,bond}
  } finally {
    if (busy.get(key) === controller) busy.delete(key)
  }
}

export function startBridge(voice,client=fallbackClient()) {
  const server = http.createServer(async (request,response) => {
    function reply(status, data) {
      response.writeHead(status, {'Content-Type':'application/json; charset=utf-8','Cache-Control':'no-store'})
      response.end(JSON.stringify(data))
    }
    if (request.headers.origin || request.headers.host !== '127.0.0.1:'+bridgePort) return reply(403,{error:'local only'})
    if (request.url === '/health' && request.method === 'GET') {
      // Health polling never creates a billed generation or hits third-party endpoints.
      const online=client.cfg.mode!=='offline'||await fetch(url+'/health',{signal:AbortSignal.timeout(2000),redirect:'error'}).then(r=>r.ok).catch(()=>false)
      try{return reply(online?200:503,{online,service:'campfire',...client.stats()})}
      catch{return reply(503,{online:false,service:'campfire',status:'meter'})}
    }
    if (!['/decide','/pulse','/orders','/ptt'].includes(request.url) || request.method !== 'POST') return reply(404,{error:'unknown endpoint'})
    let body, state
    try {
      const data = []
      let size = 0
      for await (const chunk of request) {
        size += chunk.length
        if (size > 12288) return reply(413,{error:'too large'})
        data.push(chunk)
      }
      body = JSON.parse(Buffer.concat(data).toString())
      if (request.url==='/ptt') {
        if(typeof body.down!=='boolean')throw Error('Invalid push-to-talk event')
        voice?.key(body.down)
        return reply(200,{})
      }
      if (request.url==='/orders') return reply(200,routeMessage(body.text,body.party,body.focus))
      if (request.url==='/pulse') {
        if (!/^[0-9-]{1,40}$/.test(body.session) || !['radio','spatial','mute'].includes(body.mode) || typeof body.actors!=='object') throw Error('Invalid pulse')
        for(const role of ['lin','man']){
          const trade=body.trades?.[role]
          if(trade && body.actors?.[role] && Number.isSafeInteger(trade.day) && typeof trade.text==='string'){
            journal ??= new Journal(process.env.CAMPFIRE_QA==='1'?':memory:':undefined)
            journal.trade(body.session+':'+role,trade.day,trade.text)
          }
        }
        return reply(200,voice?.pulse(body) ?? {})
      }
      state = normalize(body)
    } catch (error) {
      console.warn('Bad game request')
      return reply(400,{error:'invalid game state'})
    }
    // An abandoned HTTP response belongs to this turn only. Dropping a
    // game connection must not leave a billable retry or cancel its successor.
    const key=body.session+':'+body.role
    const pending=decide(body,state,client)
    const active=busy.get(key)
    const cancel=()=>{
      if(!response.writableEnded&&active&&busy.get(key)===active)active.abort()
    }
    response.once('close',cancel)
    if(response.destroyed)cancel()
    try {
      const value=await pending
      if(!response.destroyed)reply(200,value)
    } catch (error) {
      if(response.destroyed)return
      if (error.name === 'AbortError') return reply(409,{error:'superseded'})
      const fault=error instanceof ModelFault?error:new ModelFault('unavailable')
      console.warn('Model unavailable',fault.code,fault.message)
      reply(503,{error:'model unavailable',reason:fault.code,retryAfter:fault.retryAfter})
    }
  })
  server.once('close',()=>{
    for(const task of busy.values())task.abort()
    busy.clear()
    if (journal) {journal.close();journal=undefined}
  })
  server.listen(bridgePort,'127.0.0.1',() => console.log('Campfire 127.0.0.1:'+bridgePort))
  return server
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) startBridge()
