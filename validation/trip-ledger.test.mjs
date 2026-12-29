import {test} from 'node:test'
import assert from 'node:assert/strict'
import {travelLedger} from './trip-ledger.mjs'
test('同一采样间隔往返两次，按收发两侧事件去重；终点只有发出时保留为待核对',()=>{
  const tripEvents=['TRIP_OUT surface 1-2','TRIP_IN surface 1-3','TRIP_ACK 9-8 1-2','TRIP_IN caves 1-2','TRIP_OUT caves 1-3','TRIP_IN caves 1-2','TRIP_ACK 9-8 1-3','TRIP_OUT surface 4-4','TRIP_ABORT unsafe'].map(event=>({event,day:1,wall:8}))
  const r=travelLedger({travelMode:'native-party',tripEvents,transitions:[]})
  assert.equal(r.count,2)
  assert.equal(r.pending.length,1)
  assert(r.verified.every(t=>t.acknowledged))
  assert.equal(travelLedger({transitions:[{},{}]}).count,2)
})
