import {test} from 'node:test'
import assert from 'node:assert/strict'
import {availableActions} from '../player.mjs'
import {readJourney,projects} from '../journey.mjs'
import {routesFor} from '../routes.mjs'
function state(){
  const s={branch:'caves',team:'lin',role:'lin',message:'',phase:'night',season:'autumn',day:16,winterIn:5,
    bag:{lantern:1,food:1,livinglog:3,purplegem:1,nightmarefuel:7,spear:1,armor_pct:42},
    life:{health:150,hunger:52,temperature:6,options:['home','wood','gold','explore','eat','rest']}}
  readJourney(s,{active:true,zone:'caves',tech:3,checked:['researchlab','researchlab2','researchlab4'],known:['up'],
    travel:{food:62,light:145,spare:150,rations:false}})
  return s
}
test('四本材料齐时即使在冷洞饥饿也能明确选择洞口返回',()=>{
  const s=state()
  const legal=availableActions(s)
  assert(legal.includes('ascend'))
  assert(!legal.some(k=>['home','wood','gold','rest'].includes(k)))
  assert.deepEqual(projects(s,legal).options,['ascend'])
  s.review=true;s.current='ascend'
  assert.deepEqual(availableActions(s),['continue'])
})
test('优先使用提灯实有余量，备用草枝不会造成虚假的远征时间',()=>{
  const s=state()
  s.journey.checked.push('researchlab3')
  s.journey.travel.light=58
  s.journey.travel.spare=400
  assert.deepEqual(projects(s,availableActions(s)).options,['ascend'])
  s.message='原地等我';s.requested='stay'
  assert.deepEqual(availableActions(s),['stay'])
  assert(!projects(s,['stay']))
})
test('普通脚印不足以让同伴为了座狼错过整段备冬期',()=>{
  const s=state()
  s.journey.zone=s.branch='surface';s.journey.known=['tracks'];s.journey.checked.push('researchlab3')
  s.phase='day';s.life.temperature=20;s.life.hunger=112;s.bag.heatrock=1;s.bag.food=4;s.bag.armor_pct=89
  s.campState={have:['camp','lab','science','magic','pot','rod','chest','shadow']}
  assert(!projects(s,['food','wood','hunt']).options.includes('raid_warg'))
  s.winterIn=12
  assert(projects(s,['food','wood']).options.includes('raid_warg'))
  s.journey.huntCooling=true
  assert(!projects(s,['food','wood']).options.includes('raid_warg'))
})
test('找紫宝石久无进展可换主教或洞里雕像，受伤后移除危险选项',()=>{
  const s=state()
  s.journey.zone=s.branch='surface';s.life.hunger=90;s.life.temperature=20;s.winterIn=13
  s.campState={have:['magic']};s.bag.armor_pct=70;delete s.bag.purplegem
  s.current='shadow';s.review=true;s.journey.known=['bishop']
  s.journey.pursuit={goal:'shadow',idle:156,canDescend:true}
  assert.deepEqual(Object.keys(routesFor(s)).sort(),['bishop','ruinsGems'])
  s.life.health=72
  assert.equal(routesFor(s),undefined)
})
