import {localItems} from './inventory.mjs'
import {wrongSource} from './routes.mjs'
import {moments,rememberedGoal} from './journey.mjs'
import {bossFromText} from './bosses.mjs'
import {nameAnswer,askedName} from './familiar.mjs'
import {report} from './reports.mjs'
const common=/[，。？、！…～,;；~!？?\s“”"‘’～]/gu
const fluff=/^(行啊|好哒|好嘞|好呀|好的|收到|没问题|明白|行|好|知道了|交给我吧)[，,！!。\s]*/u

const conflict=/(已经|搞定了|做好了|砍好了|拿到了|弄好了|送到|送来|放下了|交给你了|完成了|找到啦|采好了|交啦|都到手|有了斧头)/
const stateNames={wood:'砍树',mine:'挖矿',gold:'找金矿',food:'找吃的',axe:'做斧头',pickaxe:'做镐子',twigs:'采树枝',grass:'采草',escort:'跟着你',stay:'原地等',explore:'探路',idle:'休息'}
const talkLog=new Map()
const signature=line=>line.replace(common,'').replace(/我|先|啊|吧|啦|嘛|呀|就|点|了|呢|你|去|好|再|这|一下|现在|来|还/g,'')
const compass={N:'北',S:'南',E:'东',W:'西',NE:'东北',SE:'东南',NW:'西北',SW:'西南'}
const speakDirections=line=>line.replace(/(?<![A-Za-z])(?:NE|NW|SE|SW|E|W|N|S)(?![A-Za-z])/g,word=>compass[word])
function similar(left,right) {
  if(left===right) return true
  if(!left || !right) return false
  const [shorter,longer]=left.length<right.length?[left,right]:[right,left]
  if(shorter.length>=3 && longer.includes(shorter)) return true
  const fragments=new Set()
  for(let index=0;index<shorter.length-1;index++) fragments.add(shorter.slice(index,index+2))
  return fragments.size>1 && [...fragments].filter(text=>longer.includes(text)).length/fragments.size>.65
}

const relevant={
  wood:/砍|木头|斧|伐木|树林|树/,mine:/矿|石|镐/,gold:/金矿|金子|金块|金纹/,food:/吃|浆果|食物|果子|萝卜|饿/,
  grass:/草/,twigs:/枝|柴/,flint:/燧石/,escort:/跟着|跟你|跟上|跟紧|跟来|跟住|跟好|走吧|走呀|走[，。！]|后边|后面|身边|一块走|带路|旁边|身后|掉队|一起走|并肩|带头|看路|别甩|跟丢/,
  stay:/等|这儿|原地|不动|留|守|挪|站|停/,axe:/斧/,pickaxe:/镐|锄/,science:/科技|科学|一本/,lab:/二本|炼金/,
  chest:/箱|收纳|储物/,camp:/火|营地/,rod:/雷/,guard:/保护|掩护|护|望风|盯|守|小心|后背/
}
const unfinished=/正在|等天亮|还没|还差|还缺|没找到|在找|没做|没开|就差|还得|要是|等我|做完|好了就|拿到就|[等做砍挖采]好再/
const strip=line=>line.replace(/^(?:林野|小满|我)[：:]\s*/,'').replace(/[（(【\[].*?[）)】\]]/gu,'').replace(/[*][^*]*[*]/gu,'').trim()

// Quantity checks for spoken acknowledgements use the accepted *individual*
// amount. Unlike the order parser, the material total can be over 40.
export function spokenCount(token){
  if(/^[0-9]+$/.test(token))return Number(token)
  const digits='零一二三四五六七八九'
  let value=0,last=null
  for(const ch of token.replaceAll('两','二').replaceAll('〇','零')){
    if(ch==='十'||ch==='百'){
      value+=(last??1)*(ch==='十'?10:100)
      last=null
    }else if(digits.includes(ch))last=digits.indexOf(ch)
    else return NaN
  }
  return value+(last??0)
}
const productWords={boards:'木板|木版',gold:'金块|金子',soup:'炖肉汤|肉汤',meatballs:'肉丸',pighouse:'猪人小屋|猪屋',pigskin:'猪皮',bunnystew:'兔肉炖菜'}
function badQuantity(line,s){
  const qty=s.qty
  if(!qty||s.joint||s.fromBag||!Object.hasOwn(productWords,s.requested))return false
  const count='([0-9零〇一二三四五六七八九十百两]+)'
  const goods=new RegExp(count+'(?:个|根|块|份|碗|锅|张|座)?(?:'+productWords[s.requested]+')','gu')
  const each=/(?:每|一|1)块(?:板|木板).{0,6}(?:四|4)(?:根|块|个)?(?:木头|原木)|(?:四|4)(?:根|块|个)?(?:木头|原木).{0,5}(?:每|一|1)块(?:板|木板)/.test(line)
  for(const match of line.matchAll(goods)){
    const n=spokenCount(match[1])
    if(n!==qty&&!(n===1&&each))return true
  }
  if(s.requested==='boards'){
    for(const match of line.matchAll(new RegExp(count+'(?:个|块|根|份)?(?:原木|木头)','gu'))){
      const wood=spokenCount(match[1])
      if(wood===qty*4||wood===4&&each)continue
      if(/还差|还要|再砍/.test(line)&&wood===Math.max(0,4*qty-(s.bag?.log||0)))continue
      return true
    }
  }
  return false
}
function invalid(line,state,action) {
  if(!line || /[a-z_]{3,}|(^|\s)(?:N|S|E|W)[ESWN]?\b/i.test(line)) return true
  if(['soup','meatballs','bunnystew','dumplings','trailmix','surfnturf','fishsticks','boards','gold','herd','pighouse'].includes(action)&&/煮好了|出锅|干掉了|已经|都杀|吃吧|都好了|交差|搞定了|做完了|收好了|拿好了|送到啦/.test(line))return true
  if(action==='stew' && /出锅|香|煮好|做好|开吃|满|熟了|吃吧|盛好|已经|搞定/.test(line))return true
  if(action==='stew' && (state.kitchen?.dish==='兔肉炖菜'&&/肉丸/.test(line)||state.kitchen?.dish==='肉丸'&&/炖菜/.test(line)))return true
  if(state.requested==='chat'||state.requested==='strategy')return false
  if(action==='continue')return !/不|没|缺|得先|需要|够|还差|等/.test(line)
  if(!unfinished.test(line) && conflict.test(line))return true
  if(action!=='escort' && /跟着你|紧跟你|我跟你|我跟上|跟紧你|我跟住/.test(line))return true
  if((action==='escort'||action==='stay')&&/砍|割草|镐|挖|摘|采|捡|再找|采集|矿|浆果|燧石|找吃|伐木|探探|去探|搬|木头|跟着林野|跟着小满|等着我干嘛/.test(line))return true
  if((action==='escort'||action==='stay')&&/名字|起名|食物|聊天|什么鬼|帮忙|墨迹|工作|浪漫/.test(line))return true
  if(action==='stay' && /我去|我跟|出发|回去|回来|再走|这就走|等我|拖着|走了|换地方|回营/.test(line))return true
  if(action==='gold'&&state.destination==='chest'&&!/箱|存/.test(line))return true
  if(action==='gold'&&state.noTrade&&!/挖|镐|不交易|不找猪王/.test(line))return true
  if(!state.deliver && !state.recipient && /带回|送回|拿回|给你送|送给你/.test(line))return true
  if(state.recipient==='lin' && /给你|给小满/.test(line) || state.recipient==='man' && /给你|给林野/.test(line))return true
  if(state.dawn && state.phase!=='day' && !/天亮|明早|白天|早上/.test(line))return true
  return relevant[action] && !relevant[action].test(line)
}
const actText={...stateNames,boards:'做木板',gold:'找金矿',soup:'煮肉汤',meatballs:'做肉丸',bunnystew:'煮兔肉炖菜',surfnturf:'做海鲜牛排',fishsticks:'做炸鱼排',dumplings:'包饺子',trailmix:'做什锦干果',herd:'把野牛引开',pighouse:'建猪人小屋',withdraw:'先撤',charcoal:'找木炭',pigskin:'找猪皮',science:'建科学机器',lab:'搭二本',camp:'搭火坑',chest:'造箱子',rod:'装避雷针',guard:'掩护你',solo:'自己安排',spear:'做长矛',armor:'做木甲',flint:'捡燧石',home:'回营地'}
// A delegated mobile job must describe the same job the engine received.
// Keep the model's own words for directions, weather, and shared goals.
const harvestPlans={
  wood:[/木料|木头|原木|木材|砍树|伐木|砍.{0,3}棵|林子|斧头/,'砍树备木料'],
  mine:[/石头|石料|矿|采石|凿石|镐/,'去矿区补石料'],
  gold:[/金矿|金块|金子|挖金|矿区|镐/,'找金矿'],
  grass:[/干草|稻草|割草|草丛|草地|采草|草料/,'割点草备用'],
  twigs:[/树枝|树杈|树苗|枝条/,'收些树枝'],
  food:[/吃的|口粮|找吃|食物|找饭|浆果|胡萝卜|食材|觅食/,'找点路粮'],
}
export function groundPlan(state,answer){
  const boss=answer.action?.startsWith('raid_')?answer.action.slice(5):state.boss||state.encounter?.id
  if(boss==='leif'&&answer.action!=='continue'&&/铥矿|铥棒|远古矿/.test((answer.aim||'')+(answer.say||''))){
    return {...answer,aim:'避开树精的挥击，打完捡活木',say:answer.say?'我躲开它那下再打，活木也能带回来。':''}
  }
  const match=harvestPlans[answer.action]
  if(!match||state.requested==='chat'||state.requested==='status'||state.milestone)return answer
  const off=text=>{
    if(!text||match[0].test(text))return false
    return Object.entries(harvestPlans).some(([k,[re]])=>k!==answer.action&&re.test(text))
  }
  const secondTask=/[，。；,](?:那|还有)?(?:金子|金块|矿石|木头|木料|草|树枝|口粮)(?:我|归我|交给我)/.test(answer.say||'')&&
    state.requested==='strategy'&&state.team==='both'
  const wrongAim=off(answer.aim),wrongReply=off(answer.say)||secondTask
  if(!wrongAim&&!wrongReply)return answer
  return {...answer,aim:wrongAim?match[1]:answer.aim,
    say:wrongReply?state.message?firstStep(state,answer):'':answer.say}
}
function firstStep(s,answer){
  const mate=s.nextSpeaker&&s.mate?.said
  if(mate&&s.mate?.job===answer.action)return ''
  const choices={
    coolpack:'我先把冷火的料备齐，热了就能放。',coolpit:'我去把冷火坑建起来。',strawhat:'我先编顶草帽。',
    camp:'我先去备料垒个火坑。',science:'一本我来搭。',lab:'我来凑二本的料。',magic:'我把做三本的东西凑起来。',shadow:'我去找四本还缺的材料。',
    flint:'我去捡燧石，工具坏了好换。',mine:'石头和矿交给我吧。',gold:'我去找金矿。',wood:'我去砍点木头。',pot:'我来架锅，得先备点炭。',chest:'我去做个箱子。',food:'我去张罗点吃的。',hunt:'我去看看兔洞。',fish:'我打算去钓几条鱼。',ice:'我去挖冰，做饭能省点肉。',stew:'我看看手上能凑出什么菜。',garden:'我去打理菜地。',winterstock:'我给家里存点过冬的柴草。',heatrock:'先把暖石备好。',lantern:'我去想办法做盏提灯。',ascend:'我先回地面补给。',descend:'我先收拾下洞的东西。',ancient:'我去找远古祭坛。',armor:'我先给自己备件甲。',spear:'我先做把矛。',explore:'我往外探探路。',assist:'我去给搭档搭把手。',silk:'我去弄点蛛丝。',grass:'我去割点草。',twigs:'我先收些树枝。',rescuecrew:'我先去救人。'
  }
  const plan=choices[answer.action]
  if(!plan)return mate?'':s.role==='lin'?'我看一眼手上的东西再动身。':'让我先翻翻包，看还缺什么。'
  return mate?'那'+plan:plan
}
function fallback(state,action) {
  if(action==='continue') return ({share:'你先回来，我把吃的留着。',home:'还没定好在哪儿扎营。',rescue:'现在还救不了，得有心才能救。',cook:'得有火和能烤的食物。',plant:'得先有松果。',eat:'现在吃不了。',cache:'附近没找到能用的箱子。'})[state.requested]||'现在还办不到。'
  if (state.dawn && state.phase!=='day')return '等天亮再'+(actText[action]||'动身')+'。'
  if (action==='stay')return state.role==='lin'?'我就在这儿等你。':'好呀，我不挪窝。'
  if(action==='gold'&&state.noTrade){
    const end=state.destination==='chest'?'，挖完存箱里。':'。'
    return (state.role==='lin'?'行，金矿我自己挖':'我带把镐子去挖金矿')+end
  }
  if(action==='gold'&&state.destination==='chest')return state.role==='lin'?'我来找金矿，挖到的往营地箱里放。':'金子我去找，回来放火坑旁边的箱子。'
  if(action==='nursery'){
    const shoots=/树苗|树枝/.test(state.message||'')
    const n=state.qty||''
    if(shoots)return state.role==='man'?'我去挑'+n+'棵树苗，种到家边上。':'我去挖'+n+'棵树苗，省得以后跑远找树枝。'
    return state.role==='man'?'草根我来挖，种好了还得施肥。':'我去挖草根，再找点肥。'
  }
  if(action==='chest')return state.role==='lin'?'先把三块木板凑齐，我去做箱子。':'我来搭个箱子，给咱们腾点地方。'
  if(action==='winterstock')return state.role==='man'?'我先囤草和树枝，省得冬天满地找。':'我往营地箱里补点柴草。'
  if(action==='flinger')return state.role==='man'?'先把冰留好，我去备齿轮。':'我来装雪球发射器，尽量把家里都罩住。'
  if(action==='coolpack')return state.role==='man'?'我去凑冷火的材料，留着路上用。':'先备好冷火，出门心里有底。'
  if(state.noMonster&&action===state.requested)return state.role==='man'?'行，你这份我不放怪物肉。':'记下了，这锅不用怪物肉。'
  if(action==='surfnturf')return state.role==='man'?'我去钓几条鱼，这锅不放冰。':'先找鱼，最后一格给肉留着。'
  if(action==='soup'&&state.cheap)return state.role==='man'?'两块大肉配一块怪物肉，最后一格放浆果。':'我先凑够三份肉值，留一格放冰。'
  if(action==='meatballs'&&state.cheap)return '能用怪物肉就留着大肉，剩下三格我找便宜的配料。'
  if(action==='sail')return state.role==='man'?'我去扎个草筏，沿岸转一圈。':'我带上桨，先去近海看看。'
  if(action==='boards'&&state.qty){
    const go=state.destination==='chest'?'做好放箱里。':state.destination==='owner'?'做好带回来。':'我这就去找树。'
    return state.role==='man'?state.qty+'块板，要用'+(state.qty*4)+'根原木。'+go:'先去砍树，'+state.qty+'块木板'+go
  }
  if (action==='raid'){
    if(/^shadow_(?:knight|bishop|rook)$/.test(state.boss||''))return state.role==='lin'?'先看雕像缺哪一块，新月夜再敲。':'我先把雕像补齐，等新月再动手。'
    return state.role==='man'?'我先看看地形，留条退路。':'我先检查一下装备再靠近。'
  }
  if (action==='soup')return state.role==='man'?'我先找肉，每锅最多放一块怪物肉。':'先凑够肉，最后一格能省就省。'
  if (action==='stew')return '我来看看锅里能煮点什么。'
  if (action==='escort')return '走吧，我跟着你。'
  if (state.recipient && actText[action])return '我给'+({lin:'林野',man:'小满',owner:'你'})[state.recipient]+actText[action]+'。'
  return actText[action]?'我来'+actText[action]+'。':''
}

export function fact(state) {
  const precise=report(state)
  if(precise)return precise
  const question=state.message
  const bag=state.bag
  const step=(state.step || stateNames[state.current] || '歇着').replace(/(\d+)\/(\d+)/,'$1，目标$2')
  const askedTool=/斧|镐|锄/.test(question)
  if (state.trade && /给.*了|交.*了|收到了|拿到了|送.*了/.test(question) &&
      (!askedTool || (/斧/.test(question)?state.trade.includes('斧'):state.trade.includes('镐')))) return state.trade
  if (state.current==='wood' && /砍|开工/.test(question)) {
    if(/找|等|接/.test(step))return '还没开砍，在'+step+'。'
    const tool=(bag.axe||bag.goldenaxe)?'斧头在手，':''
    return tool+(state.worked?'砍倒了'+state.worked+'棵。':'正准备砍第一棵。')
  }
  if (/进度|怎么样了|在干|在做|做什么|干啥呢|做到哪/.test(question) && state.current!=='idle') {
    if (state.current==='escort')return '我跟着你呢。'
    if (state.current==='stay')return '我还在原地。'
    return '我在'+step+'。'
  }
  if(state.done && state.current==='idle' && /好[了没]|送|交|完|进度/.test(question)) return state.done.slice(0,30)
  const held=question.includes('燧石')||question.includes('遂石')?['燧石',bag.flint||0]:
    /斧头|斧子/.test(question)?['斧头',(bag.axe||0)+(bag.goldenaxe||0)]:
    /稿子|镐/.test(question)?['镐子',(bag.pickaxe||0)+(bag.goldenpickaxe||0)]:
    /树枝/.test(question)?['树枝',bag.twigs||0]:
    /木头|原木/.test(question)?['木头',bag.log||0]:
    /金[块子矿]/.test(question)?['金块',bag.goldnugget||0]:
    /石头|矿石/.test(question)?['石头',bag.rocks||0]:
    /草/.test(question)?['草',bag.grass||0]:
    /食物|吃的|浆果/.test(question)?['吃的',bag.food||0]:null
  if(held) {
    const [name,amount]=held
    const unit=name==='斧头'||name==='镐子'?'把':/树枝|木头/.test(name)?'根':/燧石|金块|石头/.test(name)?'块':'份'
    if (amount>0) return '我有'+amount+unit+name+'。'
    if (state.current!=='idle' && !['stay','escort','wait'].includes(state.current) && step) return '还没拿到'+name+'，正在'+step+'。'
    return '我身上没有'+name+'。'
  }
  if(state.current==='idle' && state.done) return state.done.slice(0,28)
  return state.current==='idle'?'我手头没活。':state.current==='escort'?'我跟着你呢。':state.current==='stay'?'我还在原地。':'我在'+step+'。'
}

function truthfulStatus(line,s) {
  const answer=fact(s)
  if(report(s))return answer
  const number=/\d|几[份个块棵根把]|多少|数量|还有.*[吗么]|有没|交给|做出来|斧头|镐子/
  if (!line || number.test(s.message) || /\d/.test(line) || conflict.test(line))return answer
  if(s.current==='escort'||s.current==='stay')return invalid(line,s,s.current)?answer:line
  const work=(s.step||'').match(/金矿|燧石|斧头|树枝|食物|矿|砍树|木头|科学机器|火坑|营地|箱子|草|镐|二本|避雷针|木甲|长矛|烤|火把|吃|探|休息|守/)
  return work && line.includes(work[0])?line:answer
}
// Only memories from the same character may support a claim about past play.
export function unsupported(line,s,memory={}) {
  if(wrongSource(line))return true
  if(/肉汤|肉丸/.test((s.message||'')+line)&&!/(?:炸鱼排|鱼排|不用|不要|不能|不放|没法|别放|别加|不行)/.test(line)&&
      /(?:用|放|配|加|拿|和|要|丢|掺).{0,5}(?:树枝|木棍|木头|猪皮|蜂刺)|(?:猪皮|树枝).{0,5}(?:入锅|当填料|凑数|垫底|代替肉)/.test(line))return true
  if(!line)return false
  if(badQuantity(line,s))return true
  const past=moments(s)
  if(past){
    const id=rememberedGoal(line)||rememberedGoal(s.message)
    const event=s.journey?.first?.[id]
    if(!event&&/没印象|没记住|没打过|不记得|想不起来|没经历过|还没有|没见过/.test(line))return false
    if(!event&&/打死|打败|击杀|打赢|拿下|击败|那(?:天|晚|次|场)|印象最深|最难忘|我记得|当然记得|收尾|最后一击/.test(line))return true
    if(event){
      if(event.role!==s.role&&/我(?:亲手|一个人|最后|自己|那时|当时)?(?:补|收尾|解决了|把.*打死|干掉|杀了|做出|造好|搭好)|我.*(?:最后一击|最后一刀)/.test(line))return true
      if(!event.assistDay&&/我们俩.*(?:一起打|合力|配合)|咱俩.*一起打/.test(line))return true
      for(const m of line.matchAll(/第([一二三四五六七八九十百千零两0-9]+)天/gu)){
        if(![event.day,event.assistDay].includes(spokenCount(m[1])))return true
      }
    }
  }
  if(s.requested==='nursery'){
    if(/松果|松树|种子|橡果|砍树|栽好啦|移完了|全种好了|移好了/.test(line))return true
    if(/树苗|树枝/.test(s.message||'')&&/挖草|草根|草丛/.test(line))return true
    if(/草根|草丛/.test(s.message||'')&&/树苗|树枝/.test(line))return true
    for(const m of line.matchAll(/([一二两三四五六七八九十百零〇0-9]+)(?:株|棵|丛)/gu)){
      if(s.qty&&spokenCount(m[1])!==s.qty)return true
    }
  }
  if(['winterstock','sail','nursery','soup','boards','gold','herd','meatballs','pighouse','raid'].includes(s.requested)&&
    /你(?:们)?(?:就|先|也|去|来|得|负责|帮我|专心|记得|顺手){0,3}(?:搞锅|做饭|去挖|挖矿|砍树|看锅|守家|看家|来带路|留意|替我|备料)|那就交给你/.test(line))return true
  if(s.noTrade&&/交易|猪王|换金/.test(line)&&!/不(?:去|找|跟|做|用|靠|会|拿|换)|没打算|别/.test(line))return true
  if(s.noMonster&&/怪物肉/.test(line.replace(/(?:不|没|别)(?:会|再|给你|往里|给这锅|去|用|加|放|拿|带|掺|要|碰|下|塞|一块)*怪物肉(?:干)?|怪物肉(?:干)?(?:就|都|可)?(?:不用|不放|不加|不碰|不下锅|留着|省下)/gu,'')))return true
  if(s.cheap&&!s.noMonster&&['soup','meatballs'].includes(s.requested)&&/大肉优先|优先(?:用|找)?大肉|只(?:拿|放|用)大肉|不省|多放大肉|不放怪物肉/.test(line))return true
  if((s.boss==='leif'||s.encounter?.id==='leif'||bossFromText(s.message||'')==='leif')&&/铥矿|远古矿/.test(line)&&
      !/不掉|不出|没有|掉不了|不会掉|没法|打不出|拿不到|找不到|要去|得去|下洞|去废墟/.test(line))return true
  if(s.requested==='chest'&&/箱.{0,5}(?:需要|用到|要|缺|得有|还差|要用|材料).{0,9}(?:草|树枝|石头|金子|木炭|绳子)/.test(line)&&!/不用|不需要|不缺/.test(line))return true
  if(s.requested==='raid'&&!s.encounter?.prepared&&/(?:东西|补给|物资|装备|药|武器|家伙)(?:都|已经|全|可算|早就|我)?(?:带齐|备齐|齐了|准备好|装好|拿好)(?:啦|了|喽)|一切就绪/.test(line)&&!/等|先|没|再看|看看|确认/.test(line))return true
  if(s.requested==='sail'&&/下水了|上船了|离岸了|划出去啦|靠岸了|别把我弄丢|一起上船|你带路|你(?:来|去|先)(?:划|带|找|弄)|已(?:经)?(?:上船|下水|离岸)/.test(line))return true
  if(!s.message&&s.life?.hunger<35&&s.bag){
    if(!s.bag.smallmeat&&/(?:烤|手里有|还有|刚捡了).{0,3}小肉/.test(line)&&!/先去找|得去找|要是|要有|没[有了]?小肉/.test(line))return true
    if(!s.bag.meat&&/(?:烤|手里有|还有|刚捡了).{0,3}大肉/.test(line)&&!/去找|要是|没[有了]?大肉/.test(line))return true
  }
  if(s.message&&/(?:你们|你)(?:先|也|就|去|要|得|给我|负责|帮我)?(?:看着锅|收拾收拾|帮我守|看好锅|把锅边留着|给我守着|再给我)/.test(line))return true
  if(s.requested==='stay'&&/备个火把|你那边有|你要记得|你先去|天黑了你/.test(line))return true
  if(s.requested==='raid'&&/(?:\d+\s*(?:血|点血|%|％)|(?:木甲|精神值|生命|血量|饱食|护甲|防御|耐久)\s*\d+|稳过|稳拿下|保证.*打赢)/.test(line))return true
  if(s.requested==='strategy'&&/你取吧|你定吧|听你安排|你先说|等你指挥|我没想好|等你决定|听你的就是|你来安排|听着呢|我们听着/.test(line))return true
  if(['soup','gold','boards','meatballs','pighouse'].includes(s.requested)&&/你(?:们)?(?:先|去|来|得|负责|帮我|也帮我|帮忙)(?:把|去|给|帮|来|找|守|腾|弄|砍|挖|留意|注意|看看|看着|捡|收|准备)/.test(line))return true
  if(['soup','meatballs','bunnystew','dumplings','surfnturf','fishsticks','trailmix','stew','recipe'].includes(s.requested)||['soup','meatballs','stew'].includes(s.current)){
    const recipe=line.replace(/(?:别|不能|不许|不放|不用|不能放|不能用|不吃|没法用|不可以用|别用|别放)(?:拿|放|使用|用|把)?(?:猪皮|木炭|松果|皮革|蜘蛛丝|蛛丝)/g,'')
    if(/(?:猪皮|松果|木炭|皮革|蜘蛛丝|蛛丝).{0,7}(?:入锅|下锅|凑|炖|顶|当肉|当配料|代替|煮|肉值|补肉)|(?:拿|放|用|配|换成|加|再找|掺).{0,6}(?:猪皮|松果|木炭|皮革|蜘蛛丝|蛛丝)/.test(recipe)&&!/不能|不行|不算|没法|不可以|不适合/.test(recipe))return true
  }
  if(s.requested==='soup'||s.current==='soup'||s.requested==='recipe'&&/肉汤/.test(s.message||'')){
    const vegetables='(?:浆果|橡果|桦栗果|胡萝卜|素菜|素食|蔬菜|冰块|冰)'
    const fillers=line.match(/浆果|橡果|桦栗果|胡萝卜|冰(?!箱|矿|川|帽)/g)||[]
    const alternatives=/(?:或者|或是|或|也能换|也可以|二选一|任选|没.{1,3}就|没有.{1,4}用|不要|不能|别放|换成|只选|不要混)/.test(line)
    if(!alternatives&&(/(?:每锅|这锅|放|加|拿|配|补|填|塞|省|煮|做汤)/.test(line))&&
        (new Set(fillers).size>1||/(?:[二两三四234]个?)(?:颗|份|块|格|根)?(?:浆果|冰块?|胡萝卜)|[两二三234]格(?:填料|素菜)/.test(line)))return true
    if(new RegExp('(?:大肉|肉值|肉不够).{0,9}(?:用|拿|换成)'+vegetables+'.{0,6}(?:代替|替|顶|补|填)|'+vegetables+'.{0,7}(?:替代|代替|能顶|算|顶替|抵).{0,4}(?:肉值|大肉|一份肉)').test(line)&&
       !/不(?:能|算|可以|行)|不能拿|不增加|不够肉值/.test(line))return true
    if(/(?:只要|只用|一块|一份|用一个)怪物肉.{0,6}(?:三块冰|三颗浆果|三个浆果).{0,10}肉汤|(?:两份|两块|两片|两个|三块)怪物肉/.test(line)&&!/别放|不能|不可以|不要/.test(line))return true
  }
  if(!s.message||s.requested==='strategy'||s.requested==='chat'){
    if(/(?:你俩|你们|你)(?:俩|也|可|都|先|再|就|去|来|得|记得|赶快|赶紧|千万|务必|帮忙|负责|去帮我|顺便|帮我|把){1,5}(?:.{0,7})(?:砍树|收拾|挖矿|打猎|看火|捡点|劈柴|找金子|备好|收草|造锅|守家|当苦力|加把劲)/.test(line)
       &&!/咱们|我们一起|你想|要不要|要不|愿意|可以吗/.test(line))return true
    if(/(?:(?:记得|得|得先|要|多)捡点|就当|拿.{1,7}当).{0,12}(?:工钱|报酬|辛苦费)/.test(line)&&/真棒|厉害|辛苦|多亏|感谢|谢谢/.test(s.message||''))return true
    if(/(?:以后|这下|我|咱们|已经|终于).{0,6}(?:毕业了|通关了|所有首领都打完|全图鉴了)/.test(line)&&
        !(s.journey?.tech===5&&s.journey?.items===3&&s.journey?.required>0&&s.journey.kills===s.journey.required))return true
    if(s.milestone==='ancient'&&/(?:做出|做完|装备|戴上|穿上|拿到).{0,4}(?:皇冠|铥矿甲|铥矿棒|远古装备)/.test(line))return true
  }
  const order=s.commitment
  if(order&&!s.message&&order.target>0){
    const remaining=Math.max(0,order.target-(order.made||0))
    const progress=line.match(/(?:还差|还缺|只差|只剩|还剩)([0-9零一二三四五六七八九十两]+)(?:份|碗|锅|只|头|块|张)/)
    if(progress&&!/还差.*(?:食材|材料|肉值|大肉|小肉|草|原木|木头|猪皮|金矿)/.test(line)){
      const raw=progress[1].replace('两','二')
      const [a,b]=raw.split('十')
      const digit=t=>'零一二三四五六七八九'.indexOf(t)
      const number=Number(raw)||(b===undefined?digit(a):10*(a?digit(a):1)+(b?digit(b):0))
      if(number!==remaining)return true
    }
    if(remaining>1&&/(?:最后一|收尾了|一锅.{0,6}齐|再.{0,4}一(?:碗|份|锅|头|张|块).{0,6}(?:够|好|完|齐|交差))/.test(line))return true
  }
  if(s.aside&&/(?:你俩|你们俩|玩家|队长|主人|照做|收到|马上去|我这就|记得|请你|你去|你负责|交给你|听你的|真棒呀|加把劲|(?:我要|我来|我去|帮你|帮我).{0,7}(?:做|找|拿|弄|捡|砍|打|送|挖)|(?:刚才|上回|昨天).{0,8}(?:捡|给|送|打|砍|杀)|[0-9])/u.test(line))return true
  if(/(?:火堆|火坑|营火|火边).{0,10}(?:回满|恢复|补满|充能|补充).{0,5}(?:火把|提灯|灯油|耐久)|(?:火把|提灯).{0,6}(?:放到|扔到|拿到|靠近).{0,5}火.{0,4}(?:补|充|回)|(?:图鉴|任务栏|成就系统).{0,5}(?:点满|满了|完成|记满)/.test(line))return true
  if(s.message&&/催我干活|又催|别催我|你怎么又|你烦不烦|你自己不会|你比.*急|又要我|活该你|自己去做/.test(line))return true
  if(!s.land?.includes('金矿') && /金矿就在|金矿在[东西南北]|矿脉.*[肥富]|那边.*有金矿/.test(line))return true
  if(/[仝]|[�]|(对吧|你说呢|好不好).*(对吧|你说呢|好不好)|我是(?:AI|人工智能|语言模型)|模型|系统提示|现在我将|身为.*助手|做为.*助手/.test(line))return true
  if(!s.message||s.aside){
    if(/恐鸟喙|恐惧鸟|被鸟啄|爬行梦魇|爬影|恐惧尖嘴/.test(line)&&/terrorbeak|crawlinghorror|尖喙|爬行恐惧/.test([s.life?.enemy,s.life?.injury].join(' ')))return true
    if(/再也不怕断粮|保证饿不死|以后不愁吃|包你通关|绝对安全|稳赢|稳过|包过/.test(line))return true
    if(/(?:满血|血回满了)/.test(line)&&s.life?.health<(s.role==='lin'?175:150))return true
    const structures=[[/科学机器|一本/,'science'],[/炼金引擎|二本/,'lab'],[/灵子分解器|三本/,'magic'],[/暗影操控器|四本/,'shadow'],[/锅/,'pot'],[/避雷针/,'rod'],[/冰箱/,'fridge']]
    const built=/(?:建|造|搭|架|立|摆|做|修)(?:好|完|出|起来).{0,2}(?:了|啦|喽|咯|！|。)|搞定了|已(?:经)?(?:搞定|建|搭|有)/
    if(built.test(line)&&!/要是|等.{0,7}(?:好了|好再|建完)|还没|没能/.test(line)){
      for(const [test,k] of structures){
        if(test.test(line)&&s.milestone!==k&&s.aside!==k&&!s.campState?.have?.includes(k))return true
      }
    }
    if(/(?:已经|刚刚|刚才|刚|总算|终于|就|都)?(?:打死|宰了|灭了|杀了|拿下|击败|打赢|杀光|全解决了)/.test(line)&&
        !/(?:去|等我|要|争取|想|打算|怎么|再|还没|没能|能不能|能否).{0,3}(?:打死|宰了|灭了|杀了|拿下|击败|打赢)/.test(line)&&
        !['victory','hunt'].includes(s.milestone)&&s.aside!=='victory'&&!/打倒|击败|已解决|打赢/.test(s.result||''))return true
    if(/(?:交齐了|给你送到了|给你放(?:进|在)|放箱子里了|都装进箱子了|已交付)/.test(line)&&s.milestone!=='delivery'&&!/已交付|放在.*脚边/.test(s.result||''))return true
    const day=line.match(/第([一二三四五六七八九十\d]+)天/)
    if(day){
      const [a,b]=day[1].split('十'),digit=w=>'零一二三四五六七八九'.indexOf(w)
      const d=Number(day[1])||(b===undefined?digit(a):(a?digit(a):1)*10+(b?digit(b):0))
      if(d!==s.day&&!/之前|记得|那会儿/.test(line))return true
    }
    if(/(?:四本|暗影操控器).{0,5}(?:6|六)(?:个|根|块|份)?活木|暗影操控器.{0,4}(?:4|四)(?:个|份)?噩梦/.test(line))return true
    if(/(?:帮我|你去|你去帮|你给我|交给你|你负责).{0,5}(?:砍|收|挖|捡|看着|做|造|守着|采|带)/.test(line))return true
  }
  if(s.requested==='chat'){
    const attributed=/(?:林野|小满)(?:刚才|刚|之前|上次|跟我|还)?(?:说|让我|告诉我|答应|许诺|夸)(.{2,14})/.exec(line)
    if(attributed&&![s.mate?.said,...(s.lastLines||[]),...(memory.events||[])].join(' ').includes(attributed[1].replace(/[，。！？].*$/,'')))return true
    if(/(?:帐篷|冰箱|猪屋|猪人房).{0,6}(?:归|是我的|留给|让给|给你睡)/.test(line)&&!/帐篷|冰箱|猪屋|猪人房/.test(s.message))return true
    const naming=/给.{0,10}(取|起).{0,3}名|起个名字|叫个啥|帮.*取名|叫什么好/.test(s.message)
    if(naming&&(/(?:就叫|叫|叫做|不如叫|我选|我投|我提|取名)[。，！]?$|你觉得呢|你有啥|想不出|你起|脑子一片|没主意|不知道|你先|你定|你想|让我想|还没想/.test(line)||!/(?:叫|我选|我投|我提|我起|「|“|名字|营地|镇|驿站|山庄|窝|村|堡|谷|小屋)/.test(line)))return true
    if(/林野|小满|你俩|你们/.test(line)&&s.team&&s.team!=='both'&&!/林野|小满/.test(s.message))return true
    if(/你.*加把劲|活归你|轮到你|该你干|你去干|换你来|你得努力|跟着我们混|饿不着|嫌你|别拖后腿|保你|你就躺|躺好|带你飞/.test(line)&&/厉害|真棒|谢谢|辛苦|多亏|好强/.test(s.message))return true
    if(/到处是|全是|刚看见|我看到|旁边有|附近有|全都[是有]|到处都|地上有|后面有|前面有|背后有|脚底下有/.test(line)&&/触手|蜘蛛|野牛|怪物|猎犬|巨鹿|树精|高脚鸟/.test(line))return true
    if(/辛苦|真棒|厉害|多亏|谢谢/.test(s.message)&&/别互相|别瞎|少来|别说了|别贫|别扯|赶紧去|你去干|不用废话/.test(line))return true
    const emotional=/不开心|拖累|难过|做不好|沮丧|委屈|好烦|好累|有点累|伤心|没意思|安慰|没用|害怕|陪我|压力/.test(s.message)
    if(emotional && /多余的|问题多余|问题.{0,4}多余|问得多余|别瞎问|别问这种|想太多|有啥可问|问这个干吗|没必要问|跟上就好|你只要跟|别想多|多虑了|多心了|瞎想|瞎猜|谁说的|想多了|想太多|矫情|废物|又不是|就你|你也配|怪你|你傻|别烦|闭嘴|你菜|拖后腿|活该|有啥好|至于吗|随你|自己想|别装|脑子|别作|没什么大不了/.test(line))return true
    if(emotional && /斧|木头|砍树|浆果|采集|挖矿|你.*找吃的|你.*捡|你.*做了|你手里|你背包|干活|分工|物资|你.*有用|你.*贡献/.test(line))return true
    if(s.ghost && /我.{0,6}(?:飘|当鬼|变成幽灵|变鬼|被打死)|(?:刚才|刚刚|时候|一下|就是|那会儿).{0,4}飘|(?:^|[，。])飘(?:回|走|起来|过去|着)/.test(line))return true
    if(s.ghost&&/(?:赶紧|我就|我还|我当时|我刚才).{0,5}(?:追了|跟着飘|去追|拿着心|守着你|捡装备|把你救)/.test(line)&&!/追|救过我/.test(s.message))return true
    if(s.ghost&&/复活石|复活台|复活门|复活祭坛|救赎之心|恶魔之门|被狗追|被蜘蛛咬/.test(line)&&!/复活石|复活台|复活门|复活祭坛|救赎之心|恶魔之门|被狗追|被蜘蛛咬/.test(s.message))return true
    if(s.ghost&&/你.{0,8}(?:很快|马上|已经|肯定|一定|这就|一会儿).{0,5}(?:活|回来|回来啦|得救)|(?:我|咱俩|我们).{0,7}(?:救回|拉起来了|复活了你)|你(?:又|已经|现在)?(?:活了|活过来了|回来了)|我(?:一直|全程).{0,6}(?:盯着你|跟着你|守着你)/.test(line))return true
    if(s.nextSpeaker&&s.mate?.said&&/说得对|我也一样|我也是|我也觉得|说得没错/.test(line)&&
        /害怕|慌|紧张|担心|拖累|不开心|难过/.test(s.message))return true
    const claims=/你(?:明明|刚才|刚刚|不是|可|又|还|正|也|刚|昨天|今早|上次|都|就|在|扛着|手里拿着|一直|正在|亲自|偷偷|已经|先前|这么|总是){0,5}(砍树|捡|拿着|扛着|造了|杀了|挖矿|在找|采了|做了|追着|迷路|给了我|帮了我|送了我|帮我|把.*给我)/.exec(line)
    if(claims&&!/要不要|能不能|可以|能帮|一起|还想|愿意|想不想|要不/.test(line) &&
        ![s.message,...(memory.events||[]).filter(v=>v.includes('玩家说'))].join(' ').includes(claims[1]))return true
  }
  if(s.requested==='strategy'&&/名字|谁说|没用的|拖累|别想|伤心|别哭|陪我|别这么说|谁不是慢慢来|感受我懂/.test(line)&&!/名字|拖累|伤心|别哭|陪我/.test(s.message))return true
  if(s.ghost&&/幽灵也能干活|你.{0,5}(砍点|挖点|拿着|帮我打|捡点|点火|生火)/.test(line))return true
  if(/(?:田|菜地|庄稼).{0,7}松果|松果.{0,7}(?:农田|菜地)/.test(line))return true
  if(/(?:烤|煮|吃|炖|嚼).{0,4}(?:松果|松子|树枝|木炭|木头|草绳)|(?:松果|树枝).{0,5}(?:垫肚子|垫垫|填肚子|充饥|当饭)/.test(line))return true
  const sources=[s.message,s.trade,s.done,s.event,s.result,...(memory.events??[]),...(past??[]).map(v=>v.experience)].filter(Boolean).join(' ')
  const old=/第[一二三四五六七八九十\d]+天|昨天|上次|那天|之前你|刚才你|还记得你|你曾经|当时你|那次|你.{0,3}(?:才来|之前|当时|昨天|先前|刚才|那会儿)/.test(line)
  const attributed=line.match(/(?:你|你们).{0,13}?(?:帮我|帮咱|帮大家|把|还嫌|说过|送过|给过|救过|捡了|砍了|带我|扛了|做了|已经|昨天|上次|当年|记不记得|还记得).{0,10}/)
  if(attributed && s.requested==='chat' && !/要不|想不想|能不能|会不会|还记得|记不记得|要不要|可以|愿意|一起去|帮我想/.test(attributed[0])) {
    const story=attributed[0].replace(/^你们?/,'')
    const known=[s.message,s.trade,...(memory.events??[])].filter(Boolean).join(' ')
    if(story.length>=3 && !known.includes(story) && (old||/过|了|曾|嫌|昨天|当年|之前/.test(story)))return true
  }
  if(old && /你|咱们|我们/.test(line)) {
    for (const detail of ['下矿','挖矿','救我','救了','砍树','丢了','迷路','打败','死了','被狗','追着','捡到','摔了','烧了','独自','一个人','说过','答应过']) {
      if(line.includes(detail)&&!sources.includes(detail))return true
    }
  }
  if(/(给你|帮你|我去|我来|明天).{0,8}(帐篷|造船)/.test(line))return true
  if(!s.message&&/附近|过来|就在|追我|盯上我|前面有|刚看见/.test(line)){
    const observer=[s.life?.enemy,s.encounter?.name,s.life?.injury,s.event].filter(Boolean).join(' ')
    for(const [cue,source] of [[/猎狗|猎犬/,/hound|猎狗|猎犬/],[/巨鹿/,/deerclops|巨鹿/],[/高脚鸟/,/tallbird|高脚鸟/],[/蜘蛛/,/spider|蜘蛛/]]){
      if(cue.test(line)&&!source.test(observer))return true
    }
  }
  if(!s.kitchen?.owned && /(给你|帮你|我去|我来|明天).{0,8}肉丸/.test(line))return true
  if(/(?:金块|金子|黄金).{0,5}(?:够了|齐了|够用)/.test(line)&&s.campState?.needs?.[/二本|炼金/.test(line)?'lab':s.current]?.goldnugget>0)return true
  if(/(?:我在|我正|我还在|正在)(?:捡|找|采|挖|砍)/.test(line)&&s.requested==='chat'){
    const doing=[s.step,s.task,stateNames[s.current]].join(' ')
    if(['草','矿','树枝','木头','浆果','燧石','石头','金子'].some(what=>line.includes(what)&&!doing.includes(what)&&!(s.current==='food'&&what==='浆果')))return true
  }
  if(!s.message && s.lastLines?.some(previous=>/搞定了|立起来|归个档/.test(line)&&/搞定了|立起来|归个档/.test(previous)))return true
  return false
}
export function utterance(actor,state,answer,now=Date.now(),memory={}) {
  if(!state.canSpeak) return ''
  const explicit=!!state.message
  const team=actor.split(':')[0]
  const recent=(talkLog.get(team)||[]).filter(entry=>now-entry.time<180000)
  const interval=(state.milestone?12:state.interval||55)*1000
  const urgent=!!state.life?.enemy || state.life?.health<38 || state.life?.hunger<28
  let line=strip(String(answer.say||'').replace(/[\u0000-\u001f<>]/g,'').replace(/秋秋天|夏夏天|冬冬天|春春天/g,word=>word.slice(1)).trim())
  // If generation stopped after a connector, keep the last complete
  // thought. Let the normal retry policy handle a wholly unfinished reply.
  if(/(?:比叫|刚想说|要不是|然后我|不如叫|我要把|以后咱|要是你|那我先把|我打算先|说起来我|因为我|不然就|我还以为|我准备把|还有那个|[，、,：:])$/u.test(line)){
    line=line.match(/^(.*[。！？!?])/u)?.[1]||''
  }
  if(!explicit||state.requested!=='chat')line=localItems(speakDirections(line))
  if(unsupported(line,state,memory)) line=line.split(/(?<=[。！？])/u).filter(part=>!unsupported(part,state,memory)).join('')
  line=nameAnswer(state,memory,line)
  const factual=['inventory','supply','recipe','status'].includes(state.requested) || state.requested==='chat'&&!!askedName(state.message)
  if(state.requested==='strategy' && !line && !state.nextSpeaker && answer.aim&&!/[a-zA-Z]/.test(answer.aim))line='我先'+answer.aim.replace(/^我(?:来|先|去)?/,'')+'。'
  if(state.joint&&state.qty&&state.requested!=='status'){
    const unit=({boards:'块木板',gold:'块金子',soup:'碗肉汤',meatballs:'份肉丸',bunnystew:'锅兔肉炖菜',surfnturf:'份海鲜牛排',fishsticks:'份炸鱼排',dumplings:'份饺子',trailmix:'份什锦干果',pigskin:'张猪皮',charcoal:'块木炭'})[state.requested]
    if(unit) {
      if(state.nextSpeaker&&state.mate?.said){
        if(/负责|分工|我来|你做/.test(state.mate.said))line=''
        else line='我这边做'+state.qty+unit+'。'
      }else line='我来'+state.qty+unit+'，'+(state.role==='lin'?'小满':'林野')+'那边'+(state.joint-state.qty)+unit[0]+'。'
    }
  } else if (state.fromBag||['inventory','supply','recipe'].includes(state.requested))line=report(state)
  else if (state.requested==='status') line=truthfulStatus(line,state)
  else if (explicit && !['chat','strategy'].includes(state.requested)) {
    line=line.replace(fluff,'')
    if (invalid(line,state,answer.action)) line=fallback(state,answer.action)
    if(answer.action==='escort'&&state.requested==='escort'&&!/(跟|走|后|身边|带路|掉队|并肩|别甩)/.test(line))line=fallback(state,answer.action)
  }
  if(explicit&&state.requested==='strategy'&&(!line||/^(嗯|好|行|收到)[，。！! ]*$/.test(line)))line=firstStep(state,answer)
  if(explicit&&state.requested==='strategy'&&/^(?:接下来|收到|现在|好的|明白)[，,]/.test(line))line=line.replace(fluff,'')
  if(!explicit && state.milestone==='delivery' && state.lastOrder?.summary){
    const message=state.lastOrder.summary
    const fact=message.match(/^(.{1,10})已交付(\d+)\/\d+(.*)/)
    if(fact){
      const [,what,qty,where]=fact
      const basket=where.match(/箱内(\d+)/)?.[1],floor=where.match(/脚边(\d+)/)?.[1]
      const unit=what==='肉汤'?'碗':/金块|木板|木炭/.test(what)?'块':what==='猪皮'?'张':'份'
      if(basket&&floor)line=what+'齐了，箱里'+basket+unit+'，脚边'+floor+unit+'。'
      else line=qty+unit+what+(basket?'都放箱子里了。':state.ghost?'放回营地了。':'给你放脚边了。')
    }
  }
  if(!explicit && state.commitment && (/(交齐|做完了|送到了|全杀了|搞定了|出锅了|已经做好)/.test(line)||/兔子.*大肉|兔洞.*大肉/.test(line)))line=''
  if(!explicit) {
    if(!state.milestone&&/先.{0,6}再说|先去.{0,5}再去|我去.{0,7}再回/.test(line)&&state.lastLines?.some(v=>/再说|再去|再回/.test(v)))return ''
    if(!urgent && !state.milestone && (!state.event && !state.review || /^(好|行|嗯|收到)|我(先|再|去|接着|这就|在|来|要)|转转|准备去|找找|继续|背包里/.test(line)))return ''
    if (!urgent && recent.some(entry=>now-entry.time<interval)) return ''
    if (urgent && recent.some(entry=>!entry.explicit && now-entry.time<12000))return ''
  }
  if(explicit&&!state.nextSpeaker&&state.requested==='strategy'&&
      (!line||!/[^好行收到嗯哦懂啦啊呀了嘞！。，, ]/.test(line)||/[a-z_]{3,}/i.test(line)||
       recent.some(entry=>now-entry.time<12000&&similar(entry.id,signature(line)))))line=firstStep(state,answer)
  if (/^(?:好|行|好的|好嘞|没问题|知道了|收到|明白|嗯|哦)[，。！!]?$/u.test(line))return ''
  if(!line || /[a-z_]{3,}/i.test(line) || [...line.replace(common,'')].length<2)return ''
  const limit=factual?56:state.requested==='chat'?44:30
  if([...line].length>limit){
    line=line.split(/(?<=[。！!？?])/u).find(part=>part.length>2&&part.length<=limit)||''
  }
  if(!line&&explicit&&!state.nextSpeaker&&!state.joint&&!state.fromBag&&!factual&&
      !['chat','strategy'].includes(state.requested)&&answer.action!=='continue')line=fallback(state,answer.action)
  // Short corrections can follow a nearly identical request. Let the new
  // constraint replace the old confirmation, but keep suppressing echoes.
  if(explicit&&!factual&&!state.joint&&!state.nextSpeaker&&!state.fromBag&&answer.action===state.requested&&
    (state.noTrade||state.noMonster)&&recent.some(entry=>entry.actor===actor&&now-entry.time<12000&&similar(entry.id,signature(line))))
    line=state.noTrade?'不做交易，我拿镐子去。':'那就用普通肉，怪物肉不下锅。'
  if(explicit&&!state.nextSpeaker&&state.requested==='strategy'&&
      (!line||recent.some(entry=>now-entry.time<12000&&similar(entry.id,signature(line))))){
    const actual={wood:'木料这边我来。',mine:'石料这趟归我。',food:'我先把晚饭安排上。',lab:'我来管二本。',gold:'我去找金子。',camp:'我负责搭火坑。'}
    line=actual[answer.action]||firstStep(state,answer)
  }
  let id=signature(line)
  if(explicit&&!state.nextSpeaker&&answer.action==='escort'&&state.requested==='escort'&&
    (!id||recent.some(entry=>now-entry.time<12000&&similar(entry.id,id)))){
    const alternate=state.role==='man'?'我就在你身边，带路吧。':'你走前头，我跟上。'
    if(!recent.some(entry=>entry.actor===actor&&now-entry.time<6000&&similar(entry.id,signature(alternate))))line=alternate
    id=signature(line)
  }
  if(!id)return ''
  if (!factual && state.nextSpeaker && state.mate?.said) {
    const heard=state.mate.said
    if(similar(signature(heard),id))return ''
    if(!/各自|每个|一人|分别|都说/.test(state.message||'')){
      if(/让我静静|别说话|让我安静|安静一会|不用安慰/.test(state.message||''))return ''
      const shared=[/(?:慌|怕|吓|紧张|担心)(?:倒是?|嘛|倒也|还|我)?(?:没|不至于|谈不上|没有)|(?:没|没有|没啥|倒是没|没怎么|没太|不太|不算|不至于|也不)(?:慌|怕|吓|紧张|担心)/,
        /(?:看见|看到|瞧见|一见|一看|看着)你(?:倒|变|飘|躺|没血|成鬼).{0,13}(?:停了|空了|漏了|咯噔|紧了|愣|沉|慌|吓|揪)/,
        /(?:砍.{0,4}树|伐木).{0,8}(?:疼|抖|累|酸|断|起劲|更有劲|使劲)|(?:疼|抖|累|酸).{0,6}砍树/,/辛苦|客气|应该的|干活.*(?:爽|瘾|高兴|快乐)/,/我在听|听你说|说说看|说来听|慢慢说/,/怕.*(?:丢|跑远|找不|飘远)/,/别急|不着急|慢慢来|不用急/,/交给我|我来了|包在我身上/]
      const echo=piece=>shared.some(re=>re.test(piece)&&re.test(heard))
      if(echo(line)){
        const parts=line.split(/(?<=[。！？!?])/u).filter(part=>part.length>3&&!echo(part)&&!similar(signature(heard),signature(part)))
        const newIdea=parts.find(part=>!/^(?:但|不过|就是|所以|然后|才|可我|只是|也|而且|因为)/.test(part))
        if(!newIdea)return ''
        line=newIdea
        id=signature(line)
        if(!id)return ''
      }
    }
  }
  if(!explicit && state.lastLines?.some(previous=>similar(signature(previous.replace(/^.*?说：/,'')),id)))return ''
  if (!factual && recent.some(entry=>similar(entry.id,id) && (entry.actor===actor||state.requested!=='status') &&
      now-entry.time<(explicit?(state.requested==='status'?1800:12000):150000)))return ''
  recent.push({actor,id,time:now,explicit})
  if(talkLog.size>=64 && !talkLog.has(team)) talkLog.delete(talkLog.keys().next().value)
  talkLog.set(team,recent.slice(-16))
  return line
}
