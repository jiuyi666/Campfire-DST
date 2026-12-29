// A repeatable, text-only check of two local Qwen players sharing facts from a session.
import {writeFileSync} from 'node:fs'
import {routeMessage} from '../orders.mjs'
import assert from 'node:assert/strict'
const session=String(Date.now())+'-18'
const requests=[]
const stats={session,day:3,phase:'dusk',season:'autumn',distance:5,mode:'radio',current:'wood',step:'砍树 1/2',
  task:'砍两棵树',worked:1,bag:{food:2,grass:4,twigs:3,flint:1,axe:1,log:3},nearby:{food:3,wood:4,grass:3,twigs:4,flint:0,mine:0},
  campState:{distance:6,have:['camp','science','chest'],fire:56,needs:{lab:{goldnugget:4,rocks:12,log:13}}},
  result:'砍倒一棵树，收了三根木头',life:{options:['home','explore','rest','plant'],hunger:88,health:145,temperature:23,spirit:140,torch:0,fire:'firepit',enemy:'',injured:''},
  partner:'',team:'both',daylight:'离天黑125秒',canSpeak:true,branch:'surface'}
let focus=''
async function group(message,extra={}) {
  const routes=routeMessage(message,{lin:true,man:true},focus)
  focus=routes.focus
  let last
  for(const role of Object.keys(routes.orders).sort((a,b)=>Number(!!routes.orders[a].nextSpeaker)-Number(!!routes.orders[b].nextSpeaker))){
    const order=routes.orders[role]
    const peer=role==='lin'?'man':'lin'
    const body={...stats,...(role==='man'?{current:'food',step:'找吃的 1/3',task:'找浆果',worked:0,result:'找到一颗浆果',bag:{food:3,berries:1,grass:6,twigs:4,carrot:2}}:{}),
      role,message:order.text,requested:order.goal,canSpeak:order.reply,qty:order.qty,nextSpeaker:!!order.nextSpeaker,recipient:order.recipient,
      mate:{role:peer,near:true,job:last?.action==='continue'||!last?(role==='lin'?'food':'wood'):last.action,said:last?.say??'',aim:last?.aim??''},...extra}
    const response=await fetch('http://127.0.0.1:17848/decide',{method:'POST',body:JSON.stringify(body),signal:AbortSignal.timeout(23000)})
    assert(response.ok,await (response.ok?'':response.text()))
    const result=await response.json()
    requests.push({message,role,requested:order.goal,heard:body.mate.said,...result})
    console.log(role,order.goal,result.action,result.mood,result.say||'—',result.aim)
    if(order.goal==='chat'||order.goal==='status')assert.equal(result.action,'continue')
    if(order.goal==='strategy'){
      assert(result.choices>=3)
      if(last&&['wood','grass','twigs','mine','gold','flint','explore','hunt','fish','garden'].includes(last.action))assert.notEqual(last.action,result.action)
      if(result.action==='mine')assert(!/砍树|继续砍|补木料/.test(result.aim))
      if(result.action==='wood')assert(!/开矿|采矿|挖石/.test(result.aim))
    }
    if(last?.say)assert.notEqual(last.say,result.say)
    if(!order.reply)assert.equal(result.say,'')
    last=result
  }
}
try{
  await group('你们给这个家取个名字吧，想听点有意思的。')
  await group('我今天有点不开心，感觉自己什么都做不好。')
  await group('你们觉得我是不是拖累大家了？')
  await group('林野，你开始砍树了吗？')
  await group('小满你喜欢这里吗？')
  await group('你俩真厉害，辛苦了。')
  await group('林野原地等我，小满跟着我')
  await group('你们自己分工，把家建起来吧')
  await group('你们说，刚才我变成幽灵的时候，心里是不是慌了？',{ghost:true,event:'队长变成了幽灵'})
  await group('你俩以后叫我小鱼吧。')
  await group('林野，还记得我叫什么吗？')
  await group('小满，咱们营地以后就叫蘑菇棚吧。')
  await group('小满，咱家叫什么？')
  await group('林野，别再叫我小鱼了，改叫小北。')
  await group('林野，我叫什么呀？')
  await group('小满，我叫什么呀？')
  await group('我今天不想挖矿了，有点累。')
  assert.equal(requests.at(-1).requested,'chat')
  assert(requests.find(r=>r.message.includes('还记得我叫什么'))?.say.includes('小鱼'))
  assert(requests.find(r=>r.message.includes('咱家叫什么'))?.say.includes('蘑菇棚'))
  const recalled=requests.filter(r=>r.message.includes('我叫什么呀'))
  assert(recalled.find(r=>r.role==='lin')?.say.includes('小北')&&recalled.find(r=>r.role==='man')?.say.includes('小鱼'))
  assert(requests.every(r=>!/活归你|你得加把劲|你来干|别想多|你想太多/.test(r.say)))
  const names=requests.filter(r=>r.message.includes('取个名字')&&r.say)
  assert(names.length>=1&&names.every(r=>r.say.length>4&&!/叫[。！]?$/.test(r.say)),'必须给出具体名字')
  assert(!requests.some(r=>/拖累/.test(r.message)&&/斧头|砍树|干活|瞎猜|想多了/.test(r.say)))
  assert(!requests.some(r=>/幽灵/.test(r.message)&&/复活石|我.*飘走|我.*变鬼/.test(r.say)))
  assert(!requests.some(r=>/幽灵/.test(r.message)&&/你.{0,6}(?:已经|马上|很快).{0,5}(?:活|回来)|我一直盯着你/.test(r.say)))
  assert(requests.filter(r=>r.say).length>=8)
  assert(requests.some(r=>r.heard&&r.say))
  assert(requests.some(r=>r.role==='lin'&&r.requested==='status'&&/一棵|1棵/.test(r.say)))
  assert(requests.some(r=>r.role==='man'&&r.action==='escort'&&r.say&&!/砍|矿|采|伐|捡|名字|起名/.test(r.say)&&/跟|走|后|身边|带路|掉队|并肩|别甩/.test(r.say)))
  assert(requests.some(r=>r.requested==='strategy'&&r.say),'宽泛分工指令至少有一人应声')
  assert(requests.filter(r=>r.requested==='strategy').every(r=>!/你取吧|听你安排|换你|你们先把/.test(r.say)))
  assert(requests.filter(r=>r.requested==='stay').every(r=>!/回去|回来|回营|走了|等我/.test(r.say)))
  assert(!requests.some(r=>/拖累/.test(r.message)&&/多虑了|多心了/.test(r.say)))
  assert(new Set(requests.map(r=>r.mood)).size>=3)
  console.log('PASS conversation',requests.length)
}finally{
  writeFileSync(new URL('../runtime/dialogue-'+session+'.json',import.meta.url),JSON.stringify(requests,null,2))
}
