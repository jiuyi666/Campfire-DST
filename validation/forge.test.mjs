import {test} from 'node:test'
import assert from 'node:assert/strict'
import {readJourney,projects,remaining} from '../journey.mjs'
import {availableActions} from '../player.mjs'
function crew(extra=[],opts={}) {
  const s={role:'man',team:'both',branch:'caves',season:'autumn',phase:'night',message:'',life:{health:130,hunger:105,temperature:17,dark:false},
    bag:{lantern:1,lantern_pct:68,spear:1,armor_pct:83,food:3},mate:{role:'lin',job:'explore'}}
  readJourney(s,{active:true,zone:'caves',checked:['researchlab','researchlab2','researchlab4','researchlab3',...extra],
    nearby:['gems','jungle','moss'],known:['up'],inSight:[],verifiedBosses:[],travel:{light:400,back:123,spare:75,food:164},...opts})
  return s
}
const plan=s=>projects(s,availableActions(s))?.options??[]
test('两人下洞时一人找站，另一人可开采亲眼见到的雕像',()=>{
  const s=crew()
  assert(plan(s).includes('ancient'))
  s.mate.job='ancient'
  assert(plan(s).includes('thule'))
  assert(!plan(s).includes('ancient'))
})
test('远古装备按队伍可调配的实物数量选，未在同层的材料不充数',()=>{
  const s=crew(['ancient_altar'],{team:{role:'lin',mate:{thulecite:2,nightmarefuel:2},prepared:{livinglog:3},job:'shadow'}})
  Object.assign(s.bag,{thulecite:2,nightmarefuel:2})
  assert(plan(s).includes('crown'))
  assert(!plan(s).includes('mail'))
  assert(!plan(s).includes('club'))
  s.bag.livinglog=3
  assert(plan(s).includes('club'))
  s.bag.thulecite=4
  assert(plan(s).includes('mail'))
})
test('棒子还缺活木时可返程，不重复制作已有两件装备',()=>{
  const s=crew(['ancient_altar','ruinshat','armorruins'],{items:2})
  assert.deepEqual(plan(s),['ascend'])
  s.bag.livinglog=3
  s.bag.nightmarefuel=4
  s.bag.thulecite=4
  assert(plan(s).includes('club'))
})
test('新到入口可以找灯油，深入以后不能拿原料的估算值冒险',()=>{
  const s=crew()
  s.journey.travel={light:75,spare:300,back:49}
  assert(plan(s).includes('ancient'))
  s.journey.travel.back=158
  assert.deepEqual(plan(s),['ascend'])
  s.message='等我一下';s.requested='stay'
  assert.deepEqual(availableActions(s),['stay'])
  assert.equal(projects(s,availableActions(s)),undefined)
})

function backHome(box={},extra={}){
  const s={role:'lin',team:'lin',branch:'surface',phase:'day',season:'autumn',day:14,winterIn:7,
    considerDay:false,current:'idle',freeSlots:5,life:{health:154,hunger:102,temperature:22,dark:false,options:['home','explore']},
    bag:{food:3,grass:6,twigs:8,log:3,armor_pct:76,lantern:1,lantern_pct:15,spear:1,heatrock:1},
    campState:{ours:true,have:['science','lab','chest','pot','camp','magic','shadow','rod']},stock:{minutes:20}}
  readJourney(s,{active:true,zone:'surface',tech:5,checked:['researchlab','researchlab2','researchlab4','researchlab3','ancient_altar'],
    known:['down'],team:{box},...extra})
  return s
}
test('回营存入四矿十九燃料后优先提示取料做皇冠，不把前往地底当成唯一目的',()=>{
  const s=backHome({thulecite:4,nightmarefuel:19})
  assert.equal(remaining(s,'thule'),0)
  assert(plan(s).includes('crown'))
  assert(!plan(s).some(x=>['descend','mail','club'].includes(x)))
  s.journey.team.box.thulecite=3
  s.journey.team.box.thulecite_pieces=5
  assert.equal(remaining(s,'thule'),1)
  assert(!plan(s).includes('crown'))
  s.journey.team.box.thulecite_pieces=6
  assert.equal(remaining(s,'thule'),0)
  assert(plan(s).includes('crown'))
})
test('冷却、缺暖石、满箱又满包时先解决眼前问题；别跨层把箱子算两遍',()=>{
  const s=backHome({thulecite:6,nightmarefuel:19,livinglog:3})
  assert(['crown','mail','club'].every(k=>plan(s).includes(k)))
  s.journey.returnedUntil=190
  assert(!plan(s).includes('crown'))
  s.journey.returnedUntil=0
  s.season='winter';s.bag.heatrock=0
  assert(!plan(s).includes('crown'))
  s.bag.heatrock=1
  s.freeSlots=0;s.campState.expand=true
  assert(!projects(s,['chest','food','explore'])?.options?.includes('crown'))
  assert(projects(s,['chest','food','explore']).options.includes('chest'))
  readJourney(s,{active:true,zone:'caves',team:{box:{thulecite:17}}})
  assert(!s.journey.team)
})
test('有四矿四燃料就能先收手做皇冠，不用继续漫无目的采集',()=>{
  const s=crew(['ancient_altar'])
  Object.assign(s.bag,{thulecite:4,nightmarefuel:4})
  assert(plan(s).includes('crown'))
  assert(!plan(s).includes('thule'))
  assert.equal(remaining(s,'thule'),0)
  assert(!plan(s).includes('fuelgem'))
  s.journey.checked.push('ruinshat')
  assert.equal(remaining(s,'thule'),2)
})

test('冬季集合前对照两份行囊，队友满包又缺粮就先备饭，收到明确委托照常接',()=>{
  const s=backHome({thulecite:4,nightmarefuel:19})
  s.team='both';s.mate={role:'man',slots:0,job:'hunt'};s.season='winter'
  const travel={food:135,light:270,spare:225,rations:true,remembered:true,companion:{slots:0,stone:true,food:58,light:24,spare:75,rations:false}}
  const record={active:true,checked:s.journey.checked,zone:'surface',tech:5,known:['down'],team:{role:'man',box:s.journey.team.box},travel}
  readJourney(s,record)
  const p=projects(s,['food','stew','cache','wood','explore'])
  assert(p.options.includes('stew')&&p.options.includes('cache'))
  assert(!p.options.includes('crown')&&!p.options.includes('descend'))
  assert(p.stage.includes('58'))
  Object.assign(travel.companion,{rations:true,food:140,slots:3})
  readJourney(s,record)
  assert(plan(s).includes('crown'))
  s.message='先去弄二十金';s.requested='gold'
  assert.equal(projects(s,availableActions(s)),undefined)
})

test('队友没有提灯但已采到两颗荧光果，可以先回地面做灯',()=>{
  const s=crew([],{travel:{light:133,back:42,spare:100,food:142,rations:true}})
  delete s.bag.lantern
  delete s.bag.lantern_pct
  s.bag.lightbulb=2
  assert.deepEqual(plan(s),['lantern','ascend'])
  s.bag.lightbulb=1
  assert.notDeepEqual(plan(s),['lantern','ascend'])
})

function springCamp(items,done=[]){
  const s={role:'lin',team:'lin',branch:'surface',season:'spring',phase:'day',day:48,message:'',considerDay:true,
    life:{health:150,hunger:92,temperature:26,spirit:72,dark:false,options:['home','eat']},stock:{minutes:17},
    bag:{lantern:1,lantern_pct:53,spear:1,armor_pct:76,food:3,twigs:6,grass:8,...items},freeSlots:3,
    campState:{have:['science','lab','camp','pot','magic','shadow','rod','chest'],storage:{}},nearby:{},hunt:{}}
  readJourney(s,{active:true,zone:'surface',checked:['researchlab','researchlab2','researchlab4','researchlab3',...done],
    nearby:[],known:['sink'],inSight:[],verifiedBosses:[],travel:{light:210,spare:132,food:147,rations:true,remembered:true}})
  return s
}
test('装备条件缺失不是无条件许可，避免第 41 天反复做同一顶头盔',()=>{
  for(const items of [{},{footballhat:1},{footballhat:1,pigskin:1},{ruinshat:1,pigskin:4}]){
    const options=plan(springCamp(items))
    assert(!options.includes('football'))
    assert(options.includes('descend'))
  }
  assert(plan(springCamp({pigskin:1})).includes('football'))
})
test('修过的祭坛有路可循，带三块铥矿和四燃料时可以选定一件装备再下洞补最后一块',()=>{
  const s=springCamp({thulecite:3,nightmarefuel:4},['ancient_altar'])
  const p=projects(s,availableActions(s))
  assert(p.options.includes('crown'))
  assert(!p.options.includes('mail'))
  assert(!p.options.includes('club'))
  assert.match(p.projects.crown,/补1块铥矿/)
  assert(!plan({...s,life:{...s.life,hunger:15}}).includes('crown'))
  assert(!plan({...s,life:{...s.life,enemy:'hound'}}).includes('crown'))
  const next=springCamp({thulecite:4,nightmarefuel:4,livinglog:3},['ancient_altar','ruinshat'])
  assert(plan(next).includes('club'))
  assert(!plan(next).includes('crown'))
  const last=springCamp({thulecite:4,nightmarefuel:4},['ancient_altar','ruinshat','ruins_bat'])
  assert(plan(last).includes('mail'))
})
