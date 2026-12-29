import assert from 'node:assert/strict'
import {setTimeout as waitTime} from 'node:timers/promises'

// A deterministic 503 on the first model decision and one later order.
// No game progress is injected. Only the resource patch and the hunger
// trigger are controlled, and all dispatches are checked using the ledger.
export async function linkLoss({send,wait,check,record,order,lines,inspect}){
  send('TheSim:SetTimeScale(4);Q:order("man");Q:order("stop");Q:resources();Q:sites(18);Q:veins(6);local a=Q.g.man;Q:give(a,"meatballs",2);Q:give(a,"flint",4)')
  order('小满，帮我做两块木板拿给我')
  await wait(/\] request failed/,14000)
  send('local a=Q.g.man;print("CF_TEST_DEFER",a.modelWait and a.modelWait.goal,a.modelWait and a.modelWait.qty,a.request==nil,a.pending==nil);a.inst.components.hunger:SetPercent(.12)')
  await wait(/CF_TEST_DEFER\s+boards\s+2\s+true\s+true/,5000)
  const fed=await check('断线等待时给应急动作让路，自己吃掉口粮',s=>s.man?.hunger>55&&(s.man.bag.meatballs??0)<2,9)
  assert.equal(fed.ledger.boards.floor,0)
  assert(!lines.some(t=>t.includes('] MODEL')&&t.includes('boards')))
  record('fed',fed)
  await wait(/\] MODEL\s+man\s+boards/,32000)
  record('restored',await check('恢复连接后按原来的数量交付两块木板',s=>s.ledger.boards.floor===2&&!s.man.bag.boards,110))
  assert.equal(lines.filter(t=>/ORDER\s+man\s+boards/.test(t)).length,1)
  const marker=lines.length
  order('小满，帮我挖两个金子')
  await wait(/\] request failed/,12000,marker)
  send('local a=Q.g.man;print("CF_TEST_QUEUED",a.modelWait and a.modelWait.goal)')
  await wait(/CF_TEST_QUEUED\s+gold/,5000,marker)
  order('小满原地等我')
  await wait(/ORDER\s+man\s+stay/,10000,marker)
  await waitTime(14000)
  send('local a=Q.g.man;print("CF_TEST_CANCELLED",a.modelWait==nil,a.action,a.job==nil)')
  await wait(/CF_TEST_CANCELLED\s+true\s+stay\s+true/,5000,marker)
  assert(!lines.slice(marker).some(t=>/MODEL\s+man\s+gold/.test(t)))
  record('cancelled',await inspect())
  console.log('PASS 重连后旧任务不会盖过最新的原地等候指令')
}
