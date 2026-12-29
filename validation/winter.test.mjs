import {test} from 'node:test'
import assert from 'node:assert/strict'
import {routeMessage} from '../orders.mjs'
import {availableActions,readScene} from '../player.mjs'
import {springGarden,winterKitchen} from '../outlook.mjs'
import {unsupported,utterance} from '../conversation.mjs'
import {projects} from '../journey.mjs'
const order=t=>Object.values(routeMessage(t,{lin:true,man:true},'').orders)[0]
function ready(){
  const s={role:'lin',team:'both',branch:'surface',day:12,season:'autumn',phase:'day',message:'',current:'idle',
    bag:{grass:5,twigs:5,log:5,food:4,spear:1,armor_pct:87,heatrock:1},nearby:{food:0,twigs:2,grass:3},
    life:{health:155,hunger:115,temperature:23,options:['home','explore']}}
  readScene(s,{role:'lin',team:'both',winterIn:8,considerDay:true,freeSlots:7,
    campState:{have:['science','lab','camp','rod','pot','chest','magic'],ours:true,storage:{cutgrass:2,log:4}},
    journey:{active:true,zone:'surface',checked:['researchlab','researchlab2','researchlab4','researchlab3']}})
  return s
}
test('过冬储备和近岸探路可以点名，普通采草及询问仍分开处理',()=>{
  assert.equal(order('小满帮我囤点过冬的草和树枝').goal,'winterstock')
  assert.equal(order('小满，先去采草').goal,'grass')
  assert.equal(order('林野，给自己做把雨伞').goal,'umbrella')
  const d=order('小满，等天亮再出海探路')
  assert.equal(d.goal,'sail');assert(d.dawn)
  assert.equal(order('小满，你会不会出海探路？').goal,'chat')
})
test('只有同伴公用箱缺物资时，才提出一次能实际存入的冬储计划',()=>{
  const s=ready()
  assert(projects(s,availableActions(s)).options.includes('winterstock'))
  s.campState.storage={cutgrass:18,twigs:12,log:8}
  assert(!availableActions(s).includes('winterstock'))
  s.campState.storage={}
  s.mate={role:'man',job:'winterstock'}
  assert(!availableActions(s).includes('winterstock'))
  s.mate=undefined;s.campState.ours=false
  assert(!availableActions(s).includes('winterstock'))
})
test('从同一队伍获悉临近开战时，模型有会合和留守选项，明确委托优先',()=>{
  const s=ready()
  s.review=true;s.current='wood';s.mate={role:'man',job:'raid',boss:'eyeofterror'}
  s.journey.invite={id:'eyeofterror',phase:'night',dist:89}
  assert.deepEqual(projects(s,availableActions(s)).options,['raid_eyeofterror','continue'])
  s.locked=true
  assert(!projects(s,['continue']))
  s.locked=false;s.mate.boss='klaus'
  assert(!projects(s,['continue']))
})
test('雨伞候选取决于季节、实际湿度和可用材料',()=>{
  const s=ready()
  s.season='spring';s.life.wet=18;s.bag.pigskin=1;s.campState.storage.silk=2
  assert(availableActions(s).includes('umbrella'))
  s.bag.umbrella=1
  assert(!availableActions(s).includes('umbrella'))
})

test('移栽只说当下实际要做的事，不把松果当树苗，不让玩家来补工作',()=>{
  const s={role:'man',canSpeak:true,message:'搬三棵树苗回来',requested:'nursery',qty:3}
  const line='三棵树苗是吧，我找带松果的那种，长出来快。'
  assert(unsupported(line,s))
  const reply=utterance('91211-211:man',s,{action:'nursery',say:line})
  assert(reply.includes('树苗')&&!reply.includes('松果'))
  assert(unsupported('我去挖五棵树苗。',s))
  assert(!unsupported('我带着铲子去挖三棵树苗。',s))
  assert(unsupported('你帮我留意燧石。',{...s,requested:'boards'}))
  assert(unsupported('先烤小肉，快撑不住了。',{bag:{},life:{hunger:0}}))
  assert(!unsupported('先烤小肉，快撑不住了。',{bag:{smallmeat:1},life:{hunger:0}}))
})

test('冬天有热石和陷阱时为下一餐备冰，搭档去挖冰的情况下就地收兔',()=>{
  const s=ready()
  Object.assign(s,{season:'winter',kitchen:{owned:true,available:true},land:'冰矿区',hunt:{ready:2},stock:{light:140},role:'man'})
  const actions=['hunt','ice','food','explore','descend','wood']
  assert(winterKitchen(s,actions).options.includes('ice'))
  s.mate={job:'ice'};s.life.hunger=72
  const other=winterKitchen(s,actions)
  assert(other.options.includes('hunt')&&!other.options.includes('ice'))
  s.mate=undefined;s.campState.storage.ice=12
  assert(!winterKitchen(s,actions).options.includes('ice'))
  s.message='我现在要你造块板'
  assert(!winterKitchen(s,actions))
  s.message='';s.life.hunger=17
  assert(!winterKitchen(s,actions))
})

test('已结束的首领战不再应邀开第二场，明确重打指令照常接',()=>{
  const s=ready()
  s.review=true;s.current='wood';s.mate={role:'man',job:'raid',boss:'eyeofterror'}
  s.journey.invite={id:'eyeofterror',phase:'combat',dist:70}
  s.journey.verifiedBosses=['eyeofterror']
  assert(!projects(s,['continue'])?.options?.includes('raid_eyeofterror'))
  const boss=order('林野，帮我再打一次恐怖之眼')
  assert.equal(boss.goal,'raid')
  assert.equal(boss.boss,'eyeofterror')
})

test('入春兔洞封了，有种子时模型可以主动种菜，成熟时收菜，不抢玩家指令',()=>{
  const s=ready()
  s.season='spring';s.summerIn=12;s.day=38
  s.garden={allowed:true,busy:false,stored:4,seeds:0}
  const plan=springGarden(s,availableActions(s))
  assert(plan.options.includes('garden')&&plan.stage.includes('4颗种子'))
  s.message='小满去找20块金子'
  assert(!springGarden(s,['garden','food']))
  s.message='';s.garden.stored=0;s.garden.ripe=3
  assert(springGarden(s,['garden','food']).stage.includes('3株'))
  s.mate={role:'lin',job:'garden'}
  assert(!springGarden(s,['garden','food']))
})

test('队伍已有六丝时优先制作三本，不再拿库存凑采集数字',()=>{
  const s=ready()
  s.campState.have=s.campState.have.filter(x=>x!=='magic')
  s.journey.checked=['researchlab','researchlab2']
  s.journey.team={box:{silk:5},mate:{silk:1},prepared:{}}
  s.life.hunger=100
  const p=projects(s,availableActions(s))
  assert(p.options.includes('magic'))
  assert(!p.options.includes('silk')&&!p.options.includes('fish'))
  s.message='我需要一把钓鱼竿'
  assert(!projects(s,['fish']))
})

test('白天开的盒子留到傍晚再择机回去，单人也有赴约选项，追问不会启动战斗',()=>{
  const s=ready()
  s.team='lin';s.role='lin';s.mate=undefined;s.phase='dusk';s.considerDay=false
  s.journey.orbReserved='eyeofterror';s.journey.invite={id:'eyeofterror',phase:'watch',dist:74}
  const plan=projects(s,availableActions(s))
  assert(plan.options.includes('raid_eyeofterror')&&plan.options.includes('home'))
  s.locked=true;s.review=true
  assert(!projects(s,['continue']))
  s.locked=false;s.review=false;s.message='这个盒子能干什么';s.requested='chat'
  assert(!projects(s,['continue']))
  s.message='';s.requested='';s.journey.verifiedBosses=['eyeofterror']
  assert(!projects(s,availableActions(s))?.options.includes('raid_eyeofterror'))
})
