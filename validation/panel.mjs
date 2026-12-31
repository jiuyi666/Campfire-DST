// Start the real Windows panel off-screen. Interact through the standard frame pipe and
// application controls. No microphone or speakers are used.
import {inventoryRows} from '../inventory.mjs'
import {spawn} from 'node:child_process'
import {createInterface} from 'node:readline'
import {once} from 'node:events'
import {fileURLToPath} from 'node:url'
import assert from 'node:assert/strict'
import {setTimeout as delay} from 'node:timers/promises'
const root=fileURLToPath(new URL('../',import.meta.url))
const exe=process.argv.includes('--windows-voice')?'CampfireVoiceWindows.exe':'CampfireVoice.exe'
const panel=spawn(root+'runtime/'+exe,['--check-panel'],{cwd:root,windowsHide:true,stdio:['pipe','pipe','pipe']})
const closed=once(panel,'close')
const rows=[],errors=[]
createInterface({input:panel.stdout}).on('line',l=>{try{rows.push(JSON.parse(l))}catch{errors.push(l)}})
createInterface({input:panel.stderr}).on('line',l=>errors.push(l))
function send(frame){panel.stdin.write(JSON.stringify(frame)+'\n')}
try{
  const actor={inventory:inventoryRows({food:2,berries:2,armor_pct:96,axe:1,axe_uses:16}),snacks:2,progress:'制木板 4/20',hp:1,food:.75,mind:.95,label:'准备出发',aim:'去东边找金矿',mood:'好奇',bond:55}
  for(const [who,actors] of [['lin',{}],['man',{lin:actor}],['both',{man:actor}],['text',{lin:actor,man:actor}]]){
    const mark=rows.length
    send({session:'123-99',mode:'mute',actors,lines:[],probe:who})
    for(let n=0;n<150&&mark===rows.length&&panel.exitCode===null;n++)await delay(50)
    const r=rows[mark]
    assert.equal(r?.action,who,JSON.stringify(errors))
    assert.equal(r.session,'123-99')
    if (who==='text')assert.equal(r.text,'小满和林野，你们定个计划吧')
    console.log('PASS panel',who)
  }
  const at=rows.length
  send({session:'123-99',mode:'mute',actors:{lin:actor},lines:[],provider:'本机服务',probe:'settings'})
  for(let n=0;n<100&&rows.length===at;n++)await delay(50)
  assert.deepEqual(rows[at],{action:'settings'})
  console.log('PASS panel settings')
  for(const [probe,actors,role,count,summary] of [
    ['bagLin',{lin:actor,man:actor},'lin',3,'制木板 4/20'],
    ['bagUpdate',{lin:{...actor,progress:'制木板 5/20',inventory:inventoryRows({pigskin:2})}},'lin',1,'制木板 5/20'],
    ['bagMan',{man:actor},'man',3,'制木板 4/20'],
    ['bagUpdate',{},'',0,'']
  ]){
    const mark=rows.length
    send({session:'123-99',mode:'mute',actors,lines:[],probe})
    for(let n=0;n<130&&mark===rows.length&&panel.exitCode===null;n++)await delay(50)
    const r=rows[mark]
    assert.equal(r?.action,probe,JSON.stringify(errors))
    assert.equal(r.open,!!role)
    assert.equal(r.role,role)
    assert.equal(r.count,count)
    assert.equal(r.summary,summary)
    if(count===1)assert.equal(r.first,'猪皮')
    console.log('PASS panel',probe,role||'closed',count,summary)
  }
}finally{
  if(panel.stdin.writable)panel.stdin.end('{"kind":"exit"}\n')
  const stop=setTimeout(()=>panel.kill(),5000)
  await closed
  clearTimeout(stop)
  if(errors.length)console.log('Panel diagnostics',errors.slice(0,3))
  assert.equal(panel.exitCode,0)
}
