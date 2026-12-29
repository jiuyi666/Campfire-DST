import assert from 'node:assert/strict'
import {moveObserver,spawnObserver} from './observer.mjs'
export async function cross(source,dest,ready,expected) {
  const part=ready.trim().split(/\s+/).slice(-6)
  const [session,zone,id,link,out,count]=part
  assert.equal(session,expected)
  assert(['surface','caves'].includes(zone))
  assert([id,link,out,count].every(k=>/^\d+$/.test(k)),ready)
  const start=source.lines.length,begin=dest.lines.length
  const origin=source.shard==='Caves'?'2':'1'
  assert.equal(zone,origin==='2'?'caves':'surface')
  assert.equal(link,dest.shard==='Caves'?'2':'1')
  // Native arrival activates the paired entrance *before* obtaining the
  // replacement entity. Re-read its link and activity after the swap.
  dest.send(`
    assert(tostring(TheShard:GetShardId())=="${link}","CF_TEST_FAIL wrong shard");
    TheWorld.cfLanding=nil;
    local activated=false;
    local function locate(left)
      for _,e in pairs(Ents) do
        local m=e.components.worldmigrator;
        if m and e:IsValid() and m:IsLinked() and tostring(m.id)=="${out}" and m:IsDestinationForPortal("${origin}",${Number(id)}) then
          if m:IsActive() then
            TheWorld.cfLanding=e;print("CF_TEST_EXIT",e.prefab,m.id,activated);return
          elseif not activated and "${origin}"=="2" and e.prefab=="cave_entrance" then
            activated=true;m:ActivatedByOther();break
          end
        end
      end
      assert(left>0,"CF_TEST_FAIL no matching native portal");
      TheWorld:DoTaskInTime(.25,function() locate(left-1) end)
    end;
    locate(20)`.replace(/\s+/g,' '))
  await dest.wait('CF_TEST_EXIT',13000,begin)
  source.send('local g=TheWorld.cfcrew;local e=g.passage.gate;assert(e and e:IsValid() and e.components.worldmigrator:IsActive(),"CF_TEST_FAIL invalid launch gate");for _,k in ipairs({"lin","man"}) do local a=g[k];assert(not a or a.inst:IsNear(e,3.5) and not a.inst.cf.down,"CF_TEST_FAIL companion not at entrance") end;local owner=TheWorld.cfanchor;local party=require("campfire_party");local encoded=json.encode(party.save(owner));local hex=string.gsub(encoded,".",function(char)return string.format("%02x",string.byte(char)) end);for i=1,#hex,300 do print("CF_MOVE_BYTES",string.sub(hex,i,i+299)) end;party.detach(owner);TheWorld.cfcrew=nil;print("CF_MOVE_OUT",#encoded)')
  const sent=await source.wait('CF_MOVE_OUT',25000,start)
  const packet=Buffer.from(source.lines.slice(start).filter(l=>l.includes('CF_MOVE_BYTES')).map(l=>l.split('CF_MOVE_BYTES')[1].trim()).join(''),'hex')
  assert.equal(packet.length,Number(sent.trim().split(/\s+/).at(-1)))
  const received=JSON.parse(packet.toString('utf8'))
  assert.equal(received.session,expected)
  assert.equal(Number(!!received.lin)+Number(!!received.man),Number(count))
  if(process.env.CF_OBSERVER==='1')await moveObserver(source,dest)
  dest.send('TheWorld.cfMove={}')
  for(let i=0;i<packet.length;i+=360){
    const msg=[...packet.subarray(i,i+360)].map(k=>'\\'+String(k).padStart(3,'0')).join('')
    dest.send('table.insert(TheWorld.cfMove,"'+msg+'")')
  }
  dest.send('local owner=TheWorld.cfanchor;local gate=TheWorld.cfLanding;assert(gate:IsValid() and gate.components.worldmigrator:IsActive(),"CF_TEST_FAIL destination closed");owner.Transform:SetPosition(gate.Transform:GetWorldPosition());local party=require("campfire_party");local data=json.decode(table.concat(TheWorld.cfMove));TheWorld.cfMove=nil;owner.migrationpets={};TheWorld.cfcrew=party.restore(owner,data);assert(TheWorld.cfcrew and TheWorld.cfcrew.session==data.session,"CF_TEST_FAIL restore failed");print("CF_MOVE_IN",data.session,#owner.migrationpets,TheWorld.cfcrew.shard);owner.migrationpets=nil')
  const entered=await dest.wait('CF_MOVE_IN',26000,begin)
  assert(entered.includes(session))
  assert.equal(entered.trim().split(/\s+/).at(-2),count)
  console.log('PASS portal',zone,'via',id,'to',out,'members',count,'saveBytes',packet.length)
  return received
}
export async function passage(master,caves){
  if(process.env.CF_OBSERVER==='1')await spawnObserver(master)
  master.send('local e0;for _,e in pairs(Ents) do if e.prefab=="cave_entrance" and e.components.worldmigrator and e.components.worldmigrator:IsLinked() then e0=e break end end;assert(e0,"CF_TEST_FAIL no natural linked sinkhole");local p=e0:GetPosition();local off=FindWalkableOffset(p,0,6,16,true,true);assert(off);local owner=TheWorld.cfanchor;owner.Transform:SetPosition((p+off):Get());local party=require("campfire_party");local g=party.command(owner,"both");party.command(owner,"stop");TheWorld.cfcrew=g;print("CF_TEST_CLOSED",g.session,e0.GUID,e0.components.worldmigrator.id)')
  const first=await master.wait('CF_TEST_CLOSED')
  const session=first.trim().split(/\s+/).at(-3)
  if(process.env.CF_OBSERVER_GHOST==='1'){
    assert.equal(process.env.CF_OBSERVER,'1')
    master.send('local o=TheWorld.cfanchor;assert(#AllPlayers==1 and o==AllPlayers[1] and o.userid=="" and TheNet:IsDedicated(),"CF_TEST_FAIL observer must be the offline fixture");o.components.health:DoDelta(-999,false,"simulation");o:DoPeriodicTask(.5,function(i)if i:HasTag("playerghost") then print("CF_TEST_GHOST_READY") end end)')
    await master.wait('CF_TEST_GHOST_READY',18000)
  }
  master.send('local g=TheWorld.cfcrew;local function give(a,k,n)local v=SpawnPrefab(k);v.components.stackable:SetStackSize(n);a.inst.components.inventory:GiveItem(v) end;for _,a in ipairs({g.lin,g.man}) do give(a,"twigs",12);give(a,"cutgrass",10);give(a,"flint",5);a.paused=false end;give(g.man,"pigskin",3);g.man.action="escort";g.man.next=math.huge;require("campfire_missions").start(g.lin,{goal="descend",directed=true});TheSim:SetTimeScale(2)')
  const launch=await master.wait('PORTAL_READY',50000)
  assert(master.lines.some(l=>/MADE\s+lin\s+pickaxe/.test(l)))
  const landing=caves.lines.length
  await cross(master,caves,launch,session)
  await caves.wait('DONE\tlin\tdescend',21000,landing)
  const surface=master.lines.length
  caves.send('local e=TheWorld.cfLanding;local a=TheWorld.cfcrew.lin;print("CF_TEST_CAVE_EXIT",e.GUID,e.prefab,e:IsOnValidGround(),e:HasTag("NOCLICK"),a.inst:GetDistanceSqToInst(e),e:GetPhysicsRadius(0),e.components.worldmigrator:IsActive())')
  if(process.env.CF_OTHER_EXIT==='1'){
    caves.send('local g=TheWorld.cfcrew;local e0;for _,e in pairs(Ents) do local m=e.components.worldmigrator;if e~=TheWorld.cfLanding and e.prefab=="cave_exit" and m and m:IsLinked() and m:IsActive() then e0=e;break end end;assert(e0,"CF_TEST_FAIL no second exit");local p=e0:GetPosition();local d=FindWalkableOffset(p,0,4,24,true,true);assert(d);for _,i in ipairs({g.lin.inst,g.man.inst,TheWorld.cfanchor}) do i.Transform:SetPosition((p+d):Get()) end;g.entry={x=p.x,z=p.z};print("CF_SECOND_EXIT",e0.components.worldmigrator.id)')
    await caves.wait('CF_SECOND_EXIT',8000,landing)
  }
  if(process.env.CF_CAVE_ABORT==='1'){
    // This is a fixture for low-light retreat, with the leader's teammate
    // already in an emergency. Neither actor receives an ascend command.
    caves.send('local g=TheWorld.cfcrew;local a,b=g.lin,g.man;local M=require("campfire_missions");local V=require("campfire_vitals");local p=TheWorld.cfLanding:GetPosition();local d=FindWalkableOffset(p,0,32,32,true,true);assert(d);a.inst.Transform:SetPosition((p+d):Get());b.inst.Transform:SetPosition((p+d):Get());local inv=a.inst.components.inventory;V.light(a.inst);for _,k in ipairs({"cutgrass","twigs","torch"}) do local n=V.count(a.inst,k);if n>0 then inv:ConsumeByName(k,n) end end;M.start(a,{goal="ancient",project=true});M.start(b,{goal="food",qty=3});b.job.emergency=true;b.inst.components.hunger:SetCurrent(45);require("campfire_journey").begin(g);TheSim:SetTimeScale(3);print("CF_TEST_LIGHT_LIMIT",a.inst.cf.torch,math.floor(math.sqrt(a.inst:GetDistanceSqToInst(TheWorld.cfLanding))))')
    await caves.wait('CF_TEST_LIGHT_LIMIT',12000,landing)
    await caves.wait('RETURN_SAFELY',27000,landing)
  }else caves.send('local g=TheWorld.cfcrew;local m=require("campfire_missions");m.start(g.lin,{goal="ascend",directed=true});TheSim:SetTimeScale(2)')
  const back=await caves.wait('PORTAL_READY',45000,landing)
  await cross(caves,master,back,session)
  if(process.env.CF_OTHER_EXIT==='1')assert(master.lines.slice(surface).some(l=>/CF_TEST_EXIT\s+cave_entrance_open\s+\d+\s+true/.test(l)),'expected a fresh exit opened by native cave migration')
  if(process.env.CF_CAVE_ABORT==='1'){
    await master.wait('BACK_SAFE',15000,surface)
    master.send('local g=TheWorld.cfcrew;print("CF_ALIVE_BOTH",not g.lin.inst.cf.down,not g.man.inst.cf.down,(g.tripDelay or 0)>GetTime(),g.shard)')
    const status=await master.wait('CF_ALIVE_BOTH',9000,surface)
    assert.match(status,/true\s+true\s+true\s+surface/)
    console.log('PASS cave safety',status)
  }else await master.wait('DONE\tlin\tascend',15000,surface)
  master.send('local g=TheWorld.cfcrew;local v=require("campfire_vitals");local b=v.bag(g.lin.inst);print("CF_TEST_PASSAGE",g.session,g.shard,v.count(g.man.inst,"pigskin"),b.pickaxe_uses,g.home~=nil)')
  const result=await master.wait('CF_TEST_PASSAGE',11000,surface)
  assert.match(result,/surface\s+3\s+\d+\s+true/)
  assert(Number(result.trim().split(/\s+/).at(-2))<33)
  console.log('PASS real portal pair and return',result)
}

export async function lighting(master,caves){
  // The camp and raw ingredients are fixtures. The sinkhole and the paired
  // exit come from this map, and the actual crew have to get there twice.
  master.send('local e0;for _,o in pairs(Ents) do local m=o.components.worldmigrator;if o.prefab=="cave_entrance" and m and m:IsLinked() then e0=o;break end end;assert(e0,"CF_TEST_FAIL no cave");local p=e0:GetPosition();local off=FindWalkableOffset(p,0,7,16,true,true);local o=TheWorld.cfanchor;o.Transform:SetPosition((p+off):Get());local P=require("campfire_party");local g=P.command(o,"lin");P.command(o,"stop");TheWorld.cfcrew=g;local lab=SpawnPrefab("researchlab2");lab.Transform:SetPosition((p+off):Get());require("campfire_survival").built(g.lin,"lab",lab);print("CF_LAMP_TASK",g.session)')
  const id=cleanToken(await master.wait('CF_LAMP_TASK'))
  master.send('local a=TheWorld.cfcrew.lin;for k,n in pairs({twigs=13,cutgrass=16,flint=5,carrot=5}) do local item=SpawnPrefab(k);item.components.stackable:SetStackSize(n);a.inst.components.inventory:GiveItem(item) end;a.paused=false;require("campfire_missions").start(a,{goal="lantern",directed=true});TheSim:SetTimeScale(3)')
  const ready=await master.wait('PORTAL_READY',55000)
  const landing=caves.lines.length
  await cross(master,caves,ready,id)
  caves.send('TheSim:SetTimeScale(3);local p=TheWorld.cfLanding:GetPosition();for n=1,3 do local d=FindWalkableOffset(p,n*1.2,5+n,24,true,true);if d then local f=SpawnPrefab("flower_cave_triple");f.Transform:SetPosition((p+d):Get()) end end')
  const back=await caves.wait('PORTAL_READY',60000,landing)
  assert(caves.lines.some(l=>/GATHER\s+lin\s+flower_cave/.test(l)))
  const done=master.lines.length
  await cross(caves,master,back,id)
  await master.wait('MADE\tlin\tlantern',34000,done)
  master.send('local a=TheWorld.cfcrew.lin;local v=require("campfire_vitals").bag(a.inst);print("CF_LAMP_FINISHED",v.lantern,v.lightbulb or 0,v.grass,v.twigs,TheWorld.cfcrew.shard)')
  const end=await master.wait('CF_LAMP_FINISHED',7500,done)
  assert(/CF_LAMP_FINISHED\s+1\s+\d+\s+\d+\s+\d+\s+surface/.test(end))
  console.log('PASS cave light',id,end)
}
const cleanToken=line=>line.trim().split(/\s+/).at(-1)
