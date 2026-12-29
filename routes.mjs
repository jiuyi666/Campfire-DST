// A plan survives a retreat. The game reports observations, this layer only
// offers actions the model can send back to an actual executor.
const tasks=new Set('gold magic silk fuelgem purple livewood shadow thule ancient mail club crown lantern'.split(' '))
const sources={
  tradeGold:'去见过的猪王处，用身上的小玩具或富余肉类交易，还要把地上抛出的金块捡进包里',
  living:'先砍完全正常的树，再挖树桩取活木',
  flowers:'采恶魔花，四片一组精炼噩梦燃料',
  nightmare:'趁能看见追来的暗影怪，穿甲打掉捡燃料',
  ruinsFuel:'先备光和路粮，再下洞从无宝石雕像找燃料',
  graves:'带铲子去见过的野坟找宝石，凑红蓝合紫宝石。挖坟损精神，挖不出活木',
  ruinsGems:'带够装备、食物和光，下洞找落单的破损主教，或挖镶宝石的雕像。石笋只偶尔掉红宝石或蓝宝石，别把镐都挖坏了',
  bishop:'准备护甲和武器，单挑已看到的发条主教找紫宝石',
  weeds:'换去草原边或荒漠翻风滚草碰碰运气找宝石',
  silkWeed:'先翻路边风滚草试试蛛丝',
  lureSpider:'踩网引出蜘蛛，退到网外打，保留巢',
  huntSpider:'先打落单蜘蛛，也可清理野生蜘蛛巢',
  statues:'开采见过的远古雕像，顺便拿铥矿与宝石',
}
const n=v=>Number.isSafeInteger(v)&&v>=0?Math.min(v,9999):0
const id=v=>typeof v==='string'&&/^[a-z][a-z_0-9]{0,29}$/.test(v)?v:undefined
const route=v=>Object.hasOwn(sources,v)?v:undefined
const valid=p=>p&&tasks.has(p.goal)
export function readPlans(j,o){
  const p=o.pursuit,u=o.unfinished
  if(valid(p)){
    j.pursuit={goal:p.goal,age:n(p.age),idle:n(p.idle),missing:id(p.missing),short:n(p.short),gain:id(p.gain),
      source:route(p.source),previous:route(p.previous),readyToFight:p.readyToFight===true,canDescend:p.canDescend===true,fetching:p.fetching===true,
      waiting:typeof p.waiting==='string'?p.waiting.replace(/[<>\u0000-\u001f]/g,'').slice(0,40):''}
  }
  if(j.active&&valid(u)&&n(u.age)<2400&&u.goal!==p?.goal){
    const stage={researchlab4:['magic','silk'],researchlab3:['shadow','purple'],ancient_altar:['ancient'],ruins_bat:['club','livewood'],armorruins:['mail'],ruinshat:['crown']}
    if(!Object.entries(stage).some(([k,goals])=>j.checked.includes(k)&&goals.includes(u.goal))){
      j.unfinished={goal:u.goal,missing:id(u.missing),short:n(u.short),via:route(u.via),reason:id(u.reason),age:n(u.age)}
    }
  }
}
export function routesFor(s){
  const j=s.journey,p=j?.pursuit
  if(j?.active&&j.zone==='surface'&&s.review&&!s.message&&!s.emergency&&!s.locked&&!s.commitment&&
      ['descend','ancient','crown','mail','club','thule'].includes(s.current)){
    const g=j.gates,routes={}
    if(j.travel&&!j.travel.rations&&s.life?.hunger>=46&&s.kitchen?.owned){
      if(s.hunt?.ready&&s.hunt.distance<148)routes.packTrap='去收本队有收获的陷阱，处理猎物做路粮'
      if(s.pond?.reachable&&s.bag?.fishingrod&&s.pond.distance<170)routes.packFish='顺路回池塘钓鱼，用实际鱼肉和配菜煮饭'
      if(s.nearby?.food)routes.packPlants='就近收集食材和路上的口粮'
    }
    if(!g||g.seen<=1)return Object.keys(routes).length?routes:undefined
    routes.closeGate='去最近的洞口，地上约走'+g.shortest+'。最近这条路有'+g.stale+'次深入后没找到更好的线索。'
    if(g.best>=2)routes.ruinsGate='沿上次的线索回去，见过'+['','','泥地','苔藓','猴群或香蕉林','远古地砖','远古雕像或发条','伪科学站'][g.best]+'，地上约走'+g.toClue
    if(g.fromNear!=null)routes.closeGate+='，洞里到遗迹线索还得走约'+g.fromNear
    if(routes.ruinsGate&&g.fromClue!=null)routes.ruinsGate+='，洞里约'+g.fromClue
    if(g.best===7&&j.checked?.includes('ancient_altar')){
      if(g.fromClue!=null&&g.fromNear!=null&&g.toClue+g.fromClue+120<g.shortest+g.fromNear)
        routes.ruinsGate+='。从这边进算上地下路更短，返程也省提灯和路粮。'
      else if(g.nearRank<5)routes.ruinsGate+='。这条路确实见过祭坛，优先考虑。'
    }
    if(Number.isFinite(g.fresh))routes.otherGate='换条还没有深入探过的入口，地上约走'+g.fresh+'。别连着几次走没收获的老路。'
    return routes
  }
  if(!p||!s.review||s.message||s.emergency||p.goal!==s.current)return
  const b=s.bag||{},t=s.life||{},cave=j.zone==='caves',at=new Set(j.nearby),known=new Set([...j.known,...j.nearby])
  const visible=k=>at.has(k)
  const safe=t.health>=(s.role==='lin'?120:105)&&t.hunger>42&&t.temperature>7&&t.temperature<58&&!t.dark
  const armed=safe&&b.spear&&b.armor_pct>30
  const result={}
  const add=(k,ok)=>{if(ok)result[k]=sources[k]}
  const target=p.goal
  if(target==='gold')add('tradeGold',safe&&!cave&&s.phase==='day'&&known.has('pigking')&&j.canBarter)
  if(!cave&&(target==='magic'&&!b.tophat&&(b.silk||0)<6||target==='silk')){
    add('lureSpider',armed&&known.has('den'))
    add('huntSpider',armed&&(known.has('den')||visible('silkbeast')))
    add('silkWeed',known.has('weed'))
  }
  if(!cave&&['livewood','shadow','club'].includes(target)){
    add('living',known.has('living')&&(target==='livewood'||(b.livinglog||0)<3))
  }
  if(!cave&&(target==='purple'||target==='shadow'&&!b.purplegem)&&!(b.redgem&&b.bluegem)){
    add('graves',known.has('grave')&&safe&&t.spirit>28)
    add('weeds',known.has('weed'))
    add('bishop',armed&&known.has('bishop')&&b.armor_pct>55)
    add('ruinsGems',armed&&p.canDescend&&j.active&&!j.returnedUntil&&!p.fetching&&
      (s.campState?.have??[]).includes('magic')&&s.season!=='winter'&&!(s.season==='autumn'&&s.winterIn<4)&&
      (p.idle>=90||!known.has('grave')||p.previous==='graves')&&(target==='purple'||b.livinglog>=3))
  }
  if(['shadow','fuelgem','mail','club','crown'].includes(target)&&(target!=='shadow'||(b.nightmarefuel||0)<7)){
    add('nightmare',visible('nightmare')&&armed&&(p.readyToFight||cave))
    add('flowers',!cave&&known.has('evil'))
    add('ruinsFuel',!cave&&safe&&b.armor_pct>30&&b.spear&&p.canDescend&&j.active&&!j.returnedUntil&&
      !p.fetching&&(s.campState?.have??[]).includes('magic')&&(target==='fuelgem'||target==='shadow'&&b.livinglog>=3&&b.purplegem)&&
      s.season!=='winter'&&!(s.season==='autumn'&&s.winterIn<4))
  }
  add('statues',cave&&['ancient','mail','crown','club','thule'].includes(target)&&(known.has('gems')||known.has('fuelstatue')))
  if(Object.keys(result).length)return result
}
// A free-form description can drift from the method a player chose.
// Keep the choice and the player's own words when the two agree.
const methods={
  living:['砍完全正常的树，挖树桩收活木',/坟|宝石|墓地|恶魔花/],
  graves:['带铲子去墓地找宝石',/活木|蛛丝|铥矿|砍树|噩梦燃料/],
  flowers:['摘恶魔花，凑花瓣做噩梦燃料',/活木|宝石|蛛丝|挖坟|铥矿/],
  nightmare:['穿好护甲打影怪，捡噩梦燃料',/宝石|蛛丝|挖坟|铥矿|活木/],
  ruinsGems:['到洞里找宝石',/活木|蛛丝|挖坟|金矿/],
  ruinsFuel:['下洞找能挖出燃料的雕像',/活木|蛛丝|挖坟|金矿/],
  bishop:['找发条主教，争取拿到紫宝石',/活木|蛛丝|挖坟|恶魔花/],
  weeds:['去翻风滚草，碰碰运气找宝石',/活木|挖坟|铥矿/],
  lureSpider:['踩网引一只出来，打完捡蛛丝',/活木|挖坟|铥矿|宝石/],
  huntSpider:['找落单的蜘蛛打，收蛛丝',/活木|挖坟|铥矿|宝石/],
  tradeGold:['拿富余物品换金子，再把金子捡起来',/挖坟|砍树|金矿|挖矿/]
}
export function wrongSource(line){
  const claim=/(?:挖坟|掘墓|墓地|坟地|挖墓).{0,6}(?:出|采|得|找|收|弄|攒|凑|拿|捡|碰|取|搞|挖).{0,3}活木|(?:采|摘|捡|收集)恶魔花.{0,5}(?:做|合成|换)(?:紫|红|蓝)?宝石|(?:砍|挖)(?:活木树|完全正常的树).{0,6}(?:出|找|挖|收集)(?:紫|红|蓝)?宝石/
  return line.split(/[，,；;。！!？?]/u).some(part=>claim.test(part)&&!/不能|没有|找不到|不出|出不了|挖不到|拿不到|不要|别去/.test(part))
}
export function groundedAim(s,answer,line){
  if(answer.action!=='continue'||s.message||s.emergency||!s.journey?.pursuit)return line
  const p=s.journey.pursuit
  const selected=answer.method==='continue'?p.source:answer.method
  const route=Object.hasOwn(methods,selected)&&methods[selected]
  if(route&&route[1].test(line))return route[0]
  if(wrongSource(line))return p.missing==='livinglog'?'找活木树或树精守卫':'找能拿到宝石的地方'
  return line
}
export function routeCue(s){
  const j=s.journey
  if(!j)return ''
  let cue=''
  if(j.unfinished)cue+=' unfinished 是你上次先放下的事和当时的缺口，可能已经变了。先看队友和现有材料，有余力且选项里有原目标就考虑接着做。'
  if(j.pursuit)cue+=' pursuit 是手上正在做的事，missing 和 short 是眼下缺料，gain 是近期确实增加过的关键物资。idle 是多久没多拿到一份关键材料，单位游戏秒。'
  if(s.routes)cue+=' routes 是能真的走的路。aim 说你此刻选的办法和它实际能出的材料。活木找完全正常的树或树精守卫，墓地的目标是宝石，恶魔花瓣能做噩梦燃料。在继续这件事时选 action=continue，再从 routes 里挑 method。超过百秒没收获、上次的办法走不通，就换个地点或换种材料来源。身边的机会比旧记号可靠。遇险先保命。'
  return cue
}
