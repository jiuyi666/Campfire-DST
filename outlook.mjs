// The daily choice and the immediate moves have different horizons. The model
// chooses one feasible project to pursue. Interruptions belong to the game loop.
const work={
  assist:'搭档正在等真实缺料。看 help 里的材料、数量与现货，能帮就送过去，换了任务就不再送',
  science:'在指定营地从头备料做一本，解锁基础配方',
  camp:'需要一处能反复添柴的永久火坑',
  lab:'发展二本，解锁暖石、猪人小屋等',
  chest:'建自己的箱子存过剩资源',
  fridge:'用已有齿轮和二本做冰箱，出门前把冰和食材留一点在家',
  pot:'找炭或远离营地自种制炭，架锅把小肉和冰煮成充饥的炖菜，可能跨天',
  garden:'开田、种菜或收获自己种的作物',
  hunt:'在兔洞设置或收取本队陷阱，提供冬天可以反复取得的小肉',
  trapstock:'先做两个备用陷阱放在包里，收兔时可以就地换掉耐久耗光的旧陷阱，别等入冬才去找草',
  fish:'淡水钓竿用两份蛛丝和两根树枝，到之前见过的未结冰池塘钓鱼补肉，春天没有兔子更需要它',
  heatrock:'给自己做暖石，10石头、3燧石、1把镐。回火边充热再出门，延长冬天外出时间',
  earmuffs:'用两只活兔和一根树枝做御寒耳罩，穿戴后失温速度变慢',
  ice:'做镐，在矿区找迷你冰川。带回十到十八块冰，分给有小肉的人做兔肉炖菜。冬天靠小肉配三冰，比只烤小肉更管饱',
  stew:'用咱家的锅煮一顿热饭',
  armor:'做木甲护身，可以远行打猎',
  spear:'做长矛，有武器再动手',
  rod:'在营地立避雷针，保护家园',
  nursery:'挖野生草根和树苗移回营地，给草根上肥，下一茬能就近收',
  umbrella:'用已有的猪皮和蛛丝做伞，趁雨季减少淋雨和失温',
  winterstock:'从野外采一批草、树枝和木头，实际存入公用箱，为冬春照明留备用材料',
  wood:'备足一趟木柴，夜里和冬天火不能灭',
  grass:'带一批干草备用，兼顾照明、营火和陷阱',
  twigs:'备树枝，保证工具坏了能换，夜里能做火把',
  food:'储备路粮，顺路找植物、陷阱、猎物和营地库存',
  flinger:'先用两齿轮、十五冰、两电子元件造雪球发射器，免得箱子、锅和科技被烧掉',
  coolpit:'用二本、硝石、两件电子元件和石砖建冷火坑，给暖石降温，夏天出门前靠近它',
  coolpack:'去挖硝石，和干草一起在一本旁预制一堆冷火。远行时带着，快中暑才放下',
  strawhat:'用12份草编草帽，旧帽还可以戴就把新帽留作备用',
  home:'回到冷火坑边降温，给暖石蓄冷，顺便检查公用箱里有没有能带走的食物和柴草',
}
// Pair a catch with cheap filler while the camp still has time to send
// someone out. A human order, imminent danger or a live trip takes priority.
export function springGarden(s,legal){
  const g=s.garden,b=s.bag||{},c=s.campState||{},mate=s.mate
  if(!g?.allowed||g.busy||s.branch==='caves'||s.message||s.locked||s.emergency||s.review||s.phase!=='day'||
    !s.considerDay||s.life?.dark||s.life?.enemy||s.life?.temperature<10||s.life?.hunger<52||mate?.down||
    mate?.job==='garden'||!legal.includes('garden')||!c.have?.includes('lab')||!c.have.includes('pot')||!c.have.includes('camp'))return
  const seed=(g.seeds||0)+(g.stored||0),time=s.season==='spring'&&s.summerIn>5||s.season==='autumn'&&s.winterIn>=6&&s.day>=7
  if(!g.ripe&&(!time||!g.tend&&(!seed||g.growing>=5)||!b.food&&s.life.hunger<80||s.freeSlots<2))return
  if(!g.planted&&s.team==='both'&&mate&&s.role==='lin'&&mate?.job!=='fish'&&mate?.job!=='hunt'&&!g.ripe)return
  const options=['garden']
  for(const k of ['stew','fish','hunt','food']){
    if(legal.includes(k)&&mate?.job!==k&&options.length<3)options.push(k)
  }
  const cue=g.ripe?'地里有'+g.ripe+'株可以收，过熟会烂。':g.tend?'自家地里有'+g.tend+'株需要照顾。':
    '手里和公用箱里共有'+seed+'颗种子。兔洞入春会封，趁还能吃上饭留一块地轮种，成熟后回来收。'
  return {options,stage:cue+'有条件可让另一人准备钓鱼和照明。',projects:Object.fromEntries(options.map(k=>[k,work[k]]))}
}
export function winterKitchen(s,legal){
  const cold=s.season==='winter'||s.season==='autumn'&&s.winterIn<=5
  const b=s.bag||{},c=s.campState||{},mate=s.mate?.down?'':s.mate?.job
  if(!cold||s.phase!=='day'||s.branch==='caves'||s.message||s.review||s.emergency||s.locked||
     !s.kitchen?.owned||!c.have?.includes('camp')||s.life?.dark||s.life?.enemy||s.life?.temperature<10||
     s.life?.hunger<48||!b.heatrock||s.help?.carried||s.mate?.down)return
  const held=(b.ice||0),stock=c.storage?.ice||0
  const ready=s.hunt?.ready||0,meat=s.kitchen.meat||b.monstermeat||b.smallmeat||b.rabbit
  const preventive=!c.have.includes('flinger')&&c.have.includes('lab')&&(c.have.includes('fridge')||
    (b.gears||0)+(c.storage?.gears||0)>0||s.journey?.known?.some(k=>k==='chess'||k==='bishop'))
  const iceNeed=held+stock<(preventive?24:s.team==='both'?12:6)
  const spares=(b.trap||0)+(c.storage?.trap||0),worn=s.hunt?.worn||0
  const replace=worn>spares&&mate!=='trapstock'&&s.life.hunger>59&&legal.includes('trapstock')
  const actions=[]
  const add=(k,...conditions)=>{if(conditions.every(Boolean)&&legal.includes(k)&&!s.cooldown?.includes(k)&&!actions.includes(k))actions.push(k)}
  const warmEnough=s.life.temperature>=14||b.heatrock&&s.life.temperature>=11
  const canGo=warmEnough&&(s.life.hunger>=62||b.food>0)&&s.freeSlots!==0
  const known=/冰矿区/.test(s.land||'')||s.nearby?.ice>0
  const iceTrip=iceNeed&&canGo&&mate!=='ice'&&legal.includes('ice')&&
    (known||s.considerDay&&(s.role==='man'||s.team!=='both'||mate==='hunt'||meat))
  if(legal.includes('flinger')&&s.considerDay&&warmEnough&&!s.life.enemy&&s.life.hunger>=65&&mate!=='flinger'){
    add('flinger')
    add('stew',s.kitchen.ready)
    add('hunt',ready>0&&mate!=='hunt')
    add('wood',!b.log)
    add('food',!b.food)
  }else if(replace&&(mate==='ice'||held+stock>=3||s.team==='both'&&s.role==='lin')&&
    (s.stock?.light>=80||b.grass>=8)){
    add('trapstock')
    add('grass',b.grass<10)
    add('hunt',ready>0&&mate!=='hunt')
    add('ice',iceTrip)
    add('food',!b.food)
  }else if(iceTrip&&(meat||ready||s.considerDay||s.nearby?.ice)){
    add('ice')
    add('stew',s.kitchen.ready||meat&&s.kitchen.fill===3)
    add('hunt',ready>0&&mate!=='hunt'&&!meat)
    add('grass',b.grass<3&&s.stock?.light<75)
    add('food',s.life.hunger<66&&!b.food)
    if(actions.length===1)add('wood',!b.log)
    if(actions.length===1)add('food')
  }else if((held+stock>=3||mate==='ice')&&(meat||ready||s.hunt?.free)&&s.life.hunger<95){
    add('stew',meat||s.kitchen.ready)
    add('hunt',!meat&&mate!=='hunt')
    add('food')
    add('assist')
  }else return
  if(!actions.length)return
  return {options:actions,projects:Object.fromEntries(actions.map(k=>[k,work[k]||'根据实物选下一步'])),
    stage:'自己有'+held+'块冰，公用箱有'+stock+'块冰，能收的陷阱有'+ready+'个。'+
       (worn?'有'+worn+'个陷阱快用坏了，手里和家里共'+spares+'个备用。腾得出手就补，别把最后的火把材料花掉。':'')+
       (preventive?'雪球机要留十五块冰，实在饿了先做饭。':'')+
       (iceTrip?'趁还暖和先备够几锅的冰，留三块在身上，多的存回去。':'搭档和你分工，能凑齐一锅再去收兔子。')+
       '有锅时小肉和三块冰做兔肉炖菜，一块怪物肉和三块冰做肉丸。能等就不直接烤小肉。'}
}
export function summerPlan(s,legal) {
  if(s.message||s.requested&&s.requested!=='strategy'||s.review||s.emergency||s.locked||s.life?.enemy||
    s.life?.dark||s.phase==='night'||s.branch==='caves'||s.life?.health<45||s.life?.hunger<42||
    s.mate?.down||s.help?.carried||!(s.season==='summer'||s.season==='spring'&&s.summerIn<=7))return
  const c=s.campState||{},have=c.have||[],b=s.bag||{}
  if(!have.includes('lab')&&!have.includes('science'))return
  const pit=have.includes('coolpit'),fuel=(b.log||0)+(c.storage?.log||0),hat=b.strawhat||b.eyebrellahat||b.icehat
  const worn=b.strawhat===1&&b.strawhat_pct<24&&!b.eyebrellahat&&!b.icehat
  const heat=s.life.temperature>=50,brief=s.stock?.minutes<=10||s.life.hunger<68&&!b.food
  const first=s.considerDay&&s.phase==='day'
  const needPit=!pit&&have.includes('lab')&&s.mate?.job!=='coolpit'
  const kit=!b.coldfire_kit&&(s.season==='summer'||s.summerIn<=3)
  if(!first&&!heat&&!worn&&!(legal.includes('flinger')&&!brief))return
  if(hat&&!worn&&!needPit&&(!kit||!first)&&fuel>=4&&!brief&&!heat&&!legal.includes('flinger'))return
  const plan=[]
  const put=(k,...conditions)=>{if(conditions.every(Boolean)&&legal.includes(k)&&!s.cooldown?.includes(k)&&!plan.includes(k))plan.push(k)}
  put('home',heat&&pit&&c.distance>14)
  put('strawhat',!hat||worn)
  put('flinger',!have.includes('flinger')&&s.mate?.job!=='flinger'&&!heat)
  put('coolpit',needPit&&s.life.temperature<57)
  put('coolpack',kit&&hat&&!worn)
  put('food',brief||!b.food)
  put('fish',brief&&s.pond?.reachable&&b.fishingrod&&s.life.temperature<50&&s.mate?.job!=='fish')
  put('stew',s.kitchen?.ready||brief&&s.kitchen?.meat)
  put('hunt',s.hunt?.ready>0&&brief)
  put('wood',fuel<4&&s.mate?.job!=='wood')
  put('grass',(worn||!hat||kit)&&(b.grass||0)<(worn?16:6))
  put('heatrock',!b.heatrock&&pit&&fuel>=4&&hat&&!worn&&first&&!brief)
  if(!plan.length)return
  return {stage:'夏天出门前先看能不能活着回来。'+(worn?'草帽只剩'+b.strawhat_pct+'%，还戴着旧的也可以编备用帽。':'')+
      (pit?'冷火坑燃料'+(c.coolFire||0)+'%，身上和箱里共'+fuel+'根木头。':'营地还没有冷火坑。')+
      (b.coldfire_kit?'已预制一堆冷火。':'一堆随身冷火要3草和2硝石。')+
      '结合队友在做什么和自己的口粮，选当下最有用的一件事。气温高时别独自走远。',
    options:plan,projects:Object.fromEntries(plan.map(k=>[k,work[k]]))}
}
export function outlook(s,options) {
  if(s.branch==='caves'&&s.journey?.active)return null
  if(!s.considerDay||s.review||s.message||s.emergency||s.life?.enemy||s.life?.dark||s.life?.health<45||
     s.life?.hunger<42||s.life?.temperature<5||s.phase!=='day')return null
  const b=s.bag,c=s.campState||{},have=c.have||[]
  const tech=have.includes('lab')
  const cold=s.season==='winter'||s.season==='autumn'&&s.winterIn<=6||s.life?.outside<10
  const stage=!have.includes('camp')||!have.includes('science')&&!tech?'第一处营地':
    !tech?'建立二本和食物来源':cold?'保暖和越冬口粮':s.season==='autumn'?'趁秋天备冬':'家园维护和食物来源'
  const plan=[]
  const put=(k,...conditions)=>{if(conditions.every(Boolean)&&options.includes(k)&&!plan.includes(k))plan.push(k)}
  const summer=summerPlan(s,options)
  if(summer)return summer
  if(tech&&!b.heatrock&&options.includes('heatrock')&&cold&&(s.life.hunger>=70||s.life.hunger>=53&&b.food)){
    put('heatrock')
    put('stew',s.kitchen?.ready&&s.life.hunger<77)
    put('food',s.life.hunger<65&&!b.food)
    put('earmuffs',!b.earmuffshat&&b.rabbit>=2)
    put('pot',!have.includes('pot'))
    put('garden',s.garden?.ripe>0)
    put('hunt',s.hunt?.ready>0&&(!have.includes('pot')||s.life.hunger<65))
    if(plan.length===1)put('wood',(b.log||0)<3)
    if(plan.length===1)put('grass',b.grass<4)
    if(plan.length===1)put('twigs',b.twigs<4)
    if(plan.length===1)put('food')
    if(plan.length>=2)return {stage:'御寒和扩大采集半径，出门前先在火边把暖石烤热',options:plan,projects:Object.fromEntries(plan.map(k=>[k,work[k]]))}
  }
  const kitchen=springGarden(s,options)??winterKitchen(s,options)
  if(kitchen)return kitchen
  if(tech&&s.pond&&s.pond.distance<270&&!b.fishingrod&&!c.storage?.fishingrod&&
     !s.mate?.urgent&&(s.season==='spring'||s.season==='autumn'&&s.day>=10)&&options.includes('fish')&&s.life.hunger>58){
    put('fish')
    put('trapstock',s.season==='autumn'&&s.hunt?.worn>0)
    put('stew',s.kitchen?.ready)
    put('food',!b.food)
    if(plan.length===1)put('twigs',b.twigs<3)
    if(plan.length===1)put('garden',s.garden?.ripe>0)
    if(plan.length===1)put('food')
    if(plan.length>=2)return {stage:'兔洞春天会封，先备好钓竿，留一条能长期取肉的路',options:plan,projects:Object.fromEntries(plan.map(k=>[k,work[k]]))}
  }
  if(s.stock&&s.stock.minutes<=11&&have.includes('camp')&&have.includes('pot')){
    put('stew')
    put('hunt',s.hunt?.ready>0)
    put('fish',s.pond?.near||b.fishingrod)
    put('food')
    put('ice',s.kitchen?.meat&&(b.ice||0)<3)
    if(plan.length>1)return {stage:'随身能直接吃的东西撑不到两天，先找稳定的饭食',options:plan,projects:Object.fromEntries(plan.map(k=>[k,work[k]]))}
  }
  if(s.freeSlots<4&&tech&&options.includes('chest')){
    put('chest');put('wood',(b.log||0)<12);put('food',b.food===0)
    if(plan.length===1)put('explore')
    if(plan.length>=2)return {stage:'背包要满了，先给常用材料留存放位置',projects:Object.fromEntries(plan.map(k=>[k,work[k]])),options:plan}
  }
  put('nursery',s.nursery?.fertilizer||s.season==='spring')
  put('umbrella',s.season==='spring'&&s.life.wet>=8)
  put('winterstock',s.season==='autumn'&&s.winterIn<=12)
  put('assist',s.help&&s.help.distance<200)
  if(options.includes('trapstock')&&s.season==='autumn'&&Number.isFinite(s.hunt?.uses)&&(s.hunt.worn>0||s.day>=10)&&b.food>0&&(s.role==='lin'||s.team!=='both'||s.mate?.job==='ice')){
    put('trapstock')
    put('ice',s.mate?.job==='hunt'||(s.winterIn<=6&&(b.ice||0)<3))
    put('grass',b.grass<8)
    put('twigs',b.twigs<4)
    if(plan.length===1)put('hunt')
    if(plan.length>1)return {stage:'现有陷阱总共只剩'+s.hunt.uses+'次，要留备用件',options:plan,projects:Object.fromEntries(plan.map(k=>[k,work[k]]))}
  }
  put('fish',s.season==='spring'||s.season==='summer'||s.day>=10&&!b.fishingrod)
  const lateFall=s.season==='autumn'&&(s.winterIn<=9||s.day>=12)
  const stockIce=(b.ice||0)+(c.storage?.ice||0)+(s.mate?.bag?.ice||0)
  const scoutIce=have.includes('pot')&&options.includes('ice')&&stockIce<7&&(lateFall||s.season==='winter')
  if(scoutIce&&s.life.hunger>60&&s.mate?.job!=='ice'&&(s.role==='man'||s.team!=='both'||s.mate?.down||s.mate?.job==='hunt'||s.land?.includes('冰矿区'))){
    put('ice')
    put('heatrock',cold&&!b.heatrock)
    put('food',b.food<1)
    put('twigs',b.twigs<3&&!b.pickaxe)
    if(plan.length===1)put('hunt',s.hunt?.ready>0)
    if(plan.length===1)put('wood',(b.log||0)<3)
    if(plan.length===1)put('grass')
    if(plan.length>1)return {stage:'冬天的锅料还不够。尽早找冰，一人找冰，另一人收兔',projects:Object.fromEntries(plan.map(k=>[k,work[k]])),options:plan}
  }
  put('camp');put('science');put('lab')
  if(cold){
    const mate=s.mate?.down?'':s.mate?.job
    put('wood',mate!=='wood'&&(b.log||0)<6&&(c.storage?.log||0)<12)
    put('twigs',b.twigs<5)
    put('grass',b.grass<6)
  }
  put('heatrock',tech&&(!b.heatrock)&&(s.day>=8||cold))
  put('earmuffs',cold)
  put('pot');put('fridge');put('stew')
  put('trapstock')
  put('hunt',(s.hunt?.ready||0)>0||s.hunt?.traps<8)
  put('ice',have.includes('pot'))
  put('garden',s.garden?.ripe||s.garden?.seeds||!s.garden?.planted&&!cold)
  put('chest')
  if(!cold||plan.length<2){put('armor');put('spear');put('rod');put('strawhat')}
  if(plan.length<2 || cold&&!b.food)put('food')
  for(const k of ['wood','grass','twigs','food'])if(plan.length<2)put(k)
  if(plan.length<2)return null
  return {stage,projects:Object.fromEntries(plan.map(k=>[k,work[k]])),options:plan}
}
export function dawnPrompt(role){
  return (role==='lin'?'你是林野，稳重的求生老手。':'你是小满，有主见，喜欢开图和试新食谱。')+
    '你正在跟人类朋友玩饥荒联机版。选一件当下值得做完的事。projects 是真实能做的方案，从中挑一件。不要汇报思考过程。'+
    '你负责你自己的生存，ghost 只表示真人变成了幽灵。注意搭档 mate 正在做什么，营地设施可以共享，暖石与防具必须各备一份。'+
    '没有永久火坑、一本先把家立起来，尽早出二本。秋天分头在不同兔洞布置陷阱。够用后不重复备，没锅时先做锅，春天改钓鱼。秋天提前做锅和陷阱，有二本且入冬前还没暖石，优先给自己做。已入冬，食物短缺优先确保热量。'+
    'stock.minutes 是当前饱腹加随身熟食折算出的常速游戏分钟，一天八分钟。readyHunger 和 storedHunger 分别是你随身和家里能直接吃的总饥饿值，不含等加工的生食。light 是已做好的照明秒数，提灯不保暖。'+
    '秋末备冬优先记下冰矿区并带冰回家。搭档有肉没有冰，主动分工找冰，炖菜比单烤兔肉管饱。'+
    '春末先编草帽或做冷火坑防暑。入冬前先留两套火把材料。队友忙着找吃的，营地木柴不足时你去砍树，一次至少带回八根原木。'+
    'aim 只写你决定做的事，十五字内。action 和 aim 要一致，qty 是采集量，建筑装备填0。bearing 是方向，auto 沿已知线索。'+
    '任务执行时会自己先备料，生存反应会临时中断它再接着干。canSpeak=false 时 say 留空。有 milestone 时，say 只接 cue 里刚发生的事，说一句自己的感受或跟同伴打趣。任务进度和下一步留给 aim，不许给真人分派工作。聊天不能改掉已有任务。只返回约定的 JSON。'
}
