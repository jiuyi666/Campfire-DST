// Reconstruct explicit names from the local player's words only. Separate
// players, separate worlds and separate listeners have separate histories.
const chinese=/^[\u3400-\u9fff]{1,7}$/u
const trimName=w=>w?.trim().replace(/^[“「『]|[」”』]$/gu,'').replace(/(?:就行了?|就好|好啦|吧|啦|哈|哦|呀)$/u,'')
function name(raw){
  const w=trimName(raw)
  return w&&chinese.test(w)&&!/什么|怎么|哪个|谁|啥|名字|外号|帮|跟|不要|林野|小满|去[做帮拿捡找挖打]|[去来]$|你们|以后|记得|[吗么呢]|(?:砍树|挖矿|做饭|打怪)/.test(w)?w:undefined
}
export function mention(q=''){
  const line=q.replace(/\s+/gu,'').replace(/^[，,、]*(?:小满|林野|你俩|你们两个|你们)[，,、]?/u,'')
  if(/[?？]|叫什么|叫啥|怎么叫|还记得|记不记得|记得.{0,4}叫|如果|假如|比如|要是|是不是|你觉得|能不能叫我去/u.test(line))return
  const pieces=line.split(/[，,。！!；;]/u).reverse()
  let kind
  for(const part of pieces){
    if(!part)continue
    const player=part.match(/(?:^|记住|以后|从今以后|可以|还是|你就|就|请|改)(?:喊我|叫我|称呼我|我叫|我的名字(?:是|叫))(.{1,12})$/u)
    const camp=part.match(/(?:咱们的?|我们的?|这个|这座|咱)?(?:营地|基地|家|小屋)(?:的名字)?(?:以后|还是|就|改|定了|决定){0,3}(?:叫做?|命名为|定名为|是)(.{1,12})$/u)
    if(!/不要|别再|别叫|不叫|不用|不许/u.test(part)){
      const accept=part.match(/^(?:以后|那就|还是)?改叫(.{1,10})$/u)
      if(name(player?.[1]))return {kind:'friend',value:name(player[1])}
      if(name(camp?.[1]))return {kind:'camp',value:name(camp[1])}
      if(name(accept?.[1])&&/(?:叫我|喊我|我叫)/.test(line))return {kind:'friend',value:name(accept[1])}
    }
    if(!kind&&/(?:不要|别|不用|不许|不准)(?:再)?(?:叫我|喊我)|忘了我的(?:名字|外号)/u.test(part))kind='friend'
    if(!kind&&/(?:营地|基地|家|小屋).{0,3}(?:不叫|别叫|不再叫|改名了)/.test(part))kind='camp'
  }
  if(kind)return {kind,value:''}
}
export function askedName(q=''){
  if(/给.{0,8}(?:取|起).*名|叫什么好|叫个啥好|想个名/.test(q))return
  if(/(?:营地|基地|咱(?:们)?家|我们家|小屋).{0,7}(?:叫什么|叫啥|名字(?:是|还|你|记|叫|呢)|起了啥名)|记得.{0,7}(?:营地|基地|咱家).{0,5}名/.test(q))return 'camp'
  if(/我(?:叫什么|叫啥|的名字(?:是|呢|还|叫|你)|的外号|让你(?:们)?叫我什么)|怎么(?:叫|称呼)我|记得.{0,5}我(?:的)?名字/.test(q))return 'friend'
}
export function familiar(notes=[]){
  const current={}
  for(const row of notes){
    if(row.kind!=='玩家说')continue
    const m=mention(row.story)
    if(m&&!Object.hasOwn(current,m.kind))current[m.kind]=m.value
    if(Object.keys(current).length===2)break
  }
  return Object.fromEntries(Object.entries(current).filter(([,v])=>v))
}
export function nameAnswer(s,memory,line) {
  if(s.aside||s.requested!=='chat')return line
  const kind=askedName(s.message)
  if(!kind)return line
  const word=memory.names?.[kind]
  if(s.nextSpeaker&&s.mate?.said&&(!word||s.mate.said.includes(word))&&!/各自|分别|每人|都说/.test(s.message))return ''
  // The shared name has an authoritative value, but no timestamp here.
  // Without a dated observation, do not invent when a nickname was given.
  if(word&&line.includes(word)&&!/(?:昨天|前天|今早|刚刚|昨晚|(?:第|[一二三四五六七八九十0-9])[一二三四五六七八九十0-9]*天(?:前|说的|起的)|好像|可能|大概|不记得|我猜|之前叫|还叫|应该是|还是叫|忘了|没记住|搞错)/.test(line))return line
  if(word)return kind==='camp'?'咱们家叫'+word+'。':s.role==='lin'?word+'。这可没忘。':'记着呢，'+word+'。'
  return kind==='camp'?'我还没记下咱家的名字。':'我还没记住，该怎么叫你呀？'
}
