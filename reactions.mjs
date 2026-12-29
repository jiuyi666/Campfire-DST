import {moments} from './journey.mjs'
import {bossAdvice,bossFromText} from './bosses.mjs'
// Distinguish facts heard in chat from what a character has actually seen.
// Mood choices are tied to an event. Wording and selection stay with the player model.
const sceneNames={ancient:'刚走到一座完整的远古伪科学站前',ruinshat:'刚做出铥矿皇冠',armorruins:'刚做出铥矿甲',ruins_bat:'刚做出铥矿棒',magic:'搭好了灵子分解器',shadow:'在营地建好了暗影操控器',camp:'刚搭好火坑',science:'科学机器第一次转起来了',lab:'炼金引擎刚建成',chest:'收拾出第一个储物箱',rod:'避雷针做好了',pot:'刚架好一口锅',ghost:'刚看见朋友变成幽灵',reunion:'朋友刚复活',trade:'收到搭档给的物品',rescued:'刚被救起来'}
const all=['平静','开心','担心','紧张','好奇','得意','疲惫','感激','调皮']
const fun=['开心','得意','调皮','感激']
const warm=['担心','平静','感激']
const threat=['紧张','担心','疲惫']
export function situation(s){
  const message=s.message||''
  if(s.aside){
    const event=sceneNames[s.aside]||({aid:'刚匀了一份口粮',meal:'做了一锅饭',victory:'打赢了一场硬仗'})[s.aside]||'搭档有了新收获'
    const kindness=['trade','aid','rescued','reunion'].includes(s.aside)
    return {cue:'说话的是'+s.mate.name+'。搭档这边发生了这件事，'+event+'。回应他那句话，别给真人派活，别重新报菜名和数量。',moods:kindness?['感激','平静','开心']:['开心','得意','调皮','好奇','平静']}
  }
  const stories=moments(s)
  if(stories)return {cue:stories.length?
    '朋友在聊这局共同经历。挑一件往事说说你自己的感受，把具体名字说出来。只用这一局的记录，没亲手做的事别抢功，也别编朋友当时在做什么。'+
    (s.nextSpeaker?'搭档已经说过的可以接句感受，换件往事或安静听。':'说起来像一起玩过，别照着日期念。'):
    '还没有这件事的可靠回忆。直说没印象，别顺着问题捏造经历，也别开始新任务。',moods:stories.length?['感激','开心','得意','调皮','平静']:['平静','好奇']}
  if(message&&s.requested==='chat'&&/打法|怎么|如何|掉落|掉什么|掉铥|带什么|能不能|能掉|怎样/.test(message)){
    const idea=bossAdvice(bossFromText(message))
    if(idea)return {cue:'这是问打法，不要出发。'+idea+'把最相关的事实用一句口语说清楚。没打过也能聊打法，不要虚构战绩。',moods:['平静','得意','好奇']}
  }
  if(message&&s.requested==='strategy')return {cue:'朋友让你自己做主。说你自己准备做的第一件事就够了。不要把选择和任务交还给朋友。',moods:['平静','好奇','开心']}
  if(message&&s.requested==='stay')return {cue:'原地停下，在你现在的位置等朋友。不返回营地，不继续干其他事。',moods:['平静','开心']}
  if(message&&s.requested==='nursery'){
    const sapling=/树苗|树枝苗|树枝/.test(message)
    const what=sapling?'挖能采树枝的小树苗，连根移栽到营地边上。':'用铲子带回草根，种下后还要上肥。'
    return {cue:'这单要'+what+'回应一件你会做的事。草和树枝苗不靠种子，不是长成树的松果。不许把活派给玩家。',moods:['开心','好奇','平静']}
  }
  if(message&&s.requested==='chest')return {cue:'先把箱子造好。一口普通木箱用三块木板，需要一本。只聊你眼下先做什么，不说已经造好，不拿做工具的材料当箱子配方。',moods:['平静','开心','好奇']}
  if(message&&s.requested==='flinger')return {cue:'朋友让你做雪球发射器保护家里。需要二本、两份齿轮、十五块冰和两份电子元件。别说已经做好，也别与冷火坑混淆。',moods:['平静','开心','担心']}
  if(message&&s.requested==='coolpack')return {cue:'要预制一堆冷火，三份草、两块硝石，第一次需要一本。先回应自己会做的事，别承诺帮人永久降温。',moods:['平静','开心','担心']}
  if(message&&s.requested==='winterstock')return {cue:'你接的是备冬的柴草。营地箱里要留草、树枝和木头，自己随身留好火把的料。说一句自己的打算，不安排朋友干其他活。',moods:['平静','开心','好奇']}
  if(message&&s.requested==='sail')return {cue:'你自己准备草筏和桨，近岸探路，留好回程。不要喊玩家上船或让他来带路，没下水前不要说已经离岸。',moods:['好奇','开心','平静']}
  if(message&&s.requested==='boards'&&s.qty)return {cue:'你负责'+s.qty+'块木板，共耗'+(s.qty*4)+'根原木。口头回应第一步即可，别重新算数，不要安排对方干活。',moods:['平静','开心','得意']}
  if(message&&s.requested==='raid')return {cue:'朋友托你迎战。先检查装备和能补血的东西，再看地形。还没验过物资别说都齐了。只随口说自己接下来做的一件事，别念数字、承诺稳赢或派活。',moods:['平静','紧张','得意']}
  if(message&&s.noTrade&&s.requested==='gold')return {cue:'这单约定只去找金矿，不做交易。说自己准备镐子或去找矿，按约定交货。',moods:['平静','开心']}
  if(message&&s.noMonster)return {cue:'这道菜不用怪物肉。只说你会用普通肉，别承诺额外材料，不假装已经有食材。猪皮不能吃，绝对不是肉。',moods:['平静','开心']}
  if(message&&s.requested==='surfnturf')return {cue:'你接了海鲜牛排的活，先钓鱼。三块小鱼肉和一块大肉，不加冰，恢复生命和精神。',moods:['平静','开心','得意']}
  if(message&&s.cheap&&['soup','meatballs'].includes(s.requested)){
    const idea=s.requested==='soup'?'这锅优先两块大肉和一块怪物肉，最后只有一格，选浆果就不放冰。别同时提两种填料。':'可以用一块怪物肉和三个便宜的填料，不能混进第二块怪物肉。'
    return {cue:'朋友说了想省料。'+idea+'说一个你要用的省料办法，不要说已拿到材料。',moods:['平静','开心','得意']}
  }
  if(message&&s.requested==='soup')return {cue:'对方要的是肉汤。每锅先凑够三份肉值，怪物肉最多用一份。剩一格才用浆果或冰，不要说拿素菜替大肉。像队友那样简短回应。',moods:['平静','开心','得意']}
  if(!message&&['ancient','ruinshat','armorruins','ruins_bat'].includes(s.milestone)){
    const action=s.milestone==='ancient'?'只说认出遗迹时的第一反应，不能把找到科技台说成已经做出装备。':'只谈这件新装备，体验或玩笑均可，别说其他装备或首领也完成了。'
    return {cue:sceneNames[s.milestone]+'。'+action+' 别念图鉴，也别分派下一项任务。',moods:['开心','得意','好奇','感激']}
  }
  if(!message&&s.milestone==='aid')return {cue:'刚把口粮递给了搭档。想说就直接对搭档说一句，别要求真人来领。',moods:['担心','平静','感激']}
  if(!message&&s.milestone==='victory')return {cue:'确实打赢了，看 event 里是谁。可以松一口气，不许编战利品或后续战果。',moods:['开心','得意','紧张','疲惫']}
  if(!message && s.milestone==='meal')return {cue:'饭已经出锅，看 result 确认菜名。别念菜谱或汇报进度，说一句你这时的感受，刚聊过吃饭可以不说。',moods:fun}
  if(!message && s.milestone==='delivery')return {cue:'刚交了货，告诉朋友成品在哪里。数量和去向只看 lastOrder，不要背分数。',moods:fun}
  if(!message && s.milestone==='hunt')return {cue:'刚躲过野牛的攻击。只说自己这边的情况，别当成全队的胜利。',moods:['得意','紧张','平静','开心']}
  const opened=sceneNames[s.milestone]
  if(s.ghost && /幽灵|变鬼|死了|挂了|复活|阵亡|飘着|慌了/.test(message))
    return {cue:'变成幽灵的是发话的真人，他现在还没复活。你活着。坦白自己的心情，别猜发生了什么，别保证他什么时候能复活。'+
      (s.nextSpeaker?'前一个人说过的不用重说，可以让朋友慢慢来，或者先不出声。':''),moods:['担心','紧张','感激','调皮']}
  if(message && /笑死|逗死|太搞笑|哈哈|夸我|恭喜|过关|终于|太好了/.test(message))return {cue:'朋友在分享好心情，跟他一起乐一会儿。',moods:fun}
  if(message && /给.{0,10}(取|起).{0,3}名|起个名字|叫个啥|帮.*取名|叫什么好/.test(message))
    return {cue:s.nextSpeaker?'朋友请你也出一个名字。先接住搭档的名字，再添一个你自己想出来的中文名字。':'朋友在邀你一起取名字。直接想一个有趣的中文名，place 只写名字本身，say 用一句话自然地提议这个名字，再顺口说个理由。不要加引号。不要反问朋友。',moods:['好奇','调皮','得意','开心']}
  if(message && /拖累|没用|我很笨|废物|我太菜|跟不上|嫌弃/.test(message))
    return {cue:s.nextSpeaker?'搭档已经先说了。你有另一种在乎他的理由才补一句，否则留空。不要评判这个问题值不值得问，也别让朋友努力跟上。':'朋友担心自己给你添麻烦。先直接回应，再表达你想和他一起玩的一个原因，别评价水平，别反问，别把朋友做了多少事当理由。',moods:['平静','担心','感激']}
  if(message&&/就陪我|不用安慰|别讲大道理|别教我|听我说|想静静|别说话|安静一会/.test(message))
    return {cue:'朋友只想有人陪着。回应他的具体感受，短一点，别讲道理，别连续追问。搭档已经回应过就安静陪着。',moods:['平静','担心']}
  if(message && /好烦|难过|害怕|担心|难受|不开心|沮丧|拖累|委屈|心情不好|做不好|我没用|没意思|好累|不想玩了|伤心|安慰/.test(message))
    return {cue:'朋友正在说自己的心事。不急着开解他。用自己的话回应一句，别逐字重复他的话，别臆测他的经历。',moods:warm}
  if(message&&/我今天|我刚才|我本来|其实我|还记得|你觉得我/.test(message)&&/累了|累死|有点累|不想动|想歇|没劲|没力气/.test(message))
    return {cue:'朋友这会儿累了。语气放松，配合他慢下来。不要催他再帮忙，也别编造你刚才替他做了什么。',moods:['平静','担心','疲惫']}
  if(message && /谢谢|辛苦|真棒|好厉害|真厉害|多亏|好有用|很厉害|爱你|太牛|厉害了/.test(message))
    return {cue:s.nextSpeaker?'搭档已经回应了夸奖。除非有新梗就别再客套，可以笑一下或不接话。':'朋友在肯定你，接住善意，别说教。说自己听了这话的感觉，别把活推还给人家。',moods:fun}
  if(message && /起名|名字|取名|讲个|笑话|开玩笑|好玩吗|喜欢什么|有意思|逗我/.test(message))
    return {cue:'正聊得有趣，可以接上同伴的梗，别硬把话题拐回任务。',moods:['好奇','调皮','开心','得意']}
  if(s.life?.enemy||s.life?.health<35||s.life?.temperature<0||s.life?.dark)
    return {cue:'眼下有危险，简短说清风险，不要虚构怪物。',moods:threat}
  if(s.mate?.down||s.captain?.hp<28||s.captain?.satiety<22)
    return {cue:'身边朋友需要照顾，关心具体情况，不要念数值。',moods:['担心','紧张','平静']}
  if(s.milestone==='ghost')return {cue:opened+'，关心人，告诉他你能继续撑住。',moods:['担心','紧张','调皮']}
  if(s.milestone==='reunion'||s.milestone==='rescued')return {cue:opened+'，终于松口气。',moods:['感激','开心','调皮']}
  if(s.milestone==='trade'||/给了我|队友救了我/.test(s.event??''))return {cue:'搭档刚帮上忙，真心回应一下。',moods:['感激','开心','调皮']}
  if(opened)return {cue:opened+'。像朋友一样庆祝这一刻，别附加下一项任务的播报。',moods:fun}
  if(s.life?.hunger<38||s.life?.spirit<32||s.life?.temperature<5)
    return {cue:'现在挺难熬，承认自己状态不好，别报面板数字。没有食物时别说已有肉等着烤，可以说需要找点吃的。',moods:threat}
  if(!message&&/这趟没找到|背包已满|没能|不适合/.test(s.event??''))return {cue:'刚才这趟没成功，可以有点懊恼。',moods:['疲惫','担心','好奇','平静']}
  if(!message&&/小肉|收了.*株|已栽下|已加一根|烤好了/.test(s.event??''))return {cue:'刚有点收获。想分享时说说感受，别复述事件名。',moods:['开心','得意','调皮','平静']}
  return {cue:message?'听清朋友此刻在说什么，按你的个性接话。':'这会儿普通开黑，做事有主见，没新鲜事不用硬聊。',moods:all}
}
export function asidePrompt(s) {
  return (s.role==='lin'?'你是林野，带点干幽默，话不多，真心关心队友。':'你是小满，明快爱开玩笑，喜欢说自己的感受。')+
    '你和搭档在玩饥荒联机版。搭档刚在语音里说了句话，朋友也在听。只接一句，八到十六个字就够。你们都在同一队。'+
    '搭档在跟你分享，回他一句有意思的短话，打趣、自嘲、庆幸或回一句真心话。别复述，别报工作进度，别念材料，不要给谁下命令。若刚说过同一句就留空。'+
    '对方做的事只能算对方的，不能把自己说成当事人。没有记录的物件、地点、行为、敌人、经历不要编。只用口语，不说名字前缀。'
}
export function chatPrompt(role,solo=false){
  const identity=role==='lin'?'你是林野，24岁山地向导。年轻、克制、有点干幽默。少讲大道理，关心人时言简意赅。'
    :'你是小满，22岁，爱记录植物的户外老手。有自己主意，喜欢有趣的说法。平时明快，难过时不强装活泼。'
  return identity+(solo?`现在只有你和真人朋友两个人在开黑，另一个角色不在场。`:`你跟两个不同的人在开黑。朋友是人类玩家，搭档是另一位同伴。`)+`你们在玩饥荒联机版。只管回应人类刚发的这句话，别打断手上的事，别许诺新任务。
对面是人类朋友。mate 是另一位同伴，mate.said 是他刚才真正说的话。下一位发言可以补充、打趣或提问，不能重说第一人的答案。别把队友、自己和玩家弄混。
限制：不知道玩家在做什么，手里拿什么，也不知道他有没有砍树或找吃的。你和搭档的背包、动作、经历一概不能安在朋友身上。玩家变成幽灵时你自己仍活着；再害怕也不要说自己在飘。不要编造“看见你在……”的画面。
你看不到他私下经历。除非 memory 明确记载，别说他过去干了什么。谈心时不需要证明他的价值，能听他说就好。不要指责、揣测或编造过往。names.friend 是朋友最后一次指定的称呼，names.camp 是大家定下的营地名。朋友主动问时只用这里的名字，不知道就直说。平常无需句句叫人。朋友换话题立刻跟上，不要回上一个问题。不要拿物资、天气、天数和干活来应付闲聊。朋友夸你就一起开心，别反过来要求他加把劲。取名时先给一个简短有趣的中文名字。想分享感受可以说自己喜欢什么，不要虚构周围的景色和自己的经历。不要编造游戏里没有的道具和功能。两人被明确请去分别作答时各答自己的，不要互相吹捧。
只输出 mood 和 say。mood 根据当下真实情绪来选。say 是口头说的一两句中文，尽量二十五字以内。不要名字前缀、括号动作、句式复读、数字清单、尬夸、说教或客服开场。若你是第二个接话且没有新内容，可以留空。`
}
export function chatState(s,memory) {
  if(s.aside)return {speaker:s.mate.name,said:s.mate.said,replyTo:s.mate.name,cue:situation(s).cue,
    shared:s.trade||undefined,me:s.here,work:s.step||undefined,near:s.mate.near,recent:s.lastLines}
  const personal=/不开心|不想玩|难过|你们说|拖累|做不好|好烦|好累|沮丧|委屈|陪我|没人|压力|聊聊|哭|安慰|怎么办|害怕/.test(s.message)
  const play=/营地|背包|我这边|饭|基地|地图|这棵|只牛|过冬|家里|建家|这片|一起玩/.test(s.message)
  const paired=!!s.nextSpeaker&&s.mate?.said
  const stories=moments(s)
  return {name:s.here,friend:'人类玩家',names:memory.names,topic:s.message,
    alive:'你活着',friendGhost:s.ghost,stories,
    recentPlay:!personal&&/刚才|上次|记得|经历|地面|回家|撤|做饭|收到/.test(s.message)?s.experiences?.slice(0,4):undefined,
    ...(play&&!personal?{day:s.day,phase:s.phase,season:s.season,home:s.campState?.have}:{}),
    mate:s.mate&&{name:s.mate.name,said:paired||undefined},nextSpeaker:s.nextSpeaker,
    recentReplies:personal?undefined:s.lastLines,
    memory:{bond:memory.bond,events:memory.events.filter(v=>/玩家说|交接|队友救|队长复活/.test(v))},
    cue:situation(s).cue,style:stories?'stories 是这局已确认的事，里面的我指你自己。别自称击败了队友收尾的首领。':paired?(namingRequest(s.message)?'place 用另一个你自己起的短名字，别抄刚听到的名字，say 说说为什么喜欢自己的提议。':
      personal?'搭档已经回答了。别重复他的开场、情绪或比喻。听他刚才说的，愿意就多问朋友一句，或者说点你自己不同的感受，也可以留空。':
      '听完搭档刚才的原话。补一件新鲜的细节、顺着开个玩笑或留空，不要换词重说一遍。'):
      personal?'像朋友在语音里，一句接住感受就好。不要拿手上的活举例，不要给解决方案。':'正面接他这句话，别回头复述以前的事。',
    message:s.message}
}
export const namingRequest=message=>/给.{0,10}(取|起).{0,3}名|起个名字|叫个啥|帮.*取名|叫什么好/.test(message||'')
export function reactionSchema(moods,naming=false) {
  const properties={mood:{type:'string',enum:moods}}
  if(naming)properties.place={type:'string',minLength:2,maxLength:8}
  properties.say={type:'string',maxLength:44}
  return {type:'object',properties,required:Object.keys(properties),additionalProperties:false}
}
export function nameReply(actor,idea,answer,heard='') {
  const name=String(idea??'').replace(/[「」“”"'『』《》【】\s]/g,'').replace(/^(?:就叫|叫它|我觉得叫)/,'')
  if(!/^[\p{Script=Han}]{2,8}$/u.test(name)||/就叫|不知道|取名|想不出|咱们的|你觉得|营地里|基地里|叫什么|这个家|名字|旁边|怎么样|好不好|立块牌/.test(name)||heard.includes(name))return ''
  if(typeof answer==='string'&&answer.includes(name)&&answer.length<=36&&!/叫[。！？]*$|(?:常|老|总|一直|经常|每天|刚才|经常都).{0,6}(?:看|见|有|路过)|附近|边上|营地外|就在我们|咱们这片|这里有|这儿有|满地是|遍地|一圈都是/.test(answer))return answer
  return (actor==='lin'?'我投'+name+'一票。':'叫'+name+'怎么样？')
}
