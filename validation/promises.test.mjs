import assert from 'node:assert/strict'
import test from 'node:test'
import {routeMessage} from '../orders.mjs'
import {report} from '../reports.mjs'
import {utterance} from '../conversation.mjs'
import {LocalVoice} from '../voice-link.mjs'
import {inventoryRows} from '../inventory.mjs'
import {readCommitment,tactics} from '../strategy.mjs'
import {availableActions} from '../player.mjs'

test('讨论、进度、取消和指定野牛群的战斗授权分开',()=>{
  const goal=text=>routeMessage('林野，'+text,{lin:true}).orders.lin.goal
  for(const t of ['那边的牛群好可爱','牛群这么多，你打得过吗','我刚才打了一头野牛','我打算去杀牛','你觉得打牛好玩吗','要是打野牛我就害怕','刚才的肉汤真好吃','我喜欢吃肉汤','猪人小屋好不好看','如果打牛会怎么样'])assert(['chat','status','recipe'].includes(goal(t)),t+' '+goal(t))
  for(const t of ['牛群别打了','别再追那头牛','撤退','停手'])assert.equal(goal(t),'withdraw')
  for(const t of ['那边有个牛群，你去帮我全杀了','去杀一头野牛','把牛群都清掉'])assert.equal(goal(t),'herd',t)
  assert.equal(goal('不要做肉汤了'),'stay')
  assert.equal(goal('肉汤煮了几碗了'),'status')
  assert.equal(goal('我刚把猪皮丢你脚边了'),'supply')
})
test('真实计数优先于与现状矛盾的口头回答',()=>{
  const s={role:'man',requested:'status',canSpeak:true,bag:{boards:5,pigskin:2},step:'砍树',current:'wood',message:'木板做了几块了',
    commitment:{goal:'boards',made:15,delivered:10,target:20,destination:'owner',focus:'砍树',missing:'木头',need:3}}
  const answer=utterance('202:man',s,{action:'continue',say:'我都做好了！'})
  assert.match(answer,/20块.*15块.*交10块.*差5块/)
  assert.match(report({...s,message:'我问你身上有几块木板'}),/5块木板/)
  assert.match(report({...s,message:'猪皮有几张'}),/2张猪皮/)
  assert.match(report({...s,message:'肉汤还差几碗',commitment:{...s.commitment,goal:'soup',made:4,delivered:3,target:10,focus:'等肉汤出锅'}}),/差6碗/)
  assert.doesNotMatch(report({...s,commitment:{...s.commitment,made:20,target:20}}),/交齐|交完/)
  assert.match(report({...s,message:'肉汤交了吗',lastOrder:{goal:'soup',summary:'肉汤已交付10/10，箱内10'}}),/箱内10/)
  assert.match(report({...s,message:'肉汤怎么做',requested:'recipe'}),/两块大肉.*怪物肉.*浆果/)
  assert.match(report({...s,message:'猪皮在地上',requested:'supply',supply:'pigskin',offerSeen:false}),/没看见/)
  assert.match(utterance('204:man',{...s,bag:{goldnugget:2},requested:'gold',qty:5,fromBag:true},{action:'gold',say:'我来找金矿。'}),/只带了2块金块/)
})
test('剩余次数、穿戴和口粮不重复算成物品，读档后接受新轮次',()=>{
  const bag={armor_pct:86,food:1,boards:3,axe:1,axe_uses:24,carrot:1,grass:0}
  const rows=inventoryRows(bag)
  assert.equal(rows.length,4)
  assert(rows.some(r=>r.title==='斧头'&&r.detail==='余 24 次'))
  const link=new LocalVoice(),frames=[]
  link.process={stdin:{writable:true,writableLength:0,write:x=>frames.push(JSON.parse(x))}}
  const payload={session:'12-6',epoch:'1-4',mode:'radio',actors:{man:{bag,progress:'木板 3/20'}},turn:19}
  link.pulse(payload)
  link.receive({session:'12-6',action:'text',text:'小满，进度如何'})
  link.pulse(payload)
  link.pulse({...payload,epoch:'6-2',turn:0,lines:[{role:'man',say:'接着干。'}]})
  assert.equal(frames.at(-1).lines[0].say,'接着干。')
  assert.equal(frames.at(-1).actors.man.inventory.length,4)
  link.pulse(payload)
  assert.equal(frames.length,3)
})
test('饥饿打断时模型仍可选方法，原委托不会被换掉',()=>{
  const scene={current:'food',emergency:true,review:true,life:{hunger:20}}
  readCommitment(scene,{review:true,emergency:true,commitment:{goal:'gold',target:20,made:3,delivered:1},survivalMethods:['trap','scout','campStock','nonsense']})
  assert.deepEqual(availableActions(scene),['continue'])
  assert.deepEqual(tactics(scene),['trap','scout','campStock'])
})

test('总量分单、分别指定和点名目标保持独立',()=>{
  const order=t=>routeMessage(t,{lin:true,man:true}).orders
  const both=order('你们一起做二十块木板给我')
  assert.equal(both.lin.qty+both.man.qty,20)
  assert.equal(both.man.joint,20)
  const odd=order('林野和小满一起去弄九个金子，放到箱子里')
  assert.deepEqual([odd.lin.qty,odd.man.qty],[5,4])
  assert.equal(odd.lin.destination,'chest')
  const each=order('你们每人做二十块木板')
  assert.deepEqual([each.lin.qty,each.man.qty],[20,20])
  assert.equal(order('林野你做5块木板，小满你做5块木板').man.qty,5)
  const herd=order('你们一起打那边的野牛群')
  assert(herd.man.jointHerd&&herd.lin.jointHerd)
  assert.equal(order('你们一起做一份肉丸给我').lin,undefined)
})

test('本地库存问答走实时快照，无需排在大模型决策之后',async()=>{
  const prior=process.env.CAMPFIRE_QA
  process.env.CAMPFIRE_QA='1'
  try{
    const {decide}=await import('../bridge.mjs?facts-only')
    const body={role:'lin',session:'305-730',day:3,distance:4,phase:'day',season:'autumn',result:'收到了木板',partner:'',current:'stay',
      bag:{grass:0,twigs:0,food:0,boards:5,pigskin:1},nearby:{grass:0,twigs:0,food:0},life:{options:['stay'],health:100,hunger:110,temperature:12},canSpeak:true}
    for(const [question,kind,expected] of [['你包里有几张猪皮','inventory','1张猪皮'],['身上有多少木板','status','5块木板'],['肉汤怎么做才省','recipe','怪物肉']]){
      const f=await decide({...body,message:question,requested:kind})
      assert.equal(f.action,'continue')
      assert(f.say.includes(expected))
    }
  }finally{
    if(prior===undefined)delete process.env.CAMPFIRE_QA
    else process.env.CAMPFIRE_QA=prior
  }
})
