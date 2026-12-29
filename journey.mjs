import {springGarden,winterKitchen,summerPlan} from './outlook.mjs'
import {readPlans,routeCue} from './routes.mjs'
import {bossIntent,bossNames,bossFromText,raidPlans,bossAdvice} from './bosses.mjs'
const labels={
  umbrella:'春天出门前做雨伞，一张猪皮、两份蛛丝和六根树枝。已有的物资优先取用',
  nursery:'用铲子挖远离建筑的野生草根和树苗，移到营地外，带肥料喂草根。只移野生植株，别动现成的移栽地',
  coolpack:'带三份草和两份硝石到科学机器旁，预制一堆冷火带出门，场地合适且体温过高时再放下',
  winterstock:'采集并把柴草存入自家公用箱，身上留两套火把的料，确保冬天和开春有照明',
  sail:'用草筏和桨在近海探路，记得趁天亮沿原路回到岸上',
  rescuecrew:'搭档倒地了。先确保自己安全，缺腺体就打蜘蛛，凑三草一腺体做救赎之心要花40血，走到搭档身边救人',
  pot:'现在就备料架锅。没炭时种下自己的隔离松树，等树长时找石头、树枝和口粮',
  heal:'找蓝蘑菇或蜘蛛腺体，能开锅就做炸鱼排或什锦干果，养好伤再出门',
  assist:'帮队友补上 help 里的真实材料缺口并送过去，保留自己的应急物资',
  flinger:'在二本旁用十五块冰、两份齿轮和两份电子元件搭雪球发射器，守住自家营地',
  fridge:'二本旁用两块金子、一份齿轮和一块石砖做冰箱，冻冰储粮',
  multitool:'备好黄金斧、黄金镐与两铥矿，在完整远古伪科学站合成多用斧镐',
  magic:'建灵子分解器（三本），高礼帽用六个蛛丝，另留四只活兔、四木板',
  shadow:'建暗影操控器（四本），备三活木、一紫宝石、七噩梦燃料，回三本制作',
  ancient:'在洞穴远古区找完整伪科学站（五本），残破站可以用铥矿修复',
  crown:'用4铥矿、4噩梦燃料在完整远古伪科学站做皇冠',mail:'用6铥矿、4噩梦燃料做铥矿甲',club:'用4铥矿、4噩梦燃料和3活木做铥矿棒',
  silk:'打野生蜘蛛、寻找蛛丝',livewood:'砍完全正常的树，再挖树桩得活木',fuelgem:'收集邪恶花瓣或开采无宝石的远古雕像，做噩梦燃料',
  purple:'红蓝合成紫宝石，单独的主教会掉紫宝石，墓地没收获就去洞里找镶宝石的雕像',thule:'开采远古雕像拿铥矿',shovel:'铲子',hammer:'锤子',football:'橄榄球头盔',
  hambat:'火腿棒',blade:'暗夜剑',marble:'大理石甲',lantern:'没有荧光果就带火把短途下洞采两颗，回来用三树枝、两绳子在二本做提灯',descend:'备好装备、照明和口粮，去落水洞凿开、进洞',ascend:'到出口，回地面'
}
export const researchKeys=Object.keys(labels)
const word={
  flinger:/雪球发射器|雪球机|灭火器|灭火机/,fridge:/冰箱|冷藏箱/,umbrella:/雨伞|做把伞|造把伞/,
  multitool:/多用斧镐|远古斧镐|多功能斧镐|铥矿斧镐/,
  ancient:/远古伪科学站|远古祭坛|修复.*远古|五本|第五本|远古科技台/,
  crown:/铥矿?皇冠|远古皇冠|铥矿?头盔/,mail:/铥矿?甲|铥矿?护甲|远古护甲/,club:/铥矿?棒|远古棒|铥矿?棍/,
  shadow:/四本|暗影操控器|暗影操作器|高级魔法科技/,magic:/三本|灵子分解器|魔法一本/,
  livewood:/活木|正常树/,fuelgem:/噩梦燃料|梦魇燃料/,purple:/紫宝石/,thule:/铥矿/,silk:/蛛丝|蜘蛛丝/,
  shovel:/铲子|铁锹/,hammer:/锤子|榔头/,football:/猪皮帽|橄榄球头盔/,hambat:/火腿棒|火腿棍/,blade:/暗夜剑|影刀|暗影剑/,
  marble:/大理石甲/,lantern:/提灯|矿灯/,descend:/下洞|进洞|找到落水洞|去洞穴/,ascend:/回地面|上地面|出洞/
}
export const historyLabels={researchlab:'一本',researchlab2:'二本',researchlab4:'三本',researchlab3:'四本',ancient_altar:'五本',ruinshat:'铥矿皇冠',armorruins:'铥矿甲',ruins_bat:'铥矿棒'}
export function rememberedGoal(q){
  const item=[['ruinshat',/铥矿?皇冠|远古皇冠/],['armorruins',/铥矿?甲|远古护甲/],['ruins_bat',/铥矿?棒|远古棍/],
    ['ancient_altar',/五本|远古祭坛|伪科学站/],['researchlab3',/四本|暗影操控器/],['researchlab4',/三本|灵子分解器/],['researchlab2',/二本|炼金引擎/],['researchlab',/一本|科学机器/]]
    .find(([,re])=>re.test(q))
  return item?.[0]||bossFromText(q)
}
export function reminiscing(text=''){
  return !/请你|帮我|麻烦你|去把|你去|再来一场|再打一次|再去|接着打|停手|不要打|别打|撤退|先别|先停|还记得.*(?:叫你|让你|要你)/.test(text)&&
    (/最难忘|印象最深|最惊险|最有成就感|最得意的|最激动的|最值得吹|最有意思的事|最喜欢哪一战|最开心的事|一起经历过|这局.*(?:回忆|记得什么)/.test(text)||
    !!rememberedGoal(text)&&/还记得|记不记得|忘了没|那一?次|那一?晚|想起|回想|当时|有多难|什么感觉|什么心情|感想|聊一聊|说说.*(?:感受|那一战)/.test(text))
}
export function moments(s){
  if(s.requested!=='chat'||s.aside||!reminiscing(s.message))return
  const focus=rememberedGoal(s.message),fights=/首领|[Bb][Oo][Ss][Ss]|一场仗|哪一?战|一仗|打架|打过|哪场|战斗/.test(s.message)
  const seen=s.journey?.first||{}
  const names={man:'小满',lin:'林野'}
  return Object.entries(seen).filter(([id,r])=>focus?id===focus:
    (!fights||!!bossNames[id])&&(r.role===s.role||r.assistDay))
    .sort(([,x],[,y])=>y.day-x.day).slice(0,3)
    .map(([id,r])=>{
      const subject=bossNames[id]||historyLabels[id],actor=r.role===s.role?'我':names[r.role]
      const partner=r.role===s.role?names[s.role==='man'?'lin':'man']:'我'
      const help=r.assistDay?'第'+r.assistDay+'天'+partner+'也跟它交过手。':''
      const what=({kill:'补了最后一击',defeat:'打败了它',visit:'在洞里找到了完整的远古伪科学站',build:'亲手搭好了它',equip:'亲手做出了它'})[r.via]
      return {subject,day:r.day,experience:'第'+r.day+'天，'+actor+what+'。'+help}
    })
}
export function advanced(raw){
  if(/哪天|第几天|花了多久|当时是.*谁|记得.*谁|谁.*(?:收尾|帮忙|出过手|出手|打过)|谁跟谁|一起打的|谁也打了|谁(?:亲手|先|最先|帮忙|刚才|来着)?(?:击败|击杀|干掉|弄死|杀|打|做|造|建|修|最后|补|拿)|谁的(?:最后一击|功劳)|(?:是|由)谁|谁先|第一次.*什么时候|什么时候.*(?:打过|做出|建好|做的|打的|修的)/.test(raw)&&
    !/要是|打算|想去|帮我|请你|哪天去|谁去|谁能|谁要|下次|还要多久|还差|规划|看谁先|比比/.test(raw)&&rememberedGoal(raw))return {goal:'status',journeyStatus:true}
  if(reminiscing(raw))return {goal:'chat',journeyStatus:true}
  if(/移栽|移植|挖回.*种|挖.*种到|搬回.*种/.test(raw)&&/草根|草丛|树苗|树枝|移植草|移栽草/.test(raw)){
    if(/别|不要|不用|先停|取消/.test(raw))return {goal:'stay'}
    if(/怎么|会不会|你觉得|要不要|能不能不|了吗|了没|多少|好不好/.test(raw)&&!/帮我|请你/.test(raw))return {goal:'chat'}
    return {goal:'nursery'}
  }
  if(/出海|海上探路|划船|造(?:草筏|草船)|划草筏/.test(raw)&&
     /你会|会不会|能不能不|你想|怎么|是不是|听说|你觉得|要不要|上次|以前|好不好玩/.test(raw)&&
     !/帮我|请你|麻烦你/.test(raw))return {goal:'chat'}
  if(/出海|海上探路|沿岸探|划船|造(?:草筏|草船)|划草筏/.test(raw)&&
     !/不要|先别|别去|不想|不用|取消|怎么|如果|想不想|好不好|能不能不|为什么|了吗|了没|要不要|你会|上次|听说/.test(raw)&&
     /探路|探一圈|探探|一趟|去看看|绕一圈|沿岸|试试|兜一圈|兜个圈/.test(raw)&&
     !/帝王蟹|鲨|月岛|邪天翁|天体|杀|打|击败|捞|采|钓/.test(raw))return {goal:'sail'}
  if(/(?:帮我|你去|请你|去|来)(?:先|给我|帮我|弄点|多|提前|备点|准备|屯|囤|存|储备|积攒|收集|攒){1,6}(?:一些|一批|一点|些|点)?(?:过冬|越冬|冬天|冬季)(?:用|要用)?的?(?:柴草|木柴和草|草和树枝|燃料|照明材料)/.test(raw)&&!/不要|先别|不想|别去|怎么|了吗|能不能不|取消/.test(raw))return {goal:'winterstock'}
  if(/(?:救起?|复活|扶起)(?:一下|回|活|倒地的|倒下的)?(?:小满|林野|队友|搭档)/.test(raw)&&!/(?:先别|不要|不想|怎么|取消|能不能不|别去|有没有|为啥|不许)/.test(raw))return {goal:'rescuecrew'}
  if(/毕业|通关|养老/.test(raw)&&/听说|想不想|你觉得|你们觉得|什么叫|是什么意思|是什么感觉|要不要|想过|聊聊|以后会|如果|假如/.test(raw))return {goal:'chat'}
  if(!/毕业|通关|养老|打完所有|挑战所有/.test(raw)){
    const battle=bossIntent(raw)
    if(battle)return battle
  }
  if(/别去|不用去|先别|不想|别再|不许|不要|取消|暂停/.test(raw))return null
  if(/(?:等|先|等到).*?(?:通关|毕业|打完.{0,6}首领).{0,10}(?:再|就|后|然后|接着).*养老/.test(raw))return {goal:'strategy',graduate:true}
  if(/(?:先|去|注意|自己|把伤|你|赶紧|快点)(?:去|找东西|吃点东西|自己|把伤)?(?:补血|回血|养伤|治伤|包扎|恢复血量)/.test(raw)&&!/怎么|什么|要不要|会不会|觉得|别|不用/.test(raw))return {goal:'heal'}
  if(/养老|放下毕业|不打首领了|退出远征/.test(raw))return {goal:'strategy',settle:true}
  if(/毕业|通关|挑战所有|打完所有|挑战全[部体]|从一本.*五本|打通科技/.test(raw)){
    if(/到哪|进度|怎么才能|怎么打|还差|要多久|能不能|了吗|了没|知道吗|多少|多久|^毕业了|了[?？]$/.test(raw))return {goal:'status',journeyStatus:true}
    return {goal:'strategy',graduate:true}
  }
  if(/怎么|有没有|多少|有几|进度|做了几|是真的吗|谁能|好了|没了|不想|听说|为什么|想不想|记得|给你|丢.*地|你觉得|放.*脚|升到几/.test(raw))return null
  for(const [goal,re] of Object.entries(word)){
    if(!re.test(raw))continue
    if(goal==='flinger'&&/你觉得|要不要|会不会|能不能不|先别|不要|不用|可不可以|有没有|想不想|怎么样|要不|怎么/.test(raw)&&!/帮我|麻烦|请你/.test(raw))return {goal:'chat'}
    if(/下洞|进洞|出洞|回地面|上地面|去洞穴|做|造|搭|安装|帮|弄|建|拿|带|做个|找|升|出|制作|打点|打几|修|收集|开采|挖|开个|砍|来|打个|去/.test(raw))return {goal}
  }
  return null
}
const milestones=new Set(['researchlab','researchlab2','researchlab4','researchlab3','ancient_altar','ruinshat','armorruins','ruins_bat'])
const places=new Set('shadowforge pigking living evil den silkbeast weed grave head sink down up altar broken bulb gems fuelstatue marblerock chess bishop stalagmite nightmare largegame rabbit icehole hive queenHive hiveBase toad dragonpit terrarium sculpture stone pillar moonbase gate atrium sack stag antler jungle moss lightpost tracks scrap sacred wallruins maze ruinspillar guardianbox sculpture_knightbody sculpture_bishopbody sculpture_rookbody sculpture_knighthead sculpture_bishophead sculpture_rooknose shadowheart fossil_piece atrium_key'.split(' '))
const bossSet=new Set(Object.keys(bossNames))
const displayNames=new Set(Object.values(bossNames))
function cleanList(o,allow){
  return Array.isArray(o)?[...new Set(o.filter(s=>allow.has(s)))].slice(0,64):[]
}
const transferable='horrorfuel voidcloth voidcloth_boomerang lightbulb shadowheart fossil_piece atrium_key purpleamulet livinglog nightmarefuel petals_evil redgem bluegem purplegem silk tophat boards rabbit thulecite thulecite_pieces gears'.split(' ')
function stockpile(raw) {
  const stock={}
  for(const k of transferable)if(Number.isSafeInteger(raw?.[k])&&raw[k]>0)stock[k]=Math.min(999,raw[k])
  return stock
}
function supply(s,key) {
  const team=s.journey?.team
  return (s.bag?.[key]||0)+(team?.mate?.[key]||0)+(team?.box?.[key]||0)
}
export function remaining(s,action){
  const j=s.journey
  if(!j?.active)return
  const owned=k=>j.checked.includes(k)
  const covered=k=>supply(s,k)+(j.team?.prepared?.[k]||0)
  if(action==='thule'&&owned('ancient_altar')){
    const target=!owned('ruinshat')?4:!owned('armorruins')?6:!owned('ruins_bat')?4:0
    return Math.max(0,target-covered('thulecite')-Math.floor(covered('thulecite_pieces')/6))
  }
  if(action==='livewood'&&!owned('ruins_bat'))return Math.max(0,3-covered('livinglog'))
  if(action==='silk'&&!owned('researchlab4'))return covered('tophat')?0:Math.max(0,6-covered('silk'))
  if(action==='purple'&&!owned('researchlab3'))return Math.max(0,1-covered('purplegem'))
  if(action==='fuelgem'&&!owned('researchlab3'))return Math.max(0,7-covered('nightmarefuel')-Math.floor(covered('petals_evil')/4))
}
export function readJourney(s,o){
  if(!o||typeof o!=='object')return
  const count=n=>Number.isSafeInteger(n)?Math.min(9999,Math.max(0,n)):0
  s.journey={active:o.active===true,zone:o.zone==='caves'?'caves':'surface',tech:count(o.tech),items:count(o.items),kills:count(o.kills),required:count(o.required),
    stage:String(o.stage||'').replace(/[<>\u0000-\u001f]/g,'').slice(0,50),seen:cleanList(o.seen,displayNames),ids:cleanList(o.ids,bossSet),
    packed:o.packed===true,orbCooling:o.orbCooling===true,huntCooling:o.huntCooling===true,learnedFuel:o.learnedFuel===true,learnedPurple:o.learnedPurple===true,returnedUntil:count(o.returnedUntil),nearby:cleanList(o.nearby,places),known:cleanList(o.known,places),checked:cleanList(o.checked,milestones),inSight:cleanList(o.inSight,bossSet),verifiedBosses:cleanList(o.verifiedBosses,bossSet)}
  if(['eyeofterror','twinofterror1','twinofterror2'].includes(o.orbReserved))s.journey.orbReserved=o.orbReserved
  if(o.gates&&o.zone==='surface'&&s.journey.active){
    const gate=o.gates
    s.journey.gates={seen:count(gate.seen),shortest:count(gate.shortest),stale:count(gate.stale),
      best:Math.min(7,count(gate.best)),toClue:count(gate.toClue),nearRank:Math.min(7,count(gate.nearRank)),
      ...(Number.isFinite(gate.fromClue)?{fromClue:count(gate.fromClue)}:{}),
      ...(Number.isFinite(gate.fromNear)?{fromNear:count(gate.fromNear)}:{}),
      ...(Number.isFinite(gate.fresh)?{fresh:count(gate.fresh)}:{})}
  }
  s.journey.canBarter=o.canBarter===true
  s.journey.newMoon=o.newMoon===true
  s.journey.chessReady=o.chessReady===true
  s.journey.keyChest=o.keyChest===true
  if(o.first&&typeof o.first==='object'){
    const hits=[...s.journey.verifiedBosses,...s.journey.checked]
    s.journey.first={}
    for(const id of hits){
      const data=o.first[id]
      if(!data||!Number.isSafeInteger(data.day)||data.day<=0||data.day>(s.day??100000)+1||
         !['lin','man'].includes(data.role)||!['surface','caves'].includes(data.zone))continue
      const via=bossSet.has(id)?['daywalker','daywalker2','sharkboi','alterguardian_phase1_lunarrift'].includes(id)?'defeat':'kill':id==='ancient_altar'?'visit':
        ['ruinshat','armorruins','ruins_bat'].includes(id)?'equip':'build'
      if(data.via!==via)continue
      if(['ancient_altar','ruinshat','armorruins','ruins_bat'].includes(id)&&data.zone!=='caves')continue
      const info=s.journey.first[id]={role:data.role,zone:data.zone,via,day:data.day}
      if(bossSet.has(id)&&Number.isSafeInteger(data.assistDay)&&data.assistDay>0&&data.assistDay<=data.day)info.assistDay=data.assistDay
      if(Number.isSafeInteger(data.elapsed)&&data.elapsed>=0&&data.elapsed<=480*data.day)info.elapsed=data.elapsed
    }
  }
  if(s.team==='both'&&o.invite&&bossSet.has(o.invite.id)&&['night','combat','watch'].includes(o.invite.phase)&&
     Number.isFinite(o.invite.dist)&&o.invite.dist>=0&&o.invite.dist<=370)
    s.journey.invite={id:o.invite.id,phase:o.invite.phase,dist:count(o.invite.dist)}
  if(s.journey.inSight.includes(o.encounter))s.journey.encounter=o.encounter
  readPlans(s.journey,o)
  if(s.journey.zone==='caves'){
    const clue=t=>['菌林或岩层','泥地','苔藓地','洞穴香蕉或猴群','远古地砖','破损发条或雕像','远古祭坛','洞穴岔路','还没发现遗迹线索','未探岔路'].includes(t)?t:undefined
    s.journey.at=clue(o.at)
    s.journey.best=clue(o.best)
    if(['N','E','S','W','SW','NW','NE','SE'].includes(o.frontier?.side))s.journey.frontier={side:o.frontier.side,steps:count(o.frontier.steps),clue:clue(o.frontier.clue)}
  }
  if(o.travel)s.journey.travel={food:count(o.travel.food),rations:o.travel.rations===true,light:count(o.travel.light),spare:count(o.travel.spare),
    ...(Number.isFinite(o.travel.pickUses)?{pickUses:count(o.travel.pickUses)}:{}),
    ...(Number.isFinite(o.travel.repairPieces)&&o.travel.repairPieces>0?{repairPieces:Math.min(36,count(o.travel.repairPieces))}:{}),
    ...(Number.isFinite(o.travel.back)?{back:count(o.travel.back)}:{})}
  if(s.journey.travel&&s.journey.zone==='surface'){
    s.journey.travel.remembered=o.travel.remembered===true
    const peer=o.travel.companion
    if(s.team==='both'&&o.team?.role===(s.role==='lin'?'man':'lin')&&peer&&typeof peer==='object'&&(!s.branch||s.branch==='surface')){
      s.journey.travel.invited=o.travel.invited===true&&peer.directed!==true
      s.journey.travel.companion={rations:peer.rations===true,stone:peer.stone===true,directed:peer.directed===true,
        food:count(peer.food),light:count(peer.light),spare:count(peer.spare),slots:count(peer.slots)}
    }
  }
  if(o.team&&typeof o.team==='object'&&(!s.branch||s.branch===s.journey.zone)){
    const team={box:stockpile(o.team.box)}
    if(s.team==='both'&&o.team.role===(s.role==='lin'?'man':'lin')){
      team.mate=stockpile(o.team.mate)
      if(['shadow','magic'].includes(o.team.job))team.prepared=stockpile(o.team.prepared)
      team.distance=count(o.team.distance)
      if(typeof o.team.job==='string'&&/^[a-z_]{1,24}$/.test(o.team.job))team.job=o.team.job
    }
    s.journey.team=team
  }
}
function ruinsWork(s) {
  const j=s.journey,b=s.bag||{}
  if(!j.checked.includes('researchlab3')||j.items>=3||s.life?.dark||s.life?.enemy||s.life?.health<78||
    s.life?.hunger<48||s.life?.temperature<6||!b.armor_pct||!(b.spear||b.nightsword||b.ruins_bat||b.hambat||b.tentaclespike))return
  const pack=j.travel||{}
  const ret=pack.back??80
  if((pack.light??999)+(pack.spare??0)<ret+45)return
  const mate=j.team?.job||s.mate?.job
  const done=new Set(j.checked)
  const seen=new Set([...j.known,...j.nearby])
  const ore=supply(s,'thulecite')+Math.floor(supply(s,'thulecite_pieces')/6)
  const fuel=supply(s,'nightmarefuel')
  const wood=supply(s,'livinglog')
  const options=[]
  const add=k=>{if(!s.cooldown?.includes(k)&&!options.includes(k))options.push(k)}
  const sight=j.nearby.some(k=>['altar','broken'].includes(k))
  const together=s.mate?.near&&(s.mate?.bag?.spear||s.mate?.bag?.hambat||s.mate?.bag?.ruins_bat)
  const materials=j.nearby.some(k=>['gems','fuelstatue'].includes(k))
  // A second worker can stock the missing ingredients instead of following
  // the first worker to the exact same statue.
  if(!done.has('ancient_altar')) {
    if(mate!=='ancient'||sight)add('ancient')
    if((materials||mate==='ancient')&&ore<8)add('thule')
    if(mate==='ancient'&&ore>=6&&fuel<4)add('fuelgem')
    if(!options.length)add('ancient')
  } else {
    const choices=[['crown','ruinshat',4],['mail','armorruins',6],['club','ruins_bat',4]]
      .filter(([k,id])=>!done.has(id)&&k!==mate&&(k!=='club'||wood>=3))
    for(const [k,,n] of choices)if(ore>=n&&fuel>=4)add(k)
    if(!options.length&&choices.length){
      if(ore<Math.min(...choices.map(r=>r[2]))&&mate!=='thule')add('thule')
      if(fuel<4&&(seen.has('fuelstatue')||j.nearby.includes('nightmare'))&&mate!=='fuelgem')add('fuelgem')
      for(const [k] of choices)if(options.length<3)add(k)
    }
    if(!choices.length&&!done.has('ruins_bat')&&wood<3)add('ascend')
  }
  if(j.inSight.includes('minotaur')&&!j.verifiedBosses.includes('minotaur')&&s.life.health>=118&&b.armor_pct>=55&&(together||b.footballhat||b.ruinshat))add('raid_minotaur')
  if((!b.food&&(pack.food??100)<80)||(pack.light??999)<ret+85)add('ascend')
  if(!options.length)return
  if(options.length===1&&!options.includes('ascend')){
    if(materials&&ore<10&&!done.has('ancient_altar'))add('thule')
    if(options.length===1)add('ascend')
  }
  return {options,stage:(sight?'亲眼看见了祭坛。':'')+(done.has('ancient_altar')?'趁着有灯，在完整祭坛附近做远古装备。':'找五本。经过雕像时主动采矿，残破祭坛要凑足铥矿才能修完。')+
    (pack.repairPieces&&!done.has('ancient_altar')?'上回那座破站还差'+pack.repairPieces+'片的修理量，一整块抵六片。先给同一座站补齐。':'')+
    (pack.pickUses!=null&&pack.pickUses<12?'镐只剩'+pack.pickUses+'次，检查燧石和树枝。':'')+
    '队伍这一层可用铥矿约'+ore+'，噩梦燃料'+fuel+'，活木'+wood+'。能带回去的和能当场用的要分清。'+
    (pack.back?'回程估计至少'+ret+'秒。':'')+'照明和口粮都够就继续，物资不足再返回。',
    projects:Object.fromEntries(options.map(k=>[k,labels[k]||'迎战已看见的远古守护者']))}
}
// A failed rendezvous can cost both people a day. Report the shortfall
// before they leave camp, while there is time to solve it.
function departurePlan(s,legal){
  const j=s.journey,t=j.travel,peer=t?.companion,b=s.bag,c=s.campState
  const cold=s.season==='winter'||s.season==='autumn'&&s.winterIn<=4
  if(!cold||!t||s.phase!=='day'||j.items>=3||!j.checked.includes('researchlab3'))return
  const causes=[],options=[]
  const add=k=>{if(legal.includes(k)&&!options.includes(k)&&!s.cooldown?.includes(k))options.push(k)}
  const needed=peer&&!peer.rations
  if(peer?.directed)causes.push('搭档还有玩家交代的活')
  if(!b.heatrock||peer&&!peer.stone){
    causes.push(!b.heatrock?'自己没暖石':'搭档没暖石')
    if(!b.heatrock)add('heatrock')
    add('assist')
  }
  if(t.food<94||peer&&peer.food<92||needed&&peer.slots<1){
    causes.push('算上背包口粮，自己能撑的饥饿值约'+t.food+(peer?'，搭档约'+peer.food:''))
    add('stew')
    if(s.hunt?.ready)add('hunt')
    add('food')
    if((c.storage?.ice||0)+(b.ice||0)<3)add('ice')
  }
  if(t.light<76&&t.spare<150){
    causes.push('现成照明还剩'+t.light+'秒')
    if((b.grass||0)<4)add('grass')
    if((b.twigs||0)<4)add('twigs')
  }
  if(!causes.length)return
  if(s.freeSlots===0||peer?.slots===0){
    if(c.expand)add('chest')
    add('cache')
  }
  add('assist')
  if(options.length<2)add('wood')
  if(options.length<2)add('food')
  if(!options.length)return
  const jobs={stew:'先做能吃饱的路粮',heatrock:'先备暖石',ice:'给锅里添冰',hunt:'收兔子做炖菜',
      food:'补口粮',wood:'给营火补柴',grass:'找草备火把',twigs:'补树枝',assist:'给搭档送短缺的东西',cache:'回营整理行囊',chest:'给物资腾地方'}
  return {options,stage:causes.join('，')+'。先处理缺口，别空等在洞口。',projects:Object.fromEntries(options.map(k=>[k,jobs[k]]))}
}
function travelInvitation(s,legal){
  const j=s.journey,t=j?.travel,other=t?.companion
  if(!j?.active||j.zone!=='surface'||s.team!=='both'||!t?.invited||!other||other.directed||j.returnedUntil>0||
      !['ancient','descend','thule','crown','mail','club','lantern'].includes(j.team?.job)||!j.checked.includes('researchlab3')||
      s.message||s.emergency||s.locked||s.commitment||s.life?.dark||s.life?.enemy||s.mate?.down||s.mate?.urgent||
      s.phase==='night'||s.life?.temperature<9||s.life?.temperature>=54||s.life?.health<96||s.life?.hunger<53||
      s.current==='rescuecrew'||s.help?.carried||s.cooldown?.includes('descend'))return
  const b=s.bag||{},cold=s.season==='winter'||s.season==='autumn'&&s.winterIn<=4
  const options=[]
  const include=(k,...conditions)=>{if(conditions.every(Boolean)&&!s.cooldown?.includes(k)&&!options.includes(k))options.push(k)}
  const short=j.team?.job==='lantern'
  include(short&&!b.lantern?'lantern':'descend',!cold||b.heatrock&&other.stone)
  include('heatrock',cold&&!b.heatrock&&legal.includes('heatrock'))
  include('assist',legal.includes('assist'))
  include('stew',legal.includes('stew')&&(!t.rations||!other.rations))
  include('food',!t.rations||!other.rations)
  include('grass',t.light<140&&b.grass<4)
  include('twigs',t.light<140&&b.twigs<4)
  include('continue',s.review)
  if(options.length===1&&!s.review)include('home',legal.includes('home'))
  if(options.length===1&&!s.review)include('food')
  if(!options.length)return
  const names={lantern:labels.lantern,descend:'接下邀请，先备灯、武器、护甲、路粮和镐，再会合进洞',heatrock:'做暖石，避免出发后冻伤',assist:'回应搭档的缺料请求',
    continue:'暂时不去，手头的事情更紧迫',food:'先给路上备点吃的',stew:'就地煮顿饭',twigs:'补火把的树枝',grass:'补火把的草',home:'回营地整理补给'}
  return {options,stage:'搭档已经在为下洞做准备。自己有约'+t.light+'秒照明、连口粮共'+t.food+'点饥饿值。搭档有'+other.light+
    '秒照明和'+other.food+'点饥饿值。你们得一起进洞，能同行就先补缺的东西。安全没把握时先处理眼前的活。',
    projects:Object.fromEntries(options.map(k=>[k,names[k]]))}
}
// A first trip to the cave edge is a different decision from crossing
// the ruins. Offer it while the crew still has a useful daylight window.
// A completed station changes the next outing. The companion can decide
// to take a nearly complete recipe back and mine the shortfall on site.
// Never credit a helmet, suit or club until the engine saw it crafted.
function warmSeasonTrip(s,legal){
  const j=s.journey,b=s.bag||{},t=j.travel,c=s.campState||{}
  if(s.season!=='summer'&&!(s.season==='spring'&&s.summerIn<=4)||!t||
    !j.checked.includes('researchlab3')||j.items>=3||!b.lantern||!b.armor_pct||b.armor_pct<32||
    !(b.spear||b.ruins_bat||b.hambat)||s.locked||s.commitment||s.mate?.down||s.help?.carried||
    s.life.hunger<69||s.life.health<110||s.life.temperature>48||s.life.temperature<10||s.life.spirit<27||
    s.life.wet>=55||s.life.dark||s.life.enemy||!['day','dusk'].includes(s.phase)||
    t.light+t.spare<138||t.food<103||t.companion&&(t.companion.directed||t.companion.food<84)||
    j.returnedUntil>0||s.cooldown?.includes('descend')||s.message||s.emergency||s.review||
    ![...j.known,...j.nearby].some(k=>k==='sink'||k==='down'))return
  const options=['descend']
  const projects={descend:'备好提灯、食物、替换镐与防具，选离远古区近的洞口，避开地表高温'}
  const add=(key,label,condition)=>{if(condition&&legal.includes(key)&&!s.cooldown?.includes(key)){options.push(key);projects[key]=label}}
  add('flinger','趁手上有冰，先保护家里的设施',!c.have?.includes('flinger'))
  add('coolpit','给留在地面的队友建冷火坑',!c.have?.includes('coolpit'))
  add('coolpack','预制冷火，以免返程正赶上高温',!b.coldfire_kit)
  add('stew','出发前给自己和搭档备一餐',!t.rations&&s.kitchen?.ready)
  add('food','先补足往返的路粮',!t.rations||options.length===1)
  return {options,projects,stage:'夏天可以趁凉快进洞，地下照样要留够光和返程的饭。'+
    (t.repairPieces?'上次那座破站还差'+t.repairPieces+'片的修理量。':'')+
    (c.have?.includes('flinger')?'出门前检查雪球机的燃料。':'营地没有雪球机，先考虑保住箱子和锅。')}
}
function workshopTrip(s,legal){
  const j=s.journey,b=s.bag||{},t=j?.travel,p=t?.companion
  if(!j?.active||j.zone!=='surface'||j.items>=3||!j.checked.includes('ancient_altar')||
     !t||s.review||s.locked||s.commitment||s.emergency||s.message||s.mate?.down||s.help?.carried||
     s.life.health<110||s.life.temperature<11||s.life.temperature>48||s.life.hunger<62||
     s.life.enemy||s.life.dark||s.phase!=='day'||s.life.spirit<28||p?.directed||j.encounter||
     j.invite||s.life.wet>=60||s.season==='summer'&&s.life.temperature>39||
     s.season==='winter'&&(!b.heatrock||p&&!p.stone))return
  const partner=j.team?.job||s.mate?.job
  const stock=supply(s,'thulecite')+Math.floor(supply(s,'thulecite_pieces')/6)
  const fuel=supply(s,'nightmarefuel')
  const kits=[['crown','ruinshat',4],['mail','armorruins',6],['club','ruins_bat',4]]
    .filter(([action,id])=>!j.checked.includes(id)&&action!==partner&&
       (action!=='club'||supply(s,'livinglog')>=3)&&!s.cooldown?.includes(action))
  if(!kits.length||fuel<4||!b.lantern||!b.armor_pct||b.armor_pct<35||!(b.spear||b.hambat||b.ruins_bat))return
  const food=t.food||0
  if(food<93||p&&p.food<82||t.light+t.spare<115)return
  const options=[],projects={}
  const cheapest=Math.min(...kits.map(row=>row[2]))
  for(const [action,,amount] of kits){
    const short=Math.max(0,amount-stock)
    if(short>1&&!t.remembered)continue
    if(short>Math.max(1,cheapest-stock))continue
    if(stock===0&&!s.considerDay)continue
    options.push(action)
    projects[action]=labels[action]+(short?'，在地下还得补'+short+'块铥矿':'，带齐队伍里的原料回去做')
  }
  if(!options.length)return
  const add=(k,description)=>{if(legal.includes(k)&&!s.cooldown?.includes(k)){options.push(k);projects[k]=description}}
  if(food<136||p&&!p.rations){
    if(s.kitchen?.ready)add('stew','先把锅里的饭收起来')
    if(b.fishingrod&&s.pond?.reachable)add('fish','回看过的池塘补路粮')
    add('food','先补一顿能带走的饭')
  }
  if(!s.freeSlots&&s.campState?.expand)add('chest','先建箱子，腾包放矿石')
  if(options.length===1&&stock<4)add('explore','换个位置准备补给')
  return {options,projects,stage:'五本在上一次远征已经修好。现在有'+stock+'块铥矿当量和'+fuel+'份噩梦燃料。选一件未做过的装备，先备好返程物资。缺铥矿就沿着旧路找雕像，先做出一件再考虑下一件。'}
}
function lightWindow(s,legal){
  const j=s.journey,t=j?.travel,b=s.bag||{},peer=t?.companion
  const cold=s.season==='winter'||s.season==='autumn'&&s.winterIn<=5
  if(!j?.active||!t||j.zone!=='surface'||s.message||s.emergency||s.locked||s.commitment||s.review||
      j.items>=3||!j.checked.includes('researchlab3')||s.phase!=='day'||s.life?.enemy||s.life?.dark||s.mate?.down||s.help?.carried||
      s.life?.temperature<12||s.life.temperature>47||s.life.health<110||s.life.hunger<62||s.life.spirit<38||
      !b.armor_pct||b.armor_pct<39||!(b.spear||b.hambat||b.ruins_bat)||s.freeSlots<1||
      cold&&(!b.heatrock||peer&&!peer.stone)||peer?.directed||peer&&peer.food<78||t.food<96||t.light+t.spare<111)return
  const near=j.nearby.includes('down')||j.nearby.includes('sink')
  const known=near||j.known.includes('down')||j.known.includes('sink')
  if(!known||j.returnedUntil>0||j.invite||j.encounter)return
  const options=[]
  const add=(k,...conditions)=>{if(conditions.every(Boolean)&&!s.cooldown?.includes(k)&&!options.includes(k))options.push(k)}
  const first=!b.lantern&&!s.campState?.storage?.lantern
  if(!first||s.cooldown?.includes('lantern'))return
  add('lantern')
  add('descend',j.packed&&t.light>=140&&t.rations)
  add('grass',legal.includes('grass')&&b.grass<4&&t.light<120)
  add('twigs',legal.includes('twigs')&&b.twigs<4&&t.light<120)
  add('stew',legal.includes('stew')&&s.kitchen?.ready)
  add('food',t.food<116||peer&&!peer.rations)
  add('wood',cold&&!b.log&&legal.includes('wood'))
  if(options.length===1)add('explore',!s.considerDay&&legal.includes('explore'))
  return {options,stage:'四本已经建好。你见过洞口，手头还没有提灯。现在有约'+t.light+'秒现成照明和'+t.spare+
    '秒备用材料。只去洞口采两颗荧光果就可以回地面做灯，不必同一天走到远古区。能按时返回就先做灯，确实缺什么再去补。',
    projects:Object.fromEntries(options.map(k=>[k,labels[k]||({grass:'留草做光源',twigs:'留够火把和提灯的树枝',food:'补路粮',wood:'留够烤暖石的柴',stew:'先收锅',explore:'先找安全的路'})[k]]))}
}
export function projects(s,legal){
  const j=s.journey
  const call=j?.invite,boss=call?.id
  if(j?.active&&call?.phase==='watch'&&j.orbReserved===boss&&!j.verifiedBosses.includes(boss)&&!s.locked&&
      !s.message&&!s.emergency&&s.current!=='raid'&&!s.life?.enemy&&!s.life?.dark&&s.life.health>=100&&s.life.hunger>=48&&
      s.life.temperature>=7&&s.bag?.armor_pct>=28&&(s.bag.spear||s.bag.hambat||s.bag.ruins_bat||s.bag.nightsword)){
    const target='raid_'+boss
    const options=[target,s.review?'continue':'home']
    if(s.life.hunger<70&&legal.includes('food'))options.push('food')
    return {options,stage:'盒中泰拉白天已经打开。现在快入夜，约好的地方离你约'+call.dist+'，看看武器、食物和照明再决定要不要赴约。',
      projects:{[target]:'回集合点等'+bossNames[boss],home:'先回营地补给',continue:'优先处理手上的事',food:'先吃饱'}}
  }
  if(j?.active&&call&&call.phase!=='watch'&&!j.verifiedBosses.includes(boss)&&!s.locked&&!s.message&&!s.emergency&&s.mate?.boss===boss&&!s.mate.down&&s.current!=='raid'&&!s.life?.enemy&&!s.life?.dark&&
      s.life?.health>=100&&s.life?.hunger>=50&&s.life.temperature>=8&&s.life.temperature<56&&s.bag?.armor_pct>=28&&
      (s.bag.spear||s.bag.hambat||s.bag.nightsword||s.bag.ruins_bat)){
    const target='raid_'+boss,options=[target,s.review?'continue':'home']
    if(s.life.hunger<70&&legal.includes('food'))options.push('food')
    return {options,stage:'搭档'+(call.phase==='night'?'已经打开盒中泰拉，等天黑一起迎战':'正和首领交战，需要支援。目标是')+bossNames[boss]+'，距离约'+call.dist+'。按体力、武器和天色判断是否会合。眼前有更重要的事也可以留下。',projects:{[target]:'带装备去和搭档会合，对付'+bossNames[boss],continue:'先完成当前的事',home:'守好营地',food:'先补饭'}}
  }
  const approaching=j?.encounter
  if(j?.active&&approaching&&!s.locked&&!s.message&&!s.emergency&&!s.mate?.down&&s.current!=='raid'&&
     j.inSight?.includes(approaching)&&!j.verifiedBosses.includes(approaching)&&
     !s.life.dark&&s.life.health>=100&&s.life.hunger>=50&&s.bag.armor_pct>=30&&
     (s.bag.spear||s.bag.hambat||s.bag.ruins_bat||s.bag.nightsword||s.bag.tentaclespike)){
    const target='raid_'+approaching
    return {options:[target,'flee'],stage:bossNames[approaching]+'走进了视野。结合武器剩余次数、护甲、气温和天色，判断要不要暂时放下手头的活。别把它往家带。',
      projects:{[target]:'准备好就迎战'+bossNames[approaching]+'，注意躲招',flee:'先拉开距离，保留原来的活'}}
  }
  if(legal.includes('rescuecrew')&&s.mate?.down&&!s.review&&!s.emergency&&!s.message&&!s.life?.enemy&&!s.life?.dark){
    const options=['rescuecrew']
    if(s.life.hunger<68&&legal.includes('food'))options.push('food')
    if(!s.bag?.armor_pct&&!s.bag?.spidergland&&legal.includes('armor'))options.push('armor')
    return {options,stage:'先活下来，尽快把倒地的搭档救起来。已经有救赎之心就不用再扣血',projects:Object.fromEntries(options.map(k=>[k,labels[k]||(k==='armor'?'先做护甲':'给两个人备粮')]))}
  }
  const invitation=travelInvitation(s,legal)
  if(invitation)return invitation
  if(j?.active&&j.chessReady&&j.newMoon&&j.zone==='surface'&&!s.message&&!s.review&&!s.emergency&&
    !s.mate?.down&&!s.life?.dark&&s.life.health>=110&&s.life.hunger>65&&s.bag?.armor_pct>=58&&
    (s.bag.hambat||s.bag.ruins_bat||s.bag.nightsword)&&!j.verifiedBosses.includes('shadow_rook')){
    return {stage:'雕像已经补齐，新月夜可以敲醒三枚暗影棋子。确认武器和回血食物够用再开战。',
      options:['raid_shadow_knight','home'],projects:{raid_shadow_knight:'去雕像处迎战三枚棋子',home:'补给不够，先回营地'}}
  }
  if(j?.active&&j.zone==='caves'&&!s.review&&!s.emergency&&!s.message&&!s.mate?.down){
    const light=j.travel?.light??999, finished=!j.checked.includes('researchlab3')&&
      (supply(s,'nightmarefuel')>=7&&supply(s,'livinglog')>=3&&
        (supply(s,'purplegem')>0||supply(s,'redgem')>0&&supply(s,'bluegem')>0))
    const entryWindow=j.travel?.back<=69&&s.life.temperature>=13&&s.life.hunger>=76&&light>=45&&j.travel.spare>=170
    if(finished||light<115&&!entryWindow&&!(j.nearby.includes('bulb')&&s.bag.lantern)){
      const end=['ascend']
      if(!finished&&s.life.hunger<40&&s.bag.food>0&&legal.includes('eat'))end.push('eat')
      return {options:end,stage:finished?'随身的四本材料凑齐了。要通过真实洞穴出口回地面，在三本旁完成建造':'现有照明余量偏低，立即找地面出口，留着备用火把走回程',
        projects:{ascend:'到洞穴出口集合，回地面',eat:'先吃手里的东西'}}
    }
    if(!s.bag.lantern&&(s.bag.lightbulb||0)>=2&&j.checked.includes('researchlab2')&&(light<180||j.travel?.spare<150)){
      return {stage:'自己没有提灯，手上的荧光果够做一盏。趁着火把没烧完先带回二本，别反复用完草和树枝。',
        options:['lantern','ascend'],projects:{lantern:labels.lantern,ascend:'回地面补给'}}
    }
    const work=ruinsWork(s)
    if(work)return work
  }
  if(!s.review&&!s.emergency&&!s.message&&!s.life?.enemy&&!s.life?.dark&&s.life?.temperature>7&&
     s.life.health<(s.role==='lin'?115:100)&&s.life.hunger>=55&&s.branch!=='caves'&&legal.includes('heal')){
    const options=['heal']
    if(!s.bag?.food&&s.life.hunger<75&&legal.includes('food'))options.push('food')
    if(legal.includes('stew')&&s.kitchen?.ready)options.push('stew')
    return {options,stage:'伤还没好，先料理自己，别急着进洞或招惹怪物',projects:Object.fromEntries(options.map(k=>[k,labels[k]||'补充体力']))}
  }
  if(j?.active&&!s.review&&!s.emergency&&!s.message&&!s.life?.dark&&s.life.health>=105&&s.life.hunger>=69&&
      s.life.temperature>=8&&s.life.temperature<=58&&s.bag?.armor_pct>=55&&(s.bag.spear||s.bag.hambat||s.bag.ruins_bat||s.bag.nightsword)){
    // A roaming giant can be gone before tomorrow's planning turn.
    const now=(j.inSight||[]).filter(id=>['deerclops','bearger','moose','leif','spiderqueen','warg','lordfruitfly','minotaur','eyeofterror','twinofterror1','twinofterror2'].includes(id)&&!j.verifiedBosses.includes(id))
    if(now.length){
      const options=now.map(id=>'raid_'+id).concat('flee')
      return {options,stage:'眼前出现未完成的首领。先看护甲、血量和周围危险，能打就抓住时机，不行先拉开',
        projects:Object.fromEntries(options.map(k=>[k,k==='flee'?'避开正面冲突':'靠近并挑战'+bossNames[k.slice(5)]]))}
    }
  }
  if(!j?.active||s.review||s.emergency||(s.message&&s.requested!=='strategy')||s.life?.enemy||s.life?.dark||
      s.life?.health<58||s.life?.hunger<53||s.life?.temperature<7||s.phase==='night'&&j.zone!=='caves')return
  if(j.zone==='surface'&&(j.returnedUntil>0||s.life.health<95))return
  const have=s.campState?.have||[],b=s.bag||{},partner=j.team?.job||s.mate?.job
  const seen=[...j.nearby,...j.known]
  const ok=id=>j.checked.includes(id)||have.includes(id)
  if(j.zone==='surface'&&(!(ok('researchlab')||ok('science'))||!ok('researchlab2')&&!ok('lab')||!have.includes('camp')))return
  if(j.zone==='surface'){
    const revisit=workshopTrip(s,legal)
    if(revisit)return revisit
    const relief=warmSeasonTrip(s,legal)
    if(relief)return relief
    const heat=summerPlan(s,legal)
    if(heat)return heat
  }
  if(j.zone==='surface'&&s.campState?.expand&&legal.includes('chest')&&partner!=='chest'&&
     (s.freeSlots<2||s.mate?.slots<2)&&s.life.hunger>=56&&s.life.temperature>=11&&s.life.temperature<54){
    const options=['chest']
    if(legal.includes('assist')&&s.help?.carried)options.push('assist')
    if(legal.includes('food')&&(!b.food||s.life.hunger<65))options.push('food')
    if(legal.includes('wood')&&(b.log||0)<4)options.push('wood')
    return {options,stage:'家里公用箱全满，'+(s.mate?.slots<2?'搭档':'自己')+'已经没位置放新材料。建箱子会自动备木料，能直接帮忙就不必等明天',
      projects:{chest:'回营地再建一个公用箱子',wood:'砍树备木板',assist:'交给队友他需要的材料',food:'补能撑到回家的口粮'}}
  }
  const fourth=ok('researchlab3')||ok('shadow')
  const third=j.zone==='caves'?ok('researchlab4')||fourth:have.includes('magic')||have.includes('shadow')||fourth
  const missingStation=!third&&ok('researchlab4')
  if(j.zone==='surface'&&!third&&!missingStation&&partner!=='magic'&&s.season!=='spring'&&
      s.life.hunger>=60&&s.life.temperature>=12&&s.life.temperature<54&&!s.cooldown?.includes('magic')&&
      (supply(s,'silk')>=6||supply(s,'tophat')>0)&&!(s.season==='winter'&&!b.heatrock)){
    const options=['magic']
    if(s.hunt?.ready&&legal.includes('hunt'))options.push('hunt')
    if((b.food||0)<2&&legal.includes('food'))options.push('food')
    if(options.length===1&&legal.includes('wood'))options.push('wood')
    return {options,stage:'高礼帽和做它的蛛丝已有其一，先把三本造出来。活兔要留着，缺木板时先砍树，别把已经存好的蛛丝拿去做钓竿。',
      projects:{magic:labels.magic,hunt:'收自家陷阱',food:'找现成口粮',wood:'砍树做板'}}
  }
  if(j.zone==='surface'&&s.season==='summer'&&(s.life.temperature>=55||!b.strawhat&&!have.includes('coolpit')))return
  if(j.zone==='surface'&&s.considerDay&&s.day>=7&&have.includes('pot')&&!have.includes('rod')&&legal.includes('rod')&&
     s.season!=='winter'&&s.life.hunger>=60&&b.food>=1){
    const options=['rod']
    if(b.food<=1&&legal.includes('food'))options.push('food')
    if(!have.includes('chest')&&legal.includes('chest'))options.push('chest')
    if(!b.armor_pct&&legal.includes('armor'))options.push('armor')
    if(options.length===1&&s.season==='autumn'&&s.winterIn<6&&legal.includes('heatrock'))options.push('heatrock')
    return {options,stage:'营地已有科技和锅，先防雷，保护后续魔法研究和箱子',projects:{rod:'二本前用金子与石砖建避雷针',food:'出门的干粮',chest:'存物资',armor:'木甲护身',heatrock:'备冬'}}
  }
  if(j.zone==='surface'&&fourth){
    const prep=lightWindow(s,legal)??springGarden(s,legal)??winterKitchen(s,legal)??departurePlan(s,legal)
    if(prep)return prep
  }
  const purple=supply(s,'purplegem')>0||supply(s,'redgem')>0&&supply(s,'bluegem')>0
  const ready=third&&!fourth&&purple&&remaining(s,'fuelgem')===0&&remaining(s,'livewood')===0
  const assemble=j.zone==='surface'&&ready&&partner!=='shadow'&&s.life.hunger>=58
  if(assemble){
    const options=['shadow']
    if(legal.includes('assist')&&s.help?.carried&&s.help.forGoal==='shadow')options.push('assist')
    if(legal.includes('stew')&&s.life.hunger<68&&s.kitchen?.ready)options.push('stew')
    return {options,stage:'队伍可调配的材料合起来够四本了，先见面拿到缺料，带回三本建暗影操控器',projects:Object.fromEntries(options.map(k=>[k,labels[k]||'吃现成饭再回来']))}
  }
  if(j.zone==='surface'&&(!have.includes('chest')||s.campState?.expand)&&legal.includes('chest')&&s.freeSlots<5)return
  if(j.zone==='surface'&&!have.includes('pot')&&legal.includes('pot')&&s.season!=='summer'&&
     s.life.hunger>=57&&(b.food>=1||s.life.hunger>=80)&&s.day>=5){
    const options=['pot']
    if(s.help?.carried&&legal.includes('assist'))options.push('assist')
    if(!b.food&&legal.includes('food'))options.push('food')
    if(s.season==='winter'&&!b.heatrock&&legal.includes('heatrock'))options.push('heatrock')
    if(b.food<=1&&s.hunt?.ready&&legal.includes('hunt'))options.push('hunt')
    if(options.length===1&&legal.includes('wood')&&(b.log||0)<4)options.push('wood')
    if(options.length===1&&legal.includes('twigs')&&b.twigs<4)options.push('twigs')
    if(options.length===1&&legal.includes('food'))options.push('food')
    return {options,stage:'先有一口能做饭的锅，节省肉类，之后才能长途探索',projects:Object.fromEntries(options.map(k=>[k,labels[k]||({food:'随身口粮',wood:'储备柴火和松果',twigs:'准备造锅用的树枝',heatrock:'暖石过冬',hunt:'收现成猎物'})[k]]))}
  }
  if(j.zone==='surface'&&s.season==='spring'&&legal.includes('umbrella')&&s.considerDay&&s.life.wet>=14&&s.life.hunger>60){
    const options=['umbrella']
    if(legal.includes('food')&&b.food<2)options.push('food')
    if(legal.includes('fish'))options.push('fish')
    if(legal.includes('warm')&&s.life.temperature<13)options.push('warm')
    return {options,stage:'雨水一直在拖低体温和精神。做伞时要给手上的委托留材料，饥饿时先解决吃饭。',projects:{umbrella:labels.umbrella,fish:'去池塘钓鱼',food:'回营备饭',warm:'先烤干衣服'}}
  }
  if(j.zone==='surface'&&legal.includes('winterstock')&&s.considerDay&&s.season==='autumn'&&s.winterIn<=12&&
      s.winterIn>=3&&partner!=='winterstock'&&!(s.winterIn<=5&&!b.heatrock)){
    const options=['winterstock']
    if(s.winterIn<=7&&!b.heatrock&&legal.includes('heatrock'))options.push('heatrock')
    if((b.food||0)<2&&legal.includes('food'))options.push('food')
    if(s.hunt?.ready&&legal.includes('hunt'))options.push('hunt')
    if(options.length===1&&legal.includes('wood'))options.push('wood')
    if(options.length===1&&legal.includes('explore'))options.push('explore')
    const box=s.campState.storage||{}
    return {options,stage:'入冬后草和树枝很难补。公用箱只有'+(box.cutgrass||0)+'草、'+(box.twigs||0)+'树枝、'+(box.log||0)+'木。谁能空出手先存一批，另一人留意晚饭和科技。',projects:Object.fromEntries(options.map(k=>[k,labels[k]||({heatrock:'暖石',hunt:'收兔子',wood:'补木头',food:'找饭吃',explore:'开图'})[k]]))}
  }
  if(!b.food&&s.life.hunger<72||s.season==='winter'&&!b.heatrock&&j.zone!=='caves')return
  if(!s.considerDay&&j.zone==='surface'&&!(s.life.hunger>=60&&b.food>=2||s.life.hunger>=92&&b.food>=1))return
  if(j.zone==='surface'&&s.stock?.minutes<8&&j.tech>=3&&!s.help?.carried)return
  if(j.tech===5&&j.items===3&&j.required>0&&j.kills===j.required)return
  const tasks=[]
  // Passing an absent item count means the condition failed. Only a
  // deliberately omitted condition is unconditional.
  const add=(key,...conditions)=>{if(conditions.every(Boolean)&&!tasks.includes(key)&&!s.cooldown?.includes(key))tasks.push(key)}
  if(legal.includes('assist'))add('assist')
  if(s.mate?.boss&&Object.hasOwn(bossNames,s.mate.boss)&&s.life.health>85&&!s.mate.urgent&&
      !j.verifiedBosses.includes(s.mate.boss))add('raid_'+s.mate.boss)
  const equipped=b.spear||b.hambat||b.ruins_bat||b.nightsword
  const caveAccess=seen.some(x=>x==='down'||x==='sink')
  const approachingWinter=s.season==='autumn'&&s.winterIn<=5
  if(j.zone==='surface'&&(approachingWinter||s.season==='winter')&&
      (!b.heatrock||(b.food||0)<2&&(s.campState?.storage?.ice||0)<8&&(b.ice||0)<3))return
  if(j.zone==='surface'){
    if(j.verifiedBosses.includes('toadstool')&&!j.verifiedBosses.includes('toadstool_dark')&&j.items>=2&&equipped&&
        b.armor_pct>50&&s.life.hunger>=75&&(b.pumpkin||b.canary||b.canary_poisoned||b.birdcage_kit||s.garden?.ripe)){
      add('raid_toadstool_dark')
    }
    if(!third){
      if(missingStation&&s.season==='spring'){
        add('fuelgem',remaining(s,'fuelgem')>0&&(j.learnedFuel||caveAccess))
        add('purple',!purple&&j.learnedPurple)
        add('lantern',!b.lantern&&caveAccess&&b.armor_pct>40)
      }
      add('magic',partner!=='magic'&&s.season!=='spring')
      add('silk',!missingStation&&remaining(s,'silk')>0&&partner!=='magic'&&partner!=='silk')
      add('hunt',partner==='magic'&&s.hunt?.free&&s.hunt.traps<6&&legal.includes('hunt'))
      add('armor',!b.armor_pct&&legal.includes('armor'))
      add('spear',!equipped&&legal.includes('spear'))
      add('livewood',seen.includes('living')&&remaining(s,'livewood')>0&&partner!=='livewood')
    }else if(!ok('researchlab3')&&!ok('shadow')){
      add('shadow',partner!=='shadow')
      // Keep the incomplete station as a long project. Support the builder
      // with an actual shortage when both are out of the same resource.
      add('livewood',remaining(s,'livewood')>0&&partner!=='livewood'&&partner!=='shadow')
      add('fuelgem',remaining(s,'fuelgem')>0&&partner!=='fuelgem')
      add('purple',!purple&&partner!=='purple'&&remaining(s,'purple')>0&&
           !((j.team?.prepared?.redgem||0)>0&&(j.team?.prepared?.bluegem||0)>0))
      if(partner==='shadow'&&!tasks.length)return
      add('lantern',!ready&&partner!=='shadow'&&!b.lantern&&caveAccess&&b.armor_pct>40&&b.food>=2&&remaining(s,'fuelgem')>0)
    }else{
      add('lantern',!b.lantern&&j.items<3)
      const assembled=ok('ancient_altar')&&supply(s,'nightmarefuel')>=4
      const forge=assembled?[['crown','ruinshat',4],['mail','armorruins',6],['club','ruins_bat',4]].filter(([k,id,n])=>
        !ok(id)&&partner!==k&&supply(s,'thulecite')+Math.floor(supply(s,'thulecite_pieces')/6)>=n&&
        (k!=='club'||supply(s,'livinglog')>=3)):[]
      for(const [k] of forge)add(k)
      add('descend',!forge.length&&j.items<3&&(b.lantern||j.packed||!caveAccess))
      const visibleTree=seen.includes('living')||j.inSight?.includes('leif')
      add('livewood',remaining(s,'livewood')>0&&partner!=='livewood'&&!ok('ruins_bat')&&(visibleTree||ok('ancient_altar')||j.items>=2||!b.lantern&&s.stock?.minutes>=12))
      add('football',(b.pigskin||0)>0&&!b.footballhat&&!b.ruinshat&&s.last!=='football')
    }
  }else{
    add('lantern',!b.lantern&&seen.includes('bulb'))
    add('ancient',fourth&&!ok('ancient_altar')&&partner!=='ancient')
    add('ascend',!fourth&&(remaining(s,'fuelgem')===0||!b.lantern&&b.lightbulb>=2))
    add('thule',fourth&&j.items<3&&(b.thulecite||0)<6)
    add('fuelgem',fourth?j.items<3&&(b.nightmarefuel||0)<4:remaining(s,'fuelgem')>0)
    add('multitool',ok('ancient_altar')&&seen.includes('pillar')&&!b.multitool_axe_pickaxe&&!j.verifiedBosses.includes('daywalker')&&b.goldenaxe&&b.goldenpickaxe)
    add('crown',ok('ancient_altar')&&!ok('ruinshat'))
    add('mail',ok('ancient_altar')&&!ok('armorruins'))
    add('club',ok('ancient_altar')&&!ok('ruins_bat')&&b.livinglog>=3)
    add('ascend',j.items===3||(!b.food&&!j.travel?.rations)||!equipped||!b.armor_pct||!b.lantern&&b.lightbulb>=2)
  }
  if(equipped&&b.armor_pct>40&&b.food>=1&&s.life.health>=75){
    if(b.shadowheart||j.team?.box?.shadowheart){
      if(!j.verifiedBosses.includes('stalker_atrium')&&(b.atrium_key||j.team?.box?.atrium_key||j.keyChest)&&seen.includes('gate')&&(b.purpleamulet||j.team?.mate?.purpleamulet||s.life.spirit<20))add('raid_stalker_atrium')
      if(j.zone==='caves'&&!j.verifiedBosses.includes('stalker')&&seen.includes('stalagmite'))add('raid_stalker')
      if(j.zone==='surface'&&!j.verifiedBosses.includes('stalker_forest')&&supply(s,'fossil_piece')>=8)add('raid_stalker_forest')
    }
    let offered=0
    for(const id of raidPlans(j,s)){
      if(offered>=5)break
      if(!j.inSight.includes(id)&&!s.mate?.boss&&s.life.health<(s.role==='lin'?119:102))continue
      if(j.orbReserved&&['eyeofterror','twinofterror1','twinofterror2'].includes(id)&&!j.inSight.includes(id))continue
      if(id==='shadow_knight'&&!j.inSight.includes(id)&&(j.chessReady&&!j.newMoon||s.phase!=='day'&&!j.newMoon||
        !fourth||!b.hambat&&!b.ruins_bat&&!b.nightsword))continue
      if(id==='klaus'&&!j.inSight.includes(id)&&!s.mate?.boss&&
         !['deer_antler1','deer_antler2','deer_antler3'].some(k=>b[k])&&
         !seen.includes('antler')&&(s.season!=='winter'||!seen.includes('stag')))continue
      if(id==='warg'&&!j.inSight?.includes(id)&&!s.mate?.boss&&
         (j.huntCooling||!j.ids.includes(id)&&(!fourth||s.season==='autumn'&&s.winterIn<=6||s.season==='winter')))continue
      if(id==='toadstool_dark'&&j.zone==='caves'&&!j.inSight?.includes(id)&&!b.canary&&!b.canary_poisoned&&!b.birdcage_kit)continue
      const longBattle=['dragonfly','beequeen','toadstool','toadstool_dark'].includes(id)
      if(longBattle&&!s.mate?.boss&&!j.inSight?.includes(id)){
        const battleGear=b.hambat&&b.footballhat&&b.armor_pct>=60
        if(!ok('ancient_altar')&&(!battleGear||j.tech<4)||j.zone==='surface'&&s.season==='autumn'&&s.winterIn<7)continue
      }
      if(id.startsWith('twinofterror')&&s.season!=='winter'&&s.season!=='spring'&&!j.inSight?.includes(id))continue
      if(tasks.includes('raid_'+id))continue
      add('raid_'+id)
      offered++
    }
  }
  if(!tasks.length)return
  const forging=j.zone==='surface'&&tasks.some(k=>['crown','club','mail'].includes(k))
  for(const k of ['spear','armor','food','hunt','wood','explore'])if(tasks.length<2&&legal.includes(k))add(k)
  if(tasks.length===1)add('explore')
  return {options:tasks,stage:forging?'现有材料够做一件远古装备。出发前先把自己箱里的材料带齐，确认队友手里的份额。'+(j.travel?.remembered?'还记得原来的祭坛，沿旧路回去核对。':'先找能用的祭坛。'):missingStation?'曾建三本，但营地当前缺站，需重建后使用。':j.stage,projects:Object.fromEntries(tasks.map(k=>[k,k.startsWith('raid_')?'挑战已发现的'+bossNames[k.slice(5)]+'。'+bossAdvice(k.slice(5)):labels[k]||k]))}
}
export function journeyCue(s){
  const j=s.journey
  if(s.boss||s.encounter)return ' 眼前目标是'+(bossNames[s.boss]||s.encounter?.name)+'。'+bossAdvice(s.boss||s.encounter?.id)+'确认血量、防具、武器、食物和照明再战。prepare 准备装备，kite 走位，clearAdds 清随从，withdraw 先退。只能说已发生的事，不准假报胜利。'
  if(!j?.active&&!labels[s.requested])return routeCue(s)
  return ' 你想靠自己从空手活到毕业。想起已经达成的事看 journey.checked，见过的位置看 known，眼前看 nearby。journey.team.mate 是队友此刻能匀出的数量，box 是自家箱子，prepared 是搭档留给在建科技的，不能取用也不用再备一份。先合计缺口，材料够就去会合或回箱取货，别重复采。交接前材料还在对方身上，不能说自己已拿到。'+
    '先确认粮食、过夜、过冬和装备。科技路线是科学机器、炼金引擎、灵子分解器、暗影操控器，之后在洞穴废墟找到完整的远古伪科学站。'+
    (j?.zone==='caves'?' 在洞里要回地面一律选 ascend，home 只是在当前这层走回营地。下洞后沿泥地找苔藓与香蕉林，留意发条和地砖。at 是目前地貌，best 是记过的线索，frontier 提示没探过的岔路，不能说已发现祭坛。travel 里是随身和腹中合计的饱食、可用照明秒数与备用秒数，back 是到出口的预计用时。遇见能吃的苔藓和香蕉就近采，提灯快空先摘荧光果。按眼前情况选 bearing，别耗尽照明。':'')+
    '分工做好铥矿皇冠、铥矿甲、铥矿棒。缺口大时先找活木、蛛丝、抓活兔或探索洞口。别破坏队友设施。实际击杀、做出和获取与打算去做要说清楚。'+
    (labels[s.requested]?' 当前目标为'+labels[s.requested]+'。':'')+routeCue(s)
}
