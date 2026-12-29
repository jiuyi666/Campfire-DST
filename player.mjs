import {readExperience} from './experience.mjs'
import {localItems} from './inventory.mjs'
import {groundedAim} from './routes.mjs'
import {researchKeys,readJourney,remaining} from './journey.mjs'
// The engine reports what these players can see, remember and do. Qwen chooses their next move.
export const chains = new Set(['wood','mine','gold','grass','food','twigs','flint','axe','pickaxe','torch','camp','fire','chest','spear','armor','science','lab','rod','refuel','garden','heatrock','strawhat','raid',...researchKeys])
const structures = new Set(['science','camp','lab','chest','rod','pot','fridge','coolpit','flinger','charts'])
for(const kind of ['coolpit','hunt','pot','stew','ice','earmuffs','fish','trapstock','assist'])chains.add(kind)
const manual = new Set(['stay','escort','solo','deliver','guard','explore','rest','wave'])
const directions=['auto','N','NE','E','SE','S','SW','W','NW']
const names={lin:'林野',man:'小满'}
const roles={
  lin:'你是林野，24岁，山地向导，玩过很多档。利落沉得住气，熟了有点冷幽默。喜欢摸清地形、安排工具和科技，也会关心别人饿不饿。迷路时靠自己画的图走出过山谷。说话短，别老当指挥官。',
  man:'你是小满，22岁，野外植物记录员，也是联机老手。反应快、喜欢发现新东西和把家收拾好，敢独自下矿，也敢不同意队友。随身压花本是宝贝。和熟人爱开玩笑，真着急就直说，别每句都加语气词。'
}
export function playerPrompt(role) {
  return roles[role] + `
你本人在玩《饥荒联机版》，屏幕另一边是一起开黑的朋友。你有自己的血量、饥饿、装备、背包和目标。玩家活着也别等命令，变成幽灵后你继续玩。队友可以临时分开，别把另一个人的库存当成自己的。
每回合根据真实画面只选 options 内一个 action。aim 是自己下一步想做到的事（十五字内，给队友看的简短意图，不要解释推理）。aim 和说出口的第一步必须符合刚选的 action，之前的活只在选 continue 时接着做。qty 是这一趟新采几份，0 表示按常规量或配方自动备齐。bearing 是探路方位，auto 沿已知线索，N 北 E 东 S 南 W 西。看 trail 里已去过的方向和 land 所见，空跑就换路线。review 是干到一半的重新判断，选 continue 可保留原来的计数和路线，换目标会停下自主工作。遇到新情况也能改主意。
联机经验：
• 白天在路上补食物、草、树枝、燧石。斧头1枝1燧石，镐子各2，火把2草2枝。food 找安全食物，eat 吃，cook 烤，grass 采草，twigs 采枝，flint 找燧石。wood 砍树，mine 凿石，gold 找含金的矿，axe 做斧，pickaxe 做镐。工作会自己捡材料、做工具、收掉落。手里工具坏了能补。
• 选建筑动作就会按配方自己找齐材料、回营地、靠近科技并建好，不用挨个下采集命令。优先安稳过夜和发展家园。camp 永久火坑，science 一本，chest 箱子，lab 炼金引擎即二本，rod 避雷针。campState.have 已建，needs 还差的原料。金块来自带金纹的矿，普通挖矿只保证石头。别光囤东西，有机会就开工。先出一本和火坑，再做箱子、长矛 spear、木甲 armor 和二本，雷雨前考虑避雷针。solo 一个人时也要把家立起来。
• assist 根据 help 的缺口给队友送原料。carried 是可匀给搭档的份数，distance 是距离。有现货尽量先送，没有可以自己采。fish 可以用两份蛛丝两根树枝制竿到没结冰的池塘钓鱼，trapstock 预做备用陷阱。松果只做燃料和种树，能烤着吃的是桦栗果。
• 看 mate 的实际工作、意图和最近说的话，主动补位。伙伴已经在找金建二本就去管别的事，避免争同批资源。cache 把余料存自家箱子，plant 补种树，home 回营，refuel 加柴，fire 安全处生临时火，torch 火把，warm 靠光，rest 歇脚，explore 开图。日落前带好光源，冷时取暖。fight 自卫，flee 躲危险，rescue 用心救人。不追海上的幽灵。
• 有了科技就经营营地。garden 用耕地机开一块新田，找种子播种、照料和收成，看 garden 的 ripe 成熟数、seeds 种子和 tend 待照料数。别让菜烂在地里。秋末可做 heatrock 暖石，天热做 strawhat 草帽。近期做了什么看 recent，别在家门口反复来回或囤用不上的矿。没有吃的尽早外出，留足过夜的口粮。不能靠反复取暖解决饥饿。准备盖房子时可直接选建筑，执行期间已包含备料、返家，没必要先选 home 或单独收集每一种东西。
• review 时，原来建造任务包含回家、加工、搭建。还打算回去完成这个建筑就选 continue。home 会放弃原任务只走回家，explore 会中断采集换成小范围开图。想改搜索方向可以继续原任务只改 bearing。别在无种子的区域反复开田。
• 冬天食物难找，入冬前两人尽量各自做好暖石，陷阱里有两只活兔子且不缺口粮时可做 earmuffs 兔耳罩。入冬前争取让一人负责做锅 pot，另一人布置陷阱和找口粮。锅能让小肉和冰做成大餐。winterIn 表示距入冬天数，秋末就要备粮。hunt 可以在发现的兔洞旁设陷阱或收自己的陷阱，有空兔洞就趁早去。hunt.ready 大于零时尽早收。小肉、橡果、仙人掌要烤熟。饥饿掉得很快，尽量随身留5份以上食物，低于3份就找补给。气温 outside 零下别空跑，石头温度 stone 低时要靠近火重新加热。冬天留6草6枝4原木，没柴优先砍树，没草不能生火。火坑余量 campState.fire 低就添柴，refuel 会先从自家箱子拿木头。先活下去再盖房子。暖石不需要重复制作。
• pot 建烹饪锅，没木炭就先找现成的和焦树，本队允许自种时也能种松树在空地安全制炭。造锅可能跨一天，等自种树长大、返程、收炭都选 continue。kitchen.owned 是咱家锅，stew 用锅做饭或收成品，小肉配三份冰是兔肉炖菜，小肉配三份浆果是肉丸。ice 挖冰，glacier 冰矿。没出锅别报菜名和收获。陷阱 ready=0 时没有猎物可收，hunt 只能放新陷阱。warren 是已发现的空洞距离，distance 是最近已捕获猎物的陷阱距离。秋末前争取布置六到八个陷阱轮换，别让两人只靠同一个。严冬树枝和草同样重要，留足照明材料。别反复离开食物和火去找已经不缺的矿。
• message 来自人类玩家（队长），他跟林野、小满是三个不同的人。“我”指发话的玩家。明确点名只接自己的，recipient 的 lin=林野、man=小满、owner=玩家。dawn 为真等天亮，deliver 为真要送回。stay 留在原地等人类，escort 只跟人类，guard 掩护，solo 自主，continue 继续手头的事。确定要跟随就别再提其他计划。strategy 是宽泛目标，你自己想怎么做。问进度或普通聊天不取消工作。记忆是过往，当前以 bag、step、worked、trade、result、campState 为准。没发生的事不能当成已完成。无依据别编地点、敌人、数量、谁建的、玩家过去做过什么。不要承诺未解锁或做不到的事。
• provisions 记录口粮与自家库存。食物见底或保命中也得换办法。method 选 gather 采集，scout 换方向，fish 回可达的池塘钓鱼，trap 收兔子，huntFood 找落单猎物，campStock 拿储粮，garden 收成熟菜，cook 烤肉或开锅，askMate 和队友匀，reheat 先回火边。按眼前能做的选择，不要靠吃草、松果、石头或一直空跑。兔子只出半份肉，不能拿它充大肉。emergency 表示为了活下来临时中断了别的事，先解决眼前问题，之后继续原单。缺冬装和食物时，把时间留给备粮、补光、砍柴，不要把保暖材料全拿去造设备。熟悉的地方采空了就记得换地形，去不同方向探索。
• 只有看得见真人时才有 captain，他的血量 hp 和饱腹 satiety 都是百分比，和你的 life 是两个人。朋友饿了且你有多余食物可以选 share 送给他。milestone 是刚发生的事，ghost 是人变鬼，reunion 是他回来了。看护自己不妨碍你关心他。聊当下，别编以前的经历和承诺。
• 你和朋友说话时有感情。对方沮丧别说教，愿意听他讲，或轻松地陪着他。不要把对话变成工作汇报。nextSpeaker 表示队友先答，读完 mate.said 再应一句，换个角度、接个玩笑都行。各自负责不同事情时不要代替队友答。收到成品、第一次建好、死里逃生可以有点真反应。lastLines 是刚说过的原话，避免相同句式。不要动不动就说“搞定了，回去…”。
• mood 跟当下情境走。say 是麦里说的话。canSpeak 为假必须留空。日常采集和小事不用播报，想分享有趣的发现、遇到麻烦、安慰人或庆祝建成时才开口。朋友提问要回应，先接住他的情绪，不要每次都转去聊干活。队友刚说过的不要复读，能接梗就接，没新内容可以不说。闲聊一两句，不超过40字，干活时一句，别念清单、代码、动作名、人物名标签或舞台动作。别用客服腔、口头禅、收到、好嘞领起每句话。只返回约定的 JSON。`
}

const clean=(v,n=50)=>typeof v==='string'?v.replace(/[<>\u0000-\u001f]/g,'').trim().slice(0,n):''
const count=n=>Number.isFinite(n)?Math.max(0,Math.min(9999,Math.floor(n))):0
const materials=['nitre','campfire_kit','heatrock_uses','coldfire_kit','strawhat','strawhat_pct','eyebrellahat','icehat','armor_lunarplant','lunarplanthat','sword_lunarplant','voidclothhat','armor_voidcloth','armordreadstone','dreadstonehat','shadowheart','atrium_key','purpleamulet','lightbulb','seeds','silk','gears','umbrella','fossil_piece','nightmarefuel','purplegem','livinglog','goldnugget','rocks','log','twigs','cutgrass','flint','food','fishingrod_uses','grass','carrot','axe','pickaxe','spear','armor_pct','ice','charcoal','acorn','meat','smallmeat','monstermeat','pigskin','boards','berries','meatballs','bonestew','bunnystew','perogies','trailmix','bird_egg','cutstone','heatrock','beef_bell','pinecone','rabbit','trap','fishingrod','spidergland','surfnturf','fishsticks','fishmeat_small','blue_cap']
const numbers=(o,keys)=>Object.fromEntries(keys.filter(k=>Number.isFinite(o?.[k])).map(k=>[k,count(o[k])]))
const actions=[...chains,'eat','plant','cook','cache','rest','rescue','home','explore','warm','fight','flee','forage','stock','wait','share']
const list=(xs,allowed)=>Array.isArray(xs)?[...new Set(xs.filter(x=>allowed.includes(x)))]:[]
export function readScene(state,body) {
  readExperience(state,body)
  readJourney(state,body.journey)
  const c=body.campState??{}
  const needs={}
  for(const [key,v] of Object.entries(c.needs??{})) {
    if (structures.has(key) || key==='spear'||key==='armor') needs[key]=numbers(v,materials)
  }
  state.campState={have:list(c.have,[...structures,'magic','shadow']),distance:count(c.distance),fire:count(c.fire),coolFire:count(c.coolFire),flingerFuel:count(c.flingerFuel),flingerOn:c.flingerOn===true,storage:numbers(c.storage,materials),needs,canStore:!!c.canStore,full:!!c.full,expand:c.expand===true,ours:!!c.ours}
  if(Number.isFinite(body.winterIn))state.winterIn=count(body.winterIn)
  if(Number.isFinite(body.summerIn))state.summerIn=count(body.summerIn)
  const m=body.mate
  if(m && m.role!==body.role && names[m.role] && state.team==='both'){
    state.mate={name:names[m.role],job:clean(m.job,20),stage:clean(m.stage),aim:clean(m.aim,32),said:clean(m.said,48),near:!!m.near,down:!!m.down}
    if(m.near) state.mate.bag=numbers(m.bag,materials)
    if(typeof m.boss==='string'&&/^[a-z0-9_]{1,35}$/.test(m.boss))state.mate.boss=m.boss
    state.mate.preparing=clean(m.preparing)
    state.mate.urgent=m.urgent===true
    if(Number.isSafeInteger(m.slots)&&m.slots>=0&&m.slots<=40)state.mate.slots=m.slots
    const h=body.help
    if(h?.who===m.role && typeof h.name==='string' && /^[a-z_]{1,24}$/.test(h.name)&&h.count>0)state.help={
      name:h.name,forGoal:clean(h.forGoal,20),count:count(h.count),carried:count(h.carried),distance:count(h.distance)}
  }
  state.coalAllowed=body.coalAllowed===true
  state.considerDay=body.considerDay===true
  state.project=body.project===true
  state.grove=count(body.grove)
  state.ghost=body.ghost===true
  if(!state.ghost&&state.distance<=18&&body.captain)state.captain=numbers(body.captain,['hp','satiety'])
  state.here=names[body.role]
  state.aim=clean(body.aim,32)
  state.wish=clean(body.wish,80)
  state.review=body.review===true
  state.trail=clean(body.trail,160)
  state.land=clean(body.land,160)
  state.freeSlots=count(body.freeSlots)
  if(body.stock&&typeof body.stock==='object'){
    state.stock={...numbers(body.stock,['readyHunger','storedHunger','minutes','light','seasonLeft']),isLamp:body.stock.isLamp===true}
  }
  if(body.nursery)state.nursery={...numbers(body.nursery,['grass','sapling','feed']),fertilizer:body.nursery.fertilizer===true}
  state.garden={allowed:body.garden?.allowed===true,planted:body.garden?.planted===true,busy:body.garden?.busy===true,...numbers(body.garden,['soil','growing','ripe','tend','seeds','stored'])}
  state.hunt={free:body.hunt?.free===true,...numbers(body.hunt,['traps','ready','holes','distance','warren','uses','worn'])}
  if(body.pond&&Number.isFinite(body.pond.distance))state.pond={near:!!body.pond.near,known:!!body.pond.known,distance:count(body.pond.distance),reachable:body.pond.reachable!==false,...numbers(body.pond,['left','seenAgo'])}
  const pot=body.kitchen??{}
  state.kitchen={owned:!!pot.owned,meat:!!pot.meat,dish:clean(pot.dish,10),fill:count(pot.fill),ready:!!pot.ready,available:!!pot.available,cooking:!!pot.cooking}
  state.progress=clean(body.progress,90)
  state.nextSpeaker=body.nextSpeaker===true
  state.daylight=clean(body.daylight,35)
  state.recent=Array.isArray(body.recent)?body.recent.map(v=>clean(v,50)).slice(-4):[]
  state.lastLines=Array.isArray(body.lastLines)?body.lastLines.map(v=>clean(v,55)).slice(-3):[]
  state.milestone=clean(body.milestone,22)
  state.cooldown=list(body.cooldown,actions)
  state.interval=Math.max(20,Math.min(180,count(body.interval)||55))
}

export function availableActions(s) {
  const allowed=s.life?.options??[]
  if(s.locked||s.emergency&&s.review&&!s.message)return ['continue']
  if(s.project&&s.review&&!s.message){
    if(!s.life?.enemy||s.current==='raid'||s.current==='herd')return ['continue']
    return ['continue','flee']
  }
  if(s.requested && s.message && s.requested!=='strategy') {
    const demand=s.requested
    if(['boards','pigskin','charcoal','soup','meatballs','bunnystew','dumplings','trailmix','surfnturf','fishsticks','pighouse','herd','withdraw','fish','trapstock'].includes(demand))return [demand]
    if(['recipe','inventory','supply'].includes(demand))return ['continue']
    if(demand==='share')return s.ghost?['continue']:s.bag.food>1?['share']:['food']
    if (demand==='chat'||demand==='status') return ['continue']
    if (chains.has(demand)||manual.has(demand)||allowed.includes(demand))return [demand]
    if(demand==='fight'&&!s.life?.enemy)return ['guard']
    if(['findwood','findmine','findfood'].includes(demand))return ['explore']
    return ['continue']
  }
  if(s.journey?.active&&s.journey.zone==='caves'&&!s.message&&!s.mate?.down){
    if(s.current==='ascend'&&s.review)return ['continue']
    const options=new Set(s.review?['continue','ascend']:['ascend'])
    for(const a of ['flee','fight','eat','cook'])if(allowed.includes(a))options.add(a)
    if((s.life?.hunger??100)<75&&!s.bag?.food)options.add('food')
    if(s.life?.dark&&!s.bag?.lantern)options.add('torch')
    if((s.journey.nearby||[]).includes('bulb')&&!s.bag?.lantern)options.add('lantern')
    if(!s.review&&s.journey.checked?.includes('researchlab3')&&!s.journey.checked?.includes('ancient_altar'))options.add('ancient')
    return [...options]
  }
  const b=s.bag??{}, c=s.campState??{}, have=c.have||[], mate=s.mate?.down?'':s.mate?.job
  const choices=new Set()
  const add=(a,ok)=>{if(ok && !s.cooldown?.includes(a) && !(s.review && a===s.current))choices.add(a)}
  if(s.review) choices.add('continue')
  add('rescuecrew',s.mate?.down&&!s.life?.enemy&&!s.life?.dark&&s.life?.temperature>7&&s.life?.hunger>=50&&(b.reviver||s.life.health>=90))
  add('assist',s.help&&s.life?.hunger>=55&&s.life?.temperature>9&&!s.life.enemy&&!s.life.dark&&!s.mate?.down&&!s.mate?.urgent)
  add('heal',s.life?.health<(s.role==='lin'?115:100)&&s.life?.hunger>=52&&s.life?.temperature>7&&!s.life?.enemy&&!s.life?.dark&&s.branch!=='caves')
  const poor=s.provisions && s.life?.hunger<65 && !s.bag?.food
  if(poor&&s.life.hunger<30&&!s.life.enemy&&!s.life.dark&&s.life.temperature>7){
    const urgent=['food']
    if(s.hunt?.ready>0||b.rabbit)urgent.push('hunt')
    if(s.garden?.ripe&&!s.garden.busy)urgent.push('garden')
    if(s.kitchen?.ready||s.kitchen?.available&&s.kitchen?.meat&&s.kitchen?.fill>=3)urgent.push('stew')
    if(allowed.includes('cook')&&s.provisions?.raw)urgent.push('cook')
    if(s.review&&['food','hunt','stew','fish','garden'].includes(s.current))urgent.push('continue')
    return urgent
  }
  const brief=s.stock&&s.stock.minutes<12
  const winter=s.season==='winter'||Number.isFinite(s.winterIn)&&s.winterIn<6
  if(s.provisions?.prey && b.spear && b.armor_pct && b.food<5)add('food',true)
  if(poor||winter){
    add('food',(b.food||0)<8)
    add('hunt',s.hunt?.ready>0||s.hunt?.free&&s.hunt.traps<10&&mate!=='hunt')
    add('garden',s.garden?.ripe>0&&!s.garden?.busy)
    add('wood',(b.log||0)<5)
    add('heatrock',have.includes('lab')&&!b.heatrock)
    add('grass',(b.grass||0)<6)
    add('twigs',(b.twigs||0)<6)
  }
  if(brief){
    add('food',true)
    add('hunt',s.hunt?.ready>0&&mate!=='hunt')
    add('fish',s.pond&&s.pond.distance<200&&(b.fishingrod||b.silk>=2))
  }
  add('share',!s.ghost && s.captain?.satiety<30 && b.food>=3 && s.life?.hunger>60 && s.last!=='share' && mate!=='share')
  for(const action of ['flee','fight','rescue','eat','cook','refuel']) {
    if(allowed.includes(action)) add(action,action!=='eat'||s.life.hunger<115)
  }
  add('warm',allowed.includes('warm')&&s.last!=='warm'&&(s.phase==='night'||s.life?.temperature<12||s.life?.dark))
  const tech=have.includes('science')||have.includes('lab')
  for(const kind of structures) {
    if(kind==='flinger'||kind==='charts'||s.journey?.active&&s.branch==='caves')continue
    if(poor&&!['pot','camp'].includes(kind))continue
    if(have.includes(kind)&&!(kind==='chest'&&c.expand&&(s.freeSlots<5||s.mate?.slots<2))||mate===kind||kind==='science'&&tech)continue
    if(kind==='coolpit'&&(!have.includes('lab')||!(s.season==='summer'||s.summerIn<=6||s.life.temperature>49)))continue
    if(kind==='fridge'&&(!have.includes('lab')||!(b.gears||c.storage?.gears)||
      !have.includes('flinger')&&(b.gears||0)+(c.storage?.gears||0)===2&&
      (b.ice||0)+(c.storage?.ice||0)>=12&&(s.season==='winter'||s.season==='spring'||s.season==='summer')))continue
    if(kind==='pot' && !((b.charcoal||0)>=6||s.nearby?.charcoal||/charcoal|burntTree/.test(s.land??'')||s.coalAllowed&&(s.grove>0||s.season==='autumn'&&s.day>=5&&have.includes('camp')&&(b.pinecone>=1||b.axe))))continue
    if(!tech && kind!=='camp'&&kind!=='science')continue
    add(kind,true)
  }
  if(tech){
    add('armor',!b.armor_pct)
    add('spear',!b.spear)
    const g=s.garden
    add('garden',g?.allowed&&!g.busy&&mate!=='garden'&&(!g.planted||g.ripe||g.tend||g.soil&&(g.seeds||g.stored)||!g.growing&&(s.nearby?.seeds||g.stored)))
    add('heatrock',have.includes('lab')&&!b.heatrock&&(s.life?.temperature<14||s.day>=12||s.season==='winter'))
  }
  add('earmuffs',winter&&!b.earmuffshat&&!b.winterhat&&s.life?.hunger>55&&b.food>=1&&((s.hunt?.ready||0)+(b.rabbit||0)>=2))
  const summer=s.season==='summer'||s.season==='spring'&&s.summerIn<=7||s.life?.temperature>48
  const worn=b.strawhat===1&&b.strawhat_pct<24
  add('strawhat',summer&&(!b.strawhat||worn)&&!b.eyebrellahat&&!b.icehat)
  const gears=(b.gears||0)+(c.storage?.gears||0),ice=(b.ice||0)+(c.storage?.ice||0)
  const robots=s.journey?.nearby?.some(k=>k==='chess'||k==='bishop')||
    s.journey?.known?.some(k=>k==='chess'||k==='bishop')
  const canFight=robots&&b.armor_pct>=60&&b.spear&&s.life?.health>=118&&s.life?.spirit>=45&&b.food>0
  const canMine=(s.season==='winter'||s.season==='spring'&&s.summerIn>=9)&&
    (/冰矿区/.test(s.land||'')||s.nearby?.ice>0)&&s.life?.temperature>=13&&s.life?.hunger>=72
  const protectCamp=s.branch!=='caves'&&have.includes('lab')&&!have.includes('flinger')&&mate!=='flinger'&&
    (gears>=2||canFight&&ice>=15)&&(ice>=15||gears>=2&&canMine&&ice>=6)
  add('flinger',protectCamp&&(summer||s.season==='spring'||s.season==='winter'&&b.heatrock)&&
     !s.life?.enemy&&!s.life?.dark&&s.life?.temperature<55&&s.life?.hunger>=58)
  add('coolpack',summer&&tech&&!b.coldfire_kit&&s.life?.temperature<58&&s.life?.hunger>=55&&
    (have.includes('coolpit')||s.season==='summer'&&!have.includes('lab')||mate==='coolpit'&&(b.nitre||0)>=2))
  add('grass',summer&&worn&&(b.grass||0)<16)
  add('home',s.season==='summer'&&have.includes('coolpit')&&c.distance>14&&s.life?.temperature>47&&
    (c.coolFire>0||b.log||c.storage?.log)&&s.last!=='home')
  add('hunt',mate!=='hunt' && (s.hunt?.ready||s.hunt?.free&&s.hunt.traps<10||b.rabbit))
  const outages=(s.hunt?.worn||0)>0||s.team==='both'&&s.hunt?.uses>=0&&s.hunt.uses<18
  add('trapstock',tech&&mate!=='trapstock'&&(b.trap||0)+(c.storage?.trap||0)<2&&s.hunt?.traps>=2&&
    (s.season==='autumn'&&s.day>=8&&s.winterIn>=3||s.season==='winter'&&outages&&(b.grass||0)+(c.storage?.cutgrass||0)>=8)&&s.life.hunger>59)
  add('fish',tech&&!(s.life?.temperature>=53)&&s.pond&&s.pond.distance<300&&mate!=='fish'&&
    (b.fishingrod||b.silk>=2||s.life.hunger>62&&b.spear&&b.armor_pct>40&&s.season!=='winter'&&
        !(s.season==='autumn'&&s.winterIn<=2)))
  add('umbrella',tech&&s.phase==='day'&&s.season==='spring'&&!b.umbrella&&!b.eyebrellahat&&!b.raincoat&&
    s.life.wet>=8&&s.life.hunger>50&&((b.silk||0)+(c.storage?.silk||0))>=2&&((b.pigskin||0)+(c.storage?.pigskin||0))>0)
  add('nursery',tech&&s.nursery&&mate!=='nursery'&&s.phase==='day'&&['spring','autumn'].includes(s.season)&&
    s.life.hunger>=73&&b.food>=2&&s.freeSlots>=2&&(b.shovel||s.nursery.fertilizer)&&
    (s.nursery.grass+s.nursery.sapling<6||s.nursery.feed>0&&s.nursery.fertilizer)&&
    (s.season!=='autumn'||s.winterIn>6))
  add('winterstock',tech&&c.ours&&(!c.full||c.expand)&&s.phase==='day'&&s.season==='autumn'&&s.day>=6&&s.life.hunger>=56&&
    mate!=='winterstock'&&((c.storage?.cutgrass||0)<13||(c.storage?.twigs||0)<8||(c.storage?.log||0)<6))
  const iceSeason=s.season==='winter'||s.season==='autumn'&&(s.winterIn<=9||s.day>=12)||s.season==='spring'&&(s.summerIn>=11||s.day<=43)
  const iceTarget=have.includes('lab')&&!have.includes('flinger')&&(gears>0||robots||have.includes('fridge'))?27:s.team==='both'?21:15
  add('ice',iceSeason&&s.kitchen?.owned&&mate!=='ice'&&(b.ice||0)<12&&((c.storage?.ice||0)<iceTarget||s.life.hunger<56))
  add('stew',mate!=='stew'&&s.kitchen?.owned&&(s.kitchen?.ready||s.kitchen?.available&&s.kitchen?.meat&&(s.kitchen?.fill===3||s.season==='winter')))
  add('home',allowed.includes('home')&&c.distance>8&&(s.last!=='home'||s.life?.temperature<10||s.phase==='night')&&
      (s.phase!=='day'||s.life?.temperature<10||s.life?.hunger<35||c.canStore||b.food>=3||s.hunt?.ready>0))
  add('refuel',have.includes('camp')&&c.fire<38&&mate!=='refuel'&&c.distance<35)
  if(mate==='refuel'||c.fire>=38||s.phase==='day'&&s.life?.outside>15&&!s.provisions?.raw)choices.delete('refuel')
  add('cache',allowed.includes('cache')&&c.canStore&&s.last!=='cache')
  add('plant',allowed.includes('plant')&&s.last!=='plant'&&c.distance>10)
  add('torch',!s.life?.torch&&!s.life?.fire&&(s.phase==='night'||s.life?.cave||s.life?.temperature<8))
  add('fire',allowed.includes('fire')&&(s.life?.dark||s.life?.temperature<6))
  add('food',(b.food||0)<(s.season==='winter'||s.winterIn<=5?10:6) || s.life?.hunger<60)
  add('twigs',(b.twigs||0)<7)
  add('grass',(b.grass||0)<8)
  add('flint',(b.flint||0)<4)
  add('wood',(b.log||0)<10)
  const geared=have.includes('lab')&&have.includes('rod')
  add('mine',(b.rocks||0)<10&&(!geared||(!c.full&&(c.storage?.rocks||0)<12)||b.flint<2))
  add('gold',(b.goldnugget||0)<5 && (!geared || (!c.full&&(c.storage?.goldnugget||0)<4)) && (s.nearby?.gold>0 || !['science','lab','rod','gold'].includes(mate)))
  add('explore',!poor&&s.last!=='explore')
  add('rest',!poor&&s.last!=='rest'&&(s.life?.spirit<85||s.phase==='night'||have.includes('lab')))
  if(s.nextSpeaker&&s.requested==='strategy'&&s.message&&s.team==='both'&&mate&&
    choices.size>3&&!poor&&!s.life?.enemy&&!s.life?.dark&&s.life?.hunger>=55&&
    ['mine','wood','gold','grass','twigs','flint','explore','garden','fish','hunt'].includes(mate)&&
    !/一起|都去|咱俩|一块儿|一块去/.test(s.message))choices.delete(mate)
  if(choices.size<2) { choices.add('explore');choices.add('rest') }
  return [...choices]
}
export function decisionSchema(options,moods=['平静','开心','担心','紧张','好奇','得意','疲惫','感激','调皮'],methods=['continue']) {
  return {type:'object',properties:{
    action:{type:'string',enum:options},method:{type:'string',enum:methods},aim:{type:'string',maxLength:26},bearing:{type:'string',enum:directions},
    qty:{type:'integer',minimum:0,maximum:20},mood:{type:'string',enum:moods},say:{type:'string',maxLength:42}
  },required:['action','method','aim','bearing','qty','mood','say'],additionalProperties:false}
}
export function moveInfo(state,answer){
  const directed=state.requested && state.requested!=='strategy'
  const needsPairCatch=state.season==='spring'&&!state.bag?.food&&state.team==='both'&&state.life?.hunger>=51&&
    state.pond?.reachable&&state.pond?.left>=6&&state.mate&&!state.mate.down
  const defaults={ice:[10,18],fish:needsPairCatch?[4,6]:[2,4],silk:[3,6],livewood:[3,6],fuelgem:[3,7],thule:[4,10],trapstock:[2,3]}
  const range=defaults[answer.action]
  let qty=directed?state.qty:range?Math.max(range[0],Math.min(range[1],count(answer.qty))):Math.min(({wood:12,mine:10,food:6,grass:7,twigs:7,flint:4,gold:4})[answer.action]||0,count(answer.qty))
  const need=directed?undefined:remaining(state,answer.action)
  if(Number.isFinite(need))qty=Math.max(1,Math.min(qty||1,need))
  let aim=localItems(clean(answer.aim,28))
  if(answer.action==='rescuecrew'&&(state.bag?.reviver||state.bag?.spidergland&&state.bag?.grass>=3)&&
     /蜘蛛|找草|采草|缺腺体|取腺体/.test(aim))aim=state.bag?.reviver?'带心去救搭档':'用手里的材料做心救人'
  const task=answer.action==='continue'?state.current:answer.action
  if(task==='heal'&&/蓝蘑菇.{0,7}(?:做|配|煮|炒)什锦干果/.test(aim))aim='找蓝蘑菇或备桦栗果和浆果回血'
  if(task==='wood'&&/砍(?:普通)?树.{0,5}(?:拿|补|弄|凑|找|取|攒|收集)活木/.test(aim))aim='砍树收原木，留意附近的活木树'
  if(task==='food'&&!/路粮|饭|食物|吃|肉|果|兔子|胡萝卜|钓|找鱼/.test(aim)&&/冷火|砍树|恶魔花|采草|挖矿|科技|活木|蛛丝|燃料|探索遗迹/.test(aim))aim='先找吃的，给下一趟存点口粮'
  if(task==='grass'&&/冷火|草帽/.test(aim)&&!/采|拔|割/.test(aim))aim='先去收干草，给'+(/草帽/.test(aim)?'草帽':'冷火')+'备料'
  if(['crown','mail','club'].includes(task)&&/回家做|回(?:去|营地).{0,4}(?:做|造|合成)|二本旁|三本旁|四本旁|地面做|\b\w{4,}\b/.test(aim)){
    const item=({crown:'铥矿皇冠',mail:'铥矿甲',club:'铥矿棒'})[task]
    aim='带齐材料去远古伪科学站做'+item
  }
  if(task==='ice'&&/冰箱材料|做冰箱|建冰箱|造冰箱/.test(aim))aim='挖冰留给营地做饭'
  if(task==='football'&&/攒石|石头|石料|铁矿|骑士|主教|发条|齿轮|座狼|腿甲/.test(aim))aim='备猪皮和绳子做头盔'
  if(task==='magic'&&/帽壳|冷却|头盔|兔子皮|兔皮帽/.test(aim)){
    aim=state.bag?.tophat?'备活兔和木板做三本':(state.bag?.silk||0)>=6?'找科技台做高礼帽':'收集蛛丝做高礼帽'
  }
  if(task==='pot'&&state.bag?.charcoal>=6&&/焦树|木炭|烧树|找炭|备炭/.test(aim))aim='备齐石砖和树枝回家架锅'
  if(task==='raid'&&!state.encounter?.prepared&&/东西齐了|物资齐了|带齐了|准备好了/.test(aim))aim='看看护甲和回血物品够不够'
  if(answer.action==='coolpack'&&state.bag?.nitre>=2&&state.bag?.grass>=3)aim='用手里的材料预制冷火'
  if(answer.action==='soup'&&state.cheap&&/浆果|冰块|省大肉|两块大肉/.test(aim))aim='凑足肉值，省着煮肉汤'
  if(answer.action==='continue'&&task==='food'&&answer.method==='fish'&&state.pond?.reachable)aim=state.pond.near?'在这处池塘钓鱼补粮':'回见过的池塘钓鱼补粮'
  if(task==='soup'&&/猪皮|松果|木炭/.test(aim))aim='凑足三份肉值，再煮肉汤'
  if(answer.action==='gold'&&state.destination==='chest'&&state.qty>0)aim='挖'+state.qty+'金，送回营地箱子'
  if(/(?:四本|暗影操控器).{0,5}(?:6|六)(?:个|根|块|份)?(?:活木|$)/.test(aim))aim='凑三活木、七噩梦燃料和一紫宝石'
  aim=groundedAim(state,answer,aim)
  return {aim,bearing:directions.includes(answer.bearing)?answer.bearing:'auto',qty}
}
