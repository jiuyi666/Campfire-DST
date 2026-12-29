// A factual question about a recent interruption or handoff is read-only.
// It should neither create another order nor imply that the work is finished.
const names={lin:'林野',man:'小满'}
const kinds=new Set(['meal','give','receive','dispatch','fire','return','break','retreat'])
// A question can end with an actual request, including in unpunctuated speech.
export function afterQuestion(q=''){
  if(!/(?:为什么|为啥|怎么|咋|干嘛|怎么又|刚才|上回|之前)/.test(q))return ''
  const tail=q.match(/(?:[，,。？！?!；;]|(?:停|断|躲|撤|跑|走|砍|挖|煮|钓|做)了)(?:算了|行吧|那|现在|你们?|还是|好了|好吧|先|赶紧|快|就)*(?:(?:请你|麻烦你|帮我|替我|给我)|(?:接着|继续|重新|改为|改成|改去|换成|转去|再去))(?=.{0,6}(?:砍|挖|建|造|搭|做|合成|找|捡|拿|带|煮|钓|炖|打|送|采|杀|弄|放|收|救|跟|去|开|清|等|补|给|装|回|烧|抓|挪|丢))(.+)$/u)
  if(!tail||/^(?:还是|要不要|能不能)|(?:吗|么|好不好|对吗|好吗)[？?]?$/.test(tail[1]))return ''
  return tail[0].replace(/^(?:[，,。？！?!；;]|.了)(?:算了|行吧|那|现在|你们?|还是|好了|好吧|先|赶紧|快|就)*/u,'')
}
export function experienceQuestion(q=''){
  if(afterQuestion(q))return
  if(!q||/^(?:请|麻烦)|(?:请你|麻烦你|帮我|命令你|赶紧|立刻|你去|给我做|去给我|不用再|不要再|别再)/.test(q))return
  if(!/刚(?:刚|才)?|上回|上次|前面|昨天|怎么(?:不|没|停|撤|退|跑|躲|回)|刚才那|之前|方才|上一锅|上趟|上一趟|这趟|这次|突然|怎么又|为什么|为啥|咋又/.test(q))return
  if(/如果|假如|听说|怎么做|配方|怎么造|听我|先别|算了|怎么打|打不过就|下次|咱们能不能/.test(q))return
  if(/为什么|怎么|为啥|干嘛|咋|原因|什么情况|什么事|啥事|又缺啥|出啥事/.test(q)){
    if(/回地面|回来|回来了|原路|离开洞|出洞|上来|往回|回头/.test(q)&&/洞|地面|遗迹|探险|下去|上来|这趟/.test(q))return 'return'
    if(/逃|撤|退|躲|跑开|跑掉|跑了|跑回来|拉开距离/.test(q)&&!/跑去|跑过去/.test(q))return 'retreat'
    if(/停|放下|搁|没接着|中断|不(?:继续|做|干|砍|煮|挖|钓|采|找|收|打|建|造|捡)|歇|离开|先走|跑去|改主意|换了/.test(q))return 'break'
  }
  if(/(?:煮|做|炖|烧|出锅|锅里).{0,8}(?:什么菜|什么饭|啥菜|啥吃的|什么吃的|什么汤|什么好吃的)|(?:上一锅|上回煮的|刚才煮的).{0,8}(?:什么|啥)/.test(q))return 'meal'
  if(/(?:给了我|丢给我|放在我脚边|给我放|放进.{0,5}箱|放到.{0,5}箱|交了).{0,9}(?:什么|啥|哪样)|(?:刚才|上次|刚刚).{0,8}(?:送|交|放|搁|扔|丢).{0,5}(?:哪了|在哪|到哪|哪儿|哪里)/.test(q))return 'dispatch'
  if(/(?:收到|给你的|递给你|送给你|交给你|(?:搭档|队友|小满|林野)(?:刚刚?|刚才|上次)?给了?你).{0,10}(?:什么|啥|哪样)|(?:从|跟)(?:小满|林野|搭档|队友).{0,6}拿到.{0,6}(?:什么|啥)/.test(q))return 'receive'
  if(/(?:给了?(?:搭档|队友|小满|林野)|(?:分给|送给|递给|交给|送了|给了)(?!我|你)).{0,10}(?:什么|啥|哪样)|(?:什么|啥).{0,6}(?:给搭档|给队友|给小满|给林野)/.test(q))return 'give'
  if(/(?:灭火|冒烟|着火|扑灭|救火).{0,10}(?:了吗|了没|怎么|谁|嘛|吗|没事)/.test(q))return 'fire'
}
export function readExperience(s,b){
  if(!Array.isArray(b.experiences)||!Number.isSafeInteger(s.day))return
  const items=[]
  for(const note of b.experiences.slice(0,8)){
    if(!note||!kinds.has(note.kind)||!Number.isSafeInteger(note.day)||note.day<1||note.day>s.day||s.day-note.day>12||
       !['surface','caves'].includes(note.zone)||typeof note.what!=='string'||!note.what||note.what.length>70||
       /[<>{}\u0000-\u001f]/.test(note.what))continue
    const subject=typeof note.subject==='string'&&/^[a-z][a-z_0-9]{0,39}$/.test(note.subject)?note.subject:undefined
    if(note.age!=null&&(!Number.isSafeInteger(note.age)||note.age<0||note.age>12*480+480))continue
    if(/[a-z_]{3,}/i.test(note.what))continue
    const amount=Number.isSafeInteger(note.amount)&&note.amount>0&&note.amount<=100?note.amount:undefined
    if(note.kind==='dispatch'&&(!['owner','chest','camp'].includes(subject)||!amount))continue
    if((note.kind==='receive'||note.kind==='give')&&(!Object.hasOwn(names,subject)||!amount||subject===s.role))continue
    items.push({kind:note.kind,day:note.day,zone:note.zone,what:note.what,subject,amount,age:note.age})
  }
  if(items.length)s.experiences=items.sort((a,b)=>b.day-a.day||(a.age??Infinity)-(b.age??Infinity))
}
export function experienceReply(s){
  if(s.requested!=='status')return ''
  const q=s.message||'',key=experienceQuestion(q)
  if(!key)return ''
  const recent=/刚才|刚刚|方才|刚分|刚给|刚煮/.test(q)
  const latest=s.experiences?.find(n=>n.kind===key&&(!/昨天/.test(q)||n.day===s.day-1)&&
    (!recent||(n.age!=null?n.age<=155:n.day===s.day)))
  if(key==='break'&&latest){
    const mentioned=[[/木板/,['boards']],[/砍树|砍了|砍木/,['wood','boards','log','fuel']],[/金子|金矿|黄金/,['gold']],[/挖矿|挖了/,['mine','gold','thule','flint']],
      [/肉汤/,['soup']],[/肉丸/,['meatballs']],[/钓鱼|钓了/,['fish','fishsticks','surfnturf','food']],[/猪人|猪屋/,['pighouse']]]
    const match=mentioned.find(([re])=>re.test(q))
    if(match&&!match[1].includes(latest.subject))return '这件事我没记清，怕跟别的活弄混了。'
  }
  if(!latest)return '我没记到这件事，怕跟你说错。'
  const start=latest.day===s.day?'':latest.day===s.day-1?'昨天':'第'+latest.day+'天'
  const what=latest.what.replace(/[。！]+$/u,'')
  if(key==='meal')return start+'我上一锅做的是'+what+'。'
  const unit=({木板:'块',金块:'块',猪皮:'张',肉汤:'碗',冰块:'块',木炭:'块',木头:'根',树枝:'根',石头:'块',斧头:'把',镐子:'把',池塘鱼:'条'})[what]||'份'
  if(key==='dispatch'){
    const where={chest:'放进营地的箱子了',owner:'放在你脚边了',camp:'留在营地了'}
    if(/给了我|我脚边/.test(q)&&latest.subject!=='owner'||/箱/.test(q)&&latest.subject!=='chest')return '我没记到那次交接，不敢乱说。'
    return start+'我上一趟把'+latest.amount+unit+what+where[latest.subject]+'。'
  }
  if(key==='receive')return start+names[latest.subject]+'给了我'+latest.amount+unit+what+'。'
  if(key==='give')return start+'我给了'+names[latest.subject]+latest.amount+unit+what+'。'
  const c=s.commitment
  const resume=key==='break'&&c&&c.goal===latest.subject&&c.target>c.delivered&&c.target>c.made?
    (s.emergency?'你那单我还记着。':s.current===c.goal?'我已经接着做了。':''):''
  return (start+(start?'，':'')+what+'。'+resume).slice(0,55)
}
