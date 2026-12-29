import assert from 'node:assert/strict'
import {setTimeout as delay} from 'node:timers/promises'
// The only fixture is what the player points at. Start the test marker
// beside the nearest naturally generated herd, without touching any animal.
const minimum=Number(process.env.CF_HERD_MIN||2)
assert(Number.isInteger(minimum)&&minimum>=2&&minimum<=12)
export const pointAtHerd=`
  local origin=Q.pos;local nearest,best;local C=require("campfire_combat")
  for _,v in pairs(Ents)do
    if v.prefab=="beefalo" and C.wild(v) then
      local p=v:GetPosition();local dist=p:DistSq(origin)
      if (not best or dist<best) and #TheSim:FindEntities(p.x,0,p.z,19,{"beefalo"},{"INLIMBO"})>=2 then
        local delta=FindWalkableOffset(p,0,10,15,true,true)
        if delta then
          local q=p+delta;local first,close=nil,math.huge
          for _,b in ipairs(TheSim:FindEntities(q.x,0,q.z,29,{"beefalo"},{"INLIMBO","NOCLICK","player"}))do
            local ds=b:GetDistanceSqToPoint(q)
            if C.wild(b) and ds<close then first=b;close=ds end
          end
          if first then
            local h=first.components.herdmember and first.components.herdmember:GetHerd()
            local many=1;local qfirst=first:GetPosition()
            for _,b in ipairs(TheSim:FindEntities(qfirst.x,0,qfirst.z,24,{"beefalo"},{"INLIMBO","NOCLICK","player"}))do
              local group=b.components.herdmember and b.components.herdmember:GetHerd()
              if b~=first and C.wild(b) and ((h and group==h) or ((not h or not group) and first:IsNear(b,16))) then many=many+1 end
            end
            if many>=${minimum} then nearest=q;best=dist end
          end
        end
      end
    end
  end
  assert(nearest,"CF_TEST_FAIL no wild herd");Q.pos=nearest;print("CF_TEST_HERD_MAP",TheWorld.meta.seed)
`.trim().replace(/\s*\n\s*/g,' ')
export async function roamHerd({send,order,inspect,wait,record,lines,kit=false}){
  send('Q:order("lin");Q:order("stop");TheSim:SetTimeScale(1);Q.hits=0;Q.kills=0;Q.wildReferences={}')
  const initial=await inspect()
  assert(!initial.camp.science&&!initial.lin.bag.spear&&!initial.lin.bag.armor_pct)
  if(kit)send('local a=Q.g.lin;Q:give(a,"beef_bell");Q:give(a,"spear");a.inst.components.inventory:Equip(Q:give(a,"armorwood"));Q:give(a,"torch");Q:give(a,"carrot",5)')
  order('林野，那边有一群野牛，你去帮我全杀了，打不过就撤')
  const mark=await wait(/HERD\s+lin\s+(\d+)\s+(\d+)/,18000)
  const [,n,count]=mark.match(/HERD\s+lin\s+(\d+)\s+(\d+)/)
  console.log('MARKED',n,count)
  assert((kit||+n>=minimum)&&n===count)
  send('TheSim:SetTimeScale(7);local a=Q.g.lin;for _,o in ipairs(a.marked) do local id=o.GUID;Q.wildReferences[id]=true;o:ListenForEvent("death",function(e,d) if d and d.afflicter==a.inst then Q.kills=Q.kills+1;print("CF_TEST_HERD_KILL",id,Q.kills) end end)end')
  send('local a=Q.g.lin;local i=a.inst;local prev;local n=0;i:DoPeriodicTask(2,function() local e=a.prey;if e and e:IsValid() and a.bell and n<65 then n=n+1;local p=e:GetPosition();local vx,vy,vz=e.Physics:GetVelocity();print("CF_HERD_TRACE",e.GUID,e.entity:IsAwake(),e:IsAsleep(),e.cf_activeArea~=nil,e:GetBeefBellOwner()==i,math.floor(p.x*10),math.floor(p.z*10),math.floor(vx*10),math.floor(vz*10),e.sg.currentstate.name,e.components.locomotor.wantstomoveforward,math.floor(e:GetDistanceSqToInst(i)^.5)) end end)')
  let last=0
  const start=Date.now()
  while(Date.now()-start<690000){
    const s=await inspect(),a=s.lin,seconds=Math.floor(s.time-initial.time)
    const confirmed=lines.filter(l=>l.includes('CF_TEST_HERD_KILL')).map(l=>l.trim().split(/\s+/).at(-2))
    if(kit&&lines.some(l=>/LURE_DISTANCE\s+lin\s+\d+\s+([1-9]\d+)/.test(l))&&confirmed.length>=1&&!a.down){
      record('bell',s)
      console.log('PASS 预置牛铃，原生牛实际跟随并由使用者完成首次击杀')
      return
    }
    if(kit)assert(seconds<450,'牛铃未带离')
    assert(!a.down,'自然牛群任务中倒地')
    if(seconds>last||confirmed.length===Number(n)){
      last=seconds+85
      record('wild',s)
      console.log('HERD_FIELD',s.day,seconds,a.label,Math.floor(a.hp),a.bag.armor_pct||0,a.bag.spear_uses||0,confirmed.length,n)
    }
    if(!kit&&a.last.includes('野牛')&&confirmed.length===Number(n)){
      assert.equal(new Set(confirmed).size,+n)
      assert(lines.some(l=>/MADE\s+lin\s+armorwood/.test(l)))
      assert(lines.some(l=>/MADE\s+lin\s+spear/.test(l)))
      assert(lines.some(l=>/LOOT\s+lin\s+meat/.test(l)))
      console.log('PASS 随机地图原生野牛群，空手制作木甲长矛并完成，真实击杀',n,'实耗',Math.ceil((Date.now()-start)/1000),'游戏秒',seconds)
      return
    }
    assert(seconds<4400,'仍未清完这群野牛')
    await delay(1200)
  }
  assert.fail('未按时完成')
}
