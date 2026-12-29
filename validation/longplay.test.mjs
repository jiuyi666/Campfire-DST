import {test} from 'node:test'
import assert from 'node:assert/strict'
import {routeMessage} from '../orders.mjs'
import {readJourney,projects,remaining} from '../journey.mjs'
import {moveInfo,availableActions} from '../player.mjs'
import {report} from '../reports.mjs'
const both=q=>routeMessage(q,{lin:true,man:true}).orders
test('带着数量追问进度、问省料配方，不会把当前订单从头再开',()=>{
  for(const query of ['小满，你怎么还没做好那二十块木板呀','小满，那10碗肉汤还没煮完吗','小满，下一单是什么','小满，这20块金子还得等多久'])assert.equal(both(query).man.goal,'status',query)
  for(const query of ['小满，你做肉汤的时候会用怪物肉吗','小满肉丸里可以加素菜吗'])assert.equal(both(query).man.goal,'recipe',query)
  assert.equal(both('小满帮我用怪物肉做十份肉丸').man.goal,'meatballs')
})
test('分辨谁去救人，事后追问和拒绝都不派救援',()=>{
  for(const query of ['小满，去把林野救起来','小满，林野倒了，你去救一下他','小满去救一下林野']) {
    const orders=both(query)
    assert.deepEqual(Object.keys(orders),['man'],query)
    assert.equal(orders.man.goal,'rescuecrew')
  }
  assert.equal(both('林野，咱们要怎么救小满呀').lin.goal,'chat')
  assert.equal(both('林野别去救小满了，你过来').lin.goal,'escort')
  assert.equal(both('林野，救我').lin.goal,'rescue')
})
test('连续订单单独保留数量和去处，制斧头等子步骤由角色完成',()=>{
  const o=both('小满，等你做好20个木板，再去弄20个金子放篝火旁的箱子里').man
  assert.deepEqual([o.goal,o.qty,o.destination],['boards',20,'owner'])
  assert.deepEqual([o.thenOrder.goal,o.thenOrder.qty,o.thenOrder.destination],['gold',20,'chest'])
  assert.equal(both('林野，先造斧头，然后砍树再合成20个木板').lin.goal,'boards')
  assert.equal(both('小满，给我做10碗肉汤，然后把它们送到箱子里').man.thenOrder,undefined)
  const msg=report({requested:'status',message:'下一单是什么',bag:{},commitment:{goal:'boards',upcoming:o.thenOrder}})
  assert.match(msg,/20.*金.*箱/)
})
test('养老的时机由玩家说清楚，已经毕业再养老仍须先打通',()=>{
  assert.equal(both('等你们毕业了就一起养老吧').lin.graduate,true)
  assert.equal(both('你们接下来就养老吧').man.settle,true)
})
const create=()=>({role:'lin',team:'both',branch:'surface',phase:'day',season:'autumn',winterIn:15,
  bag:{food:3,nightmarefuel:6,livinglog:3,petals_evil:1},life:{health:130,hunger:90,temperature:20},
  campState:{have:['science','camp','lab','pot','chest','magic']},stock:{minutes:12},mate:{job:'hunt'},considerDay:true})
const inventory={active:true,zone:'surface',tech:3,checked:['researchlab','researchlab2','researchlab4'],
  team:{role:'man',mate:{purplegem:1,carrot:999,nightmarefuel:-1,meat:'3'},box:{petals_evil:3}}}
test('凑齐四本材料后会合，不会再去采整份材料或误下洞',()=>{
  const s=create()
  readJourney(s,inventory)
  assert.deepEqual(s.journey.team.mate,{purplegem:1})
  assert.equal(remaining(s,'fuelgem'),0)
  assert.equal(remaining(s,'livewood'),0)
  assert.equal(remaining(s,'purple'),0)
  const plan=projects(s,['explore','food'])
  assert(plan.options.includes('shadow'))
  for(const key of ['livewood','descend','lantern','fuelgem','purple']) assert(!plan.options.includes(key))
  s.message='先去搞木板'
  s.requested='boards'
  assert.equal(projects(s,[]),undefined)
})
test('限制自主补货数量，不缩小玩家明确托付的数量，不借另一层库存',()=>{
  const s=create()
  readJourney(s,{...inventory,team:{role:'man',mate:{},box:{}}})
  assert.equal(moveInfo(s,{action:'fuelgem',qty:5}).qty,1)
  assert.equal(moveInfo({...s,requested:'fuelgem',qty:10},{action:'fuelgem',qty:1}).qty,10)
  readJourney(s,{...inventory,zone:'caves'})
  assert.equal(s.journey.team,undefined)
  readJourney({...s,team:'lin'},inventory)
})
test('濒临饥饿时先解决食物，手里有活兔时可以直接处理',()=>{
  const s={...create(),life:{hunger:6,temperature:24,health:50},bag:{rabbit:1,food:0},provisions:{safeMeals:0}}
  const choices=availableActions(s)
  assert.deepEqual(choices.sort(),['food','hunt'])
  assert(!choices.includes('heatrock'))
})
