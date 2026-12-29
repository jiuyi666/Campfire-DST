// Choices under a commitment change how to get the result. They cannot discard it.
export const goals=new Set(['boards','pighouse','herd','soup','meatballs','bunnystew','dumplings','trailmix','surfnturf','fishsticks','charcoal','pigskin','gold'])
export const questions=new Set(['status','chat','inventory','recipe','supply'])
const kinds=['clearAdds','gather','garden','cook','stock','forage','continue','scout','campStock','takeOffer','askMate','craftNow','huntFood','trap','fish','alternate','saveMeat','withdraw','isolate','kite','prepare','reheat','eatFirst','waitSupplies','handover']
const number=v=>Number.isFinite(v)?Math.max(0,Math.min(999,Math.floor(v))):0
const clean=v=>typeof v==='string'?v.trim().slice(0,50):''
export function readCommitment(s,b){
  const job=b.commitment
  s.emergency=b.emergency===true
  s.optionsForSurvival=Array.isArray(b.survivalMethods)?b.survivalMethods.filter(k=>kinds.includes(k)).slice(0,10):[]
  if(b.provisions&&typeof b.provisions==='object'){
    s.provisions={safeMeals:number(b.provisions.safeMeals),stored:number(b.provisions.stored),raw:number(b.provisions.raw),
      drySeconds:number(b.provisions.drySeconds),lastCatch:number(b.provisions.lastCatch),approach:clean(b.provisions.approach),
      prey:clean(b.provisions.prey),danger:clean(b.provisions.danger),winterSupplies:clean(b.provisions.winterSupplies)}
  }
  s.joint=number(b.joint)
  s.supply=clean(b.supply)
  s.fromBag=b.fromBag===true
  s.offerSeen=b.offerSeen===true
  if(b.lastOrder && typeof b.lastOrder==='object')s.lastOrder={goal:clean(b.lastOrder.goal),summary:clean(b.lastOrder.summary)}
  s.destination=['owner','chest','keep','mate'].includes(b.destination)?b.destination:''
  s.herdAll=b.herdAll===true
  s.cheap=b.cheap===true
  if(b.noTrade===true||!b.message&&job?.noTrade===true)s.noTrade=true
  if(b.noMonster===true||!b.message&&job?.noMonster===true)s.noMonster=true
  if(job&&typeof job==='object'&&typeof job.goal==='string'){
    s.commitment={goal:clean(job.goal),joint:number(job.joint),teamMade:number(job.teamMade),teamGiven:number(job.teamGiven),target:number(job.target),made:number(job.made),delivered:number(job.delivered),
      missing:clean(job.missing),need:number(job.need),method:clean(job.method),problem:clean(job.problem),offer:clean(job.offer),
      held:clean(job.held),tactic:clean(job.tactic),destination:clean(job.destination),focus:clean(job.focus),cheap:job.cheap===true,
      choices:Array.isArray(job.choices)?job.choices.filter(m=>kinds.includes(m)).slice(0,14):[]}
    if(job.upcoming&&/^[a-z]{1,18}$/.test(job.upcoming.goal||'')){
      s.commitment.upcoming={goal:job.upcoming.goal,qty:number(job.upcoming.qty),destination:clean(job.upcoming.destination)}
    }
    s.locked=!!(b.review&&!b.message&&s.commitment.goal)
  }
  if(b.herd && typeof b.herd==='object'){
    s.herd={seen:number(b.herd.seen),close:number(b.herd.close),pursuing:number(b.herd.pursuing),distance:number(b.herd.distance),
      kills:number(b.herd.kills),protected:number(b.herd.protected),health:number(b.herd.health)}
  }
  if(b.ingredients&&typeof b.ingredients==='object'){
    s.ingredients={recipe:clean(b.ingredients.recipe),canCook:!!b.ingredients.canCook,meatValue:Number(b.ingredients.meatValue)||0,
      monster:number(b.ingredients.monster),filler:number(b.ingredients.filler),plan:clean(b.ingredients.plan),need:clean(b.ingredients.need)}
  }
}
// When ordinary foraging has failed, name the other real opportunities
// alongside their prices in travel time. The model still picks the method.
function dinnerChoices(s){
  if(s.current!=='food'||!s.optionsForSurvival?.length)return
  const p=s.provisions||{},h=s.life?.hunger??100
  if(!s.review||s.message||p.safeMeals||p.raw||!s.life||s.life.enemy||s.life.dark||h>60)return
  const viable=new Set(s.optionsForSurvival)
  const available=[]
  if(p.stored&&viable.has('campStock'))available.push('campStock')
  if(viable.has('garden')&&s.garden?.ripe)available.push('garden')
  if(viable.has('trap')&&s.hunt?.ready)available.push('trap')
  if(viable.has('askMate')&&s.mate?.near)available.push('askMate')
  if(viable.has('fish')&&s.pond?.reachable&&s.pond.left!==0&&s.bag?.fishingrod)available.push('fish')
  if(viable.has('huntFood')&&p.prey&&s.life.health>=90&&s.bag?.spear)available.push('huntFood')
  if(!available.length||s.nearby?.food>0||!(p.drySeconds>=32||p.approach==='fish'||h<34&&p.drySeconds>=14))return
  // Keep freedom to abandon an unsafe route, without repeating gather
  // against the exact same empty patch.
  if(viable.has('scout'))available.push('scout')
  return available
}
export function tactics(s){
  const c=s.commitment
  if(!s.message && (s.emergency||s.current==='food') && s.review && s.optionsForSurvival?.length)return dinnerChoices(s)??s.optionsForSurvival
  if(s.locked && c.choices.length) return c.choices
  if(s.requested==='raid')return ['prepare','kite','clearAdds','scout']
  if(s.requested==='herd')return ['prepare','isolate','kite','scout']
  if(s.requested==='soup'||s.requested==='meatballs'||['bunnystew','dumplings','trailmix','surfnturf','fishsticks'].includes(s.requested))return ['saveMeat','alternate','huntFood','campStock','askMate']
  if(s.requested==='boards'||s.requested==='pighouse'||s.requested==='gold')return ['continue','campStock','askMate','scout','craftNow']
  if(s.optionsForSurvival?.length && !s.message)return s.optionsForSurvival
  if(s.life?.hunger<42)return ['eatFirst','trap','huntFood','continue']
  return ['continue']
}
export function strategyCue(s) {
  const meals=dinnerChoices(s)
  if(meals)return '在这片地上已经找了'+s.provisions.drySeconds+'秒，没拿到吃的。换条能带回食物的路。'+
    (meals.includes('fish')?'你身上有钓竿。上次见到的池塘距离'+s.pond.distance+'，可选 fish 去实钓，鱼多时多钓两条留给同伴。':'')+
    '优先眼前确定的食物来源。scout 是离开这片地方去未知区域找，前面的办法都不可靠时再选。别取消原来的委托。'
  if(!s.commitment&&!goals.has(s.requested)&&!questions.has(s.requested))return ''
  return `你之前答应的活要真的干完。commitment 是还没交完的订单，target 是总数，made 是已有进度，delivered 是已交付量。交付去向 destination 为 chest 就存营地箱，没位置再放朋友脚边，owner 给真人，keep 自己带。别在数量没够、还没送到或锅还在煮时说已经完成。joint 大于零表示全队总量，qty 和 target 才是你个人负责的份额。明确用现货 fromBag 时只从背包给出，不必采集。只说你自己的事实。问进度、聊天、补料都不换任务。upcoming 是办完这件再做的下一件，没轮到前不要报它的进度。
手段 method 由你按风险、背包和眼前机会决定。选择 continue 维持做法，scout 换个方位找材料，campStock 回家取本队存料，takeOffer 捡朋友刚丢的物资，askMate 申请搭档互助，craftNow 先用现有材料加工，huntFood 看脚印追野象，或踩蛛网引出一只蜘蛛。冬天有锅时，一份怪物肉配三块冰能做一锅肉丸，留一份食物给快饿晕的搭档，trap 收陷阱，alternate 换配方，saveMeat 省大肉，withdraw 撤开，isolate 拉开分散，kite 骗攻击后走位再还击，prepare 补装备，reheat 回火边，eatFirst 觅食，waitSupplies 暂缓等缺料，handover 先交这一批。遇到问题要主动变通，必要时告诉玩家真实缺口，不要凭空报进度。优先保命，别让队友帮忙送死。饺子 dumplings 需要蛋、蔬菜和肉，什锦干果 trailmix 用桦栗果、浆果与合适填料。两者都能回血。
木板 boards 每块四木，一本解锁，可分批做。gold 找金，pigskin 捡猪皮，pighouse 二本猪人房需4木板3石砖4猪皮。herd 只处理玩家点名的那一群野牛，无甲别硬冲，别打驯牛。soup 是肉汤，肉值至少3，meatballs 是肉丸，bunnystew 是兔肉炖菜。怪物肉最多一份，小肉只有半份肉值。素菜、冰、浆果、橡果能填格但不增加肉值，先看 ingredients 和锅的实际配方。海鲜牛排可以用三块小鱼肉和一块怪物肉，不能放冰。单纯做饭不能擅自屠牛、拆房、烧林。补料 supply 只改变当前路线。`
}
