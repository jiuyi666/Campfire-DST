import assert from 'node:assert/strict'
import test from 'node:test'
import {availableActions} from '../player.mjs'
import {projects,readJourney} from '../journey.mjs'
import {raidPlans} from '../bosses.mjs'

const game=()=>({role:'lin',team:'lin',branch:'surface',phase:'day',day:51,considerDay:true,season:'spring',summerIn:4,
  life:{health:140,hunger:99,spirit:91,temperature:33,wet:20,enemy:'',dark:false,options:[]},
  bag:{spear:1,armor_pct:83,food:2,lantern:1,grass:6,twigs:8,heatrock:1},nearby:{ice:0},freeSlots:4,
  campState:{have:['camp','science','lab','magic','shadow','chest','pot'],storage:{}},
  journey:{active:true,tech:4,items:0,zone:'surface',nearby:[],ids:[],inSight:[],verifiedBosses:[],known:['down'],
    checked:['researchlab','researchlab2','researchlab4','researchlab3'],travel:{light:184,spare:162,food:146,rations:true,repairPieces:7}}})
test('准备过夏时模型可以按实际物资下洞，饥饿和队友委托优先',()=>{
  const s=game(),choose=o=>projects(o,availableActions(o))
  const plan=choose(s)
  assert(plan.options.includes('descend'))
  assert.match(plan.stage,/还差7片/)
  assert(plan.options.includes('coolpit'))
  s.life.hunger=32
  assert(!choose(s)?.options.includes('descend'))
  s.life.hunger=95
  s.journey.travel.companion={directed:true,food:102}
  assert(!choose(s)?.stage.includes('趁凉快进洞'))
  s.life.temperature=61
  assert(!choose(s)?.options.includes('descend'))
})
test('准备雪球机须有物资或已知来源与战备，已接委托不被自动计划替代',()=>{
  const s=game()
  s.campState.storage={ice:15}
  assert(!availableActions(s).includes('flinger'))
  s.journey.known.push('chess')
  assert(availableActions(s).includes('flinger'))
  s.bag.armor_pct=10
  assert(!availableActions(s).includes('flinger'))
  s.campState.storage.gears=2
  assert(availableActions(s).includes('flinger'))
  assert(!availableActions(s).includes('fridge'))
  s.season='winter'
  s.campState.storage.ice=9
  s.land='西北有冰矿区'
  assert(availableActions(s).includes('flinger'))
  s.message='去砍二十块木板'
  s.requested='boards'
  assert(!projects(s,['flinger','food']))
})
test('旧的五条无效线索不会盖住眼前的目标，不消耗不够用的海战装备',()=>{
  const s=game(),j=s.journey
  Object.assign(j,{ids:['klaus','antlion','deerclops','minotaur','toadstool','crabking','dragonfly'],inSight:['leif']})
  assert.deepEqual(raidPlans(j,s),['leif','dragonfly'])
  s.bag.voidcloth_boomerang_uses=260
  assert(raidPlans(j,s).includes('crabking'))
  s.bag.voidcloth_boomerang_uses=34
  j.team={box:{horrorfuel:16,voidcloth:8}}
  assert(!raidPlans(j,s).includes('crabking'))
  j.known.push('shadowforge')
  assert(raidPlans(j,s).includes('crabking'))
  j.verifiedBosses.push('leif')
  s.cooldown=['raid_dragonfly']
  assert.deepEqual(raidPlans(j,s),['crabking'])
})
test('修理线索按碎片显示，不能当成完整五本或已经做出的装备',()=>{
  const s=game()
  readJourney(s,{active:true,zone:'surface',travel:{repairPieces:120,pickUses:5,light:230}})
  assert.equal(s.journey.travel.repairPieces,36)
  assert.equal(s.journey.travel.pickUses,5)
  assert.equal(s.journey.travel.remembered,false)
  assert.equal(s.journey.items,0)
  assert(!s.journey.checked.includes('ancient_altar'))
})

test('主动开双子前确认过夜装备和两人状态，已经出现在眼前的敌人不能从视野消失',()=>{
  const s=game(),j=s.journey
  s.season='winter'
  j.verifiedBosses=['eyeofterror']
  j.known=['terrarium']
  const twin=()=>raidPlans(j,s).includes('twinofterror1')
  assert(!twin())
  Object.assign(s.bag,{spear_uses:189,armorwood:1})
  assert(twin())
  j.travel.companion={food:78,stone:true}
  assert(!twin())
  j.inSight=['twinofterror1']
  assert(twin())
  j.inSight=[]
  j.travel.companion={food:112,stone:true}
  assert(twin())
  s.life.spirit=21
  assert(!twin())
})
