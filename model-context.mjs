// Send only typed, normalized game facts. The player can opt into recent text.
// This allowlist is intentionally independent of the game's incoming wire object.
const fields=new Set((
  'role name here day phase season distance team branch current step requested qty worked unit recipient deliver destination '+
  'message topic alive friendGhost ghost nextSpeaker friend style cue canSpeak dawn dayLight daylight review '+
  'bag nearby life campState camp winterIn summerIn help captain stock nursery garden kitchen hunt pond freeSlots '+
  'coalAllowed considerDay project projects stage grove trail land milestone cooldown interval boss encounter guide '+
  'journey free routes options optionsForSurvival emergency provisions joint supply fromBag offerSeen herdAll '+
  'cheap noTrade noMonster commitment locked herd ingredients progress aim result event doneGoal lastOrder home '+
  'name me speaker replyTo work near goal taskName learnt partnerPlan shared'
).split(' '))
const skip=new Set(['x','y','z','xpos','zpos','coords','position','session','userid','userId','places','__proto__','constructor','prototype'])
function project(value,depth=0){
  if(depth>9)return undefined
  if(Array.isArray(value))return value.map(v=>project(v,depth+1))
  if(value&&typeof value==='object')return Object.fromEntries(
    Object.entries(value).filter(([k])=>!skip.has(k)).map(([k,v])=>[k,project(v,depth+1)]))
  return value
}
export function outgoingFacts(facts,cfg){
  if(!cfg.remote)return facts
  const selected=Object.fromEntries(Object.entries(facts).filter(([k])=>fields.has(k)))
  if(facts.mate){
    selected.mate={...facts.mate}
    if(!cfg.shareTeam)delete selected.mate.said
  }
  if(cfg.shareTeam){
    for(const key of ['said','partner','recent','recentReplies','lastLines'])if(key in facts)selected[key]=facts[key]
  }
  if(cfg.shareMemory){
    for(const k of ['experiences','stories','recentPlay','names','task','wish'])if(k in facts)selected[k]=facts[k]
    if(facts.memory){
      const {bond,feeling,names,events}=facts.memory
      selected.memory={bond,feeling,names,events:events?.filter(v=>cfg.shareTeam||!/搭档说|听见|附近朋友/.test(v)).slice(0,3)}
    }
  }
  return project(selected)
}

// Only skip an already safe review. A fixed ORDER (e.g. 20 boards) can still
// have several valid methods. Never remove the model's choice in that case.
export function quietReview(state,options,methods,cfg){
  const life=state.life
  return cfg.economy&&state.review&&!state.message&&!state.requested&&!state.canSpeak&&
    state.current&&state.current!=='idle'&&!state.event&&!state.milestone&&!state.dawn&&!state.considerDay&&
    !state.emergency&&!state.offerSeen&&!state.mate?.down&&!state.mate?.urgent&&!state.nextSpeaker&&
    !state.commitment?.problem&&!state.journey?.encounter&&!state.encounter?.id&&!state.help&&
    life&&life.health>=60&&life.hunger>=45&&life.spirit>=35&&life.temperature>6&&life.temperature<60&&
    !life.enemy&&!life.dark&&!life.injury&&!life.injured&&
    options.length===1&&options[0]==='continue'&&methods.length===1&&methods[0]==='continue'
}
