import test from 'node:test'
import assert from 'node:assert/strict'
import { mkdtempSync,rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { Journal } from '../memory.mjs'
import { LocalVoice } from '../voice-link.mjs'

const observed={
  day:5,message:'下次请叫我阿树，我喜欢南面的牛群。',partner:'',event:'收到队友给的浆果',
  branch:'surface',nearby:{food:3},life:{x:116,z:-73,fire:'',enemy:''}
}
const answer={mood:'感激'}
const actor='191-881:lin'

test('关库重开后，人物、队伍和区域记忆互相隔离',()=>{
  const dir=mkdtempSync(join(tmpdir(),'campfire-'))
  const file=join(dir,'check.sqlite')
  let journal=new Journal(file)
  try {
    const saved=journal.record(actor,observed,answer,journal.recall(actor,observed))
    assert.equal(saved,52)
    journal.close()
    journal=new Journal(file)
    const query={...observed,day:8,message:'还记得我喜欢什么吗？'}
    const recall=journal.recall(actor,query)
    assert.equal(recall.bond,52)
    assert(recall.events.some(story=>story.includes('阿树')))
    assert.equal(recall.places.length,1)
    assert.equal(journal.recall(actor,{...query,branch:'caves'}).places.length,0)
    assert.equal(journal.recall(actor,{...query,day:3}).events.length,0)
    for (const stranger of ['191-881:man','192-880:lin']) {
      const other=journal.recall(stranger,query)
      assert.equal(other.events.length,0)
      assert.equal(other.places.length,0)
      assert.equal(other.bond,50)
    }
    journal.record(actor,observed,answer,journal.recall(actor,observed))
    assert.equal(journal.recall(actor,query).bond,52)
  } finally {
    journal.close()
    rmSync(file,{force:true})
    rmSync(dir,{recursive:true})
  }
})

function pulse(session,extras={}) {
  return {session,mode:'radio',actors:{lin:{hp:.9,food:.7,mind:.8,label:'砍树',mood:'开心',bond:60}},...extras}
}

test('只有当前小队能接收面板输入，暂停会取消旧消息',()=>{
  const bus=new LocalVoice()
  assert.deepEqual(bus.pulse(pulse('11')), {})
  bus.receive({session:'22',action:'text',text:'抢话'})
  assert.deepEqual(bus.pulse(pulse('11')), {})
  bus.receive({session:'11',action:'text',text:'回营地'})
  assert.deepEqual(bus.pulse(pulse('22')), {})
  assert.equal(bus.pulse(pulse('11')).input,'回营地')
  bus.receive({session:'11',action:'text',text:'矿石'})
  bus.receive({session:'11',action:'stop'})
  assert.equal(bus.pulse(pulse('11')).command,'stop')
  assert.deepEqual(bus.pulse(pulse('11')), {})
  bus.receive({session:'11',action:'arbitrary'})
  assert.deepEqual(bus.pulse(pulse('11')), {})
  bus.updated=0
  bus.pulse(pulse('22'))
  assert.equal(bus.channel,'22')
})

test('只朗读已入队者，距离和左右声道始终在有效范围内',()=>{
  const bus=new LocalVoice()
  let frame
  bus.process={stdin:{writable:true,writableLength:0,write(line){frame=JSON.parse(line)}}}
  bus.pulse(pulse('12',{mode:'spatial',interrupt:true,lines:[
    {role:'man',say:'未加入'},
    {role:'lin',say:'在左边',pan:-8,distance:-3}
  ]}))
  assert.equal(frame.interrupt,true)
  assert.deepEqual(frame.lines,[{role:'lin',say:'在左边',pan:-1,distance:0}])
  bus.receive({session:'12',action:'stop'})
  const sent=bus.pulse(pulse('12',{lines:[{role:'lin',say:'旧回复'}]}))
  assert.equal(sent.command,'stop')
  assert.equal(frame.interrupt,true)
  assert.deepEqual(frame.lines,[])
})

test('队友提过的信息不会凭空变成自己的地图坐标',()=>{
  const journal=new Journal(':memory:')
  try {
    const state={...observed,message:'',event:'',partner:'小满说：我看见有矿石',nearby:{}}
    journal.record(actor,state,answer,journal.recall(actor,state))
    const memory=journal.recall(actor,state)
    assert.equal(memory.events.length,1)
    assert(memory.events[0].includes('听见'))
    assert.equal(memory.places.length,0)
  } finally { journal.close() }
})
