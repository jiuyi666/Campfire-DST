// No manual serialisation or delivery to a different process in this test.
// The two real shards exchange the crew through the mod's own shard RPC.
import assert from 'node:assert/strict'
const compact=s=>s.trim().replace(/\s*\n\s*/g,' ')
export async function independent(master,caves,restart){
  const reboot=process.env.CF_TRIP_REBOOT==='1'
  const meet=process.env.CF_TRIP_MEET==='1'
  const aid=process.env.CF_TRIP_AID==='1'
  const weather=process.env.CF_TRANSIT==='1'
  const encoded=x=>[...Buffer.from(x)].map(n=>'\\'+String(n).padStart(3,'0')).join('')
  const role=process.env.CF_TRIP_ROLE==='lin'?'lin':'both'
  const count=role==='lin'?1:2
  const run=(srv,s)=>srv.send(compact(s))
  const leader='local w=TheWorld;local p=w.cfanchor;local P=require("campfire_party");local g=P.at(p);'
  const remote='local w=TheWorld;local P=require("campfire_party");local T=require("campfire_trip");local g=T.lookup(w.testSession);'
  const snapshot=`
    local function living()local n=0;for _,o in pairs(Ents) do if o:HasTag("campfire_friend") and o:IsValid() and not o:IsInLimbo() then n=n+1 end end;return n end
    local function bag(a,k) return a and require("campfire_vitals").count(a.inst,k) or -1 end
  `
  run(master,`
    local w=TheWorld;local p=w.cfanchor;local P=require("campfire_party");local gate
    for _,e in pairs(Ents)do if e.prefab=="cave_entrance" and e.components.worldmigrator and e.components.worldmigrator:IsLinked() then gate=e;break end end
    assert(gate,"CF_TEST_FAIL no linked entrance")
    local v=gate:GetPosition();local d=FindWalkableOffset(v,0,7,15,true,true);assert(d,"CF_TEST_FAIL no ground")
    p.Transform:SetPosition((v+d):Get());w.fromCaptain=p:GetPosition();w.xgate=gate
    local g=P.command(p,"ROSTER");P.command(p,"stop");P.command(p,"freegate")
    local function give(a,k,n)local item=SpawnPrefab(k);if n>1 then item.components.stackable:SetStackSize(n) end;assert(a.inst.components.inventory:GiveItem(item),"CF_TEST_FAIL no space")end
    for _,k in ipairs({"lin","man"})do local a=g[k];if a then
      give(a,"lantern",1);give(a,"twigs",6);give(a,"cutgrass",6);give(a,"carrot",5);give(a,"flint",4);give(a,"pickaxe",1)
      a.landmarks.story={x=1,z=2};a.lastOrder={goal="gold",target=12,delivered=12,summary="12"}
    end end
    give(g.lin,"purplegem",3);if g.man then give(g.man,"lightbulb",4) end
    if LARGE then
      local rows={};for n=1,1250 do rows["near"..n]={x=2*n,z=47-n,title="洞穴，照明、手头的食物和装备耐久"..n} end;g.lin.landmarks.large=rows
    end
    w.sid=g.session;print("CF_TRIP_SETUP",g.session,gate.components.worldmigrator.id,#AllPlayers)
  `.replace('ROSTER',role).replace('LARGE',process.env.CF_EXTRA_MAP==='1'?'true':'false'))
  const setup=await master.wait('CF_TRIP_SETUP')
  const session=setup.trim().split(/\s+/).at(-3)
  assert.match(session,/^\d+-\d+$/)
  run(caves,'TheWorld.testSession="'+session+'";TheSim:SetTimeScale(3)')
  if(weather)run(master,leader+`
    local task;task=w:DoPeriodicTask(FRAMES,function()
      if not g.boarding or not g.lin then return end
      local i=g.lin.inst;local v=require("campfire_vitals")
      i.components.health:DoDelta(-4,false,"weather")
      i.components.inventory:ConsumeByName("twigs",1)
      print("CF_TRIP_CLIMATE",math.floor(i.components.health.currenthealth),v.count(i,"twigs"))
      task:Cancel()
    end)
  `)
  run(master,leader+`
    for _,k in ipairs({"lin","man"})do local a=g[k];if a then
      a.paused=false;a.action="wait";a.next=math.huge
      if k=="lin" then require("campfire_missions").start(a,{goal="descend",project=true});a.reviewAt=math.huge end
    end end
    TheSim:SetTimeScale(3)
  `)
  const sent=await master.wait('] TRIP_BEGIN',45000)
  const start=await master.wait('] TRIP_OUT',26000)
  const tag=start.trim().split(/\s+/).at(-1)
  assert.match(tag,/^\d+-\d+$/)
  assert((await caves.wait('] TRIP_IN',22000)).includes(tag))
  await master.wait('] TRIP_ACK',18000)
  run(master,leader+snapshot+`
    assert(g.departed and not g.departed.pending and not g.lin and not g.man,"CF_TEST_FAIL retained local seats")
    print("CF_TRIP_AWAY",living(),p:GetPosition():DistSq(w.fromCaptain)<.01,#AllPlayers)
    P.command(p,"stop")
  `)
  assert.match(await master.wait('CF_TRIP_AWAY'),/AWAY\s+0\s+true\s+0/)
  run(caves,remote+snapshot+`
    local function inspect(n)
      local crew=T.lookup(w.testSession)
      if not crew or not crew.lin or not crew.lin.paused then assert(n>0,"CF_TEST_FAIL remote stop");w:DoTaskInTime(.3,function()inspect(n-1)end);return end
      local a=crew.lin;local v=crew.guestTrip;assert(v and v.anchor and v.anchor:IsValid(),"CF_TEST_FAIL no local custodian")
      local gate=FindEntity(v.anchor,4,function(o)return o.prefab=="cave_exit" and o.components.worldmigrator and o.components.worldmigrator:IsActive() end)
      assert(gate,"CF_TEST_FAIL relay not at cave exit")
      print("CF_TRIP_HISTORY",a.landmarks.story~=nil,a.lastOrder and a.lastOrder.goal,a.lastOrder and a.lastOrder.delivered)
      assert(a.landmarks.story and a.lastOrder and a.lastOrder.delivered==12,"CF_TEST_FAIL lost history")
      print("CF_TRIP_ELSEWHERE",living(),bag(a,"purplegem"),bag(crew.man,"lightbulb"),#AllPlayers,require("campfire_vitals").bag(a.inst).pickaxe_uses)
    end
    inspect(24)
  `)
  const out=(await caves.wait('CF_TRIP_ELSEWHERE')).trim().split(/\s+/).slice(-5).map(Number)
  assert.equal(out[0],count);assert.equal(out[1],3);assert.equal(out[3],0)
  assert(out[4]>0&&out[4]<33,'洞口须由同伴凿开')
  if(count===2)assert(out[2]>=3&&out[2]<=4)
  if(weather){
    const expected=(await master.wait('CF_TRIP_CLIMATE')).trim().split(/\s+/).slice(-2).map(Number)
    assert(expected[0]===171&&expected[1]===5)
    run(caves,remote+snapshot+'print("CF_TRIP_ACTUAL",math.floor(g.lin.inst.components.health.currenthealth),bag(g.lin,"twigs"))')
    const arrived=(await caves.wait('CF_TRIP_ACTUAL')).trim().split(/\s+/).slice(-2).map(Number)
    assert.deepEqual(arrived,expected)
    console.log('PASS 发送途中实际受伤并消耗一根树枝，抵达后生命和背包都保持最新数值')
  }
  if(meet) {
    run(caves,remote+`
      local a=g.lin;local origin=g.guestTrip.anchor:GetPosition();local step=FindWalkableOffset(origin,0,41,60,false,true)
      assert(step,"CF_TEST_FAIL position");w.site=origin+step;w.gate=origin
      a.inst.Transform:SetPosition(w.site:Get());a.inst.components.health:DoDelta(-500,false,"test")
      print("CF_TRIP_DOWN_SITE",a.inst.cf.down,not a.inst:IsNear(g.guestTrip.anchor,30))
    `)
    assert.match(await caves.wait('CF_TRIP_DOWN_SITE'),/SITE\s+true\s+true/)
  }
  run(master,leader+`
    local function status(n)
      local team=P.at(p)
      if not team.remoteFrame then assert(n>0,"CF_TEST_FAIL remote inventory data");w:DoTaskInTime(.4,function() status(n-1)end);return end
      assert(team.remoteFrame.actors.lin.bag.purplegem==3,"CF_TEST_FAIL remote bag")
      local data=P.save(p);assert(data.departed and not data.lin and not data.man,"CF_TEST_FAIL owner duplicate saved")
      P.detach(p);w.marker=data;print("CF_TRIP_PARKED",data.session)
    end
    status(30)
  `)
  await master.wait('CF_TRIP_PARKED')
  await caves.wait('] TRIP_STANDBY')
  if(meet||reboot) {
    // This represents only the captain's save. It must contain no actor
    // or inventory data. The visiting shard owns those independently.
    run(master,leader+'print("CF_CAPTAIN_STUB",json.encode({state=w.marker,x=w.fromCaptain.x,z=w.fromCaptain.z}))')
    const packet=JSON.parse((await master.wait('CF_CAPTAIN_STUB')).split('CF_CAPTAIN_STUB')[1].trim())
    assert(packet.state.departed&&!packet.state.departed.pending&&!packet.state.lin&&!packet.state.man)
    const stub=encoded(JSON.stringify(packet.state))
    if(meet){
      run(caves,remote+snapshot+`
        local p=w.cfanchor;p.Transform:SetPosition(w.gate:Get())
        local data=json.decode("${stub}");P.restore(p,data)
        w:DoTaskInTime(2,function()
          local team=P.at(p)
          assert(team and team.lin and not team.departed and not team.guestTrip,"CF_TEST_FAIL same layer join")
          local actor=team.lin.inst
          print("CF_TRIP_REJOINED",living(),T.visitForSave(w.testSession)==nil,actor.cf.down,actor:GetPosition():DistSq(w.site)<.12,
            not actor:IsNear(p,32),bag(team.lin,"purplegem"),require("campfire_vitals").bag(actor).pickaxe_uses)
        end)
      `)
      await caves.wait('] TRIP_REUNION',20000)
      const row=(await caves.wait('CF_TRIP_REJOINED')).trim().split(/\s+/).slice(-7)
      assert.deepEqual(row,[String(count),'true','true','true','true','3',String(out[4])])
      console.log('PASS 队长记录移入同层，异层实体唯一，倒地位置与行囊保持原状')
      return
    }
    const next=await restart(master,caves)
    master=next.master;caves=next.caves
    await caves.wait('] TRIP_RELOAD',18000)
    run(master,leader+`w.marker=json.decode("${stub}");w.sid=w.marker.session;w.fromCaptain=Vector3(${packet.x},0,${packet.z});p.Transform:SetPosition(w.fromCaptain:Get())`)
    run(caves,'TheWorld.testSession="'+session+'"')
    run(caves,remote+snapshot+'print("CF_TRIP_ON_DISK",living(),T.visitForSave(w.testSession).session)')
  }else run(caves,remote+snapshot+`
    local v=T.visitForSave(w.testSession)
    assert(v and v.saved,"CF_TEST_FAIL no standby")
    local saved=v.anchor:GetSaveRecord();v.anchor:Remove()
    local restored=SpawnSaveRecord(saved);assert(restored and restored.cfTrip,"CF_TEST_FAIL custodian restore")
    print("CF_TRIP_ON_DISK",living(),restored.cfTrip.session)
  `)
  assert.match(await caves.wait('CF_TRIP_ON_DISK'),/DISK\s+0\s+/)
  const mark=caves.lines.length
  run(master,leader+'P.restore(p,w.marker);w.marker=nil')
  await caves.wait('] TRIP_VISIT',18000,mark)
  run(caves,remote+snapshot+`
    assert(g and g.lin and g.lin.paused and g.lin.lastOrder.delivered==12,"CF_TEST_FAIL not resumed")
    assert(bag(g.lin,"purplegem")==3,"CF_TEST_FAIL lost goods")
    print("CF_TRIP_RELOADED",living(),#AllPlayers)
  `)
  assert((await caves.wait('CF_TRIP_RELOADED')).trim().endsWith(count+'\t0'))
  if(aid){
    assert.equal(count,2)
    run(caves,remote+`
      local a,b=g.lin,g.man;local gland=SpawnPrefab("spidergland")
      assert(a.inst.components.inventory:GiveItem(gland),"CF_TEST_FAIL no space")
      b.inst.components.health:DoDelta(-500,false,"test");print("CF_TRIP_PATIENT",b.inst.cf.down)
    `)
    assert.match(await caves.wait('CF_TRIP_PATIENT'),/PATIENT\s+true/)
  }
  const back=master.lines.length
  run(master,leader+'P.command(p,"recall")')
  if(aid){
    await caves.wait('] TRIP_AID_FIRST',10000)
    await caves.wait('] HEART_COST',25000)
    await caves.wait('] RESCUE_OK',25000)
    console.log('PASS 异层召回先救倒地的搭档，收到了原生扣血和救援记录')
  }
  await caves.wait('] TRIP_RETURN')
  await caves.wait('] TRIP_OUT',50000)
  const arrival=await master.wait('] TRIP_IN',26000,back)
  assert(arrival.includes('surface'))
  await caves.wait('] TRIP_ACK',16000)
  run(master,leader+snapshot+`
    assert(not g.departed and g.lin and g.session==w.sid and g.lin.lastOrder.delivered==12,"CF_TEST_FAIL owner restore")
    if g.lin.landmarks.large then assert(g.lin.landmarks.large.near1250.title=="洞穴，照明、手头的食物和装备耐久1250","CF_TEST_FAIL incomplete text");print("CF_TRIP_LARGE") end
    print("CF_TRIP_HOME",living(),bag(g.lin,"purplegem"),p:GetPosition():DistSq(w.fromCaptain)<.01,#AllPlayers,require("campfire_vitals").bag(g.lin.inst).pickaxe_uses)
    P.command(p,"stop")
  `)
  run(caves,remote+snapshot+'print("CF_TRIP_CLEARED",living(),T.lookup(w.testSession)==nil)')
  const home=(await master.wait('CF_TRIP_HOME')).trim().split(/\s+/).slice(-5)
  if(process.env.CF_EXTRA_MAP==='1')await master.wait('CF_TRIP_LARGE')
  assert.deepEqual(home,[String(count),'3','true','0',String(out[4])])
  assert.match(await caves.wait('CF_TRIP_CLEARED'),/CLEARED\s+0\s+true/)
  for(const srv of [master,caves])assert(!srv.lines.some(l=>/\] TRIP_(ERROR|ABORT)|CF_FAULT|LUA ERROR/.test(l)))
  if(reboot)console.log('PASS 两个分片实际保存退出，重启后从磁盘恢复异层队伍并召回')
  console.log('PASS 独立过洞',role,'队长未移动，角色数',count,'原生镐剩余',out[4],'保存记录重载、跨层召回、紫宝石无丢失或重复，发送字节数',sent.trim().split(/\s+/).at(-1))
}
