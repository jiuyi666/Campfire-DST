import {test} from 'node:test'
import assert from 'node:assert/strict'
import {questionSubject,guideAnswer,readGuide} from '../guide.mjs'
import {routeMessage} from '../orders.mjs'

function answer(message,guide,bag={},extra={}){
  const s={requested:'recipe',message,bag,...extra}
  readGuide(s,{guide})
  return guideAnswer(s)
}
test('做法与委托分开，当前材料不足的问句交给已有队员',()=>{
  assert.equal(questionSubject('四本还差什么？'),'researchlab3')
  assert.equal(questionSubject('小满，手头能不能煮肉汤？'),'soup')
  assert.equal(questionSubject('林野，帮我造四本'),'')
  assert.equal(questionSubject('先别做肉汤了'),'')
  assert.equal(questionSubject('配方里的活木怎么弄？'),'')
  const routed=routeMessage('林野，做四本还差什么？',{lin:true,man:true})
  assert.deepEqual(Object.keys(routed.orders),['lin'])
  assert.equal(routed.orders.lin.recipeKey,'researchlab3')
  assert.equal(routed.orders.lin.goal,'recipe')
})
test('四本缺口按当局实际配方计算，物料齐时说明科技台',()=>{
  const guide={key:'researchlab3',parts:{livinglog:3,nightmarefuel:7,purplegem:1},tier:'三本'}
  const bag={nightmarefuel:6,purplegem:1,livinglog:3}
  assert.match(answer('做四本还差什么？',guide,bag),/还差1份噩梦燃料/)
  assert.match(answer('做四本还差什么？',{...guide,parts:{...guide.parts,nightmarefuel:9}},bag),/还差3份噩梦燃料/)
  assert.match(answer('做四本还差什么？',guide,{...bag,nightmarefuel:7}),/够做四本.*三本/)
  assert.equal(answer('做四本还差什么？',{...guide,key:'boards'},bag),'')
})
test('复活说明含生命代价，草按背包实际字段核算',()=>{
  const guide={key:'reviver',parts:{cutgrass:3,spidergland:1}}
  assert.match(answer('救赎之心怎么做？',guide),/3份草.*1份蜘蛛腺体.*40点生命/)
  assert.match(answer('救赎之心还差什么？',guide,{grass:4}),/还差1份蜘蛛腺体/)
})
test('按实际能煮的菜回答，缺锅会说，不能把别的菜当肉汤',()=>{
  assert.match(answer('背包里这些食材能做什么？',{key:'available',dishes:['肉汤','肉丸','未知']}),/能做肉汤、肉丸。还得找口能用的锅/)
  const q='手头能不能煮肉汤？'
  const ingredients={recipe:'肉汤',canCook:true,plan:'大肉×2、怪物肉×1、冰×1'}
  assert.match(answer(q,{key:'soup'},{},{ingredients}),/2块大肉、1块怪物肉、1块冰.*肉汤/)
  assert.equal(answer(q,{key:'soup'},{},{ingredients:{...ingredients,recipe:'肉丸'}}),'')
})
