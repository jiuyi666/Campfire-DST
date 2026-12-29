import test from 'node:test'
import assert from 'node:assert/strict'
import {availableActions} from '../player.mjs'
import {projects,readJourney,remaining} from '../journey.mjs'
import {outlook} from '../outlook.mjs'
import {routeMessage} from '../orders.mjs'
import {unsupported} from '../conversation.mjs'
import {situation,chatState} from '../reactions.mjs'
import {raidPlans} from '../bosses.mjs'
const example=()=>({role:'man',team:'both',branch:'surface',day:56,season:'summer',phase:'day',message:'',
  bag:{food:4,grass:5,twigs:5,axe:1,pickaxe:1,spear:1,armor_pct:83},freeSlots:6,life:{hunger:78,health:137,temperature:51,spirit:90,options:['explore','rest']},
  campState:{have:['camp','science','lab','rod','chest','pot'],storage:{}},considerDay:true,kitchen:{owned:true},hunt:{traps:3,ready:1,uses:5}})
test('炎热到来前可备草帽和冷火坑，体温危险时不派钓鱼',()=>{
  const s=example()
  const options=availableActions(s),plan=outlook(s,options)
  for(const key of ['strawhat','coolpit'])assert(plan.options.includes(key))
  const hot={...s,pond:{near:true,distance:9},life:{...s.life,temperature:63}}
  assert(!availableActions(hot).includes('fish'))
  assert.equal(routeMessage('小满，帮我造个冷火坑',{man:true}).orders.man.goal,'coolpit')
  assert.equal(routeMessage('小满你快点回血',{man:true}).orders.man.goal,'heal')
})
test('夏季离营要看草帽耐久、柴火和已有的预制冷火，紧急指令不被自主规划打断',()=>{
  const s=example()
  s.campState.have.push('coolpit')
  s.campState.coolFire=6
  s.bag.strawhat=1;s.bag.strawhat_pct=11;s.bag.log=0
  const worn=outlook(s,availableActions(s))
  assert(worn.options.includes('strawhat')&&worn.options.includes('wood'))
  assert.match(worn.stage,/11%/)
  s.bag.strawhat_pct=83
  assert(outlook(s,availableActions(s)).options.includes('coolpack'))
  s.bag.coldfire_kit=1
  assert(!availableActions(s).includes('coolpack'))
  assert.equal(routeMessage('小满，帮我预制一堆冷火带上',{man:true}).orders.man.goal,'coolpack')
  assert.notEqual(routeMessage('小满，先别做冷火',{man:true}).orders.man.goal,'coolpack')
  assert.equal(routeMessage('小满，帮我做个冷火坑',{man:true}).orders.man.goal,'coolpit')
  assert.deepEqual(availableActions({...s,requested:'boards',message:'做20个木板'}),['boards'])
})
test('失去三本后不拿曾经建过的记录冒充可用科技，春天不等封闭兔洞',()=>{
  const s={...example(),season:'autumn',day:72,winterIn:16}
  readJourney(s,{zone:'surface',tech:3,active:true,checked:['researchlab','researchlab2','researchlab4']})
  const fall=projects(s,['hunt','explore'])
  assert(fall.options.includes('magic')&&!fall.options.includes('shadow'))
  assert(!projects({...s,season:'spring'},['hunt','explore'])?.options.includes('magic'))
})
test('听到为四本留好的宝石和燃料，不重复准备，也不视作自己能取走的物品',()=>{
  const s=example()
  readJourney(s,{active:true,zone:'surface',checked:['researchlab4'],team:{role:'lin',job:'shadow',mate:{},prepared:{nightmarefuel:6,purplegem:1,livinglog:3}}})
  assert.equal(remaining(s,'fuelgem'),1)
  assert.equal(remaining(s,'purple'),0)
  assert.equal(remaining(s,'livewood'),0)
  assert.deepEqual(s.journey.team.mate,{})
})
test('明确选择撤退时可以躲开再回到在做项目，日常追问不能覆盖玩家委托',()=>{
  const s={...example(),project:true,review:true,current:'shadow'}
  s.life.enemy='hound'
  assert.deepEqual(availableActions(s),['continue','flee'])
  assert.deepEqual(availableActions({...s,locked:true}),['continue'])
})
test('同伴之间只接上真实上文，夸奖和沮丧时不反向指挥玩家',()=>{
  const s={...example(),requested:'chat',aside:'camp',mate:{name:'林野',said:'火坑搭好了。',near:true},message:'火坑搭好了。',nextSpeaker:true}
  assert.match(situation(s).cue,/林野/)
  const brief=chatState(s,{events:[]})
  assert.equal(brief.said,'火坑搭好了。')
  assert.equal(brief.friend,undefined)
  assert(unsupported('你去帮我捡点草。',s))
  assert(unsupported('行，那以后砍树搬家的活归你。',{...s,aside:undefined,message:'你俩辛苦了'}))
  assert(unsupported('别想多，按自己节奏来。',{...s,aside:undefined,message:'我是不是拖累你们了'}))
  assert(unsupported('去火坑边恢复火把耐久。',s))
})
test('双子为两个单独战果，冷却时跳过，普通询问不会强制开战',()=>{
  assert.equal(routeMessage('林野去挑战双子魔眼',{lin:true}).orders.lin.twins,true)
  const j={active:true,known:['terrarium'],ids:[],verifiedBosses:['eyeofterror','twinofterror1']}
  assert.deepEqual(raidPlans(j),['twinofterror2'])
  assert.deepEqual(raidPlans({...j,orbCooling:true}),[])
  assert.equal(routeMessage('双子魔眼怎么打',{lin:true}).orders.lin.goal,'chat')
})
