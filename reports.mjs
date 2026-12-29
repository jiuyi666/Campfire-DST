import {experienceReply} from './experience.mjs'
import {historyLabels,rememberedGoal} from './journey.mjs'
import {guideAnswer} from './guide.mjs'
import {inventoryRows,itemName} from './inventory.mjs'
import {bossFromText,bossNames} from './bosses.mjs'

const measure=k=>({猪皮:'张',木头:'根',树枝:'根',金块:'块',木板:'块',石砖:'块',大肉:'块',草:'份',燧石:'块'})[k]||'份'
const requests={
  surfnturf:['海鲜牛排','份',/海鲜牛排|海鲜牛扒|海陆(?:大餐|套餐)/],fishsticks:['炸鱼排','份',/鱼排|鱼条|鱼柳/],fish:['池塘鱼','条',/池塘鱼|钓鱼|钓了|条鱼/],dumplings:['饺子','份',/饺子|水饺/],trailmix:['什锦干果','份',/什锦干果|什锦坚果|什锦果仁/],
  boards:['木板','块',/木板|木版/],gold:['金块','块',/金矿|金子|金块|黄金/],soup:['肉汤','碗',/肉汤/],
  meatballs:['肉丸','份',/肉丸/],bunnystew:['兔肉炖菜','锅',/兔肉炖菜|炖兔肉/],
  herd:['野牛','头',/野牛|牛群|牛/],pighouse:['猪人小屋','座',/猪人|猪屋|猪房|猪舍/],
  charcoal:['木炭','块',/木炭/],pigskin:['猪皮','张',/猪皮/],wood:['原木','根',/原木|木头|砍/],mine:['石头','块',/石头|矿石/],
  grass:['草','份',/草/],twigs:['树枝','根',/树枝/],flint:['燧石','块',/燧石/],ice:['冰','块',/冰/],
}
const inventory=[
  ['surfnturf',/海鲜牛排|海鲜牛扒|海陆(?:大餐|套餐)/,'份'],['fishsticks',/炸鱼排|鱼条|鱼柳/,'份'],['pondfish',/池塘鱼|几条鱼/,'条'],['fishingrod',/钓竿|鱼竿/,'把'],['perogies',/饺子|水饺/,'份'],['trailmix',/什锦干果|什锦果仁|什锦坚果/,'份'],['bird_egg',/鸟蛋|鸡蛋/,'个'],['acorn',/桦栗果|白桦果|橡果/,'个'],
  ['ruinshat',/铥矿?皇冠|远古皇冠/,'顶'],['ruins_bat',/远古棒|铥矿?棒/,'根'],['thulecite_pieces',/铥矿?碎片/,'个'],
  ['thulecite',/铥矿(?!甲|护甲)/,'块'],['silk',/蛛丝|蜘蛛丝/,'个'],['livinglog',/活木/,'根'],
  ['nightmarefuel',/噩梦燃料|梦魇燃料/,'个'],['purplegem',/紫宝石/,'颗'],['redgem',/红宝石/,'颗'],['bluegem',/蓝宝石/,'颗'],
  ['lantern',/提灯|矿灯/,'盏'],['lightbulb',/荧光果/,'个'],['torch',/火把/,'根'],['hambat',/火腿棒/,'根'],
  ['footballhat',/猪皮帽|橄榄球头盔/,'顶'],['rabbit',/兔子|活兔/,'只'],['spidergland',/蜘蛛腺/,'个'],
  ['pigskin',/猪皮|猪人皮/,'张'],['boards',/木板|木版/,'块'],['cutstone',/石砖/,'块'],
  ['goldnugget',/金块|金子|黄金/,'块'],['log',/木头|原木/,'根'],['flint',/燧石|遂石/,'块'],
  ['charcoal',/木炭/,'块'],['twigs',/树枝/,'根'],['grass',/干草|草料|草/,'份'],['rocks',/石头|石块/,'块'],
  ['monstermeat',/怪物肉/,'块'],['smallmeat',/小肉/,'块'],['meat',/大肉/,'块'],['bonestew',/肉汤/,'碗'],
  ['meatballs',/肉丸/,'份'],['bunnystew',/兔肉炖菜/,'份'],['ice',/冰块/,'块'],['food',/吃的|口粮|食物/,'份'],
  ['axe',/斧头|斧子/,'把'],['pickaxe',/镐子|鹤嘴锄|矿镐/,'把'],['spear',/矛/,'把'],['armor_pct',/甲|护甲/,''],
  ['heatrock',/暖石/,'块'],['beef_bell',/牛铃/,'个'],['berries',/浆果/,'颗'],['carrot',/胡萝卜/,'根']
]
function stock(s){
  const b=s.bag??{},q=s.message||''
  const row=inventory.find(([,re])=>re.test(q))
  if(!row)return ''
  const [key,,unit]=row
  if(key==='armor_pct'){
    const kind=b.wearing_ruins?'armorruins':b.wearing_marble?'armormarble':'armorwood'
    const target=/远古甲|铥矿?甲/.test(q)?'armorruins':/大理石甲/.test(q)?'armormarble':/木甲/.test(q)?'armorwood':kind
    const name=itemName(target)
    if(kind===target&&b.armor_pct)return name+'穿着呢，还剩百分之'+b.armor_pct+'。'
    return b[target]?name+'在包里，还没穿。':'我身上没有'+name+'。'
  }
  const n=(b[key]||0)+(['axe','pickaxe'].includes(key)?b['golden'+key]||0:0)
  const uses=b[key+'_uses']??b['golden'+key+'_uses']
  const name=key==='food'?'口粮':itemName(key)
  const need=s.commitment?.missing,delta=s.commitment?.need
  const addon=need&&delta&&[name,key==='log'?'木头':''].includes(need)?'，还差'+delta+unit:''
  return n?'我带着'+n+unit+name+(uses!=null?'，还能用'+uses+'次':addon)+'。':'我身上没有'+name+addon+'。'
}

export function report(s){
  const recent=experienceReply(s)
  if(recent)return recent
  const q=s.message||'',c=s.commitment,b=s.bag||{}
  if(s.journey&&s.requested==='status'){
    const subject=rememberedGoal(q)
    if(subject&&/第几天|哪天|谁|什么时候|花了多久|首次|第一次|一起打的/.test(q)){
      const what=historyLabels[subject]||bossNames[subject]
      const first=s.journey.first?.[subject]
      if(!first)return '我这边还没记下'+what+'第一次完成的时间。'
      const who=first.role===s.role?'我':first.role==='lin'?'林野':'小满'
      if(/花了多久/.test(q)&&Number.isFinite(first.elapsed)){
        const m=Math.floor(first.elapsed/60),r=first.elapsed%60
        return '从开始记进度算，'+what+'是在第'+first.day+'天完成的，游戏里过了'+(m?m+'分':'')+r+'秒。'
      }
      if(first.via==='kill'||first.via==='defeat'){
        const other=first.role===s.role?(s.role==='man'?'林野':'小满'):'我'
        const ending=first.via==='defeat'?'打败了它':'补的最后一击'
        if(first.assistDay&&first.assistDay<first.day)return '第'+first.assistDay+'天'+other+'就跟'+what+'交过手了，第'+first.day+'天'+who+ending+'。'
        if(first.assistDay)return '第'+first.day+'天，我们俩一起打的'+what+'。'+who+ending+'。'
        return '第'+first.day+'天，'+what+'是'+who+(first.via==='defeat'?'打败的。':'补的最后一击。')
      }
      if(first.via==='visit')return '第'+first.day+'天，'+who+'在洞里找到了完整的远古伪科学站。'
      return '第'+first.day+'天，是'+who+(first.via==='build'?'搭好了':'做出了')+what+'。'
    }
    const id=bossFromText(q)
    if(id&&bossNames[id])return s.journey.verifiedBosses?.includes(id)?bossNames[id]+(['daywalker','daywalker2','sharkboi'].includes(id)?'有咱们的击败记录。':'有咱们的击杀记录。'):
      s.encounter?.id===id&&s.encounter.engaged?'还在打'+bossNames[id]+'，没打完。':bossNames[id]+'还没拿到击杀记录。'
  }
  if(s.journey&&s.requested==='status'&&/毕业|通关|首领|科技进度/.test(q)){
    return '五项科技完成了'+s.journey.tech+'项，远古装备有'+s.journey.items+'件，首领记录'+s.journey.kills+'项。'
  }
  if(s.fromBag && requests[s.requested]){
    const [label,unit]=requests[s.requested]
    const key={gold:'goldnugget',soup:'bonestew',dumplings:'perogies'}[s.requested]||s.requested
    const held=b[key]||0
    const amount=Math.min(s.qty||held,held)
    const who=s.recipient==='lin'?'林野':s.recipient==='man'?'小满':'你'
    if(!held)return '我身上没有'+label+'。'
    const prefix=s.qty>held?'我只带了':'我这儿有'
    return prefix+amount+unit+label+(s.destination==='chest'?'，我去放箱子。':'，这就给'+who+'。')
  }
  if(s.requested==='recipe'){
    const live=guideAnswer(s)
    if(live)return live
    if(/鱼排|鱼条|鱼柳/.test(q))return '一份鱼肉配一根树枝，再放两块冰。只能放一根树枝，能补血。'
    if(/冰箱|冷藏箱/.test(q))return '在二本旁用两块金子、一个齿轮和一块石砖，就能做冰箱。'
    if(/海鲜牛[排扒]|海陆(?:大餐|套餐)/.test(q))return '三块小鱼肉配一块大肉，别放冰。大肉可以换成一块怪物肉。'
    if(/饺子|水饺/.test(q))return '一颗鸟蛋、一块怪物肉、一根胡萝卜，再填一块冰，做出来能回血。'
    if(/什锦干果|什锦坚果|什锦果仁/.test(q))return '一颗桦栗果、两颗浆果，再填一块冰，不加肉。'
    if(/猪/.test(q))return '二本旁边做，四块木板、三块石砖、四张猪皮。'
    if(/兔肉/.test(q))return '一份小肉、两块冰，最后一格再塞块冰。'
    if(/烹饪锅|造锅/.test(q)&&!/肉/.test(q))return '一本解锁，六块木炭、六根树枝、三块石砖。'
    if(/肉丸/.test(q)&&!/肉汤/.test(q))return '一块怪物肉配三颗浆果就行，别放第二块怪物肉。'
    if(/木板/.test(q))return '先解锁一本，四根木头做一块板。'
    if(/小肉/.test(q))return '两块小肉算一份肉，再放大肉和怪物肉，刚好一锅肉汤。'
    if(/肉汤|怪物肉|省/.test(q))return '两块大肉、一块怪物肉，再填颗浆果。素菜只填格，不算肉值。'
    return '你想问哪道菜？肉汤、肉丸和兔肉炖菜我都会。'
  }
  if(s.requested==='inventory'){
    if(stock(s))return stock(s)
    const rows=inventoryRows(b)
    if(!rows.length)return s.role==='man'?'我包里空空的，正好能装东西。':'我这儿还空着。'
    const sample=rows.slice(0,4).map(r=>r.key==='armor_pct'?r.title+'还剩百分之'+b.armor_pct:r.title+r.amount).join('、')
    return '我带着'+sample+(rows.length>4?'，剩下的你看我背包。':'。')
  }
  if(s.requested==='supply'){
    const name=s.supply?itemName(s.supply):c?.missing||'材料'
    if(/^刚在你脚边捡到了/.test(s.event||'')&&(!s.supply||s.event.includes(name)))return s.event+'。'
    if(s.supply&&b[s.supply]>0&&/接到了|捡到/.test(s.event||''))return s.event+'。'
    if(!s.offerSeen)return '你脚边我还没看见'+name+'，再指一下位置？'
    return s.role==='man'?'看到了，我去捡'+name+'！':'看见'+name+'了，我过去拿。'
  }
  if(s.requested!=='status')return ''
  if(/忙完.*还要做什么|下一(?:个|步|单)(?:是|要|做|干)|后面还要做什么|排了几单|还记得.*(?:接着|接下来|下一单)/.test(q)){
    const next=c?.upcoming
    if(!next)return c?'手头这单做完，暂时没别的安排。':'我这儿没有排着的活。'
    const [name,unit]=requests[next.goal]||[({science:'科学机器',lab:'二本',magic:'三本',shadow:'四本',chest:'储物箱',pot:'锅',fridge:'冰箱',rod:'避雷针',camp:'火坑'})[next.goal]||'下一件','个']
    return '做完这单，接着弄'+(next.qty?next.qty+unit:'')+name+(next.destination==='chest'?'，送营地箱子里。':'。')
  }
  if(/为什么|为啥|怎么突然|怎么还在|什么打算|有啥打算|准备干啥|准备做什么|想做什么|想干什么|打算干嘛|打算做什么|什么计划|叫你(?:去)?做什么|说说(?:你|你的)计划/.test(q)){
    const aim=(s.aim||s.step||'').trim()
    const p=s.journey?.pursuit,old=s.journey?.unfinished
    const names={magic:'三本',shadow:'四本',ancient:'远古祭坛',silk:'蛛丝',fuelgem:'噩梦燃料',livewood:'活木',thule:'铥矿',lantern:'提灯',purple:'紫宝石',club:'铥矿棒',crown:'铥矿皇冠',mail:'铥矿甲'}
    if(!c&&old&&names[old.goal]&&/为什么|为啥|接下来|计划|打算/.test(q)&&aim&&!/[a-z_]{3}/i.test(aim))return '我先'+aim.replace(/^(?:我先|我在|我)/,'')+'。'+names[old.goal]+'那事我还记着。'
    if(!c&&p?.missing&&p.short&&names[p.goal]&&itemName(p.missing)&&!/[a-z_]{3}/i.test(itemName(p.missing))){const ingredient=itemName(p.missing);return '我在忙'+names[p.goal]+'，还缺'+p.short+measure(ingredient)+ingredient+'。'}
    if(c?.held)return '手上那单我记着，先得'+(s.step||'保命')+'。'
    if(c?.goal&&requests[c.goal]){
      const name=requests[c.goal][0]
      if(c.missing&&c.need)return '我在给'+name+'备料，差'+c.need+measure(c.missing)+c.missing+'。'
      return '你托我的'+name+'还在做，'+(s.step||c.focus||'正在备料')+'。'
    }
    return aim&&!/[a-z_]{3}/i.test(aim)?'我打算'+aim.replace(/^(?:我打算|我想|我|打算|计划)/,'')+'。':'我在看看下一步做什么合适。'
  }
  const status=/进度|还没|没做|没交|没拿|催一下|还差|还缺|还剩|搞定|到哪|交了|交付|送到|好了|好没|完了|完没|怎么样|做了|做出|做几|弄了|收了|挖了|杀了|杀完|打完|杀几|放进|放好|建好|够了|缺啥|煮了|煮好|煮完|做完|齐了/
  const named=Object.entries(requests).find(([,v])=>v[2].test(q))?.[0]
  if(!status.test(q)&&/有没有|有多少|有几|身上|背包|还有|耐久|剩几|带没|你有|捡到|拿到/.test(q)&&stock(s))return stock(s)
  if(s.lastOrder && (named===s.lastOrder.goal||!named&&!c) && status.test(q) && c?.goal!==s.lastOrder.goal){
    return s.lastOrder.summary.replace(/(\d+)\/\d+/,'$1')+'。'
  }
  if(c&&/还差|还缺|缺啥|缺什么/.test(q)&&c.missing&&c.need&&(!named||c.goal==='pighouse'||c.missing.includes(requests[named]?.[0])))return '手头还差'+c.need+measure(c.missing)+c.missing+'，'+(s.step||'在找')+'。'
  if(c && requests[c.goal] && (status.test(q)||named===c.goal||/在忙|干什么|干嘛/.test(q))){
    const [label,u]=requests[c.goal]
    if(c.joint>0&&/一起|一共|总共|合计|加起来|你们/.test(q)){
      return '我俩一共要'+c.joint+u+label+'，现在有'+c.teamMade+u+'，已交'+c.teamGiven+u+'。'
    }
    const left=Math.max(0,c.target-c.made)
    if(c.goal==='herd')return c.made?'解决了'+c.made+'头，还有'+left+'头。':(c.focus||'正准备装备')+'，还没打倒。'
    if(c.goal==='pighouse')return (c.focus||'在备料')+(c.missing&&c.need?'，还差'+c.need+measure(c.missing)+c.missing:'')+'。'
    const unit=c.goal==='wood'&&s.unit==='trees'?'棵':u
    const first=(unit==='棵'?'树':label)+(c.joint?'我负责':'一共要')+c.target+unit+'，'
    if(!left && c.destination==='keep')return first+'备齐了，留在我这。'
    if(!left)return first+'齐了，'+(c.destination==='chest'?'正往箱子送。':'这就给你送来。')
    const doing=(c.focus||'').replace(/\s*[0-9]+\/[0-9]+/g,'').replace(/已合成.*|.*出锅了.*/,'')
    return first+(c.made?'有'+c.made+unit+'了':'刚开始')+(c.delivered?'，已交'+c.delivered+unit:'')+
      '，还差'+left+unit+(doing&&doing.length<9?'，在'+doing:'')+'。'
  }
  if(!/开砍|砍树|砍了/.test(q)&&stock(s))return stock(s)
  return ''
}
