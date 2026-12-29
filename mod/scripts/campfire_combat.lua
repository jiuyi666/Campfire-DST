-- The player picks a herd. Lock the actual wild individuals before going to get gear.
-- All damage, cooldowns, loot and equipment wear come from DST's own components.
local Vitals=require("campfire_vitals")
local Nav=require("campfire_navigation")
local Raid=require("campfire_raid")
local Activity=require("campfire_activity")
local Combat={}
local function valid(e) return e and e:IsValid() and not e:IsInLimbo() end
local function living(e) return valid(e) and e.components.health and not e.components.health:IsDead() end
local function own(e)
    local co=e.components
    return (co.follower and (co.follower.leader or co.follower:GetLeader())) or
        (co.rideable and (co.rideable:IsBeingRidden() or co.rideable:IsSaddled())) or e.hitchingspot or
        (co.hitchable and not co.hitchable.canbehitched) or e:HasTag("domesticated") or e:HasTag("baby") or
        (co.domesticatable and (co.domesticatable:IsDomesticated() or co.domesticatable:GetDomestication()>0 or co.domesticatable:GetObedience()>0))
end
function Combat.wild(e)
    return living(e) and e.prefab=="beefalo" and not own(e) and not e:HasTag("player") and not e:HasTag("burning")
end
local function cows(p,r)
    return TheSim:FindEntities(p.x,0,p.z,r,{"beefalo"},{"INLIMBO","FX","player","NOCLICK"})
end
local function origin(a) return a.owner:GetPosition() end
local function herd(e) return e.components.herdmember and e.components.herdmember:GetHerd() end
local function eligible(a,e)
    return Combat.wild(e) and (not a.claims[e] or a.claims[e]==a)
end
local function selectGroup(a,point,range)
    local first,d
    for _,e in ipairs(cows(point,range)) do
        if eligible(a,e) then
            local dist=point:DistSq(e:GetPosition())
            if not d or dist<d then first,d=e,dist end
        end
    end
    if not first then return end
    local g=herd(first)
    local list={first}
    for _,e in ipairs(cows(first:GetPosition(),24)) do
        if e~=first and eligible(a,e) and (g and herd(e)==g or (not g or not herd(e)) and e:IsNear(first,16)) then table.insert(list,e) end
    end
    return list
end
local function mark(a,j,group)
    local pos=group[1]:GetPosition()
    j.area={x=pos.x,z=pos.z}
    j.mark=a.group.session.."-"..a.key.."-"..tostring(group[1].GUID).."-"..math.floor(GetTime())
    if j.herdAll then j.target=#group end
    j.marked=#group
    a.marked=group
    for _,e in ipairs(group) do e.cf_huntMark=j.mark end
    print("[Campfire] HERD",a.key,#group,j.target)
end
function Combat.begin(a,j,request)
    j.kills=j.kills or 0
    j.placeAt=j.placeAt or request.placeAt or {x=origin(a).x,z=origin(a).z}
    if j.mark then return end
    if j.jointHerd and j.jointId then
        local mate=a.group[a.key=="lin" and "man" or "lin"]
        local team=mate and (mate.suspended and mate.suspended.job or mate.job)
        if team and team.jointId==j.jointId and team.mark then
            j.area=team.area j.mark=team.mark j.target=team.target j.kills=team.kills j.marked=team.marked
            a.marked=mate.marked
            return
        end
    end
    local near=selectGroup(a,Vector3(j.placeAt.x,0,j.placeAt.z),34)
    if not near and a.inst:IsNear(a.owner,28) then near=selectGroup(a,a.inst:GetPosition(),26) end
    if near then mark(a,j,near) end
end
local function getGroup(a,j)
    if not a.marked then
        a.marked={}
        for _,e in ipairs(cows(j.area,90)) do
            if e.cf_huntMark==j.mark then table.insert(a.marked,e) end
        end
    end
    return a.marked
end
local function enemyCount(inst,radius)
    local p=inst:GetPosition()
    local n,nearest,d=0
    for _,e in ipairs(TheSim:FindEntities(p.x,0,p.z,radius,{"_combat"},{"INLIMBO","FX","player","campfire_friend","NOCLICK"})) do
        if living(e) and e.components.combat.target==inst then
            n=n+1
            local delta=inst:GetDistanceSqToInst(e)
            if not d or delta<d then nearest,d=e,delta end
        end
    end
    return n,nearest
end
local function crowd(e,r)
    local n=0
    for _,v in ipairs(cows(e:GetPosition(),r)) do
        if e~=v and living(v) then n=n+1 end
    end
    return n
end
function Combat.describe(a,state)
    local j=a.job
    local p=a.inst:GetPosition()
    local h={seen=0,close=0,protected=0,pursuing=enemyCount(a.inst,17),kills=j and j.kills or 0}
    local function scan(point,r)
        for _,e in ipairs(cows(point,r)) do
            if Combat.wild(e) then
                h.seen=h.seen+1
                if e:IsNear(a.inst,12) then h.close=h.close+1 end
                local d=math.floor(math.sqrt(e:GetDistanceSqToInst(a.inst)))
                if not h.distance or d<h.distance then
                    h.distance=d
                    h.health=math.floor(e.components.health.currenthealth)
                end
            elseif living(e) and e~=a.prey then h.protected=h.protected+1 end
        end
    end
    if state.requested=="herd" then scan(origin(a),34) else scan(p,31) end
    if h.seen>0 or h.protected>0 or state.requested=="herd" or j and j.goal=="herd" then state.herd=h end
end
local function releaseBell(a)
    local item=a.bell
    a.bell=nil a.lure=nil
    if item and valid(a.prey) and a.prey.cf_escortBell==item then
        a.prey.cf_escortBell=nil
        a.prey.entity:SetCanSleep(true)
    end
    if item and item:IsValid() and item.GetBeefalo and item:GetBeefalo()==a.prey then
        item.components.useabletargeteditem:StopUsingItem()
        print("[Campfire] UNBELL",a.key)
    end
end
function Combat.release(a)
    Raid.endSession(a)
    releaseBell(a)
    if a.prey and a.claims[a.prey]==a then a.claims[a.prey]=nil end
    a.prey=nil a.duel=nil a.lure=nil a.stalk=nil a.researchPrey=nil
end
function Combat.cancel(a)
    Combat.release(a)
    local mate=a.group[a.key=="lin" and "man" or "lin"]
    local other=mate and (mate.suspended and mate.suspended.job or mate.job)
    local shared=other and other.jointId and a.job and a.job.jointId==other.jointId
    for _,e in ipairs(a.marked or {}) do
        if valid(e) and a.job and e.cf_huntMark==a.job.mark and not shared then e.cf_huntMark=nil end
    end
    a.marked=nil a.lootSpot=nil a.lootQueue=nil a.caution=nil a.healAt=nil
end
function Combat.save(a)
    if a.bell then
        releaseBell(a)
        a.stop(a)
        a.stalk=nil
    end
end
local function equipped(a)
    local inst=a.inst
    local gear=inst.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY)
    return gear and gear.components.armor and gear.components.armor:GetPercent() or 0
end
local function armed(a)
    local i=a.inst
    for _,k in ipairs({"sword_lunarplant","voidcloth_scythe","ruins_bat","nightsword","hambat","tentaclespike","spear"}) do
        local weapon=Vitals.usableGear(i,k)
        if weapon and weapon.components.weapon then return weapon end
    end
end
local function stage(a,s)
    if a.stage~=s then
        a.stage=s
        print("[Campfire] TACTICAL",a.key,s)
    end
end
-- Score the whole escape corridor, not just its far end. A pot or trunk right behind
-- the actor should force a side-step even when there is clear land beyond it.
local pathcaps={ignorewalls=false,ignorecreep=true,allowocean=false}
-- In the absence of portable light, a chase must not pull the survivor
-- into darkness. Move between two points of a real, burning fire's glow.
local function safetyFire(a)
    local i=a.inst
    if i.cf.torch>8 or not (TheWorld:HasTag("cave") or TheWorld.state.isnight and not TheWorld.state.isfullmoon) then return end
    local now=GetTime()
    if (a.fireScan or 0)<=now then
        a.fireScan=now+.4
        local p=a.warm
        local function burning(e)
            return valid(e) and (e.prefab=="firepit" or e.prefab=="campfire" or e.prefab=="coldfirepit" or e.prefab=="coldfire")
                and e.components.burnable and e.components.burnable:IsBurning() and e.components.fueled and not e.components.fueled:IsEmpty()
        end
        a.fireRefuge=not Vitals.canLight(i) and (burning(p) and i:IsNear(p,14) and p or
            FindEntity(i,8,burning,nil,{"INLIMBO","burnt"})) or nil
    end
    local pit=a.fireRefuge
    if valid(pit) and pit.components.burnable:IsBurning() and not pit.components.fueled:IsEmpty() and i:IsNear(pit,16) then return pit end
end
local function phantom(e)
    return e and (e.prefab=="crawlinghorror" or e.prefab=="terrorbeak" or e.prefab=="crawlingnightmare" or e.prefab=="nightmarebeak")
end
-- When the attacker stands between us and the light, the far side of
-- the pit is a bad retreat. Take a short step along its lit edge, avoiding
-- both the attack line and the real collision circles of nearby buildings.
local function lightFootwork(a,pit,enemy,other)
    local i,now=a.inst,GetTime()
    local p,c,q=i:GetPosition(),pit:GetPosition(),enemy:GetPosition()
    local urgent=enemy.sg and enemy.sg:HasStateTag("attack") and enemy.sg:GetTimeInState()<=16*FRAMES+.03
    if p:DistSq(c)>4.48^2 or (not urgent and (p:DistSq(c)>3.35^2 or Vitals.dark(i))) then return false end
    local shadow=phantom(enemy)
    local limit=urgent and 4.31 or shadow and 2.45 or 3.16
    local q2=other and other~=enemy and living(other) and other:GetPosition()
    local left=urgent and math.max(.06,16*FRAMES-enemy.sg:GetTimeInState()) or .37
    local step=a.litStep
    if step and step.untiltime>now and step.enemy==enemy and step.other==other and p:DistSq(step.goal)>.35^2 then
        i.components.locomotor:RunInDirection(i:GetAngleToPoint(step.goal:Get()))
        a.moving=step.goal
        return true
    end
    local obstacles=TheSim:FindEntities(c.x,0,c.z,5,nil,{"FX","INLIMBO","stump"},{"structure","tree","wall","blocker","MINE_workable"})
    local away=(i:GetAngleToPoint(q:Get())+180)*DEGREES
    local best,score=nil,-math.huge
    local here=math.sqrt(p:DistSq(q))
    for _,offset in ipairs({0,.39,-.39,.78,-.78,1.17,-1.17,1.56,-1.56,1.95,-1.95,2.34,-2.34}) do
        local dir=away+offset
        local dx,dz=math.cos(dir),-math.sin(dir)
        for _,stride in ipairs({3.2,2.4,1.65,1.04}) do
            local dest=Vector3(p.x+dx*stride,0,p.z+dz*stride)
            if c:DistSq(dest)<limit^2 and TheWorld.Map:IsPassableAtPoint(dest:Get()) and
                TheWorld.Pathfinder:IsClear(p.x,0,p.z,dest.x,0,dest.z,pathcaps) then
                local dt=math.min(stride,left*6.1)
                local x,z=p.x+dx*dt,p.z+dz*dt
                local gap=math.sqrt((x-q.x)^2+(z-q.z)^2)
                local value=(gap-here)*6+stride*.56+math.cos(offset)*2-math.sqrt(c:DistSq(dest))*.26
                if q2 then
                    local gap2=math.sqrt((x-q2.x)^2+(z-q2.z)^2)
                    value=value+math.min(gap,gap2)*3+math.min(4,gap2)*.9
                end
                for _,thing in ipairs(obstacles) do
                    local r=thing:GetPhysicsRadius(0)
                    if r>0 then
                        local o=thing:GetPosition()
                        local forward=(o.x-p.x)*dx+(o.z-p.z)*dz
                        if forward>0 then
                            local t=math.min(forward,stride)
                            if (p.x+dx*t-o.x)^2+(p.z+dz*t-o.z)^2<(r+.47)^2 then value=value-20 break end
                        end
                    end
                end
                if value>score then score,best=value,dest end
                if value>=0 then break end
            end
        end
    end
    if not best or score<0 then return false end
    a.litStep={untiltime=now+.14,goal=best,enemy=enemy,other=other}
    i.components.locomotor:RunInDirection(i:GetAngleToPoint(best:Get()))
    a.moving=best
    return true
end
local function fireStep(a,pit,enemy,dodge,other)
    local i=a.inst
    local center=pit:GetPosition()
    local dx,dz=0,0
    if living(enemy) then
        local p=enemy:GetPosition()
        dx,dz=p.x-center.x,p.z-center.z
    end
    local d=math.max(.15,math.sqrt(dx*dx+dz*dz))
    -- If our weapon is still recovering, avoid closing head-on with
    -- a shadow that is free to attack. Stay just inside the firelight.
    local back=not dodge and living(enemy) and phantom(enemy)
        and i.components.combat:GetCooldown()>.18 and enemy.components.combat:GetCooldown()<.42
    local reach=dodge and -2.1 or back and -1.62 or 1.42
    local goal=center+Vector3(dx/d*reach,0,dz/d*reach)
    if not TheWorld.Map:IsPassableAtPoint(goal.x,0,goal.z) then goal=center end
    local moved=dodge and living(enemy) and lightFootwork(a,pit,enemy,other)
    if not moved then
        a.litStep=nil
        if i:GetPosition():DistSq(goal)<.45^2 then a.stop(a)
        elseif i:IsNear(pit,4.8) and TheWorld.Pathfinder:IsClear(i:GetPosition().x,0,i:GetPosition().z,goal.x,0,goal.z,pathcaps) then
            i.components.locomotor:RunInDirection(i:GetAngleToPoint(goal:Get()))
            a.moving=goal
        else Nav.steer(a,goal) end
    end
    if (a.fireFightAt or 0)<GetTime() then
        print("[Campfire] HOLD_LIGHT",a.key,enemy and enemy.prefab or "-",math.floor(i:GetDistanceSqToInst(pit)^.5))
        a.fireFightAt=GetTime()+13
    end
end
local function flee(a,e,other)
    local refuge=safetyFire(a)
    if refuge and not a.bell then fireStep(a,refuge,e,true,other) return end
    local inst=a.inst
    local p=inst:GetPosition()
    local time=GetTime()
    local angle=(inst:GetAngleToPoint(e.Transform:GetWorldPosition())+180)*DEGREES
    local safe=a.caution and (a.group.shard=="caves" and a.group.entry or a.group.home)
    local toward=safe and math.atan2 and math.atan2(p.z-safe.z,safe.x-p.x)
    local steering=a.escape
    if steering and time-steering.time>.65 then steering=nil end
    local stuck=steering and time-steering.time>.19 and steering.start:DistSq(p)<.32
    local best,score=nil,-math.huge
    local swarm
    if a.caution and (e:HasTag("spider") or e.prefab=="spiderden") then
        local row=a.caution
        if not row.neighbors or (row.recheck or 0)<time then
            row.neighbors={}
            row.recheck=time+.22
            for _,o in ipairs(TheSim:FindEntities(p.x,0,p.z,12,{"spider"},{"INLIMBO","FX","companion","player"})) do
                if living(o) and o.components.combat and o.components.combat.target==inst then
                    table.insert(row.neighbors,o:GetPosition())
                end
            end
        end
        swarm=row.neighbors
    end
    local obstacles=TheSim:FindEntities(p.x,0,p.z,8,nil,{"FX","INLIMBO","stump"},{"structure","tree","wall","MINE_workable","blocker","multiplayer_portal"})
    for _,offset in ipairs({0,.42,-.42,.84,-.84,1.26,-1.26,1.67,-1.67,2.12,-2.12,2.66,-2.66,3.14}) do
        local heading=angle+offset
        local ux,uz=math.cos(heading),-math.sin(heading)
        local value=math.cos(offset)*6
        if toward and safe and (safe.x-p.x)^2+(safe.z-p.z)^2>32^2 then
            -- Break contact on a homeward arc. Never run through the enemy.
            local bias=math.cos(heading-toward)
            if math.cos(offset)>-.12 then value=value+bias*(inst:IsNear(e,5) and 3.5 or 7.5) end
        end
        if other and other~=e and living(other) and inst:IsNear(other,6) then
            local q=other:GetPosition()
            local before=math.sqrt((p.x-q.x)^2+(p.z-q.z)^2)
            local after=math.sqrt((p.x+2.5*ux-q.x)^2+(p.z+2.5*uz-q.z)^2)
            value=value+math.max(-2.5,math.min(2.5,after-before))*1.65
            if after<2.8 then value=value-9 end
        end
        if swarm and #swarm>=2 then
            local gap=13
            for _,q in ipairs(swarm) do
                local first=math.sqrt((p.x+1.45*ux-q.x)^2+(p.z+1.45*uz-q.z)^2)
                local nextDist=math.sqrt((p.x+4.7*ux-q.x)^2+(p.z+4.7*uz-q.z)^2)
                gap=math.min(gap,nextDist)
                if first<1.08 then value=value-7 end
            end
            value=value+gap*3
            if TheWorld.GroundCreep:OnCreep(p.x+5.4*ux,0,p.z+5.4*uz) then value=value-14 end
            if steering and not stuck then value=value+math.cos(heading-steering.dir)*5.7 end
        end
        if steering then
            local overlap=math.cos(heading-steering.dir)
            value=value+overlap*1.3
            if stuck and overlap>.6 then value=value-18 end
        end
        for _,len in ipairs({1.3,2.9,5.4}) do
            local nx,nz=p.x+len*ux,p.z+len*uz
            if not TheWorld.Map:IsPassableAtPoint(nx,0,nz) or not TheWorld.Pathfinder:IsClear(p.x,0,p.z,nx,0,nz,pathcaps) then
                value=value-(len<2 and 20 or len<4 and 10 or 3)
                break
            end
        end
        for _,o in ipairs(obstacles) do
            local op=o:GetPosition()
            local x,z=op.x-p.x,op.z-p.z
            local projection=x*ux+z*uz
            if projection>0 and projection<5 then
                local gap=math.abs(x*uz-z*ux)
                local radius=math.max(o:GetPhysicsRadius(0),o:HasTag("tree") and .45 or .7)+.53
                if gap<radius then value=value-(projection<2 and 24 or projection<3.5 and 9 or 2.5) end
            end
        end
        if value>score then best,score=heading,value end
    end
    if not steering or stuck or steering.start:DistSq(p)>1.5 then
        a.escape={dir=best,start=p,time=time}
    else steering.dir=best end
    inst.components.locomotor:RunInDirection(best/DEGREES)
    a.moving=e
end
Combat.dodge=flee
function Combat.keepLight(a,e)
    local pit=safetyFire(a)
    if not pit then return false end
    fireStep(a,pit,e,true)
    return true
end
-- During a pursuit a tool is preferable to running unarmed. Do not draw
-- from a commissioned stack or consume the lantern for damage.
local function sidearm(a)
    local blade=armed(a)
    if blade then return blade end
    local i=a.inst
    for _,k in ipairs({"goldenaxe","axe","goldenpickaxe","pickaxe","hammer","shovel"}) do
        local tool=Vitals.find(i,k)
        if tool and tool.components.weapon and tool.components.finiteuses and tool.components.finiteuses:GetUses()>0 and
            not (a.job and a.job.directed and a.job.goal==k and a.job.delivery) then
            if a.duel and a.duel.sidearm~=k then
                a.duel.sidearm=k
                print("[Campfire] SIDEARM",a.key,k,tool.components.finiteuses:GetUses())
            end
            return tool
        end
    end
end
-- Retreat is usually safer than fighting on a web. If the same wild
-- spider lands blows while the survivor is pinned, push back only while
-- it remains in reach. Never chase a fleeing animal or a player's follower.
local function breakPursuit(a,c,n,e)
    local i,now=a.inst,GetTime()
    if not living(e) or not e:HasTag("spider") or own(e) or e.components.combat.target~=i or
        a.action=="withdraw" or a.job and (a.job.goal=="withdraw" or a.job.method=="withdraw") then
        c.pushback=nil
        return false
    end
    local p=i:GetPosition()
    local recent=(a.hurtAt or -100)+3.7>=now and a.injury and string.find(a.injury,"spider",1,true)
    if not c.sampleAt or now-c.sampleAt>=1.3 then
        if c.sampleAt then
            local distance=p:DistSq(c.sample)
            c.pinned=distance<4.5^2 and recent
            if distance>6^2 then c.pushback=nil end
        end
        c.sampleAt=now c.sample=p
    end
    local target=c.pushback
    if target and (not living(target) or target.components.combat.target~=i or own(target) or not i:IsNear(target,3.4)
        or now>c.untilHit) then target=nil c.pushback=nil end
    if not target and recent and (c.pinned or n==1 and now-c.began>2.6) and i:IsNear(e,3.1) then
        target=e c.pushback=e c.untilHit=now+3.3
    end
    if not target or Vitals.dark(i) and not Vitals.light(i) then return false end
    local weapon=sidearm(a)
    local ours=i.components.combat
    if not weapon or not ours:CanTarget(target) then return false end
    if i.sg:HasStateTag("busy") then return true end
    if not ours:CanAttack(target) then
        if i:GetDistanceSqToInst(target)>ours:CalcAttackRangeSq(target) then return false end
        a.stop(a)
        return true
    end
    local prior=target.components.health.currenthealth
    local name=target.prefab
    a.stop(a)
    i:FacePoint(target.Transform:GetWorldPosition())
    ours:StartAttack()
    ours:DoAttack(target,weapon)
    if i:IsValid() and not i.cf.down then i.sg:GoToState("attack") end
    local remain=living(target) and target.components.health.currenthealth or 0
    if remain<prior then
        stage(a,"被追到身边了，先打退这只蜘蛛")
        print("[Campfire] WEB_COUNTER",a.key,name,math.floor(remain),n)
    end
    if remain<=0 then
        c.pushback=nil c.pinned=nil c.sampleAt=nil c.enemy=nil
        c.untiltime=now+.45
        a.escape=nil
        a.lootSpot={x=p.x,z=p.z,after=now+1.1,untiltime=now+8}
    end
    return true
end
function Combat.fallback(a,why)
    local enemy=a.prey
    Combat.release(a)
    a.caution={began=GetTime(),untiltime=GetTime()+8,enemy=enemy,reason=why}
    a.stop(a)
    a.inst.components.combat:DropTarget()
    a.problem=why a.event=why
    a.reviewAt=GetTime()+4
    a.mood="担心"
    stage(a,"先拉开距离")
    require("campfire_experience").note(a,"retreat",why,a.job and a.job.boss)
    print("[Campfire] RETREAT",a.key,why)
end
function Combat.evade(a)
    local c=a.caution
    if not c then return false end
    local n,enemy=enemyCount(a.inst,17)
    if not enemy and living(c.enemy) and a.inst:IsNear(c.enemy,10) then enemy=c.enemy end
    if enemy then
        local i=a.inst
        c.enemy=enemy
        if enemy:HasTag("spider") then
            Combat.changeArmor(a)
            if breakPursuit(a,c,n,enemy) then return true end
        else c.pushback=nil c.pinned=nil c.sampleAt=nil end
        if n>=2 and enemy:HasTag("spider") then
            c.enemy=enemy
            c.untiltime=GetTime()+1
            if not c.swarm then print("[Campfire] WEB_ESCAPE",a.key,n) c.swarm=true end
            if Vitals.dark(i) then Vitals.light(i) end
            Combat.changeArmor(a)
            if not i.sg:HasStateTag("busy") then flee(a,enemy) end
            return true
        end
        local refuge=safetyFire(a)
        if refuge and (not i:IsNear(refuge,2.55) or Vitals.dark(i)) then
            c.returning=GetTime()+1
            fireStep(a,refuge,enemy,true)
            return true
        end
        local elapsed=GetTime()-(c.began or GetTime())
        if Vitals.dark(i) then Vitals.light(i) end
        Combat.changeArmor(a)
        local away=i:GetDistanceSqToInst(enemy)
        local aim=a.group.shard=="caves" and a.group.entry or a.group.home
        if elapsed>4 and aim and away>35 and
            (elapsed>13 or i.cf.temperature<9 or i.cf.temperature>56 or i.components.health:GetPercent()<.5 or i.components.hunger.current<29) then
            local home=Vector3(aim.x,0,aim.z)
            local range=i:GetPosition():DistSq(home)
            if range>10^2 then
                c.returning=GetTime()+.75
                if (c.refugeAt or 0)<GetTime() then
                    c.refugeAt=GetTime()+12
                    print("[Campfire] ESCAPE_HOME",a.key,enemy.prefab,math.floor(math.sqrt(range)))
                end
                Nav.steer(a,Nav.home(a,home))
                if not phantom(enemy) or not sidearm(a) or i.cf.temperature<3 or i.components.health.currenthealth<=25 then return true end
            elseif not i:IsNear(enemy,10) then
                a.caution=nil a.stop(a)
                return false
            end
        end
        if not i.sg:HasStateTag("busy") and (i:GetDistanceSqToInst(enemy)>36 or n<2 and enemy.components.combat:GetCooldown()>1.25) then
            if i.components.health:GetPercent()<.68 and Vitals.recover(i,true) then return true end
            if i.components.hunger.current<21 and Vitals.eat(i) then return true end
        end
        -- A pursuing terrorbeak can outpace a straight retreat indefinitely.
        -- Recover our footing, then resume defending or harvesting the fuel.
        if elapsed>=1.2 and n<=2 and phantom(enemy) and sidearm(a) and
            i.components.health.currenthealth>(equipped(a)>0 and 24 or 53) and i.components.hunger.current>15 and
            i.cf.temperature>2 and i.cf.temperature<63 and (not Vitals.dark(i) or i.cf.torch>12) then
            a.caution=nil
            if a.blocked then a.blocked[enemy.GUID]=nil end
            a.stop(a)
            return false
        end
        c.untiltime=GetTime()+1.6
        flee(a,enemy)
        return true
    end
    if GetTime()<c.untiltime then a.stop(a) return true end
    a.stop(a)
    a.caution=nil
    return false
end
local function low(a)
    local inst=a.inst
    return inst.components.health:GetPercent()<.52 or inst.cf.spirit<13 and not inst.components.sanity:IsCrazy() or inst.components.hunger.current<(a.job and a.job.goal=="food" and 7 or 20) or
        inst.cf.temperature<4 or inst.cf.temperature>64 or Vitals.dark(inst) and inst.cf.torch<15
end
local function rest(a)
    local inst=a.inst
    local hp=inst.components.health
    if hp:GetPercent()<.63 then
        if Vitals.find(inst,"spidergland") then
            local item=Vitals.find(inst,"spidergland")
            local healer=item.components.healer
            if healer and healer:Heal(inst,inst) then inst.sg:GoToState("eat") return true end
        end
        local food=inst.components.inventory:FindItem(function(item)
            return Vitals.edible(item) and item.prefab~=inst.cf_orderFood and item.components.edible:GetHealth(inst)>0
        end)
        if food and Vitals.eat(inst,food) then return true end
        return false
    end
    return true
end
local function aliveWild(e)
    return living(e) and not own(e) and not e:HasTag("companion") and not e:HasTag("player") and not e:HasTag("epic")
end
local resourceTargets={spider=true,spiderden=true,spider_hider=true,spider_dropper=true,spider_warrior=true,spider_spitter=true,
    knight=true,bishop=true,rook=true,knight_nightmare=true,bishop_nightmare=true,rook_nightmare=true,tallbird=true,
    crawlingnightmare=true,crawlinghorror=true,nightmarebeak=true,terrorbeak=true}
local function available(a,e)
    if not living(e) then return false end
    if a.researchPrey==e then return resourceTargets[e.prefab] and not own(e) and not e:HasTag("bedazzled") end
    if a.job and a.job.goal=="herd" then return e.cf_huntMark==a.job.mark and Combat.wild(e) end
    return aliveWild(e) and (e.prefab=="spider" or e.prefab=="tallbird" or e.prefab=="frog" or e.prefab=="bat" or e.prefab=="koalefant_summer" or e.prefab=="koalefant_winter")
end
local function kill(a,e)
    local j=a.job or {}
    local p=e:GetPosition()
    local herd=j.goal=="herd" and e.prefab=="beefalo" and j.mark and e.cf_huntMark==j.mark
    if herd then
        j.kills=(j.kills or 0)+1
        j.done=j.kills
        if j.jointHerd and j.jointId then
            local mate=a.group[a.key=="lin" and "man" or "lin"]
            local ally=mate and (mate.suspended and mate.suspended.job or mate.job)
            if ally and ally.jointId==j.jointId then
                ally.kills=j.kills ally.done=j.kills
                mate.event="队友已解决一头野牛"
            end
        end
        a.result="已解决"..j.kills.."/"..j.target.."头野牛"
        a.event=a.result
        a.milestone="hunt"
        e.cf_huntMark=nil
        print("[Campfire] KILL",a.key,e.prefab,j.kills,j.target,math.floor(a.inst.components.health.currenthealth))
    else
        a.result="打倒了猎物，看看掉了什么"
        print("[Campfire] PREY",a.key,e.prefab)
    end
    if a.lootSpot and phantom(e) then
        a.lootQueue=a.lootQueue or {}
        if #a.lootQueue<4 then table.insert(a.lootQueue,a.lootSpot) end
    end
    a.lootSpot={x=p.x,z=p.z,after=GetTime()+1.5,untiltime=GetTime()+13,herd=herd}
    Combat.release(a)
    a.stop(a)
    a.inst.components.combat:DropTarget()
    a.reviewAt=GetTime()+4
    a.problem=nil
    a.lastMeat=nil
    j.attempts=0
    stage(a,"收拾战利品")
end
local lootItems={armorskeleton=true,skeletonhat=true,thurible=true,nightsword=true,armor_sanity=true,royal_jelly=true,hivehat=true,dragon_scales=true,deerclops_eyeball=true,bearger_fur=true,goose_feather=true,mooseegg=true,
    minotaurhorn=true,shroom_skin=true,spoiled_fish=true,shadowheart=true,fossil_piece=true,atrium_key=true,atrium_gate=true,greengem=true,yellowgem=true,orangegem=true,mandrake=true,
    gears=true,nightmarefuel=true,purplegem=true,redgem=true,bluegem=true,thulecite=true,thulecite_pieces=true,livinglog=true,meat=true,monstermeat=true,smallmeat=true,spidergland=true,beefalowool=true,horn=true,froglegs=true,batwing=true,silk=true}
function Combat.loot(a)
    local spot=a.lootSpot
    if not spot then return false end
    if a.seaBoat and a.inst:GetCurrentPlatform()==a.seaBoat then
        -- Land pathfinding cannot follow floating drops. Only take loot
        -- already within reach without taking even a step off the deck.
        local i=a.inst
        if GetTime()>=spot.after and GetTime()<spot.untiltime and not i.sg:HasStateTag("busy") then
            local p=i:GetPosition()
            for _,o in ipairs(TheSim:FindEntities(p.x,0,p.z,1.72,{"_inventoryitem"},{"INLIMBO","FX","NOCLICK"})) do
                if lootItems[o.prefab] and not o.cf_delivered and o.components.inventoryitem and not o.components.inventoryitem:IsHeld() and
                    i.components.inventory:CanAcceptCount(o,1)>0 and (p.x-spot.x)^2+(p.z-spot.z)^2<25 then
                    local k=o.prefab
                    local n=Vitals.count(i,k)
                    if ACTIONS.PICKUP.fn(BufferedAction(i,o,ACTIONS.PICKUP)) and Vitals.count(i,k)>n then
                        print("[Campfire] LOOT",a.key,k,Vitals.count(i,k)-n)
                        i.sg:GoToState("harvest")
                        return true
                    end
                end
            end
        end
        a.lootSpot=nil a.lootQueue=nil
        return false
    end
    local now=GetTime()
    if now<spot.after then return true end
    local inst=a.inst
    local best,d
    for _,e in ipairs(TheSim:FindEntities(spot.x,0,spot.z,spot.evolved and 8 or 5,{"_inventoryitem"},{"INLIMBO","NOCLICK","burning","fire"})) do
        local space=inst.components.inventory:GetNumSlots()-inst.components.inventory:NumItems()
        local guard=a.group.journey and a.group.journey.guardPrize
        local keySlot=guard and guard.owner==a.key and not guard.checked and GetTime()-guard.seenAt<35 and
            space<=1 and not Vitals.canStack(inst,e.prefab)
        if lootItems[e.prefab] and not keySlot and not e.cf_delivered and e.components.inventoryitem and not e.components.inventoryitem:IsHeld()
            and inst.components.inventory:CanAcceptCount(e,1)>0 then
            local score=inst:GetDistanceSqToInst(e)+(e.prefab=="beefalowool" and 140 or 0)
            if e.prefab=="shadowheart" or e.prefab=="atrium_key" then score=score-1200
            elseif e.prefab=="fossil_piece" or e.prefab=="thulecite" or e.prefab=="nightsword" then score=score-80 end
            if not d or score<d then best=e d=score end
        end
    end
    if not best or now>spot.untiltime then
        a.lootSpot=nil
        while a.lootQueue and #a.lootQueue>0 do
            local last=table.remove(a.lootQueue)
            if (last.x-inst:GetPosition().x)^2+(last.z-inst:GetPosition().z)^2<44*44 then
                last.untiltime=now+13
                a.lootSpot=last
                break
            end
        end
        a.stop(a)
        return a.lootSpot~=nil
    end
    if a.approach(a,best,1.8) then
        local key=best.prefab
        local n=Vitals.count(inst,key)
        if ACTIONS.PICKUP.fn(BufferedAction(inst,best,ACTIONS.PICKUP)) then
            print("[Campfire] LOOT",a.key,key,Vitals.count(inst,key)-n)
            inst.sg:GoToState("harvest")
        end
        a.stop(a)
    end
    return true
end
local function checkDanger(a)
    local now=GetTime()
    local du=a.duel
    if now>=(du.dangerAt or 0) then
        du.dangerAt=now+.3
        local n,closest=enemyCount(a.inst,15)
        du.pursuing=n
        du.second=closest~=a.prey and closest or nil
        du.crowded=a.prey.prefab=="beefalo" and crowd(a.prey,30)>0
    end
    if du.pursuing==2 and phantom(a.prey) and (not du.second or phantom(du.second))
        and equipped(a)>.24 and a.inst.components.health:GetPercent()>.68 then return false end
    return du.pursuing>1 or du.crowded
end
-- Shadow attacks land on frame 16. Their short recovery cannot use a
-- beefalo's long gap. Wait just outside actual reach and step straight
-- back into range after the swing, checking *both* attackers first.
-- Predict the hit frames of overlapping shadow attacks. When defending a
-- fire without a torch, pick a clear step that avoids the worst hit first,
-- then prefer an endpoint inside the steady glow. Movement is still native.
local function shadowDodge(a,pit,swings)
    local i=a.inst
    local p,c=i:GetPosition(),pit:GetPosition()
    local blockers=TheSim:FindEntities(c.x,0,c.z,6,nil,{"FX","INLIMBO","stump"},{"structure","tree","wall","blocker","MINE_workable"})
    local best,score
    local function consider(dx,dz,stride)
        local x,z=p.x+dx*stride,p.z+dz*stride
        local radius=math.sqrt((x-c.x)^2+(z-c.z)^2)
        if radius>4.32 then return end
        local worst,sum=1,0
        for _,s in ipairs(swings) do
            local travel=math.min(stride,s.travel)
            local tx,tz=p.x+dx*travel-s.x,p.z+dz*travel-s.z
            local gap=math.sqrt(tx*tx+tz*tz)-s.range
            worst=math.min(worst,gap)
            sum=sum+math.min(.35,gap)
        end
        local value=math.min(.29,worst)*8+math.min(worst,0)*16+sum*2.5
            -math.max(0,radius-2.37)*2.3-radius*.24-stride*.06
        if score and value<=score then return end
        if stride>0 then
            if not TheWorld.Map:IsPassableAtPoint(x,0,z) or not TheWorld.Pathfinder:IsClear(p.x,0,p.z,x,0,z,pathcaps) then return end
            for _,obj in ipairs(blockers) do
                local r=obj:GetPhysicsRadius(0)
                if r>0 then
                    local o=obj:GetPosition()
                    local along=math.min(stride,(o.x-p.x)*dx+(o.z-p.z)*dz)
                    if along>0 and (p.x+along*dx-o.x)^2+(p.z+along*dz-o.z)^2<(r+.43)^2 then return end
                end
            end
        end
        score=value
        best=stride>0 and Vector3(x,0,z) or false
    end
    consider(0,0,0)
    for n=0,23 do
        local angle=n*PI/12
        local dx,dz=math.cos(angle),math.sin(angle)
        for _,step in ipairs({3.3,2.5,1.75,1.15,.68}) do consider(dx,dz,step) end
    end
    if not score then return false end
    a.litStep=nil
    if best then
        i.components.locomotor:RunInDirection(i:GetAngleToPoint(best:Get()))
        a.moving=best
    else a.stop(a) end
    return true
end
local function shadowStep(a,now)
    local i,d,e=a.inst,a.duel,a.prey
    local ours=i.components.combat
    if i.sg:HasStateTag("busy") then return end
    local fire=safetyFire(a)
    if (d.nextShadowScan or 0)<=now then
        local p=i:GetPosition()
        d.nextShadowScan=now+(fire and .06 or .10)
        d.incoming={}
        for _,o in ipairs(TheSim:FindEntities(p.x,0,p.z,15,{"_combat"},{"INLIMBO","NOCLICK","FX","player","campfire_friend"})) do
            if o~=e and living(o) and o.components.combat.target==i and phantom(o) then table.insert(d.incoming,o) end
        end
    end
    local swings={}
    local first,soon,second,candidate,priority,hold
    local function consider(o)
        if not living(o) or not o.sg or not o.components.combat then return end
        local co=o.components.combat
        if co.target~=i and not i.components.sanity:IsCrazy() then return end
        local d2=i:GetDistanceSqToInst(o)
        local age=o.sg:GetTimeInState()
        local wind=o.sg:HasStateTag("attack") and age<=16*FRAMES+.025
        local targeted=co.target==i or o.sg.statemem and o.sg.statemem.target==i
        if wind and targeted then
            if fire and d2<7^2 then
                local pos=o:GetPosition()
                swings[#swings+1]={x=pos.x,z=pos.z,range=math.sqrt(co:CalcHitRangeSq(i))+.16,
                    travel=math.max(.12,(16*FRAMES-age-.03)*i.components.locomotor.runspeed)}
            end
            if d2<(math.sqrt(co:CalcHitRangeSq(i))+(fire and .32 or .48))^2 then
                if not first or age>soon then second=first first=o soon=age else second=second or o end
            elseif d2<36 then hold=true end
            return
        end
        if o.sg:HasStateTag("noattack") or o.sg:HasStateTag("hit") or o.sg:HasStateTag("teleporting") or
            o.components.health:IsInvincible() or not o.entity:IsVisible() or o.wantstodespawn then return end
        if o~=e and a.claims[o] and a.claims[o]~=a then return end
        local cd=co:GetCooldown()
        local can=ours:CanAttack(o)
        local score=(can and 90 or 0)+math.max(0,22-math.sqrt(d2)*3)+(1-o.components.health:GetPercent())*39+
            (o==e and 8 or 0)+(cd>.35 and 12 or 0)+(o.prefab=="terrorbeak" and 5 or 0)
        if not candidate or score>priority then candidate=o priority=score end
    end
    consider(e)
    for _,o in ipairs(d.incoming or {}) do if o~=e then consider(o) end end
    if first then
        d.baitStart=nil
        if not d.evading then d.evading=true d.dodges=d.dodges+1 end
        if not (fire and #swings>0 and shadowDodge(a,fire,swings)) then flee(a,first,second) end
        return
    end
    d.evading=nil
    if now-d.last>20 or not candidate and now-d.last>4 and (not i.components.sanity:IsCrazy() or e.wantstodespawn)
        or not i.components.sanity:IsCrazy() and not (candidate and candidate.components.combat.target==i) and not first then
        a.blocked[e.GUID]=now+2
        Combat.release(a) a.stop(a) a.knownAfter=0
        return
    end
    if fire and hold and i:IsNear(fire,2.45) then a.stop(a) return end
    if fire and (Vitals.dark(i) or not i:IsNear(fire,3.16)) then
        fireStep(a,fire,candidate or e,false)
        return
    end
    if hold or not candidate then a.stop(a) return end
    if candidate~=e then
        if a.claims[e]==a then a.claims[e]=nil end
        a.claims[candidate]=a a.prey=candidate a.researchPrey=candidate
        d.nextShadowScan=0
        e=candidate
    end
    local ready=ours:CanAttack(e)
    if ready then
        -- A hit on one shadow teleports that shadow, but does nothing to
        -- the other one's swing. Lure the second attack before committing
        -- the next ten frames to our own attack animation.
        local unsafe,dist
        for _,o in ipairs(d.incoming or {}) do
            if o~=e and living(o) and o.sg and o.components.combat and o.components.combat.target==i and
               not o.sg:HasStateTag("attack") and not o.sg:HasStateTag("hit") and
               not o.sg:HasStateTag("teleporting") and not o.sg:HasStateTag("noattack") and
               o.entity:IsVisible() and o.components.combat:GetCooldown()<.32 and not o.wantstodespawn then
                local sq=i:GetDistanceSqToInst(o)
                local reach=math.sqrt(o.components.combat:CalcAttackRangeSq(i))+(fire and 1.60 or .75)
                if sq<reach*reach and (not dist or sq<dist) then unsafe,dist=o,sq end
            end
        end
        if unsafe and now-d.last<2.6 and (not d.baitStart or now-d.baitStart<.65) then
            d.baitStart=d.baitStart or now
            if dist<(fire and 6 or 3) then flee(a,unsafe,e) else a.stop(a) end
            return
        end
        d.baitStart=nil
        local weapon=sidearm(a)
        if not weapon then return end
        a.stop(a)
        i:FacePoint(e.Transform:GetWorldPosition())
        local hp=e.components.health.currenthealth
        ours:StartAttack()
        ours:DoAttack(e,weapon)
        if i.cf.down then return end
        i.sg:GoToState("attack")
        if valid(e) and e.components.health.currenthealth<hp then
            d.hits=d.hits+1 d.last=now
            if d.hits==1 or e.components.health:IsDead() then
                print("[Campfire] DUEL",a.key,e.prefab,d.hits,d.dodges,math.ceil(e.components.health.currenthealth),math.floor(i.components.health.currenthealth))
            end
            if e.components.health:IsDead() then
                kill(a,e)
                a.lastsafe=nil
                a.enemy=nil
                a.hazard=nil
            end
        end
        return
    end
    local refuge=safetyFire(a)
    if refuge then fireStep(a,refuge,e,false) return end
    if i:GetDistanceSqToInst(e)>ours:CalcAttackRangeSq(e)*.84 then
        if i:IsNear(e,12) then i.components.locomotor:RunInDirection(i:GetAngleToPoint(e.Transform:GetWorldPosition())) a.moving=e
        else a.approach(a,e,2.2) end
    else a.stop(a) end
end
-- Run on a short clock only while committed to a duel. During a swing animation
-- respect the actor's own recovery time. Wait out the enemy's windup before closing.
function Combat.frame(a)
    if a.inst and a.inst:IsValid() and a.inst.sg and a.inst.sg:HasStateTag("devoured") then return end
    if (a.reachTorch or 0)>GetTime() then return end
    local inst,du,e=a.inst,a.duel,a.prey
    if a.caution and valid(inst) and not a.paused and not inst.cf.down and living(a.caution.enemy)
        and inst:IsNear(a.caution.enemy,13) and not inst.sg:HasStateTag("busy") then
        local hold=a.caution.pushback
        if hold and living(hold) and hold.components.combat.target==inst and GetTime()<a.caution.untilHit and
            inst:GetDistanceSqToInst(hold)<=inst.components.combat:CalcAttackRangeSq(hold) then return end
        if (a.caution.returning or 0)<GetTime() or inst:IsNear(a.caution.enemy,5.8) then flee(a,a.caution.enemy) end
        return
    end
    if not du or not valid(inst) or a.paused or inst.cf.down or not a.job and not du.defending then return end
    local now=GetTime()
    if du.boss then return Raid.frame(a,Combat) end
    if not available(a,e) then Combat.release(a) a.stop(a) return end
    if Combat.changeArmor(a) then return end
    if phantom(e) then
        local refuge=safetyFire(a)
        if refuge and not inst.sg:HasStateTag("busy") then
            if not inst:IsNear(refuge,4.59) or (a.darktime or 0)>2 then fireStep(a,refuge,e,false) return end
            if refuge.components.fueled:GetPercent()<.12 and require("campfire_hearth").fuel(a,refuge,true) and require("campfire_hearth").stoke(a,refuge,.17) then return end
        end
    end
    if phantom(e) and sidearm(a) and inst.components.health.currenthealth>(equipped(a)>0 and 24 or 53) and
        (inst.components.hunger.current>14 or safetyFire(a)) and inst.cf.temperature>2 and inst.cf.temperature<66 and
        (not Vitals.dark(inst) or safetyFire(a) or Vitals.light(inst)) then
        return shadowStep(a,now)
    end
    if low(a) or equipped(a)==0 or not armed(a) then return Combat.fallback(a,"先撤开，补给或补装备") end
    if not du.pointBlank and (du.reposition or 0)>now then
        if not inst.sg:HasStateTag("busy") and inst:IsNear(e,8) then flee(a,e) end
        return
    end
    if checkDanger(a) then return Combat.fallback(a,"有别的敌人靠近，重新拉开") end
    if living(du.second) and phantom(du.second) and du.second.sg and du.second.sg:HasStateTag("attack")
        and inst:IsNear(du.second,4.5) and not inst.sg:HasStateTag("busy") then
        flee(a,du.second)
        return
    end
    if now-du.last>12 then
        a.blocked[e.GUID]=now+(phantom(e) and 2 or 90)
        a.watching=nil
        return Combat.fallback(a,"这边不好走，得换个角度")
    end
    if inst.sg:HasStateTag("busy") then return end
    local their=e.components.combat
    local ours=inst.components.combat
    local d=inst:GetDistanceSqToInst(e)
    local wind=e.sg and e.sg:HasStateTag("attack")
    local cd=their:GetCooldown()
    local ready=ours:CanAttack(e)
    local aggro=their.target==inst
    local angle=inst:GetAngleToPoint(e.Transform:GetWorldPosition())
    local needDodge=not du.pointBlank and wind and (cd>their.min_attack_period-.72 or cd==0)
    if needDodge then
        if d<math.max(28,their:CalcHitRangeSq(inst)+12) then
            if not du.evading then du.dodges=du.dodges+1 du.evading=true end
            flee(a,e)
        else a.stop(a) end
        return
    end
    du.evading=nil
    if not du.pointBlank and aggro and cd>0 and cd<.65 and d<12.5 then flee(a,e) return end
    if ready and (du.pointBlank or not aggro or cd>.82 or not e.sg or phantom(e) and not wind and cd==0 and now-du.last>2.8) then
        local weapon=armed(a)
        if not weapon or not available(a,e) then return end
        a.stop(a)
        inst:FacePoint(e.Transform:GetWorldPosition())
        local prior=e.components.health.currenthealth
        ours:StartAttack()
        ours:DoAttack(e,weapon)
        inst.sg:GoToState("attack")
        if valid(e) and e.components.health.currenthealth<prior then
            du.hits=du.hits+1 du.last=now
            if e.prefab=="spiderden" and not e.components.health:IsDead() then
                Activity.watchWeb(a,e)
                local spider=FindEntity(inst,13,function(o)
                    return (o.prefab=="spider" or o.prefab=="spider_warrior") and living(o) and not own(o)
                end,{"_combat"},{"INLIMBO","companion","player"})
                if spider then
                    a.blocked[e.GUID]=now+9
                    a.knownAfter=0
                    Combat.release(a)
                    a.stop(a)
                    print("[Campfire] WEB_GUARD",a.key,spider.prefab)
                    return
                end
            end
            if du.hits%10==1 or e.components.health:IsDead() then
                print("[Campfire] DUEL",a.key,e.prefab,du.hits,du.dodges,math.ceil(e.components.health.currenthealth),math.floor(inst.components.health.currenthealth))
            end
            if e.components.health:IsDead() then return kill(a,e) end
        end
        return
    end
    local near=not du.pointBlank and aggro and cd<.7 and their:CalcAttackRangeSq(inst)*.91 or ours:CalcAttackRangeSq(e)*.97
    if d>near then
        if d>13*13 then a.approach(a,e,2.3) else inst.components.locomotor:RunInDirection(angle) a.moving=e end
    else a.stop(a) end
end
local function start(a,e,defending)
    a.prey=e
    a.claims[e]=a
    a.escape=nil
    a.duel={last=GetTime(),hits=0,dodges=0,defending=defending}
    -- The bishop's ranged attack continues following a straight retreat.
    -- Close the gap while armoured and use normal player melee timing,
    -- still checking actual range, cooldown and the swing animation.
    if e.prefab=="bishop" or e.prefab=="bishop_nightmare" then
        a.inst.components.combat:SetAttackPeriod(TUNING.WILSON_ATTACK_PERIOD or .4)
        a.rapid=true a.duel.pointBlank=true
    end
    a.problem=nil
    stage(a,e.prefab=="beefalo" and "等牛出招再还手" or "看准空当打猎")
    print("[Campfire] ENGAGE",a.key,e.prefab,math.floor(a.inst.components.health.currenthealth),math.ceil(equipped(a)*100))
    Combat.frame(a)
end
function Combat.changeArmor(a)
    local i=a.inst
    local inv=i.components.inventory
    local body=inv:GetEquippedItem(EQUIPSLOTS.BODY)
    if body and body:HasTag("heavy") and a.job and a.job.chess and not (a.hazard or a.caution or a.duel) then return false end
    local worn=equipped(a)
    local danger=a.caution or a.duel or a.hazard or i.components.health:GetPercent()<.68 or i.cf.spirit<i.cf.maxspirit*.36
    if worn>(danger and .32 or .21) or i.sg:HasStateTag("busy") and worn>0 then return false end
    local nextArmor,best=nil,worn
    for _,o in pairs(inv.itemslots) do
        local def=o.components.armor
        if def and o.components.equippable and o.components.equippable.equipslot==EQUIPSLOTS.BODY and
            def:GetPercent()>best and (worn==0 or def:GetPercent()>math.max(.35,worn+.15)) then nextArmor,best=o,def:GetPercent() end
    end
    if nextArmor and inv:Equip(nextArmor) then
        print("[Campfire] REARM",a.key,nextArmor.prefab,math.ceil(best*100))
        return true
    end
    return false
end
-- The same timing and native damage as a resource hunt, on an enemy that
-- has already targeted this companion. The original job is never replaced.
function Combat.intercept(a,e)
    local i=a.inst
    if not phantom(e) or not living(e) or not e.components.combat or e.components.combat.target~=i or
        not e:IsNear(i,12) or a.duel or a.bell or a.fishing or a.drops or a.request or
        a.action=="stay" or a.action=="escort" or (a.job and a.job.engaged) or
        not sidearm(a) or i.components.health.currenthealth<=(equipped(a)>0 and 24 or 53) or i.components.hunger.current<16 and not safetyFire(a) or
        i.cf.temperature<=3 or i.cf.temperature>=64 or not i.components.combat:IsValidTarget(e) then return false end
    Combat.changeArmor(a)
    if (a.blocked[e.GUID] or 0)>GetTime() then return false end
    if a.prey~=e then Combat.release(a) end
    a.stop(a)
    if a.job then a.action="mission" end
    a.researchPrey=e
    print("[Campfire] INTERCEPT",a.key,e.prefab,a.job and a.job.goal or "free")
    start(a,e,true)
    return true
end
local function prepare(a,ops,needBell)
    local inst=a.inst
    local helping=a.job and a.job.goal=="rescuecrew" and equipped(a)>.42 and inst.components.health.currenthealth>86
    if Combat.changeArmor(a) then return false end
    if low(a) or inst.components.health:GetPercent()<(helping and .52 or .63) then
        stage(a,"先恢复体力")
        if not rest(a) then
            a.problem="血量偏低，先找能回血的食物"
            if not a.healthAlert or a.healthAlert<GetTime() then
                a.notice="我这血量冲上去太悬了，先补点血。"
                a.healthAlert=GetTime()+75
            end
            if a.job and a.job.goal=="rescuecrew" and not a.job.directed and inst.components.health:GetPercent()<.55 then
                a.job.postpone=true a.watching=nil
            elseif not Vitals.recover(inst,true) then ops.food(a) end
        end
        return false
    end
    if not armed(a) or equipped(a)==0 or needBell and not Vitals.find(inst,"beef_bell") then
        if not ops.tech(a,1) then return false end
        if equipped(a)==0 and not ops.equipment(a,"armor") then return false end
        if not armed(a) and not ops.equipment(a,"spear") then return false end
        if needBell and not Vitals.find(inst,"beef_bell") and not ops.equipment(a,"bell") then return false end
        return false
    end
    return true
end
Combat.prepare=prepare
local function chooseExit(a,e)
    local base=e:GetPosition()
    local best,top
    local desired=a.searchHeading or 0
    for i=0,15 do
        local dir=desired+i*PI/8
        local dx,dz=math.cos(dir),-math.sin(dir)
        local score=0
        for k=1,15 do
            if not TheWorld.Map:IsPassableAtPoint(base.x+dx*k*3.6,0,base.z+dz*k*3.6) then score=score-220 break end
        end
        local pt=base+Vector3(dx*51,0,dz*51)
        local closest=80
        for _,o in ipairs(cows(pt,80)) do
            if e~=o and living(o) then closest=math.min(closest,math.sqrt(pt:DistSq(o:GetPosition()))) end
        end
        score=score+closest+5*math.cos(dir-desired)+math.min(24,math.sqrt(pt:DistSq(origin(a))))
        if not top or score>top then best,top=pt,score end
    end
    return top and top>0 and best
end
local function escortBell(e)
    if not valid(e) or not e.cf_escortBell then return end
    local bell=e.cf_escortBell
    if not bell:IsValid() or not bell.GetBeefalo or bell:GetBeefalo()~=e or not living(e) then
        e.cf_escortBell=nil
        e.entity:SetCanSleep(true)
        return
    end
    e:DoTaskInTime(1,escortBell)
end
local function lead(a,e)
    local inst=a.inst
    if not a.bell then
        stage(a,"靠近落单的野牛")
        if not a.approach(a,e,2.5) then return end
        local bell=Vitals.find(inst,"beef_bell")
        local exit=chooseExit(a,e)
        if not exit or not bell or not Combat.wild(e) or bell:GetBeefalo()~=nil then
            return Combat.fallback(a,"没找到能安全拉牛的位置")
        end
        a.stop(a)
        -- This actor has no player HUD. Link only a verified feral animal and skip the naming screen.
        if not bell.components.useabletargeteditem:StartUsingItem(e) then
            return Combat.fallback(a,"这头牛没跟来，换一个")
        end
        a.bell=bell
        -- Normal wild-area simulation excludes followers. The verified
        -- animal now follows our bell and must stay awake for this trip.
        e.cf_escortBell=bell
        Activity.escort(e,inst,bell)
        e:DoTaskInTime(1,escortBell)
        a.lure={p=exit,untiltime=GetTime()+49,origin=e:GetPosition(),check=GetTime()+6}
        print("[Campfire] LURE",a.key,e.GUID)
        inst.sg:GoToState("harvest")
        return
    end
    if not valid(e) or not a.bell:IsValid() or a.bell:GetBeefalo()~=e or GetTime()>a.lure.untiltime then
        if valid(e) then a.blocked[e.GUID]=GetTime()+90 end
        return Combat.fallback(a,"这次没拉开，换条路")
    end
    stage(a,"用牛铃带离牛群")
    if (a.lure.check or 0)<=GetTime() then
        local travel=math.floor(math.sqrt(a.lure.origin:DistSq(e:GetPosition())))
        print("[Campfire] LURE_DISTANCE",a.key,e.GUID,travel,math.floor(math.sqrt(inst:GetDistanceSqToInst(e))),e.sg and e.sg.currentstate.name or "-")
        if travel<2 and not inst:IsNear(e,14) then
            a.lure.returning=true
            a.lure.p=chooseExit(a,e) or a.lure.p
        end
        a.lure.check=GetTime()+6
        a.lure.origin=e:GetPosition()
    end
    if a.lure.returning then
        if not inst:IsNear(e,8) then a.approach(a,e,6) return end
        a.lure.returning=nil
    end
    if crowd(e,33)==0 and e:IsNear(inst,13) then
        releaseBell(a)
        a.stop(a)
        if available(a,e) then return start(a,e) end
        return Combat.release(a)
    end
    if inst:GetPosition():DistSq(a.lure.p)<6 then
        if inst:IsNear(e,12) then
            a.lure.p=chooseExit(a,e) or a.lure.p
        else a.stop(a) end
    elseif inst:IsNear(e,16) then
        Nav.steer(a,a.lure.p)
    else a.stop(a) end
end
local function approach(a,e)
    if a.prey~=e then
        Combat.release(a)
        a.stop(a)
        a.prey=e a.claims[e]=a
        a.stalk={d=math.huge,limit=GetTime()+16}
    end
    if not a.stalk then a.stalk={d=math.huge,limit=GetTime()+16} end
    local d=a.inst:GetDistanceSqToInst(e)
    if d<a.stalk.d-2 then a.stalk.d=d a.stalk.limit=GetTime()+17 end
    if GetTime()>a.stalk.limit then
        a.blocked[e.GUID]=GetTime()+60
        Combat.fallback(a,"绕路找别的角度")
        return false
    end
    if e.prefab=="beefalo" and (a.bell or crowd(e,32)>0) then lead(a,e) return true end
    stage(a,e.prefab=="beefalo" and "接近单独的野牛" or "跟上猎物")
    if a.inst:IsNear(e,8) then start(a,e)
    else a.approach(a,e,4) end
    return true
end
local function noTarget(a,text)
    a.problem=text
    stage(a,text)
    a.stop(a)
    if (a.lastHerdNotice or 0)<GetTime() then
        a.lastHerdNotice=GetTime()+65
        a.reviewAt=GetTime()+1
        a.notice=text
    end
    a.retry=GetTime()+4
end
function Combat.step(a,ops,complete)
    local j=a.job
    if Combat.loot(a) then return end
    if j.kills>=j.target then
        local line=(j.jointHerd and "我俩已解决" or "已解决")..j.kills.."/"..j.target.."头野牛"
        Combat.cancel(a)
        a.milestone="delivery"
        return complete(a,line)
    end
    if a.duel then return end
    if j.method=="withdraw" then
        j.method="prepare"
        return Combat.fallback(a,"先撤出来，等安全了再上")
    end
    if a.bell then
        if low(a) then return Combat.fallback(a,"体力不够，先撤") end
        return lead(a,a.prey)
    end
    if not j.mark then
        Combat.begin(a,j,{})
        if not j.mark then
            local p=Vector3(j.placeAt.x,0,j.placeAt.z)
            if a.inst:GetPosition():DistSq(p)>12*12 then
                stage(a,"去你说的地方看牛")
                return Nav.steer(a,p)
            end
            return noTarget(a,"你指的附近没看到无主野牛，带我靠近点吧。")
        end
    end
    local candidates=getGroup(a,j)
    local target,score
    for _,e in ipairs(candidates) do
        if eligible(a,e) and e.cf_huntMark==j.mark and (a.blocked[e.GUID] or 0)<GetTime() then
            local nearby=crowd(e,32)
            local value=math.sqrt(a.inst:GetDistanceSqToInst(e))+nearby*12+(nearby>0 and 40 or 0)
            if e==a.prey then value=value-200 end
            if e.components.health:GetPercent()<1 then value=value-50 end
            if j.method=="isolate" then value=value+nearby*12 end
            if not score or value<score then target,score=e,value end
        end
    end
    if not target and j.jointHerd then
        local mate=a.group[a.key=="lin" and "man" or "lin"]
        if mate and mate.prey and mate.job and mate.job.jointId==j.jointId then
            a.stage="守在侧面等队友脱战" a.stop(a)
            return
        end
    end
    if not target then return noTarget(a,"原来那群里已经没看到能安全动手的野牛了。") end
    if not prepare(a,ops,crowd(target,32)>0) then return end
    return approach(a,target)
end
local preyType={koalefant_summer="large",koalefant_winter="large",tallbird="large",spider="monster",frog="small",bat="small"}
local function safePrey(a,e,m)
    local kind=preyType[e.prefab]
    if not kind or not aliveWild(e) or a.claims[e] and a.claims[e]~=a or (a.blocked and a.blocked[e.GUID] or 0)>GetTime() then return false end
    if not Activity.running(e) then
        if not a.inst:IsNear(e,34) then return false end
        if a.inst:IsNear(e,21) then
            Activity.activate(e)
            if not Activity.running(e) then return false end
        end
    end
    if kind=="monster" and m.t.monster>0 or kind=="small" and m.need=="large" or kind~="small" and m.need=="small" then return false end
    if e.components.combat.target and e.components.combat.target~=a.inst then return false end
    if kind=="large" and a.inst.components.health:GetPercent()<.8 then return false end
    if e:HasTag("koalefant") and (e:HasTag("domesticated") or e.components.follower and e.components.follower:GetLeader() or e:HasTag("named") or a.group.home and ((a.group.home.x-e:GetPosition().x)^2+(a.group.home.z-e:GetPosition().z)^2)<17^2) then return false end
    local p=e:GetPosition()
    for _,other in ipairs(TheSim:FindEntities(p.x,0,p.z,e.prefab=="tallbird" and 12 or 9,nil,{"FX","INLIMBO","NOCLICK","player","campfire_friend"})) do
        if e~=other and (other.prefab=="spiderden" or other.prefab=="spiderhole" or other:HasTag("epic") or
            living(other) and (other.prefab==e.prefab or other:HasTag("monster"))) then return false end
    end
    return true
end
function Combat.opportunity(a)
    local p=a.inst:GetPosition()
    local m={need="anyMeat",t={monster=0}}
    local names={koalefant_summer="夏象",koalefant_winter="冬象",tallbird="高脚鸟",spider="落单蜘蛛",frog="离群青蛙",bat="蝙蝠"}
    for _,o in ipairs(TheSim:FindEntities(p.x,0,p.z,35,{"_combat"},{"INLIMBO","NOCLICK","player","campfire_friend","burning"})) do
        if safePrey(a,o,m) then return names[o.prefab],o end
    end
end
function Combat.findFood(a,m,ops)
    if a.duel or Combat.loot(a) then return true end
    if low(a) or a.inst.components.health:GetPercent()<.63 then return false end
    local e=a.prey or a.watching
    if not valid(e) or not safePrey(a,e,m) then
        if a.prey then Combat.release(a) end
        e=nil a.watching=nil
        local d
        local p=a.inst:GetPosition()
        for _,o in ipairs(TheSim:FindEntities(p.x,0,p.z,34,{"_combat"},{"INLIMBO","NOCLICK","player","campfire_friend","burning"})) do
            if safePrey(a,o,m) then
                local distance=math.sqrt(a.inst:GetDistanceSqToInst(o))+(o.prefab=="tallbird" and 18 or 0)
                if not d or distance<d then e=o d=distance end
            end
        end
    end
    if not e then return false end
    a.watching=e
    if not prepare(a,ops,false) then return true end
    a.watching=nil
    return approach(a,e)
end
function Combat.harvest(a,e,ops)
    if not resourceTargets[e.prefab] or not living(e) or own(e) or e:HasTag("bedazzled") then return false end
    if a.duel or Combat.loot(a) then return false end
    if not prepare(a,ops,false) then return false end
    if not Activity.running(e) and a.inst:IsNear(e,5) then
        a.blocked[e.GUID]=GetTime()+100
        a.problem="目标还不在活动范围里，换个位置"
        a.knownAfter=0
        Combat.release(a)
        return false
    end
    if a.prey~=e then
        Combat.release(a)
        a.stop(a)
        a.prey=e a.claims[e]=a
    end
    a.researchPrey=e
    approach(a,e)
    return false
end
return Combat
