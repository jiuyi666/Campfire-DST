// Test-only, loopback game bridge and synthetic responses. Does not use
// the host settings, a microphone, a real API key, a model or private saves.
import assert from 'node:assert/strict'
import {once} from 'node:events'
import {spawn} from 'node:child_process'
import {fileURLToPath} from 'node:url'
import {childEnvironment} from '../model-config.mjs'
process.env.CAMPFIRE_QA='1'
const {makeClient}=await import('../model-client.mjs')
const {startBridge}=await import('../bridge.mjs')
const root=fileURLToPath(new URL('../',import.meta.url))
let rejected=0,plans=0,postCount=0
const client=makeClient({mode:'local',model:'scripted',base:'http://127.0.0.1:17849/v1'},{
  fetcher:async (_address,{body})=>{
    postCount++
    const input=JSON.parse(body)
    const facts=JSON.parse(input.messages.at(-1).content)
    const schema=input.response_format.json_schema.schema
    if((facts.requested==='boards'&&rejected===0)||(facts.requested==='gold'&&rejected===1)){
      rejected++
      return new Response('{}',{status:503})
    }
    const fields=schema.properties
    const action=fields.action?.enum.includes(facts.requested)?facts.requested:fields.action?.enum[0]
    const out=action?{action,aim:'继续手里的活',bearing:'auto',qty:facts.qty||0,method:fields.method.enum[0]}:{}
    if(action==='boards')plans++
    out.mood=fields.mood.enum[0];out.say=''
    return new Response(JSON.stringify({choices:[{message:{content:JSON.stringify(out)},finish_reason:'stop'}]}))
  }})
const app=startBridge(undefined,client)
try{
  await once(app,'listening')
  const field=spawn(process.execPath,['--no-warnings','validation/field.mjs','linkloss'],{cwd:root,
    env:{...childEnvironment(),CF_MODEL_FIXTURE:'offline-recovery'},stdio:'inherit',windowsHide:true})
  const [code]=await once(field,'exit')
  assert.equal(code,0,'game checks failed')
  assert.equal(rejected,2)
  assert.equal(plans,1)
  console.log('PASS linkloss',JSON.stringify({rejected,plans,postCount}))
}finally{
  app.close()
  app.closeAllConnections()
  client.close()
}
