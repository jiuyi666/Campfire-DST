// Match questions separately from commissions. Quantities and accessible
// ingredients are read from the game handling this conversation.
import {itemName} from './inventory.mjs'
const foods={
  surfnturf:/海鲜牛排|海鲜牛扒|海陆大餐|海陆套餐/,fishsticks:/炸鱼(?:排|条|柳)|鱼条/,soup:/肉汤/,meatballs:/肉丸/,bunnystew:/兔肉炖菜|炖兔肉/,
  dumplings:/饺子|水饺/,trailmix:/什锦干果|什锦果仁|什锦坚果/
}
const crafts=[
 ['researchlab3','四本',/四本|暗影操控器/],['researchlab4','三本',/三本|灵子分解器/],
 ['researchlab2','二本',/二本|炼金引擎/],['researchlab','一本',/一本|科学机器/],
 ['ancient_altar','五本',/五本|远古伪科学站|远古祭坛/],
 ['ruinshat','铥矿皇冠',/铥矿?皇冠|远古皇冠/],['armorruins','铥矿甲',/铥矿?甲|远古甲|远古护甲/],
 ['ruins_bat','铥矿棒',/铥矿?棒|远古棒/],['multitool_axe_pickaxe','多用斧镐',/多用斧镐|远古斧镐/],
 ['pighouse','猪人小屋',/猪人小?屋|猪人房|猪舍/],['coldfirepit','冷火坑',/冷火坑|吸热火坑/],
 ['firepit','火坑',/火坑/],['cookpot','烹饪锅',/烹饪锅|炖锅/],['icebox','冰箱',/冰箱/],['firesuppressor','雪球发射器',/灭火器|灭火机|雪球发射器|雪球机/],
 ['lightning_rod','避雷针',/避雷针/],['treasurechest','箱子',/储物箱|木箱/],
 ['fishingrod','钓竿',/鱼竿|钓竿/],['armormarble','大理石甲',/大理石甲/],['armorwood','木甲',/木甲/],
 ['footballhat','橄榄球头盔',/猪皮帽|橄榄球头盔/],['hambat','火腿棒',/火腿棒/],
 ['heatrock','暖石',/暖石|保温石/],['strawhat','草帽',/草帽/],['lantern','提灯',/提灯/],
 ['torch','火把',/火把/],['tophat','高礼帽',/高礼帽/],['axe','斧头',/斧头|斧子/],
 ['pickaxe','镐子',/鹤嘴锄|镐子/],['spear','长矛',/长矛/],['hammer','锤子',/锤子|榔头/],
 ['shovel','铲子',/铲子/],['trap','陷阱',/陷阱/],['boards','木板',/木板|木版/],
 ['nightmarefuel','噩梦燃料',/噩梦燃料|梦魇燃料/],['purplegem','紫宝石',/紫宝石/],['reviver','救赎之心',/救赎之心/]
]
const byKey=Object.fromEntries(crafts.map(([k,n])=>[k,n]))
const context=/身上|包里|背包|手头|食材|现有|现在能|眼下|凑得出|做得出|够不够|够做|还能煮|还差|还缺|咱们能/
const how=/怎么(?:做|建|造|合成|弄|煮|修|拿|省|配|出|获得|解锁)|配方|食谱|用什么|都要啥|要什么|需要(?:什么|啥|几|多少|哪些|哪些材料)|用几|要几|要多少|得几个|能放|能不能用|可以(?:用|放|搭配).*[吗么？?]|怎么弄最省|什么材料|要啥料|缺什么材料|够不够做|材料够不够/
export function questionSubject(text){
  if(/帮我(?:去|做|弄|造|建|煮|来)|给我(?:做|煮|来|造|弄)|你去|你来造|你来做|先别|别再|改成|取消|停手|别做|不用做/.test(text)&&!/怎么做|怎么造|缺什么材料/.test(text))return ''
  if(/(?:远古|铥矿).{0,4}装备/.test(text)&&how.test(text))return 'ruins_set'
  if(/(?:四本|三本|二本|一本|暗影操控器|灵子分解器|炼金引擎|科学机器|救赎之心|木板|提灯|多用斧镐|猪人小屋).{0,7}(?:还差(?:几|什么|啥|哪些)|还缺(?:什么|哪些|啥)|需要的料|料齐了吗)/.test(text))return crafts.find(([,n,r])=>r.test(text))?.[0]||''
  if(/(?:身上|手头|现有|背包|包里|这些|这点).{0,11}(?:能|可以|够)(?:做|煮|炖|配)(?:个|点|出|些|哪|几|什么|啥)/.test(text)&&!/几(?:个|份|碗|锅)/.test(text))return 'available'
  if(!how.test(text)&&!(context.test(text)&&/(?:能|够|可以)(?:不能|不够)?(?:做|造|煮|建|出|合成|炖)|还(?:差|缺)(?:什么|啥|哪些)|材料齐了/.test(text)))return ''
  const dish=Object.keys(foods).find(k=>foods[k].test(text))
  if(dish)return dish
  const candidates=crafts.filter(([,n,r])=>r.test(text))
  if(candidates.length<2)return candidates[0]?.[0]||''
  const closer=candidates.find(([,n,r])=>new RegExp('(?:做|建|合成|造|修|弄|出|解锁)(?:一个|一份|一把|个)?(?:'+r.source+')').test(text))
  return (closer||candidates[0])[0]
}
const units={goldnugget:'块',cutgrass:'份',twigs:'根',log:'根',boards:'块',rocks:'块',cutstone:'块',flint:'块',livinglog:'根',pigskin:'张',rabbit:'只',tophat:'顶',purplegem:'颗',redgem:'颗',bluegem:'颗',gears:'个',axe:'把',pickaxe:'把',silk:'份',lightbulb:'颗',thulecite:'块',nightmarefuel:'份',petals_evil:'片'}
function part(k,n){return n+(units[k]||'份')+itemName(k)}
export function readGuide(s,body){
  const guide=body.guide
  if(!guide||s.requested!=='recipe'||typeof guide.key!=='string'||guide.key!==questionSubject(s.message))return
  if(guide.key==='available'||Object.hasOwn(foods,guide.key)){
    s.guide={key:guide.key,dishes:Array.isArray(guide.dishes)?guide.dishes.filter(t=>['肉汤','肉丸','海鲜牛排','炸鱼排','兔肉炖菜','饺子','什锦干果'].includes(t)).slice(0,7):[]}
  }else if(Object.hasOwn(byKey,guide.key)){
    const parts={}
    for(const [k,n] of Object.entries(guide.parts||{})){
      if(/^[a-z][a-z_0-9]{1,32}$/.test(k)&&Number.isSafeInteger(n)&&n>0&&n<256)parts[k]=n
    }
    s.guide={key:guide.key,parts,known:guide.known===true,near:guide.near===true,tier:['一本','二本','三本','四本','五本'].includes(guide.tier)?guide.tier:''}
  }
}
export function guideAnswer(s) {
  const q=s.message||'',info=s.guide||{}
  const key=info.key||questionSubject(q)
  if(!key)return ''
  if(key==='ruins_set')return '三件都得在完整五本旁做。合起来要14铥矿、12噩梦燃料和3活木，修祭坛要另算。'
  if(key==='ancient_altar')return '五本得下洞找远古伪科学站。带铥矿修复残破的，完整的才能做全套远古装备。'
  if(key==='available')return info.dishes?.length?'光看我包里的材料，能做'+info.dishes.slice(0,3).join('、')+(s.kitchen?.owned?'。':'。还得找口能用的锅。'):'我手头这些还凑不出一锅熟悉的菜。'
  if(Object.hasOwn(foods,key)&&context.test(q)&&s.ingredients){
    const m=s.ingredients
    if(m.plan&&m.canCook&&foods[key].test(m.recipe)){
      const contents=m.plan.split('、').map(t=>{const [name,n]=t.split('×');return n?n+(/冰|大肉|小肉|怪物肉|鱼块/.test(name)?'块':/树枝|萝卜/.test(name)?'根':'份')+name:name}).join('、')
      return '我这儿有'+contents+'，能配出'+m.recipe+'。'
    }
    if(m.need&&foods[key].test(m.recipe))return '这锅'+m.recipe+'还凑不齐，我得再找'+m.need+'。'
    return ''
  }
  if(!info.parts||!Object.keys(info.parts).length||!byKey[key])return ''
  const ingredients=Object.entries(info.parts),name=byKey[key]
  if((context.test(q)||/需要的料|料齐了吗/.test(q))&&!/怎么做|怎么建|配方|食谱/.test(q)){
    const short=ingredients.map(([k,n])=>[k,n-(s.bag?.[k==='cutgrass'?'grass':k]||0)]).filter(([,n])=>n>0)
    if(short.length)return '看我包里，做'+name+'还差'+short.map(([k,n])=>part(k,n)).join('、')+'。'
    return '我包里的料够做'+name+'了'+(!info.known&&info.tier&&!info.near?'，还得去'+info.tier+'旁边。':'。')
  }
  const where=info.tier?(info.tier==='五本'?'去完整五本旁边，':'在'+info.tier+'旁边，'):''
  const note=key==='reviver'?'，还会耗掉40点生命':''
  return where+ingredients.map(([k,n])=>part(k,n)).join('、')+'能做'+name+note+'。'
}
