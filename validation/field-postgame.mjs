// The startup event stands in for an already prepared
// arena. Only the machine is placed. Its own state graph must spawn the scion.
import assert from 'node:assert/strict'
export async function machine({send,wait,inspect,record,lines}){
  const run=s=>send(s.trim().replace(/\s*\n\s*/g,' '))
  const team=process.env.CF_ROSTER==='lin'?'lin':'both'
  const kit=process.env.CF_KIT||'rift'
  assert(['rift','ancient','shadow','relay'].includes(kit))
  const [hat,body,weapon]=({rift:['lunarplanthat','armor_lunarplant','sword_lunarplant'],
    relay:['lunarplanthat','armor_lunarplant','sword_lunarplant'],ancient:['ruinshat','armorruins','ruins_bat'],shadow:['voidclothhat','armor_voidcloth','voidcloth_scythe']})[kit]
  run(`
    Q:order("${team}");Q:order("stop");Q:walk(45,0);Q:order("here")
    Q.hits={};Q.deaths={};Q.units={};Q.saw={}
    function Q:watchMachine(e)
      if not e or not e:IsValid() or self.units[e.prefab] then return end
      local k=e.prefab;self.units[k]=e;self.hits[k]=0;self.deaths[k]=0
      e:ListenForEvent("attacked",function(_,d)
        if d and d.attacker and d.attacker:HasTag("campfire_friend") then Q.hits[k]=Q.hits[k]+1 end
      end)
      e:ListenForEvent("resetboss",function() print("CF_TEST_MACHINE_RESET",k,e.GUID,math.floor(e.components.health.currenthealth)) end)
      e:ListenForEvent("death",function(_,d)
        Q.deaths[k]=Q.deaths[k]+1
        print("CF_TEST_MACHINE_DEATH",k,e.GUID,d and d.afflicter and d.afflicter.prefab,Q.hits[k],Q.deaths[k])
      end)
    end
    Q.first=Q:animal("wagboss_robot",11,0)
    local e=Q.first;Q:watchMachine(e)
    assert(e.sg and e.sg:HasStateTag("off") and not e.hostile,"CF_TEST_FAIL machine must start in off state")
    Q.first:PushEvent("activate")
    e:DoTaskInTime(1,function(r) print("CF_TEST_MACHINE_SWITCH",r.GUID,r.sg.currentstate.name,r.hostile) end)
    for _,a in ipairs({Q.g.lin,Q.g.man}) do
      local i=a.inst;local inv=i.components.inventory
      i.Transform:SetPosition(Q.pos.x-3,0,Q.pos.z+(a.key=="lin" and 2 or -2))
      inv:Equip(Q:give(a,"${hat}"));inv:Equip(Q:give(a,"${body}"))
      for n=1,3 do Q:give(a,"${hat}");Q:give(a,"${body}") end
      Q:give(a,"${weapon}");Q:give(a,"${weapon}");Q:give(a,"${kit==='relay'?weapon:'hambat'}");Q:give(a,"lantern")
      Q:give(a,"lightbulb",8);Q:give(a,"perogies",19);Q:give(a,"meatballs",5);Q:give(a,"cutgrass",8);Q:give(a,"twigs",8)
      a.retryModel=math.huge;a.inspectDuel=true
      i:ListenForEvent("attacked",function(_,d)
        local o=d and d.attacker
        if o and o:IsValid() and Q.units[o.prefab]==o and o.sg then
          print("CF_TEST_MACHINE_IN",a.key,o.sg.currentstate.name,math.floor(o.sg:GetTimeInState()*30),
              math.floor(math.sqrt(o:GetDistanceSqToInst(i))*10),o.components.combat.target==i,
              math.floor((o:GetAngleToPoint(i.Transform:GetWorldPosition())-o.Transform:GetRotation()+540)%360-180))
        end
      end)
    end
    TheWorld:DoPeriodicTask(.3,function()
      local x=Q.first
      if x:IsValid() and x.sg and x.sg.statemem.alter then Q:watchMachine(x.sg.statemem.alter) end
      for k,unit in pairs(Q.units) do
        if unit:IsValid() and unit.components.health and not Q.saw[k] and (k~="wagboss_robot" or unit.hostile and not unit.sg:HasStateTag("noattack")) then
          Q.saw[k]=true
          print("CF_TEST_MACHINE_LIVE",k,unit.GUID,unit.components.health.maxhealth,unit.sg.currentstate.name)
        end
      end
    end)
    TheWorld:DoPeriodicTask(6,function()
      local e=Q.units.alterguardian_phase4_lunarrift or Q.first
      if e:IsValid() then
        local function life(a) if not a then return "-" end
          local b=Q.vitals.bag(a.inst)
          return table.concat({math.floor(a.inst.components.health.currenthealth),b.armor_pct or 0,b.perogies or 0,a.stage or "-"},"/")
        end
        print("CF_TEST_MACHINE",e.prefab,e.sg.currentstate.name,e.components.health and math.floor(e.components.health.currenthealth),Q.hits[e.prefab],life(Q.g.lin),life(Q.g.man))
      end
    end)
    TheSim:SetTimeScale(5)
  `)
  await wait(/CF_TEST_MACHINE_SWITCH\s+\d+\s+activate\s+false/,12000)
  const live=await wait(/CF_TEST_MACHINE_LIVE\s+wagboss_robot\s+\d+\s+22500/,16000)
  const initial=live.match(/wagboss_robot\s+(\d+)/)[1]
  run(`
    for _,a in ipairs({Q.g.lin,Q.g.man}) do a.paused=false
      require("campfire_missions").start(a,{goal="raid",boss="wagboss_robot",directed=true,text="挑战战争瓦器人和天体后裔",method="kite"})
    end
  `)
  await wait(/BOSS_BEGIN\s+\w+\s+wagboss_robot/,18000)
  record('hostile',await inspect())
  await wait(/BOSS_KILL\s+\w+\s+wagboss_robot\s+/,132000)
  const next=await wait(/CF_TEST_MACHINE_LIVE\s+alterguardian_phase4_lunarrift\s+\d+\s+16000/,20000)
  const final=next.match(/lunarrift\s+(\d+)/)[1]
  assert.notEqual(initial,final)
  record('transform',await inspect())
  await wait(/BOSS_BEGIN\s+\w+\s+alterguardian_phase4_lunarrift/,22000)
  await wait(/BOSS_KILL\s+\w+\s+alterguardian_phase4_lunarrift\s+/,136000)
  for(const [type,id] of [['wagboss_robot',initial],['alterguardian_phase4_lunarrift',final]]){
    const evt=await wait(new RegExp('CF_TEST_MACHINE_DEATH\\s+'+type+'\\s+'+id+'\\s+campfire_(lin|man)\\s+[1-9]\\d*\\s+1'))
    const actor=evt.match(/campfire_(lin|man)/)[1]
    assert.equal(lines.filter(x=>x.includes('] BOSS_KILL\t'+actor+'\t'+type+'\t'+id+'\t')).length,1)
  }
  record('victory',await inspect())
  console.log('PASS 预置战争瓦器人、启动事件和战备，第二个首领由游戏生成，两次击杀独立核验',team,kit)
}
