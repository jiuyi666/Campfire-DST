import {test} from 'node:test'
import assert from 'node:assert/strict'
import {advanced,readJourney,projects} from '../journey.mjs'
import {routeMessage} from '../orders.mjs'
import {report} from '../reports.mjs'
import {bossNames} from '../bosses.mjs'
import {readFileSync} from 'node:fs'
import {chatState,nameReply} from '../reactions.mjs'
import {utterance,unsupported} from '../conversation.mjs'

const one=q=>routeMessage(q,{lin:true}).orders.lin
test('讨论、条件撤退、立即撤退和清晰的战斗授权各自生效',()=>{
  for(const q of ['林野，咱们要不要去打蜂后','你听说过毕业这个词吗','林野你要是没猪皮我给你丢地上','你想不想去打巨鹿','听说打龙蝇很难','如果打死巨鹿会怎样']) assert.equal(one(q).goal,'chat',q)
  for(const [q,id] of [['林野去打龙蝇，打不过就先撤','dragonfly'],['林野，挑战蜂后','beequeen'],['去帮我处理掉独眼巨鹿','deerclops']]) {
    const r=one(q)
    assert.equal(r.goal,'raid',q)
    assert.equal(r.boss,id)
  }
  assert.equal(one('打不过了，快撤').goal,'withdraw')
  assert.equal(one('你去把那群牛杀了，打不过就撤').goal,'herd')
  assert.equal(one('你刚才打赢蜂后了吗').goal,'status')
  assert.equal(one('巨鹿打赢了吗').goal,'status')
})
test('毕业由明确指令开启，查进度不换任务，退休停止推进',()=>{
  assert.equal(advanced('自己通关毕业').graduate,true)
  assert.equal(one('现在毕业进度怎么样了').goal,'status')
  assert.equal(advanced('接下来就留在家里养老吧').settle,true)
  assert.equal(one('先别通关').graduate,undefined)
  const order=routeMessage('你俩一起通关毕业',{lin:true,man:true}).orders
  for(const v of Object.values(order))assert(v.graduate)
  const data=readFileSync(new URL('../mod/scripts/campfire_journey.lua',import.meta.url),'utf8').split('local index=')[0]
  const all=[...data.matchAll(/\{"([\w_]+)","([^"]+)","[a-z]+"\}/g)]
  assert.equal(all.length,Object.keys(bossNames).length)
  for(const [,key,title] of all) assert.equal(bossNames[key],title)
})
test('远征按分片观察与真实里程碑选方案，洞穴无需第二套营地',()=>{
  const s={phase:'day',campState:{have:[]},season:'autumn',bag:{food:5,spear:1,armor_pct:90,livinglog:3},life:{health:110,hunger:98,temperature:15}}
  readJourney(s,{active:true,zone:'caves',stage:'铥矿皇冠',checked:['ancient_altar','ruins_bat','无效'],ids:['minotaur','unknown'],known:['toad','altar','bogus'],verifiedBosses:['minotaur','forged']})
  const {options}=projects(s,['wood','food'])
  assert(options.includes('crown')&&options.includes('mail')&&options.includes('raid_toadstool'))
  for(const skip of ['ancient','club','raid_minotaur','raid_unknown'])assert(!options.includes(skip))
  assert.deepEqual(s.journey.checked,['ancient_altar','ruins_bat'])
  assert.deepEqual(s.journey.known,['toad','altar'])
  s.message='林野，帮我弄20个金子'
  s.requested='gold'
  assert.equal(projects(s,['food']),undefined)
})
test('查询背包、装备与战果只读实际数据',()=>{
  const s={role:'lin',bag:{wearing_ruins:1,armor_pct:68,thulecite:3,nightmarefuel:4},requested:'inventory'}
  for(const [q,t] of [['你有多少铥矿','3块铥矿'],['你穿着什么甲','铥矿甲'],['你有木甲吗','没有木甲'],['噩梦燃料有吗','4个噩梦燃料']])assert(report({...s,message:q}).includes(t),q)
  const seen={requested:'status',journey:{verifiedBosses:['beequeen']}}
  assert.match(report({...seen,message:'蜂后打死了吗'}),/蜂王有咱们/)
  assert.match(report({...seen,message:'巨鹿打死了吗'}),/还没/)
  assert.match(report({...seen,encounter:{id:'deerclops',engaged:true},message:'巨鹿打赢了吗'}),/还在打/)
})
test('双人闲聊补充观点，跟随时不许诺无关工作',()=>{
  const chat={team:'both',requested:'chat',message:'你俩真厉害，辛苦了',canSpeak:true,nextSpeaker:true,mate:{name:'林野',said:'不辛苦，我挺喜欢的。'}}
  assert.equal(utterance('711:man',chat,{say:'干活真的很过瘾！'}),'')
  assert.match(utterance('711:man',chat,{say:'嘿嘿，夸得我都快飘起来了。'}),/飘/)
  const style=chatState(chat,{bond:50,events:[]}).style
  assert(!style.includes('安慰'))
  assert.equal(nameReply('man','松风居','叫松风居旁边立块牌怎么样？','叫松风居吧！'),'')
  assert.equal(utterance('712:man',{requested:'escort',canSpeak:true,message:'小满跟着我'},{action:'escort',say:'跟着你走，天黑前再捡点。'}),'走吧，我跟着你。')
})
test('交接指定现货立即确认缺口并按原订单上限交付',async()=>{
  const old=process.env.CAMPFIRE_QA
  process.env.CAMPFIRE_QA='1'
  try{
    const {decide}=await import('../bridge.mjs?held-only')
    const state={role:'lin',session:'101-44',day:3,distance:4,phase:'day',season:'autumn',result:'',partner:'',current:'stay',team:'lin',fromBag:true,
      requested:'gold',qty:5,message:'林野，把你包里的五块金子给我',bag:{grass:0,twigs:0,food:0,goldnugget:2},nearby:{grass:0,twigs:0,food:0},life:{options:['stay'],health:100,hunger:110,temperature:12},canSpeak:true}
    const r=await decide(state)
    assert.equal(r.action,'gold')
    assert.equal(r.qty,5)
    assert.match(r.say,/只带了2块金块/)
  }finally{
    if(old===undefined)delete process.env.CAMPFIRE_QA
    else process.env.CAMPFIRE_QA=old
  }
})

test('正在进行的订单可以改数量、改目的地，不把初次下单当成改口',()=>{
  const first=one('林野，去帮我做够二十块木板')
  assert.equal(first.goal,'boards')
  assert.equal(first.qty,20)
  const change=one('林野，刚才的木板改成六块，剩下的放到箱子里')
  assert.equal(change.goal,'amend')
  assert.equal(change.subject,'boards')
  assert.equal(change.changeTo,'chest')
  assert.equal(change.reviseQty,6)
  assert.equal(one('改成十二份，放我脚边').changeTo,'owner')
  assert.equal(one('剩下的你先留着').changeTo,'keep')
  assert.notEqual(one('你觉得改成五份怎么样').goal,'amend')
  const together=routeMessage('你们这单改成九块木板',{lin:true,man:true})
  assert(together.orders.lin.reviseTogether&&together.orders.man.reviseTogether)
  assert.equal(together.orders.lin.reviseQty,9)
})
test('指定两份饺子、什锦干果与询问配方互不混淆',()=>{
  assert.equal(one('你知不知道饺子怎么包').goal,'recipe')
  const dumplings=one('做两份饺子，拿回来给我')
  assert.equal(dumplings.goal,'dumplings')
  assert.equal(dumplings.qty,2)
  const fruit=one('去弄八份什锦干果，存到家里的箱子')
  assert.equal(fruit.goal,'trailmix')
  assert.equal(fruit.qty,8)
  assert.equal(fruit.destination,'chest')
  assert.match(report({requested:'recipe',message:'做饺子需要什么'}),/鸟蛋.*怪物肉.*胡萝卜.*冰/)
  assert.match(report({requested:'recipe',message:'什锦干果怎么做'}),/桦栗果.*浆果.*冰/)
  assert.match(report({requested:'supply',supply:'pigskin',event:'刚在你脚边捡到了2张猪皮',bag:{}}),/捡到了2张/)
})
test('还在飘的玩家不能说成已复活，方位念中文，不能无故发出警报',()=>{
  const s={ghost:true,requested:'chat',message:'你俩看到我变成幽灵会慌吗？',team:'both',mate:{said:'我吓了一跳'}}
  for(const text of ['你马上就能回来。','我一直盯着你。','你又活过来了。','林野说得对，你很快就回来了。'])assert(unsupported(text,s),text)
  assert(!unsupported('说真的，刚才有点慌。',s))
  assert(unsupported('附近有猎狗，快跑！',{message:'',life:{enemy:''}}))
  assert(!unsupported('附近有猎狗，快跑！',{message:'',life:{enemy:'icehound'}}))
  assert.equal(utterance('718:man',{canSpeak:true,life:{health:20}},{say:'SW没货，换N那边看看。'}),'西南没货，换北那边看看。')
})
test('冬天允许提前分头采冰，背包够用时不重复派',async()=>{
  const {availableActions,moveInfo}=await import('../player.mjs')
  const {outlook}=await import('../outlook.mjs')
  const s={role:'man',team:'both',mate:{job:'hunt'},season:'autumn',day:13,winterIn:7,phase:'day',considerDay:true,life:{health:118,hunger:87,temperature:23,options:[]},
    campState:{have:['science','lab','chest','camp','pot'],storage:{}},kitchen:{owned:true},bag:{food:2,twigs:4,grass:6,flint:3,axe:1},hunt:{traps:5,ready:1}}
  assert(outlook(s,availableActions(s)).options.includes('ice'))
  assert(!availableActions({...s,mate:{job:'ice'}}).includes('ice'))
  assert(!availableActions({...s,bag:{...s.bag,ice:14}}).includes('ice'))
  assert.equal(moveInfo(s,{action:'ice',qty:1}).qty,10)
  assert.equal(moveInfo({...s,requested:'ice',qty:3},{action:'ice',qty:15}).qty,3)
})

test('按条数钓鱼和提前备陷阱都能成为可选项目',async()=>{
  const {availableActions}=await import('../player.mjs')
  const {outlook}=await import('../outlook.mjs')
  assert.equal(one('你会不会钓鱼').goal,'chat')
  const order=one('林野你去池塘钓两条鱼，送给我')
  assert.equal(order.goal,'fish')
  assert.equal(order.qty,2)
  assert.equal(order.destination,'owner')
  assert.equal(one('提前备两个陷阱').goal,'trapstock')
  const s={role:'lin',team:'lin',day:13,winterIn:7,phase:'day',season:'autumn',considerDay:true,
    bag:{food:2,silk:2,twigs:4,grass:5},life:{options:[],health:140,hunger:76,temperature:15},campState:{have:['science','camp','chest','lab','pot']},
    hunt:{ready:1,traps:6,uses:16,worn:2},pond:{distance:90,known:true},kitchen:{owned:true}}
  assert(outlook(s,availableActions(s)).options.includes('trapstock'))
  assert(availableActions({...s,season:'spring'}).includes('fish'))
  assert(!availableActions({...s,bag:{...s.bag,trap:2}}).includes('trapstock'))
})
