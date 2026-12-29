import {test} from 'node:test'
import assert from 'node:assert/strict'
import {readPlans,routesFor,routeCue} from '../routes.mjs'
import {availableActions} from '../player.mjs'
import {readJourney} from '../journey.mjs'
function scenario(goal='shadow'){
  const s={role:'lin',team:'both',branch:'surface',review:true,project:true,current:goal,season:'autumn',winterIn:13,
    life:{health:140,hunger:90,temperature:22,spirit:47},campState:{have:['camp','magic','lab']},
    bag:{spear:1,armor_pct:65},message:''}
  readJourney(s,{active:true,zone:'surface',checked:['researchlab4'],nearby:['nightmare','living','den'],known:['evil','grave','weed'],
    pursuit:{goal,age:160,idle:108,waiting:'上条路走不通',canDescend:true,readyToFight:true,previous:'graves'},
    unfinished:{goal:'magic',missing:'rabbit',short:2,age:98}})
  return s
}
test('计划只允许根据真实所见改走法，不替换委托',()=>{
  const s=scenario()
  assert.equal(s.journey.unfinished,undefined)
  assert.deepEqual(availableActions(s),['continue'])
  assert.deepEqual(Object.keys(routesFor(s)).sort(),['flowers','graves','living','nightmare','weeds'])
  s.routes=routesFor(s)
  assert.match(routeCue(s),/换个地点/)
  s.journey.nearby=[]
  s.journey.known=['nightmare']
  assert.equal(routesFor(s),undefined)
  s.journey.known=['grave']
  s.life.health=53
  assert.equal(routesFor(s),undefined)
})
test('已有材料、入冬与队员状态共同限制燃料远征',()=>{
  const s=scenario()
  s.bag.livinglog=3
  s.bag.purplegem=1
  assert.deepEqual(Object.keys(routesFor(s)).sort(),['flowers','nightmare','ruinsFuel'])
  s.winterIn=1
  assert(!routesFor(s).ruinsFuel)
  s.season='winter'
  assert(!routesFor(s).ruinsFuel)
  s.life.dark=true
  assert.deepEqual(Object.keys(routesFor(s)),['flowers'])
  s.bag.nightmarefuel=7
  assert.equal(routesFor(s),undefined)
})
test('旧目标在同伴建成、五天后和养老时让位',()=>{
  const j={active:true,checked:['researchlab4']}
  const unfinished={goal:'shadow',missing:'livinglog',short:1,age:120,reason:'home',via:'graves'}
  readPlans(j,{unfinished})
  assert.equal(j.unfinished.goal,'shadow')
  assert.match(routeCue({journey:j}),/可能已经变了/)
  for(const condition of [{active:true,checked:['researchlab3']},{active:false,checked:[]},{active:true,checked:[],age:2500}]){
    readPlans(condition,{unfinished:{...unfinished,age:condition.age||120}})
    assert(!condition.unfinished)
  }
})
test('蜘蛛路线只在实际目标符合时出现，紧急求生和主动聊天优先',()=>{
  const s=scenario('silk')
  assert.deepEqual(Object.keys(routesFor(s)).sort(),['huntSpider','lureSpider','silkWeed'])
  for(const c of [{message:'你怎么样？'},{review:false},{emergency:true},{current:'hunt'}]){
    assert.equal(routesFor({...s,...c}),undefined)
  }
  s.bag.armor_pct=22
  assert.deepEqual(Object.keys(routesFor(s)),['silkWeed'])
})
