// One local verification run. Servers use their own test storage and loopback ports.
import {spawn} from 'node:child_process'
import {once} from 'node:events'
import {fileURLToPath} from 'node:url'
import {join} from 'node:path'
import {createWriteStream,readFileSync} from 'node:fs'
const root=fileURLToPath(new URL('../',import.meta.url))
const id=process.env.CF_PASS||String(Date.now())
if(!/^[a-z0-9]+$/.test(id))throw new Error('Use a short alphanumeric pass name')
if(process.env.CAMPFIRE_QA!=='1')throw Error('Start the local QA service and set CAMPFIRE_QA=1')
const lanes=[
  ['hud','frozenfire','winterbox','bulbkit','warmkit','twobenches','gates','gecko','chainore','kinggold','mineonly','plainstew','mealspace','pondtrail','catchshare','embers','flinger','surfmeal','cooltrail','summerkit','trailmeal','helmetduty','shareharvest','fieldtrap','warmrescue','saferation','watchnight','duolamp','tripmeal','lifelight','newstock','newlamp','amulettable','oldcall','greensnack','torchsupply','handspace','travelspace','forgepack','nursery','giantpath','giantfire','torchheat','webescape','webcorner','stockcamp','rainwalk','lowfire','litaxe','raftturn','raftload','raftsink','boneday','input','roster','ghost','light','lightmeter','campmind','hearth','lantern','branches','activity','shadows','lastbunny','guardmind','patcharmor','mindrest','choosepath','returnplan','shadowfuel','seaswap','cold','lend','aid','feedfull','allyheal','carryore','fallen','greenrelief','hotmeal','springpot','springveg','wintermeal','wintercache','iceway','winterweb','sharepot','ration','kitchenstock','lastbite','stores','expandpack','packstone','giantbreak','cavemeal','sharebulb','gatewinter','stocklock','cachepause','foodresume','reserves','duskreturn','bedroll','redress','cavearmor','nightpair','shorttorch','heatfish','sunstroke','packraid','healing','fishsticks','ice','hunt','replace','fish','fishmeal','garden','gardenhoe'],
  ['existing','lunarcage','icehole','lunar','shadowboard','chessfight','forestduel','bones','guide','sparespear','seasupply','longtrip','sidearm','firesiege','saveplace','gemsource','tasks','joint','orders','sequence','amend','assist','split','rescuecrew','rescuepack','webrescue','banter','reforge','preserve','fridge','boards','gold','house','effigy','lion','fallback','meals','wildmeal','sleepmeal','elephant','birdfeed','pies','trailmix','outfit','arcane','kitchen','charcoal','duel','herd','withdraw']
]
const laneBase=Number(process.env.CF_LANE_BASE||0)
if(!Number.isInteger(laneBase)||laneBase<0||laneBase>4)throw Error('invalid lane base')
const report=createWriteStream(join(root,'runtime','regression-'+id+'.log'))
const summarize=(...args)=>{console.log(...args);report.write(args.join(' ')+'\n')}
let failures=0
let count=0
async function run(suite,lane) {
  const tag=suite+id
  const path=join(root,'runtime','run-'+tag+'.log')
  const log=createWriteStream(path)
  const p=spawn(process.execPath,['--no-warnings','validation/field.mjs',suite],
    {cwd:root,windowsHide:true,stdio:['ignore','pipe','pipe'],env:{...process.env,CF_LANE:String(lane),CF_RUN:tag}})
  for(const pipe of [p.stdout,p.stderr])pipe.pipe(log,{end:false})
  const [code]=await once(p,'close')
  await new Promise(resolve=>log.end(resolve))
  const text=readFileSync(path,'utf8')
  const passed=code===0&&text.includes('PASS field '+suite)
  failures+=Number(!passed)
  count++
  summarize(passed?'PASS':'FAIL',tag,'checks',text.split(/\r?\n/).filter(l=>l.startsWith('PASS ')).length,
    passed?'':text.match(/^(?:Error|AssertionError).*$/m)?.[0].slice(0,110)??'see run log')
}
const selected=process.argv.slice(2)
if(selected.length&&!selected.every(name=>lanes.flat().includes(name)))throw Error('Unknown suite')
const workers=process.env.CF_SERIAL==='1'?[lanes.flat()]:lanes
await Promise.all(workers.map(async (suites,lane)=>{
  for(const suite of suites)if(!selected.length||selected.includes(suite))await run(suite,lane+laneBase)
}))
summarize('TOTAL',count,'ok',count-failures,'failed',failures)
report.end()
process.exitCode=failures?1:0
