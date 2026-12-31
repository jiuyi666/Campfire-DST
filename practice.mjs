// No network client, credentials or usage meter in the optional practice mode.
// Use the same legal actions and actual inventory as a model-assisted game.
import {validateAnswer} from './model-client.mjs'

export function practiceAction(state, allowed) {
  if(!allowed.length)throw Error('No game actions')
  if(allowed.length===1)return allowed[0]
  const {life={},bag={},mate={},current,requested,review,role}=state
  const first=(...items)=>items.find(x=>allowed.includes(x))
  if(requested && requested!=='strategy' && state.message && allowed.includes(requested))return requested
  const hungry=(life.hunger??125)<44
  const cold=(life.temperature??20)<7
  const safe=first(life.enemy&&'flee',life.dark&&'refuel',life.dark&&'torch',cold&&'warm',
    hungry&&'eat',hungry&&bag.food<1&&'food',mate.down&&'rescuecrew','assist')
  if(safe)return safe
  if(review && current && current!=='idle' && !state.commitment?.problem && allowed.includes('continue'))return 'continue'
  const have=state.campState?.have??state.camp?.have??[]
  const canDo=(goal,condition=true)=>condition&&goal!==mate.job&&allowed.includes(goal)&&goal
  const preferred=[
    canDo('food',(bag.food||0)<2),canDo('heal',(life.health??100)<50),canDo('torch',life.dark),
    canDo('grass',(bag.grass||0)<3),canDo('twigs',(bag.twigs||0)<3),canDo('flint',!bag.flint&&!bag.axe),
    canDo('science',!have.includes('science')&&!have.includes('lab')),canDo('camp',!have.includes('camp')),
    canDo('chest',!have.includes('chest')),canDo('lab',!have.includes('lab')),canDo('pot',!have.includes('pot')),
    canDo('food',(bag.food||0)<4),canDo('wood',(bag.log||0)<5),canDo('mine',(bag.rocks||0)<4)
  ]
  const chosen=preferred.find(Boolean)
  if(chosen)return chosen
  const others=allowed.filter(x=>x!==mate.job&&!['continue','rest','wave','fight','flee','raid','rescue','home','withdraw'].includes(x))
  return others[role==='man'&&others.length>1?1:0]??first('continue','explore','rest')??allowed[0]
}

const plans={
  boards:['做木板','我先做把斧头，砍够木头再做木板。'],gold:['找金矿','我去备把镐子找金矿。'],
  wood:['砍树','我去找树，看看还缺什么工具。'],grass:['采草','我去割些草。'],twigs:['捡树枝','我去找树枝。'],
  camp:['建火坑','我来准备火坑。'],science:['建科学机器','我来凑一本的材料。'],chest:['造箱子','我去找木料做箱子。'],
  food:['找吃的','我去弄点吃的。'],soup:['备料做肉汤','我先去凑肉汤的材料。'],pighouse:['建猪人小屋','我去找猪皮和建房的材料。'],
  stay:['原地等候','好，我在这儿等你。'],escort:['跟着队长','我跟着你。'],rescuecrew:['去救搭档','我去看看能不能救人。']
}
export function makePracticeClient(){
  const cfg={mode:'practice',remote:false,shareMemory:false,shareTeam:true,timeout:15,economy:true}
  return {
    cfg, close(){},skip(){},
    stats:()=>({mode:'practice',status:'ready',calls:0,ok:0,cap:0,pool:'local',detail:''}),
    async generate({schema,messages},{signal}={}){
      signal?.throwIfAborted()
      const p=schema.properties
      const state=JSON.parse(messages.at(-1).content)
      const action=p.action?practiceAction(state,p.action.enum):'continue'
      const item=plans[action], answer={}
      if(p.action){
        const methods=p.method.enum
        const method=(state.noTrade&&methods.includes('mine'))?'mine':methods.includes('continue')?'continue':methods[0]
        Object.assign(answer,{action,method,bearing:'auto',aim:item?.[0]??'',qty:0})
      }
      if(p.place)answer.place=state.role==='man'?'萤火湾':'松溪营地'
      if(p.mood)answer.mood=p.mood.enum.includes('平静')?'平静':p.mood.enum[0]
      if(p.say){
        const reply=p.action?state.message?(item?.[1]??''):'':p.place?'咱们叫它'+answer.place+'吧。':
          '试玩时可以让我做木板，想聊天就切换到 AI 陪玩吧。'
        answer.say=p.say.enum?.[0]??reply.slice(0,p.say.maxLength??42)
      }
      return validateAnswer(answer,schema)
    }
  }
}
