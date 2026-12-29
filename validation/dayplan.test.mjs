import assert from 'node:assert/strict'
import test from 'node:test'
import {outlook} from '../outlook.mjs'
import {availableActions} from '../player.mjs'
import {chatState,situation,chatPrompt,nameReply} from '../reactions.mjs'
import {unsupported} from '../conversation.mjs'

test('临冬时留给模型的不只一项选择，玩家委托和风险优先',()=>{
  const s={day:16,phase:'day',winterIn:4,season:'autumn',current:'idle',bag:{food:4,grass:5,twigs:3,axe:1,pinecone:3},coalAllowed:true,considerDay:true,
    life:{health:100,temperature:20,hunger:90,options:['home']},campState:{have:['camp','lab','science','chest'],distance:22,fire:45},hunt:{traps:1,ready:1,free:true},garden:{allowed:true,planted:true,ripe:2}}
  const legal=availableActions(s)
  const p=outlook(s,legal)
  for(const k of ['heatrock','pot','hunt','garden'])assert(p.options.includes(k))
  assert(!p.options.includes('home'))
  for(const extra of [{message:'小满做20块木板'},{review:true},{emergency:true},{phase:'night'},{life:{enemy:'spider'}}])assert.equal(outlook({...s,...extra},legal),null)
  assert(!availableActions({...s,coalAllowed:false}).includes('pot'))
})
test('谈心与幽灵问答分清说话人，起名不能只反问',()=>{
  assert(chatPrompt('lin',true).includes('只有你和真人'))
  assert(chatPrompt('man').includes('搭档'))
  assert.match(nameReply('lin','鹿角棚','就叫鹿角棚吧，咱们营地边上老能看到鹿角。'),/^我投鹿角棚一票/)
  assert.equal(nameReply('man','基地里','基地里。'),'')
  const s={requested:'chat',team:'both',message:'你们觉得我拖累大家了吗？',role:'lin',step:'砍树',aim:'收木头',bag:{axe:1},mate:{name:'小满',said:'我去收庄稼'},lastLines:['我在砍树']}
  const shown=chatState(s,{events:[]})
  assert(!JSON.stringify(shown).includes('砍树'))
  assert(!JSON.stringify(shown).includes('收庄稼'))
  assert(unsupported('谁说的，你自己瞎猜的？',s))
  assert(unsupported('你还扛着斧头砍树呢。',s))
  assert(!unsupported('我上线就是为了跟你一起玩。',s))
  assert(situation(s).moods.includes('担心'))
  assert(unsupported('我刚才飘回家的时候有点迷路了。',{...s,message:'刚刚我变鬼你慌吗',ghost:true}))
  const name={...s,message:'你们给这个家取个名字吧'}
  assert(unsupported('你有啥好点子？',name))
  assert(!unsupported('我投松果镇一票。',name))
})
