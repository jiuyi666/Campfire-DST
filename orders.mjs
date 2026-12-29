import {experienceQuestion,afterQuestion} from './experience.mjs'
import {mention,askedName} from './familiar.mjs'
import {questionSubject} from './guide.mjs'
import {advanced} from './journey.mjs'
const names={lin:'林野',man:'小满'}
const person=name=>name==='林野'?'lin':'man'
const splitNames=/林野|小满/gu
const everyone=/你们|你俩|两个人|两位|大家|都给我|都去|一起|各自|分头|一个人.*另一个/
const separate=/(别|不要|不用|不准|停止|别再|不许|无需|别老|不要再|不用再).{0,7}(跟|黏|粘|尾随)|跟.{0,4}(干啥|干什么|做什么|干嘛|干吗)|各[走干]各|自己玩|分头行动|散开|离我远点/
const follow=/跟[着随上紧]?我|跟好|跟上|到我这|过来陪我|在我[旁身]边|随我|跟我来/
const still=/别动|停在|不许动|原地|待命|留守|等我|守在这|留在这|待在这|站住|等一下|停下来/
const reporting=/在干什么|在做什么|在干嘛|干啥呢|干嘛呢|进度|做到哪|怎么样了|情况如何|状态如何|搞定了吗|做出.*了[吗没]|(砍|找|挖|采|给|送|做|开始|弄|拿|捡|交|到|收|造|带|跟|建).*(了吗|了没|了嘛|了么|好了没|到没|了多少|了几|完没|好没|到没有|到哪)|不是有|有没有|有多少|带了什么|有.*[吗么？?]$|还差什么|缺啥|还缺|背包里|有几[个把根块份颗]|[拿带]到.*没|在哪[里儿呢]?了?$/
const tool=/斧头|斧子|把斧|石斧|镐头|十字镐|鹤嘴锄|矿镐|镐子|把镐/
const returns=/带(给我|回来|回去|到|来)|送(来|回|到|给我)|给我(送|拿|带)|交(给|到)我|拿(来|回)|放我|回来(找|交|给)|搬回|都给我$/
const largeWork=/砍|伐|挖|凿|砸|摘|采|割|捡|找|收集|做[把个]|造[把个]|弄|搞[点些]/
const orderGoods={surfnturf:/海鲜牛排|海鲜牛扒|海陆大餐|海陆套餐/,fishsticks:/炸鱼排|炸鱼条|鱼条|炸鱼柳/,fish:/池塘鱼|淡水鱼|小鱼|鱼(?!竿|饵|群|排)/,dumplings:/饺子|波兰水饺|水饺/,trailmix:/什锦干果|什锦果仁|什锦坚果|坚果杂烩|果仁杂烩/,boards:/木板|木版|木头板/,gold:/金子|黄金|金块|金矿|采金|挖金/,soup:/肉汤|炖肉汤|大肉汤/,meatballs:/肉丸子?/,bunnystew:/兔肉炖菜|炖兔肉/,pigskin:/猪皮|猪人皮/,charcoal:/木炭|焦炭/}
const deliveryBox=/(?:放|存|丢|装|塞|送|带|交|扔|进).{0,18}(?:箱子|箱里|箱中|木箱|储物箱|宝箱|箱内|仓库)|(?:箱子|储物箱|木箱|宝箱|箱里|仓库).{0,5}(?:放|存|装|塞)/
const herdOrder=/(?:牛群|头牛|头野牛|皮弗娄牛|皮弗洛牛|野牛|牦牛|几只牛|那群牛|这群牛|牛牛|牛都|牛全|杀牛|打牛|牛，|牛。)/
const supplyNotice=/(?:扔|丢|给|放).{0,7}(?:地上|脚下|脚边|这儿|这里)|(?:掉|在|有).{0,4}(?:地上|地面|这儿|这里|我旁边|我脚下|我这)|(?:捡|拿|收|拾)(?:起来|一下|上|下|走|去|好)|来捡|来拿|给你了|地上有/
const supplyItems={bird_egg:/鸟蛋|鸡蛋/,acorn:/桦栗果|白桦果|橡果/,silk:/蜘蛛丝|蛛丝/,livinglog:/活木/,nightmarefuel:/噩梦燃料/,marble:/大理石/,lightbulb:/荧光果/,pigskin:/猪皮|猪人皮/,boards:/木板/,goldnugget:/金子|黄金|金块/,log:/木头|原木/,rocks:/石头|石块/,flint:/燧石/,twigs:/树枝/,cutgrass:/草/,monstermeat:/怪物肉/,smallmeat:/小肉/,meat:/大肉|生肉|肉块/,ice:/冰块|冰/,charcoal:/木炭/,cutstone:/石砖/,berries:/浆果/,seeds:/种子/}
function amountFor(text,goal){
  const target=orderGoods[goal]
  if(!target)return 0
  const match=text.match(new RegExp('([0-9一二三四五六七八九十两]{1,3})(?:个|张|块|份|盘|碗|锅|笼|颗|组|根|条|把|套)?(?:'+target.source+')'))
  return match?parseNumber(match[1]):0
}
const gearGive=/(?:给|交给|递给|送给|帮|支援|分给|拿给|共享给|交到|交予|递到|送到)(林野|小满|我)/g
const construction=/先|帮|去|做|造|合成|制作|弄|给|来|把|整|缺|需要|送|拿/
const groupClaim=/^(?:请|麻烦|你们)?(?:都[去给跟来要把先别原帮]|一起|你俩|你们|两个人|各自|都$)/
const teamDelivery=/[，,；;。！!\s]+(?:采好|做完|弄好|好了|采完|干完|弄完|最后|记得|然后|再|把|[两你]人|你们|全部|都|一起|木头|和|树枝|矿(?:石)?|草|东西|物资|材料|石头|浆果|、|\s)*(?:带回来|送回来?|送给我|交给我|拿回来|搬回来|放我脚边)[^，,。；;！!]*[。！!]?$/u
const parseNumber=value=>{
  if (/^\d+$/.test(value)) return Math.max(1,Math.min(40,Number(value)))
  const digit={'零':0,'一':1,'二':2,'两':2,'三':3,'四':4,'五':5,'六':6,'七':7,'八':8,'九':9}
  if(value.includes('十')){
    const [tens,ones]=value.split('十')
    return Math.min(40,(digit[tens]??1)*10+(digit[ones]??0))
  }
  return digit[value]||1
}

export function spokenNames(raw) {
  const text=raw.replace(/林也|林夜|林冶|林爷|凌野|林业/g,'林野').replace(/小蛮|小曼|小慢|晓满/g,'小满')
  const positions=[]
  for (const match of text.matchAll(splitNames)) {
    const left=text.slice(0,match.index).trimEnd()
    const right=text.slice(match.index+2).trimStart()
    if (positions.length && /(?:给了|交给了|递给了|送给了|分给了)$/.test(left)&&/什么|啥|哪样/.test(right))continue
    if (positions.length && /^(?:刚才|刚刚|昨天|上次|之前)?(?:给了?你|送给你|递给你|交给你)/.test(right)&&/什么|啥|哪样/.test(right))continue
    if (positions.length && (/^(?:倒了|倒下了|快死了|被打倒|没血了|需要救|快饿|救起来|扶起来|拉起来|复活)/.test(right)||/(?:救一下|扶起|扶一下|复活|拉起|救回|救活|救起|救倒地的|把)$/.test(left)&&/救|扶|拉起|复活/.test(text)))continue
    if (/(给|帮|递|交到|递到|送到|换给|找|交由|问问|跟着|向|从|救|交予|支援)$/.test(left) && positions.length) continue
    if (/(给|递给|交到|拿给|帮|送给|跟着|救|支援)$/.test(left) && !/^(你|去|来|帮我)/.test(right)) continue
    if (/^(有材料|那里|手里|的|已经有)/.test(right) && left && !/[，,。；;]$/.test(left)) continue
    positions.push({role:person(match[0]),start:match.index})
  }
  return {text,positions}
}

// A negative ingredient or source is scoped to that clause. It shouldn't
// cancel the accompanying commission or become a new commission by itself.
const skipTrade=/(?:别|不要|不许|不准|不可|不能|不用|不必|禁止)(?:再|去|拿东西|用东西|和|跟|找|到|向|通过|从|去找|拿肉|拿玩具|用肉|用玩具)*(?:猪王(?:那[里儿边])?(?:交易|换(?:金子?|黄金|金块)?)?|交易|做交易|换(?:金子?|黄金|金块))/u
const skipMonster=/(?:生|熟)?怪物肉(?:干)?(?:可|千万|都|就)?(?:别|不要|不能|不许|不准|不用)(?:再)?(?:用|加|放|掺|下)|(?:别|不要|不许|不准|不可|不能|不用|不加|禁止)(?:再|给我|往锅里|在锅里|用|加|放|掺|拿|带|塞|下|任何|一点|一块|熟|生)*怪物肉(?:干)?/u
const withoutBans=text=>text.replace(skipTrade,'').replace(skipMonster,'')
function parseClause(text,role) {
  const clean=text.replace(/\s+/g,'')
  const simple=afterQuestion(clean)||clean
  const disband=separate.test(simple)
  const command=simple.replace(/你们?不用(?:一直)?跟着我|你们?别跟着我|不要跟我|你老跟着我干啥|你跟着我干啥/g,'')
  const caution=/(?:[，,。；; ]|(?=打不过|打不赢|扛不住|有危险))(?:如果|要是)?(?:打不过|打不赢|扛不住|有危险|没血了|残血|血不够|没状态|打不过了)(?:了|的话)?(?:就|再|记得|赶紧|马上|先|快)*(?:撤退?|跑|走|停手|回来|别打了|拉开距离)[！!。]*$/
  const whole=command.replace(caution,'')||command
  const noTrade=skipTrade.test(whole)||/(?:只(?:准|许|能|靠|要|让你)?|必须|务必)(?:你|亲自|自己|去|给我|靠|从|到|通过)*(?:挖|采|开采|挖矿|采矿)/.test(whole)
  const noMonster=skipMonster.test(whole)
  const clause=withoutBans(whole)
  if((noTrade||noMonster)&&!clause.replace(/[林野小满请你呀啊哦吧啦了，,。；;！!]/g,''))return {text,goal:'chat',qty:0}
  const late=advanced(clause)
  const askRecipe=questionSubject(clause)
  const gifts=[...clause.matchAll(gearGive)]
  const gift=gifts.find(match=>match[1]!=='我')??gifts.at(-1)
  const recipient=gift?.[1]==='我'?'owner':gift?person(gift[1]):''
  const waiting=/天亮|到早上|明天早上|等白天/.test(clause) && !/天亮前|天亮之前/.test(clause)
  const query=(reporting.test(clause)||/还差(多少|几|啥)|做了几|做好几|杀完|打完|杀了几|杀了多少|打得怎么样|还剩几|完事没/.test(clause)&&/吗|没|几|多少|怎么样|[？?]/.test(clause)) && !/自己去|能不能帮|请帮|帮我去|可以帮/.test(clause)
  const goods=Object.keys(orderGoods).find(k=>(k!=='fish'||/钓|捕鱼|池塘鱼|淡水鱼/.test(clause))&&orderGoods[k].test(clause))
  const stash=deliveryBox.test(clause)&&!/(?:不用|不要|别|无需).{0,6}(?:存|放|交|箱)/.test(clause)
  const corrected=clause.match(/(?:改成|改到|改为|改一下[，,]?|换成|减到|减少到|加到|增加到|总共只要|其实只要|这单只做|这批只做|刚才的只要)([0-9一二三四五六七八九十两]{1,3})(?:个|张|块|份|盘|碗|锅|颗|根|条|把|套|就行|就好|$)/)
  const reroute=/(?:刚才的|之前的|这一单|那一单|这批|那批|^(?:小满|林野)?[，,]?剩下的|我改主意了|改成|改为|改送|改放|改交|还是|不用送|别送|不用给我|别给我).{0,16}(?:放|送|存|交|给|拿|留|扔|丢)/.test(clause)
  const changeTo=stash?'chest':/(?:自己留着|留在身上|不用给我了|你先留着|别送了)/.test(clause)?'keep':
    /(?:送给|拿给|交给|丢给|给|送到)(?:我|队长)|拿回来|送回来|放我脚边/.test(clause)?'owner':''
  if((corrected||reroute&&changeTo)&&!/吗|好不好|怎么样|能否|可不可以|如果|假如|\?|？|每人|每个|分别|各做|各自|猪人(?:小)?[房屋]|野牛|打怪|牛群/.test(clause)){
    const n=corrected?parseNumber(corrected[1]):0
    if(!corrected||Number(corrected[1])!==0)return {text,goal:'amend',subject:goods||'',reviseQty:n,changeTo,qty:0}
  }
  const supply=Object.keys(supplyItems).find(k=>supplyItems[k].test(clause))||''
  const herd=herdOrder.test(clause)
  const noAction=/(?:先别|不要|别再|不用|没让|不准|不许|停止|取消|暂停|别)(?:你|再|去|帮我|动手|继续|忙着|给我){0,4}(?:找|拿|做|包|搞|开|弄|建|搭|造|装|合成|煮|炖|杀|打|采|收|捡|灭|清|猎|砍|挖|追|攻击|宰)/
  const musing=/(?:听说|假如|如果|是不是|会不会|为什么|怎么打|能打过|打得过|敢不敢|上次|之前|刚才|牛群.*(?:好可爱|好看|可爱|好大|厉害)|可好吃|真好吃|我打算|我想自己|我准备|你觉得|还是算了|你说|你见过|想过)/
  const taskWords=/(帮我|给我|你去|你来|去(?:找|砍|做|捡|打|杀|挖|弄|搞|收|清)|麻烦|请你|帮忙|替我|我需要|咱们做|来[点个份碗]|做[点份个碗一二三四五六七八九十两0-9]|煮|建个|搭个|造个|合成)/
  const asking=/(?:怎么样|好吗|会吗|好不好|还好么|对吧|你知道|你见到|哪里|哪边|在哪|怎么办|怎么了|见过|见着|好吃吗|能吃吗|有用吗|厉害吗|你怕|我怕)/
  const fromBag=!!goods&&/(?:身上|背包|包里|手头|现有|已经有|带着的|你那几|手里)/.test(clause)&&
    /(?:递|丢|扔|拿|交|送|分|放|存|给我|给林野|给小满)/.test(clause)&&!/有多少|有没有|还有几|给我看看|跟我说|在不在|能不能看|看一下|告诉|帮我查|麻烦看看|给我报/.test(clause)
  let goal=''
  const revive=/(?:救|拉起|扶起|复活)(?:一下|回|活|倒地的|倒下的)?(?:小满|林野|队友|搭档)|(?:小满|林野).{0,12}(?:倒下|倒了|重伤|快死|救起来|拉起来|扶起来|复活)/.test(clause)
  const sharing=/(?:我(?:今天|刚才|现在|这会儿|一个人|总算|终于|自己|打算|准备|不太|也|都|已经|差点|真|好|有点|太){0,4}(?:不想|想自己|不喜欢|不爱|讨厌|害怕|怕|懒得|忘了|想念|最爱|好想|很想)|我(?:自己|刚刚|刚才|已经|快|刚|在|也在|一直|今天|昨天|以前){1,3}(?:去|做|砍|挖|打|杀|捡|拿|收|造|建|采|吃|跑|找|被|钓)|(?:我|咱们).{0,12}(?:好累|累死|烦死|真累|累坏|真难|太麻烦|吓坏|真开心|不容易))/.test(clause)
  const realOrder=/(?:你们?|帮我|替我|麻烦|给我|请你|咱们一起|轮到你|换你|你俩|记得)(?:先|再|也|去|给|来|帮忙|把|快|能不能|赶紧|帮我|给我|替我|们|俩|接着|继续|自己)*.{0,3}(?:打|救|砍|挖|弄|做|造|建|煮|捡|跟|等|拿|放|送|来|清|钓|找|过来|采|踩|给|帮|停|撤|杀)|[，,。；;](?:先|再|去|改为)*(?:去帮|给我|帮忙|跟着|原地|快撤|快跑|砍|做|挖|弄|捡|找|造|杀)/.test(clause)
  if(experienceQuestion(clause))goal='status'
  else if(!realOrder&&(mention(clause)||askedName(clause)))goal='chat'
  else if(askRecipe==='reviver'||askRecipe&&/(?:身上|手头|背包|包里|食材|材料|原料|现有).{0,10}(?:能不能|能做|能煮|够不够|可以|够做|凑得出)/.test(clause))goal='recipe'
  else if(!realOrder&&sharing&&!askRecipe&&!supplyNotice.test(clause)&&!noAction.test(clause)&&!disband&&!/还差|还缺|进度|做完了吗|打完了吗|原地等|叫你|刚才让你/.test(clause))goal='chat'
  else if(/(?:你们?|各自|分别|你俩).{0,8}(?:什么打算|有啥打算|准备干啥|准备做什么|想做什么|想干什么|打算干嘛|打算做什么|什么计划)/.test(clause)&&!/帮我|你去|给我|请你|麻烦你/.test(clause))goal='status'
  else if(revive&&/别救|别去救|别管|别再|不要救|不用救|不用去救|先别|不许|取消救/.test(clause))goal=/过来|跟着我/.test(clause)?'escort':'stay'
  else if(revive&&/怎么|要不要|如果|假如|为什么|你觉得|要是|听说|有没有|会不会/.test(clause))goal='chat'
  else if(revive&&/救|复活|扶起|拉起/.test(clause))goal='rescuecrew'
  else if(/(?:为什么|为啥|怎么).{0,10}(?:你|刚才|现在|突然|还在|一直|跑去|跑来|去|要|在)(?:去|要|在)?(?:打|收|砍|挖|采|造|建|捡|做|煮|钓|找|回|躲|撤|跑|站|停)|刚(?:刚|才)叫你(?:去)?做什么|接下来你想做啥|现在什么打算|说说(?:你|你的)计划/.test(clause))goal='status'
  else if(/怎么还没|怎么没(?:做|造|去|开始|给|交|送|弄|捡|砍|杀|打)|还没(?:弄|做|煮|造|送|交|拿|带|打|杀|砍)[^，。!?！？]{0,12}(?:好吗|完吗|完呢|吗|啊|呀|呢|么|[?？])$|还得等多久|多久能好|一直没(?:好|给|交)|催一下|这单还在|做得咋样/.test(clause))goal='status'
  else if(/忙完.*还要做什么|下一(?:个|步|单)(?:是|要|做|干)|后面还要做什么|排了几单|还记得.*(?:接着|接下来|下一单)/.test(clause))goal='status'
  else if(/肉丸|肉汤|海鲜牛排|海鲜牛扒|海陆大餐|兔肉炖菜|饺子|炸鱼排|什锦干果|怪物肉/.test(clause)&&/会(?:不会)?用|可以(?:用|放|配|加).*[吗么?？]|要用(?:多少|几|什么)|能用.{0,14}(?:吗|么|[?？])|用什么(?:做|配|省)/.test(clause)&&!/去帮我|帮我做|给我[煮做]|麻烦你|你去/.test(clause))goal='recipe'
  else if (/(?:要不要|该不该|需不需要|能不能|想不想|愿不愿意)(?:去|一起|先|再|试着|动手)*(?:打|杀|做|建|搭|造|装|挖|找|采|钓|收|砍|煮|挑战|进攻|清)|(?:要是|如果|假如).{0,14}我(?:再|会|就|可以)?给你/.test(clause)&&!/帮我|麻烦你|请你/.test(clause)) goal='chat'
  else if (/别.{0,3}(打|杀|追|碰|动).{0,5}牛|(?:别|不要|停止|取消)(?:再)?(?:打|杀|追|猎|进攻)|停手|脱战|收手|快撤|撤退|别打了/.test(clause)) goal='withdraw'
  else if (noAction.test(clause))goal='stay'
  else if (fromBag)goal=goods
  else if (askRecipe&&(!query||!/刚才|这批|这单|上一个|之前那|才做了|你们?做得|你做了/.test(clause)))goal='recipe'
  else if (/冰箱|冷藏箱/.test(clause)&&/怎么|需要什么|用什么|配方/.test(clause))goal='recipe'
  else if (late)goal=late.goal
  else if (/背包|包里|库存|身上都有什么|身上有什么|带了啥|谁有|谁带了|身上有几|身上有没有/.test(clause)&&!/放箱|存到|给我|放下/.test(clause))goal='inventory'
  else if (/海鲜牛排|海鲜牛扒|海陆大餐|炸鱼排|炸鱼条|鱼条|水饺|饺子|什锦干果|什锦坚果|木板|兔肉炖菜|肉汤|肉丸|怪物肉|食谱|配方|烹饪锅|猪人.*[房屋]/.test(clause)&&/怎么做|怎么包|怎么煮|怎么造|知道.*[吗么]|需要什么|配方|能不能用|会不会|可不可以用|食谱|怎么省|怎么搭配|需要几|几个.*能做|能放|可不可以放|怎么合成/.test(clause))goal='recipe'
  else if (/还记得|记住|叫我|记不记得|上次说|我喜欢|你喜欢|还记不记得|你们?觉得|你们?想不想|你们?咋看|你们?怎么看|怎么建家|该不该|值不值得|聊聊|讲个|安慰|难过|不开心|好烦|心情|想家|好害怕/.test(clause)) goal='chat'
  else if (query||/还剩多少|还差几|有几张|有几碗|现在缺|几块了|送到了没|交了没|交了几|放进去了没|煮了几|几份了|还差啥|进展|做好没|够了没|还要多久/.test(clause)) goal='status'
  else if ((goods||herd||/猪人|猪房/.test(clause))&&!taskWords.test(clause)&&(musing.test(clause)||asking.test(clause)))goal='chat'
  else if (supplyNotice.test(clause)&&!/建.*[屋房]|放.{0,8}箱|带回|交给我|送给我/.test(clause)&& (supply||/丢|扔|地上|捡起来/.test(clause))) goal='supply'
  else if (goods==='fish'&&/怎么|喜欢|会不会|有没有|想不想|好玩吗|能不能钓/.test(clause)&&!/帮我|你去|麻烦/.test(clause))goal='chat'
  else if (/备.{0,5}陷阱|陷阱.{0,5}备用/.test(clause))goal='trapstock'
  else if (herd && /杀|清光|清掉|清了|干掉|宰|干翻|打|解决|搞定|猎|弄死/.test(clause)){
    const order=/(?:一起(?:去)?(?:杀|打|清|宰)|帮我|给我|替我|请你|你去|你来|麻烦|去把|帮忙|咱们去|动手|全杀|全干|全清|全打|清光|都杀|都宰|都打|一头不留|把.{0,6}牛.{0,6}(?:杀|清|打|宰|解决)|^(林野|小满)?[，,。]?(?:去|直接|先)?(?:杀|打|宰|清|干掉|猎杀|解决))/
    goal=(!taskWords.test(clause)&&musing.test(clause))||!order.test(clause)||/别.*牛|别.*杀|不要.*牛|不要.*杀|有主的牛|家养的牛|驯服的牛|我的牛/.test(clause)?'chat':'herd'
  }
  else if (herd)goal='chat'
  else if (goods && !taskWords.test(clause)&&!stash&&/看到了|有个|有群|没了|没见过|真难|不错|爱吃|不爱|喜欢|不想|不要|算了|太多|真多|是我的|糊了|挺好|香|难吃|吃过|吃了|听着|给你看|见过|想念/.test(clause))goal='chat'
  else if (/猪人(?:小)?[屋房舍]|猪(?:人)?小屋|猪房|猪舍|猪屋|猪人家/.test(clause))goal='pighouse'
  else if (goods && !/别|不要|停止|取消|先别|不用/.test(clause.replace(/(?:别|不要|不用)(?:太|去)?(?:浪费|省|多放|乱用|全用|放太多|用太多|担心|把自己|着急|急|勉强|冒险|硬冲)/g,'')) && !(goods==='gold'&&/带路|带我去/.test(clause)))goal=goods
  else if (stash && /木头|原木|树木|砍树|伐木|木材/.test(clause))goal='wood'
  else if (stash && /挖矿|矿石|石头|石块/.test(clause))goal='mine'
  else if (/建家|安家|安营扎寨|扎营|营地建起来|发展(一下|起来|科技|营地)|你们?自己(想办法|决定|安排|看着办|分工|做主|生存|玩)|自由发挥|活下去|看着办|自主行动|怎么活|准备过冬|过冬准备|各自发展/.test(clause) && !/别|不要|停下|不用/.test(clause)) goal='strategy'
  else if (/别管我|不用管我|不用等我|别等我|你自己忙|你们自己忙|各自去忙/.test(clause)) goal='solo'
  else if (/(?:不用|别|不要|取消|停止|先别|暂停)(?:再|去|继续)?(?:砍|伐|挖|干活|工作|找|采|摘|收集|搜|做)/.test(clause)) goal='stay'
  else if ((still.test(clause) || /停一下|别跑|先别走|留在原地/.test(clause)) && !/等我.*再/.test(clause)) goal='stay'
  else if (follow.test(clause) && !disband) goal='escort'
  else if (/救我|复活|救人|救一下|救小满|救林野/.test(clause)) goal='rescue'
  else if (/我(?:快|有点|好|太|很)?饿|我想吃|给我(?:分|拿|来)?(?:点|些|一份|一口)?(?:吃的|食物|口粮)|分我(?:点|些).*吃/.test(clause) && !/采|找|摘|砍|带回来|捡/.test(clause)) goal='share'
  else if (/快跑|快逃|撤退|远离/.test(clause)) goal='flee'
  else if (/保护|掩护|守护|帮我防|守家/.test(clause)) goal='guard'
  else if (/打[死掉]|杀掉|攻击|打怪|打蜘蛛|打狗/.test(clause)) goal='fight'
  else if (/给.*添柴|添火|添柴|加柴/.test(clause)) goal='refuel'
  else if (/肉丸|开锅|收锅|煮一锅|兔肉炖菜|炖肉|炖菜|用锅做饭/.test(clause)) goal='stew'
  else if (/烹饪锅|做锅|造锅|建锅|炖锅|做个锅/.test(clause)) goal='pot'
  else if (/挖冰|采冰|敲冰|冰块/.test(clause)) goal='ice'
  else if (/烤|烧饭|烹饪/.test(clause)) goal='cook'
  else if (/火把|点个火把/.test(clause)) goal='torch'
  else if (/冷火坑|吸热火坑|寒冰火坑/.test(clause)) goal='coolpit'
  else if (/(?:预制|预做|做|带|备|打包).{0,7}(?:冷火|吸热营火|吸热篝火)/.test(clause)&&!/怎么|用什么|需要什么|配方|别|不要|没有|了吗|吗[？?]?$/.test(clause)) goal='coolpack'
  else if (/火坑|石头篝火/.test(clause)) goal='camp'
  else if (/营火|生火|篝火|点火|起火堆/.test(clause)) goal='fire'
  else if (/炼金引擎|二本|二级科技/.test(clause)) goal='lab'
  else if (/避雷针/.test(clause)) goal='rod'
  else if (/开田|耕地|开垦|种田|种菜|收菜|种地|收庄稼|种种子|播种|菜地/.test(clause)) goal='garden'
  else if (/兔耳罩|兔子耳罩|保暖耳罩/.test(clause))goal='earmuffs'
  else if (/暖石|暖宝石|保温石/.test(clause)) goal='heatrock'
  else if (/草帽/.test(clause)) goal='strawhat'
  else if (/捉兔|抓兔|捕兔|兔子|收陷阱|放陷阱|布置陷阱|做陷阱/.test(clause)) goal='hunt'
  else if (/科学机器|一本|科技机器|建科技|做科技/.test(clause)) goal='science'
  else if (/箱子|储物箱|木箱/.test(clause)) goal=/存|放|整理|塞/.test(clause)?'cache':'chest'
  else if (/木甲|护甲/.test(clause)) goal='armor'
  else if (/长矛|做矛/.test(clause)) goal='spear'
  else if (/种树|种松果/.test(clause)) goal='plant'
  else if (/带路|带我去|带我找/.test(clause)) goal=/矿|石/.test(clause)?'findmine':/吃|果/.test(clause)?'findfood':'findwood'
  else if (/回营地|回家|回基地/.test(clause) && !largeWork.test(clause)) goal='home'
  else if (/采金|金块|黄金|金子|金矿|挖金/.test(clause)) goal='gold'
  else if (/挖.{0,6}(矿|石)|敲石|凿矿|砸石|矿石|石头/.test(clause)) goal='mine'
  else if (/砍|伐木|木头|原木|木材/.test(clause)) goal='wood'
  else if (tool.test(clause) && construction.test(clause)) goal=/镐|锄/.test(clause)?'pickaxe':'axe'
  else if (/燧石|遂石|碎石/.test(clause)) goal='flint'
  else if (/树枝|树苗|小枝/.test(clause)) goal='twigs'
  else if (/割草|干草|采草|草料|[点些份个根把棵株捡摘拾集弄要找割拿]草/.test(clause)) goal='grass'
  else if (/浆果|食物|吃的|吃点|吃些|吃饭|找吃|果子|弄吃|弄点吃|吃食|胡萝卜/.test(clause)) goal=/自己吃|先吃点|快吃|你吃/.test(clause)?'eat':'food'
  else if (/散开|自由行动|自己玩|分头行动|继续行动|各忙各的/.test(clause)) goal='solo'
  else if (/探路|探险|探索|逛逛|开图/.test(clause)) goal='explore'
  else if (/材料放下|交货|交给我|身上的.*给我|把东西.*我|给我东西|材料给我|把物资.*我/.test(clause)) goal='deliver'
  else if (/备料|囤点|储备/.test(clause)) goal='stock'
  else if (/打招呼|挥手/.test(clause)) goal='wave'
  else if (/休息/.test(clause)) goal='rest'
  if (!goal && disband) goal='solo'
  if (!goal) goal='chat'
  const count=clause.match(/([0-9一二三四五六七八九十两]{1,3})(?:个|把|根|棵|块|颗|份|组|株|只|点|堆|次)?(?:木|树|矿|石|草|浆|燧|食|果|胡|金|材料|颗|块|棵|根)/)
  const unit=goal==='wood'&&/[一二三四五六七八九十两0-9]棵树/.test(clause)?'trees':'items'
  const requested=amountFor(clause,goal)
  const beast=clause.match(/([0-9一二三四五六七八九十两]{1,3})(?:头|只)(?:野牛|牛|牦牛)/)
  const plants=goal==='nursery'&&clause.match(/([0-9一二三四五六七八九十两]{1,3})(?:棵|株|丛|根|个|颗)?(?:树苗|草丛|草根|草)/)
  const qty=plants?parseNumber(plants[1]):goal==='herd'?(beast?parseNumber(beast[1]):0):requested||(count?parseNumber(count[1]):0)
  const handoff=recipient && recipient!==role && ['axe','pickaxe','flint','twigs','food','grass','wood','mine','gold','boards','soup','bunnystew','dumplings','trailmix','surfnturf','fishsticks','meatballs','pigskin','charcoal'].includes(goal) && (recipient!=='owner' || goal==='axe' || goal==='pickaxe' || returns.test(clause))
  const sendBack=returns.test(clause)&&!/(?:别|不必|不要|不用|无需).{0,3}(带回|送|交|拿回)/.test(clause)
  const give=goal==='share'||sendBack||recipient==='owner'&&!!handoff||/(?:丢给我|扔给我|拿给我|丢给玩家|交给玩家|送给玩家|给到我|交给队长|交到我手上)/.test(clause)
  const explicitKeep=/自己留|先留|你留|留着|留在身上|不用交|不用带回/.test(clause)&&!/给我.*(?:剩下|其它|多的)|(?:剩下|其它|多的).*自己留/.test(clause)
  const delivery=stash?'chest':explicitKeep?'keep':handoff&&recipient!=='owner'?'mate':give||fromBag?'owner':requested&&orderGoods[goal]?'owner':''
  const herdAll=goal==='herd'&&!beast&&/全|都|一群|整群|牛群|这群|那群|一头不留/.test(clause)&&!/只杀一|就杀一|只打一个|只打[一1]/.test(clause)
  return {text,...(late?.goal===goal?late:{}),...(goal==='recipe'&&askRecipe?{recipeKey:askRecipe}:{}),goal,qty:goal==='share'?1:qty,unit,recipient:goal==='share'?'owner':handoff&&!stash?recipient:'',deliver:delivery==='owner',
    ...(goal==='gold'&&noTrade?{noTrade:true}:{}),
    ...(noMonster&&['soup','meatballs','dumplings','bunnystew','surfnturf','fishsticks'].includes(goal)?{noMonster:true}:{}),
    destination:delivery,fromBag,herdAll,supply:goal==='supply'?supply:'',cheap:/省|低成本|怪物肉|代替|替代|便宜/.test(clause),
    makeNew:/做|造|合成|打造/.test(clause)&&['axe','pickaxe'].includes(goal),
    dawn:waiting,free:disband,keep:/一直|不停|持续|尽量多|多砍点|多采点/.test(clause)}
}

// Only explicit, ordered deliverables form a queue. Getting an axe, chopping a
// tree or picking a different ingredient stays inside the main commission.
const sequenceGoals=new Set(['boards','gold','soup','meatballs','bunnystew','dumplings','trailmix','surfnturf','fishsticks','pigskin','charcoal','fish','pighouse','pot','science','lab','magic','shadow','camp','chest','rod','fridge'])
function parseSteps(clause,role,allow) {
  if(!allow||/如果|要是|假如|先别|取消|暂时不|不要|避免|算了|改成|与其|还没|会不会|该不该|能不能不|[?？]/.test(withoutBans(clause)))return parseClause(clause,role)
  const parts=clause.split(/(?:[，,；;。]\s*|\s+)?(?:然后再?|接着再?|之后再?|随后|最后再?|再)(?=\s*(?:你|帮我|给我|麻烦|去|做|弄|搞|找|拿|挖|采|钓|建|搭|造|煮|炖|包|合成|打包))/u).map(s=>s.trim()).filter(Boolean)
  if(parts.length<2||parts.length>4)return parseClause(clause,role)
  const orders=parts.map(p=>parseClause(p,role))
  if(orders.some(o=>!sequenceGoals.has(o.goal)||o.fromBag||o.keep||o.goal==='fish'&&!/钓/.test(o.text)||
    orderGoods[o.goal]&&!o.qty&&!o.destination))return parseClause(clause,role)
  if(new Set(orders.map(o=>o.goal)).size<2)return parseClause(clause,role)
  for(let i=0;i<orders.length-1;i++)orders[i].thenOrder=orders[i+1]
  return orders[0]
}
export function routeMessage(raw,party,focus='') {
  const roster=['lin','man'].filter(key=>party?.[key])
  if(!roster.length || typeof raw!=='string' || !raw.trim()) return {orders:{}}
  const {text,positions}=spokenNames(raw.trim().slice(0,400).replace(/^\/cf\s+/i,''))
  const orders={}
  const first=positions[0]
  const intro=first?text.slice(0,first.start):text
  const allFree=separate.test(intro)&&(!first || everyone.test(intro))
  const last=roster.includes(focus)?focus:roster[0]
  const targets=positions.filter(point=>roster.includes(point.role))
  if(first && !targets.length) return {orders:{},notice:names[first.role]+'没有入队'}
  const simple=text.replace(/\s/g,'')
  if (targets.length) {
    const shared=positions.length>1 && text.match(teamDelivery)?.[0]
    const task=shared?text.slice(0,-shared.length):text
    for (const [index,entry] of positions.entries()) {
      if(!roster.includes(entry.role)) continue
      let clause=task.slice(entry.start,positions[index+1]?.start??task.length).trim()
      if (index===0 && intro.trim() && (positions.length===1 || !everyone.test(intro))) clause=intro.trim()+' '+clause
      if (/^(林野|小满)[和跟与、，,。！! ]*$/.test(clause) && positions.length>1) clause=names[entry.role]+task.slice(positions.at(-1).start+2)
      clause=clause.replace(/[，,；;\s]+$/u,'')
      if (shared) clause+='，带回来给我'
      const order=parseSteps(clause,entry.role,positions.length===1||!everyone.test(text))
      if (allFree) order.free=true
      orders[entry.role]=order
    }
    if (allFree) for(const key of roster) orders[key]??=parseClause('各自行动，不要跟着我',key)
  } else {
    const initial=parseSteps(text,last,!everyone.test(text))
    let selected=last
    if(!/^你(?!们)/.test(simple) && !/上次|还记得|刚才|原来|怎么了/.test(simple)) {
      if (['food','twigs','explore','cook','fish','pickaxe','mine','soup','meatballs','bunnystew','dumplings','trailmix','surfnturf','fishsticks','stew'].includes(initial.goal) && roster.includes('man')) selected='man'
      if (['wood','axe','grass','camp','science','spear','herd'].includes(initial.goal) && roster.includes('lin')) selected='lin'
    }
    const beneficiary=[...simple.matchAll(gearGive)].find(gift=>gift[1]!=='我')?.[1]
    if (beneficiary && person(beneficiary)===selected && roster.length===2) selected=roster.find(key=>key!==selected)
    const both=everyone.test(text) || groupClaim.test(text) || initial.goal==='strategy' || /^(别跟|不要跟|不用跟|都别|不要再跟|跟我|跟着我)/.test(simple)
    for (const key of (both?roster:[selected])) orders[key]=parseSteps(text,key,!both)
  }
  const pair=orders.lin && orders.man && orders.lin.goal===orders.man.goal
  const joint=pair && !/每人|每个|各自|各[去做找造弄捡拿煮挖来杀收帮]|分别|一人/.test(simple) &&
    (!targets.length||/一起|一共|总共|合计|合力|加起来|共同|一块儿/.test(simple)) &&
    orders.lin.destination===orders.man.destination && !orders.lin.fromBag && !orders.man.fromBag &&
    ![orders.lin.recipient,orders.man.recipient].some(k=>k==='lin'||k==='man')
  if(joint && orders.lin.goal==='herd'){
    for(const who of ['lin','man'])orders[who].jointHerd=true
  }
  if(joint && orders.lin.qty>0 && orders.lin.qty===orders.man.qty && orderGoods[orders.lin.goal]){
    const total=orders.lin.qty
    const first=['soup','bunnystew','dumplings','trailmix','surfnturf','fishsticks','meatballs'].includes(orders.lin.goal)?'man':'lin'
    const second=first==='lin'?'man':'lin'
    if(total===1)delete orders[second]
    else{
      orders[first].qty=Math.ceil(total/2)
      orders[second].qty=Math.floor(total/2)
      orders[first].joint=orders[second].joint=total
    }
  }
  const keys=Object.keys(orders)
  const same=keys.length>1 && orders[keys[0]].goal===orders[keys[1]].goal
  for (const key of keys) {
    const order=orders[key]
    if(same&&order.goal==='amend')order.reviseTogether=true
    const groupChat=same && order.goal==='chat'
    const firstVoice=groupChat && !positions.length?last:keys[0]
    const splitWork=order.goal==='strategy'&&/分工|分头|各自|各忙|分别|商量|你们俩|你俩/.test(text)
    order.reply=!(same && key!==firstVoice && !splitWork && !['status','chat','inventory'].includes(order.goal))
    if (same && key!==firstVoice && ['strategy','status','chat'].includes(order.goal)) {
      order.nextSpeaker=true
      order.after=firstVoice
    }
    if(same&&order.goal==='status'&&/一起|一共|总共|合计|加起来/.test(text)&&firstVoice!==key)order.reply=false
    for(let pending=order.thenOrder;pending;pending=pending.thenOrder){
      if(pending.recipient&&pending.recipient!=='owner'&&!roster.includes(pending.recipient))order.missing=true
    }
    if (order.recipient && order.recipient!=='owner' && !roster.includes(order.recipient)) order.missing=true
    if (order.free && order.goal==='status') order.cancelEscort=true
  }
  const exclusive=positions.length===1 && keys.length===1 && orders[keys[0]].goal==='escort' && !/也跟|也来|一起/.test(text)
  const next=same && orders[keys[0]]?.goal==='chat'?keys.find(key=>orders[key].nextSpeaker):null
  return {orders,focus:keys.length===1?keys[0]:next||last,exclusive:exclusive?keys[0]:''}
}
