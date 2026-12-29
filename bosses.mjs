// IDs from the installed survival-world field guide. Keep active fight decisions separate from sightings.
export const bossNames={
  "alterguardian_phase1": "天体英雄",
  "alterguardian_phase1_lunarrift": "天体仇灵",
  "alterguardian_phase4_lunarrift": "天体后裔",
  "antlion": "蚁狮",
  "bat_boss_shadow": "枯萎猎犬蝙蝠",
  "bearger": "熊獾",
  "beequeen": "蜂王",
  "charlie_boss": "藏影女王",
  "crabking": "帝王蟹",
  "daywalker": "梦魇疯猪",
  "daywalker2": "拾荒疯猪",
  "deerclops": "独眼巨鹿",
  "dragonfly": "龙蝇",
  "eyeofterror": "恐怖之眼",
  "klaus": "克劳斯",
  "leif": "树精守卫",
  "lordfruitfly": "果蝇王",
  "malbatross": "邪天翁",
  "minotaur": "远古守护者",
  "moose": "麋鹿鹅",
  "mutatedbearger": "装甲熊獾",
  "mutateddeerclops": "晶体独眼巨鹿",
  "mutatedwarg": "附身座狼",
  "rocky_boss_shadow": "枯萎岩石大师",
  "shadow_bishop": "暗影主教",
  "shadow_knight": "暗影骑士",
  "shadow_rook": "暗影战车",
  "sharkboi": "大霜鲨",
  "shrouden": "暗影憎恶",
  "spiderqueen": "蜘蛛女王",
  "stalker": "复活的骨架",
  "stalker_atrium": "远古织影者",
  "stalker_forest": "森林骨架",
  "toadstool": "毒菌蟾蜍",
  "toadstool_dark": "悲惨的毒菌蟾蜍",
  "twinofterror1": "激光眼",
  "twinofterror2": "魔焰眼",
  "vault_pillar_guard": "远古戍卫塔",
  "wagboss_robot": "战争瓦器人",
  "warg": "座狼",
  "worm_boss": "巨大洞穴蠕虫",
  "worm_boss_shadow": "枯萎洞穴巨虫"
}
// Only send the entry that is relevant to this turn. Advice is separate
// from sightings, battle results and items the party actually picked up.
const pieces='补齐三座雕像，新月夜再敲。倒下一枚后其余的会变强，最后留意暗影心脏。'
const burrow='看准露出来的虫头和虫尾，躲开带刺的移动虫身。只打得到土堆时也要等稳一点的机会。'
const twins='要先让盒中泰拉变红。两只分别算战果，别打完一只就收工。'
const notes={
  leif:'挥击前退开，打完捡活木。铥矿得去洞穴废墟找，树精守卫不掉铥矿。',
  spiderqueen:'先跟小蜘蛛拉开距离，找空当打女王，留意蛛丝和蜘蛛腺体。',
  warg:'追踪脚印不一定遇见座狼，开打前得给围上来的猎犬留出空间。',
  lordfruitfly:'先保住菜地，留意果蝇，别把战场拖进作物中间。',
  deerclops:'冬天注意独眼巨鹿。把它带离家，躲开正面冰击，照明和暖石要留退路。',
  bearger:'秋天守好食物，把熊獾引离建筑。它要拍地时离远些。',
  moose:'春天注意麋鹿鹅的冲撞，战斗前先看好周围的幼鹅。',
  antlion:'夏季沙暴时找蚁狮。交足够热或足够冷的暖石才能引战，常温石头只算普通贡品。',
  dragonfly:'火山地形留意岩浆池。备耐用护甲、恢复食物和武器，幼虫出现时注意走位，暴怒时可用排箫。',
  beequeen:'锤巨大蜂巢可以叫出蜂王。先留好跑动的空地，把嗡嗡蜜蜂和蜂王分开打。',
  toadstool:'在洞穴找毒菌蟾蜍的蘑菇，带够斧头砍掉孢子树，别让它们一直加防。',
  toadstool_dark:'中毒的金丝雀能使蘑菇变异。多备斧头和回血食物，战斗中优先处理孢子树。',
  klaus:'冬天找赃物袋和鹿角。尽量别误伤宝石鹿，克劳斯复活后还要继续打。',
  eyeofterror:'盒中泰拉要等到夜里生效，躲连续冲撞。天亮飞走不算战胜。',
  twinofterror1:twins,twinofterror2:twins,
  daywalker:'先处理束缚和寄生物，再打疯猪，等它真正认输才算。',
  daywalker2:'给拾荒疯猪的冲撞留出空位，等它认输。不要追着已经倒下的目标打。',
  minotaur:'进远古迷宫要留灯。找柱子躲冲撞，打完再开守护者的宝箱找远古钥匙。',
  shadow_knight:pieces,shadow_bishop:pieces,shadow_rook:pieces,
  stalker:'在洞穴拼完整骨架，等夜里用暗影心脏唤醒。',
  stalker_forest:'在地面拼好八块化石，夜里放入暗影心脏。',
  stalker_atrium:'中庭远古大门要用远古钥匙，骨架需要化石和暗影心脏。护盾出现时先对付暗影之手。',
  sharkboi:'冬天找海上冰场，用海钓竿向冰洞钓三条鱼。大霜鲨认输算胜利。',
  malbatross:'去海上找邪天翁。船的耐久和回程都得留余量，飞走了不能算打赢。',
  crabking:'要有九颗普通宝石、木船、桨和修船物资。回旋镖远攻要留足耐久，先在暗影术基座备好，别用珍珠。',
  alterguardian_phase1:'天体英雄有三个阶段。滚动时横躲，变形后还得打完最后一阶段。',
  alterguardian_phase1_lunarrift:'天体仇灵会复苏。带幻灵捕获机，倒地露出幻灵后赶快靠近捕获。',
  alterguardian_phase4_lunarrift:'战争瓦器人倒下后留意天体后裔，躲开双手拍击与冲刺。',
  mutatedbearger:'躲开连拍，等到连招收尾再靠近。',
  mutatedwarg:'留意火焰和猎犬，先找能退的地方。',
  mutateddeerclops:'留意晶体冰刺，躲开正面连击，冬季结束离场不能算赢。',
  worm_boss:burrow,worm_boss_shadow:burrow,
  bat_boss_shadow:'留意飞扑，别让自己夹在蝙蝠和墙之间。',
  rocky_boss_shadow:'备好对付暗影的装备，躲开冲撞，护甲快坏时先换。',
  shrouden:'当心快速移动和连续攻击，尽量带足位面防御和恢复品。',
  charlie_boss:'小心藤蔓反击，别贪刀，留出撤退的空间。',
  vault_pillar_guard:'先绕开连续攻击，武器耐久和备用护甲要够用。',
  wagboss_robot:'注意机器的连踢和跳砸。倒下后还可能出现天体后裔，留好恢复物资。',
}
export const bossAdvice=id=>notes[id]||''
const aliases={
  '巨鹿':'deerclops','冬季boss':'deerclops','熊大':'bearger','秋季boss':'bearger','鹿鸭':'moose','鹿鹅':'moose','鹅鹿':'moose','春季boss':'moose','夏季boss':'antlion',
  '蜂后':'beequeen','蜜蜂女王':'beequeen','蟾蜍':'toadstool','蘑菇蛤蟆':'toadstool','毒菌蛤蟆':'toadstool','蛤蟆':'toadstool',
  '毒菌蟾蜍变异版':'toadstool_dark','暗黑蟾蜍':'toadstool_dark','悲惨蟾蜍':'toadstool_dark','毒蟾蜍':'toadstool',
  '大蜘蛛':'spiderqueen','蜘蛛女王':'spiderqueen','树人精':'leif','树人守卫':'leif','疯猪':'daywalker',
  '犀牛':'minotaur','远古犀牛':'minotaur','织影者':'stalker_atrium','远古骨架':'stalker_atrium',
  '天体':'alterguardian_phase1','克总':'klaus','独眼怪':'eyeofterror','双子魔眼':'twinofterror1','双子眼':'twinofterror1','双眼巨怪':'twinofterror1','机械双眼':'twinofterror1',
  '帝王螃蟹':'crabking','暗影三棋':'shadow_knight','暗影棋子':'shadow_knight','暗影三基佬':'shadow_rook','暗影三兄弟':'shadow_rook','巨型蠕虫':'worm_boss'
}
for(const [key,name] of Object.entries(bossNames))aliases[name]=key
const tokens=Object.keys(aliases).sort((a,b)=>b.length-a.length)
const verb=/杀|处理掉|打|击败|清掉|挑战|宰|讨伐|进攻|干掉|干翻|解决|消灭|揍|清理|战胜|团灭|开战/
const ask=/打算|打得过|能打过|好打吗|有多强|怎么打|怎么挑战|好不好打|害怕|打不过|不打|想不想|太难|打不动|打输了|打赢了没|打过没|要不要|厉害吗|哪天|听说|以前|曾经|刚才|我自己|我想自己|觉得|我来打|要是|假如|如果|(?:[吗么]|[?？])$/
export function bossFromText(raw){
  const text=raw.toLowerCase()
  const k=tokens.find(word=>text.includes(word))
  return k?aliases[k]:''
}
export function bossIntent(raw){
  const text=raw.toLowerCase()
  const boss=bossFromText(text)
  if(boss&&/(?:聊聊|说说|讲讲|想想|教我|解释|告诉我|分析).{0,16}(?:怎么|怎样|能不能|会不会|打法|掉落|要不要|能掉)|(?:怎么打|怎么挑战|如何打|怎么引|拿什么打|打完掉|打它会掉|会掉什么|什么时候出|要带什么)/.test(text))return {goal:'chat'}
  if(!boss&&!/那个首领|附近的首领|这个首领|这只boss|这个boss/.test(text))return null
  if(/(?:别|不要|不准|停手|停止|取消|先撤|不许|快跑|别打|撤退).*(打|追|杀|去|挑战|进攻)|先撤|快撤|撤退|停手|脱战|不打了|别追了/.test(text))return {goal:'withdraw'}
  if(/打了几|打完了没|打死了吗|击败了没|杀掉了吗|杀了没|还差几个|打过没|打赢了没|打掉了吗|打完了吗|打死了没|杀了多少|击杀记录|打赢了吗|(?:打赢|击败|杀掉|打死|打倒|打过|拿下|打完).{1,16}(?:了吗|了没|没有|过吗)/.test(text))return {goal:'status',journeyStatus:true}
  const summon=/敲醒|唤醒|叫醒|召唤|复活出|唤出|召出|敲开雕像|敲碎雕像/.test(text)&&
    /^(?:shadow_(?:knight|rook|bishop)|stalker(?:_forest|_atrium)?|toadstool(?:_dark)?|beequeen|eyeofterror|twinofterror[12])$/.test(boss)
  if(summon&&/不要|不用|别|停下|取消|先缓缓|等一等/.test(text))return {goal:'withdraw'}
  if(!verb.test(text)&&!summon||ask.test(text)&&!/(?:帮我|请你|麻烦你|你去帮)/.test(text))return {goal:'chat'}
  return {goal:'raid',boss:boss||'',...(/暗影(?:三基佬|三兄弟|三棋|棋子)/.test(text)?{trio:true}:{}),...(/双子魔眼|双子眼|双眼巨怪|机械双眼/.test(text)?{twins:true}:{})}
}
export function raidPlans(journey,context={}){
  if(!journey?.active)return []
  const visible=new Set(journey.inSight||[])
  const known=new Set([...visible,...journey.ids])
  if(journey.known.includes('icehole'))known.add('sharkboi')
  if(journey.known.includes('queenHive'))known.add('beequeen')
  if(journey.known.includes('toad'))known.add(journey.verifiedBosses.includes('toadstool')?'toadstool_dark':'toadstool')
  if(journey.known.includes('dragonpit'))known.add('dragonfly')
  if(journey.known.includes('sack'))known.add('klaus')
  if(journey.zone==='surface'&&journey.checked?.includes('researchlab3')&&journey.known.some(k=>/^sculpture_(?:knight|bishop|rook)body$/.test(k))&&
    !journey.verifiedBosses.includes('shadow_rook')&&(!journey.chessReady||journey.newMoon))known.add('shadow_knight')
  if(journey.zone==='caves'&&journey.known.includes('maze')&&journey.checked?.includes('ancient_altar')&&journey.items>=1)known.add('minotaur')
  if(journey.known.includes('tracks'))known.add('warg')
  if(!journey.orbCooling&&journey.known.includes('terrarium'))known.add(!journey.verifiedBosses.includes('eyeofterror')?'eyeofterror':journey.verifiedBosses.includes('twinofterror1')?'twinofterror2':'twinofterror1')
  // Filter *before* limiting the final choices. Old seasonal sightings
  // used to hide a real fight or an objective discovered later in the run.
  const seasons={deerclops:'winter',antlion:'summer',moose:'spring',klaus:'winter'}
  const caves=new Set(['minotaur','toadstool','toadstool_dark','stalker_atrium','stalker','worm_boss','worm_boss_shadow','daywalker'])
  const surface=new Set(['crabking','malbatross','beequeen','antlion','dragonfly','klaus','moose','bearger','deerclops','warg','sharkboi','stalker_forest'])
  const blocked=new Set(context.cooldown||[])
  const viable=k=>{
    if(!Object.hasOwn(bossNames,k)||journey.verifiedBosses.includes(k)||blocked.has('raid_'+k))return false
    if(visible.has(k))return true
    if(journey.zone==='surface'&&caves.has(k)||journey.zone==='caves'&&surface.has(k))return false
    if(context.season&&seasons[k]&&context.season!==seasons[k])return false
    if(k.startsWith('twinofterror')&&context.life&&context.bag){
      // Opening the box is optional. Meeting a live attacker or backing up
      // the teammate who already opened it is handled separately.
      const b=context.bag,t=context.life,trip=journey.travel
      const seconds=trip?.light??(t.torch||0)
      const fallback=(b.grass||0)>=4&&(b.twigs||0)>=4
      const hits=(b.spear_uses||0)+(b.ruins_bat_uses||0)+(b.nightsword_uses||0)
      const backup=b.armorwood||b.armorruins||b.footballhat||b.ruinshat||b.voidclothhat
      if(t.health<(context.role==='lin'?125:107)||t.hunger<73||t.spirit<50||t.temperature<13||
         (b.armor_pct||0)<55||(!backup&&!b.wearing_ruins)||(!b.hambat&&hits<120)||
         (seconds<118&&!fallback)||context.season==='winter'&&(!b.heatrock||!fallback&&seconds<165)||
         trip?.companion&&(trip.companion.directed||trip.companion.food<86||
           context.season==='winter'&&!trip.companion.stone))return false
    }
    if(k==='crabking'&&context.bag){
      const have=key=>(context.bag[key]||0)+(journey.team?.box?.[key]||0)
      const left=context.bag.voidcloth_boomerang_uses||0
      const craft=journey.known.includes('shadowforge')||journey.nearby?.includes('shadowforge')
      if(left<255&&have('voidcloth_boomerang')<3&&!(craft&&have('horrorfuel')>=4&&have('voidcloth')>=2))return false
    }
    return true
  }
  const priority=id=>visible.has(id)?0:id===context.mate?.boss?1:seasons[id]===context.season&&context.season?2:
    journey.ids.includes(id)?3:4
  return [...known].filter(viable).sort((a,b)=>priority(a)-priority(b))
}
export function readEncounter(s,b){
  if(b.boss&&Object.hasOwn(bossNames,b.boss))s.boss=b.boss
  if(b.encounter&&Object.hasOwn(bossNames,b.encounter.id)){
    const e=b.encounter
    s.encounter={id:e.id,name:bossNames[e.id],phase:String(e.phase||'').slice(0,25),engaged:!!e.engaged,
      health:Number(e.hp)||0,defense:Number(e.defense)||0,guards:Number(e.guards)||0,
      prepared:e.ready===true,shortage:String(e.prep||'').replace(/[<>\u0000-\u001f]/g,'').slice(0,40)}
  }
}
