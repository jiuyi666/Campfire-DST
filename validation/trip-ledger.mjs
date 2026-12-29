// A complete outward-and-back trip can happen between two position
// samples. Count each handoff exactly once by its matching sender/receiver.
export function travelLedger(result){
  if(result.travelMode!=='native-party')return {mode:'队长带队',count:result.transitions?.length||0,verified:[],pending:[]}
  const routes=new Map()
  for(const {day,wall,event} of result.tripEvents||[]){
    const [kind,place,id]=String(event).trim().split(/\s+/)
    if(!['TRIP_OUT','TRIP_IN','TRIP_ACK'].includes(kind)||!/^\d+-\d+$/.test(id))continue
    const item=routes.get(id)??{id}
    if(kind==='TRIP_OUT')item.from=place
    if(kind==='TRIP_IN'&&!item.to){item.to=place;item.day=day;item.wall=wall}
    if(kind==='TRIP_ACK')item.acknowledged=true
    routes.set(id,item)
  }
  const valid=t=>(t.from==='surface'&&t.to==='caves')||(t.from==='caves'&&t.to==='surface')
  const verified=[...routes.values()].filter(valid).sort((a,b)=>a.wall-b.wall)
  const pending=[...routes.values()].filter(t=>!valid(t))
  return {mode:'队员独立过洞',count:verified.length,verified,pending}
}
