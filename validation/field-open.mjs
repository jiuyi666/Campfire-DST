import assert from 'node:assert/strict'
import {setTimeout as delay} from 'node:timers/promises'
const tasks={
  openboards:['man','小满你自己去弄20块木板给我','boards',20],
  opengold:['lin','林野，先建一个储物箱，再弄20个金子放到篝火旁的箱子里','goldnugget',20],
  openhouse:['lin','林野，你去建个猪人小屋，缺什么告诉我','pighouse',1],
  opensoup:['man','小满，先建一口烹饪锅，再做十份肉汤给我','bonestew',10],
  openballs:['man','小满，做十份肉丸给我，原料尽量省一点','meatballs',10],
}
export const openSuites=Object.keys(tasks)
export async function commission(suite,{send,wait,order,inspect,record,lines}){
  const [key,request,item,target]=tasks[suite]
  assert(lines.some(x=>x.includes('CF_TEST_PORTAL')))
  send('Q:order("'+key+'");Q:order("stop");local a=Q.g.'+key+';local inv=a.inst.components.inventory;assert(inv:NumItems()==0 and not inv:GetEquippedItem(EQUIPSLOTS.BODY),"CF_TEST_FAIL start items");TheSim:SetTimeScale(8);print("CF_TEST_EMPTY",TheWorld.meta.seed,TheWorld.state.cycles+1)')
  await wait(/CF_TEST_EMPTY/,10000)
  const initial=await inspect()
  assert(!initial.camp.science&&!initial.camp.chest&&!initial.camp.pot)
  record('empty',initial)
  order(request)
  let last=0,finished=false,gift=false
  const started=Date.now()
  const limit=Number(process.env.CF_OPEN_LIMIT||(item==='bonestew'?7800:4400))
  const receipt=new RegExp('RECEIPT\\s+'+key+'\\s+'+item+'\\s+'+target+'\\s')
  while(Date.now()-started<(limit/8+110)*1000){
    let s=await inspect()
    // A receipt can arrive while a previous snapshot is still crossing stdout.
    // Read the post-dispatch floor and chest after observing the receipt.
    const credited=item!=='pighouse'&&lines.some(x=>receipt.test(x))
    if(credited)s=await inspect()
    const a=s[key],elapsed=Math.round(s.time-initial.time)
    assert(a&&!a.down,'倒地，订单未完成')
    assert(!lines.some(x=>/CF_FAULT|LUA ERROR|CF_TEST_FAIL/.test(x)),'运行错误')
    const done=item==='pighouse'?!!s.camp.pighouse:credited
    if(done||elapsed>=last){
      last=elapsed+85
      record('field',s)
      console.log('OPEN',suite,'d'+s.day,elapsed,s.phase,a.job,a.label,Math.floor(a.hp),Math.floor(a.hunger),a.mind,a.bag[item]||0,JSON.stringify(s.ledger[item]||{}))
    }
    if(item==='pighouse'&&!gift&&!done&&s.camp.lab&&lines.some(l=>/猪皮还差|脚边.*猪皮|缺.*猪皮|找猪皮/.test(l))){
      const missing=4-(a.bag.pigskin||0)
      if(missing>0){
        send('Q:drop("pigskin",1,1,'+missing+');print("CF_TEST_OFFER","pigskin",'+missing+')')
        order('林野，缺的猪皮我放脚边了，过来拿吧')
        gift=true
      }
    }
    if(done){
      if(item==='boards')assert(s.camp.science&&s.ledger[item].floor===target)
      if(item==='goldnugget')assert(s.camp.chest&&s.ledger[item].box===target)
      if(item==='pighouse')assert(s.camp.lab&&s.camp.pighouse)
      if(item==='bonestew'||item==='meatballs'){
        assert(s.camp.pot)
        assert(lines.filter(l=>l.includes('] BATCH')&&l.includes(item)).length>=target)
      }
      assert(!lines.some(x=>/CF_TEST_FAIL|CF_FAULT|LUA ERROR/.test(x)))
      console.log('PASS 开局空包，在随机小型地图昼夜循环中完成',request,'实耗',Math.ceil((Date.now()-started)/1000),'游戏秒',elapsed,'玩家补料',gift?'猪皮':'无')
      finished=true
      break
    }
    assert(elapsed<=limit,'超过观察时间，未收到足额交付凭据')
    await delay(1250)
  }
  assert(finished,'超时，未完成')
}
