// The server runs the game's own idle survivor. It has no login, input,
// starter inventory grants, immunity, hunger override or model of its own.
import assert from 'node:assert/strict'
export async function spawnObserver(world) {
  const offset=world.lines.length
  world.send('local old=TheWorld.cfanchor;local p=old:GetPosition();old:Remove();local o=SpawnPrefab("wilson");o.persists=false;o.entity:SetCanSleep(false);o.Transform:SetPosition(p:Get());TheWorld.cfanchor=o;o:DoTaskInTime(.4,function(o) print("CF_OBSERVER",o.prefab,o:HasTag("player"),o.components.campfirebond~=nil,#AllPlayers,o:IsAsleep()) end)')
  const row=await world.wait('CF_OBSERVER',14000,offset)
  assert.match(row,/wilson\s+true\s+true\s+1\s+false/)
  console.log('PASS observed natural player lifecycle',world.shard)
}
export async function moveObserver(source,dest){
  const start=source.lines.length,entry=dest.lines.length
  source.send('local owner=TheWorld.cfanchor;assert(owner and owner.isplayer,"CF_TEST_FAIL no observer");local t=owner:GetSaveRecord();local packet={record=t,ghost=owner:HasTag("playerghost"),hp=owner.components.health.currenthealth};local encoded=json.encode(packet);local hex=string.gsub(encoded,".",function(c)return string.format("%02x",string.byte(c))end);for i=1,#hex,300 do print("CF_WITNESS_RECORD",string.sub(hex,i,i+299)) end;owner:Remove();TheWorld.cfanchor=nil;print("CF_WITNESS_OUT",#encoded)')
  const last=await source.wait('CF_WITNESS_OUT',22000,start)
  const bytes=Buffer.from(source.lines.slice(start).filter(l=>l.includes('CF_WITNESS_RECORD')).map(l=>l.split('CF_WITNESS_RECORD')[1].trim()).join(''),'hex')
  assert.equal(bytes.length,Number(last.trim().split(/\s+/).at(-1)))
  const check=JSON.parse(bytes.toString('utf8'))
  assert.equal(check.record.prefab,'wilson')
  assert(!check.record.data?.campfirebond,'队伍必须单独迁移，不能在观察角色中再复制一次')
  dest.send('TheWorld.cfObserverPacket={}')
  for(let i=0;i<bytes.length;i+=360){
    const message=[...bytes.subarray(i,i+360)].map(n=>'\\'+String(n).padStart(3,'0')).join('')
    dest.send('table.insert(TheWorld.cfObserverPacket,"'+message+'")')
  }
  dest.send('local p=json.decode(table.concat(TheWorld.cfObserverPacket));TheWorld.cfObserverPacket=nil;local old=TheWorld.cfanchor;if old and old:IsValid() then old:Remove() end;local s=TheWorld.cfLanding:GetPosition();p.record.x=s.x;p.record.z=s.z;local o=SpawnSaveRecord(p.record);o.persists=false;o.entity:SetCanSleep(false);o.Transform:SetPosition(s:Get());TheWorld.cfanchor=o;o:DoTaskInTime(.2,function(i)print("CF_WITNESS_IN",i.prefab,i:HasTag("playerghost")==p.ghost,math.abs(i.components.health.currenthealth-p.hp)<3,#AllPlayers,i:IsAsleep()) end)')
  const ok=await dest.wait('CF_WITNESS_IN',24000,entry)
  assert.match(ok,/wilson\s+true\s+true\s+1\s+false/)
  console.log('PASS observer migration',source.shard,dest.shard,check.ghost?'ghost':'alive')
}
