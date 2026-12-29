-- One visible stretch of shoreline at a time. Only boats launched by this
-- party are steered. Both hops and strokes go through the game's components.
local V=require("campfire_vitals")
local Nav=require("campfire_navigation")
local Sea={}
local function valid(e)return e and e:IsValid() and not e:IsInLimbo() end
local function pt(x,z)return Vector3(x,0,z) end
local function sq(p,q)return (p.x-q.x)^2+(p.z-q.z)^2 end
local function vec(p)return pt(p.x,p.z) end
local function paper(p)return {x=p.x,z=p.z} end
local function unit(p,q)
    local d=math.sqrt(sq(p,q))
    if d<.01 then return 0,0,d end
    return (q.x-p.x)/d,(q.z-p.z)/d,d
end
local function dry(x,z)
    return TheWorld.Map:IsAboveGroundAtPoint(x,0,z,false,false) and not TheWorld.Map:IsOceanAtPoint(x,0,z)
end
local function water(x,z)
    return TheWorld.Map:IsOceanAtPoint(x,0,z) and not TheWorld.Map:GetPlatformAtPoint(x,z)
end
local function note(a,t)
    a.stage=t
end
-- deck walks start either from the combat clock or the slower job
-- clock. Brake between decisions so the same movement cannot run past
-- a moving rail. Never move the actor by changing its coordinates.
local function deckWalk(a,b,point,lock)
    local i=a.inst
    local delta=point-b:GetPosition()
    local radius=b.components.walkableplatform.platform_radius
    local command={}
    a.deckWalk=command
    local deadline=GetTime()+.4
    local function walk(o)
        if a.deckWalk~=command or not valid(o) or not valid(b) or o:GetCurrentPlatform()~=b or
            o.sg:HasStateTag("busy") or o.sg:HasStateTag("jumping") or o.components.locomotor.hopping or
            a.paused or o.cf.down then return end
        local here,p=o:GetPosition(),b:GetPosition()
        local dest=p+delta
        local x,z,d=unit(here,dest)
        local after=here+pt(x,z)*math.max(.26,o.components.locomotor:GetRunSpeed()*FRAMES*1.45)
        if GetTime()>=deadline or d<.24 or sq(after,p)>(radius-.38)^2 and sq(after,p)>=sq(here,p) or
            TheWorld.Map:GetPlatformAtPoint(after.x,after.z)~=b then
            a.deckWalk=nil
            o.components.locomotor:Stop()
            a.moving=nil
            return
        end
        o.components.locomotor:SetAllowPlatformHopping(false)
        o.components.locomotor:RunInDirection(o:GetAngleToPoint(dest:Get()))
        a.moving=lock
        o:DoTaskInTime(FRAMES,walk)
    end
    walk(i)
end
local function setBack(a,v,t)
    if v.back then return end
    v.back=true
    a.event=t
    v.attempts=0
    print("[Campfire] SEA_HOME",a.key,t)
end
function Sea.observe(a)
    local i,g=a.inst,a.group
    if not TheWorld.has_ocean or g.shard~="surface" or i:GetCurrentPlatform() then return end
    local p=i:GetPosition()
    if a.shorePos and sq(p,a.shorePos)<10^2 and (a.shoreAfter or 0)>GetTime() then return end
    a.shorePos=paper(p) a.shoreAfter=GetTime()+11
    for n=0,23 do
        local dx,dz=math.cos(n*PI/12),math.sin(n*PI/12)
        if water(p.x+dx*14,p.z+dz*14) and water(p.x+dx*22,p.z+dz*22) then
            g.shore=g.shore or {}
            local best
            for r=1,13,1 do
                local x,z=p.x+dx*r,p.z+dz*r
                if not dry(x,z) then break end
                best={x=x,z=z}
            end
            if best then
                local id=math.floor(best.x/30)..":"..math.floor(best.z/30)
                local old=g.shore[id]
                best.time=GetTime()
                best.retry=old and old.retry
                g.shore[id]=best
            end
        end
    end
end
local function shore(a)
    local p=a.inst:GetPosition()
    local best,score
    for _,s in pairs(a.group.shore or {}) do
        local d=sq(p,s)
        if (s.retry or 0)<=GetTime() and d<530^2 and (not score or d<score) then best=s score=d end
    end
    return best
end
local function kit(a,key,ops,R)
    local i=a.inst
    local found=V.find(i,key)
    if not found and key=="oar" then
        local h=i.components.inventory:GetEquippedItem(EQUIPSLOTS.HANDS)
        if h and h.components.oar then found=h end
    end
    if found then return found end
    if not ops.supply(a,key) then return end
    if not R.room(a,1,{log=true,cutgrass=true,twigs=true}) then return end
    local built=V.make(i,key)
    if built and built.components.inventoryitem.owner==i then
        print("[Campfire] SEA_MADE",a.key,key)
        i.sg:GoToState("build")
        a.stop(a)
    end
end
-- A fast shore survey can use a grass raft. A prolonged fight calls for
-- a reusable wooden boat built at a Think Tank with the actual recipe.
local function warship(a,ops,R)
    local i=a.inst
    local kit=V.find(i,"boat_item")
    if kit then return kit end
    local S=require("campfire_survival")
    local C=require("campfire_craft")
    local station=S.inspect(a.group).charts
    local known=i.cf.learned and i.cf.learned.boat_item
    if not known and not valid(station) then
        R.construct(a,"charts",ops)
        return
    end
    local needed=0
    for _,part in ipairs(AllRecipes.boat_item.ingredients) do
        if part.type=="boards" then needed=part.amount end
    end
    if needed>0 and V.count(i,"boards")<needed then
        if ops.fromCamp(a,"boards",needed) then return end
        R.construct(a,"boards",ops,true)
        return
    end
    if not ops.supply(a,"boat_item") then return end
    if not known and not S.arrive(a,"hull") then return end
    if not C.possible(i,"hull") and not R.room(a,1,{boards=true,log=true}) then return end
    note(a,"做木船套装，备好回程的桨")
    if C.execute(a,"hull",true) and V.find(i,"boat_item") then
        print("[Campfire] SEA_MADE",a.key,"boat_item")
    end
end
local function berth(a,item)
    local i=a.inst
    local p=i:GetPosition()
    local best,top
    for n=0,31 do
        local theta=n*PI/16
        local x,z=math.cos(theta),math.sin(theta)
        for _,r in ipairs({4.25,4.75,5.25,5.75,6.25,6.75,7.15}) do
            local q=p+pt(r*x,r*z)
            if item.components.deployable:CanDeploy(q,nil,i) then
                local clear=0
                for k=4,24,2 do
                    if not water(q.x+x*k,q.z+z*k) or not water(q.x+x*k-z*3,q.z+z*k+x*3)
                        or not water(q.x+x*k+z*3,q.z+z*k-x*3) then break end
                    clear=k
                end
                local score=clear-r*.7
                if clear>=14 and (not top or score>top) then best={pos=q,dx=x,dz=z,range=clear} top=score end
                break
            end
        end
    end
    return best
end
local function hop(a,b,goal)
    local i=a.inst
    local loc=i.components.locomotor
    if loc.hopping or i.sg:HasStateTag("jumping") then return true end
    local old=i:GetCurrentPlatform()
    if old==b then return false end
    loc:SetAllowPlatformHopping(true)
    local p=i:GetPosition()
    local target=b and b:GetPosition() or vec(goal)
    local x,z,d=unit(p,target)
    local reach=loc:GetHopDistance()
    -- Only commit to the hop when a real dry landing is within the
    -- locomotor's reach, including after the hull has drifted sideways.
    if old and not b and d<=reach-.2 and dry(target.x,target.z) and
        sq(p,old:GetPosition())>1.7^2 and
        TheWorld.Pathfinder:IsClear(p.x,0,p.z,target.x,0,target.z,{ignorewalls=false,ignorecreep=true,allowocean=true}) then
        a.stop(a)
        loc:StartHopping(target.x,target.z,nil)
        print("[Campfire] SEA_HOP",a.key,"off",math.floor(d*10))
        return true
    end
    for _,angle in ipairs({0,.16,-.16,.35,-.35,.56,-.56}) do
        local ux,uz=x*math.cos(angle)-z*math.sin(angle),z*math.cos(angle)+x*math.sin(angle)
        local ok,px,pz,found,blocked=loc:ScanForPlatform(old,p.x+ux*reach,p.z+uz*reach,reach)
        if ok and not blocked and found==b and (b or dry(px,pz)) and
            (p.x-px)^2+(p.z-pz)^2<=(reach+1)^2 then
            a.stop(a)
            loc:StartHopping(px,pz,found)
            print("[Campfire] SEA_HOP",a.key,b and "on" or "off",math.floor(math.sqrt((p.x-px)^2+(p.z-pz)^2)*10))
            return true
        end
    end
    -- A scan only succeeds at a physical edge. Walk the last distance
    -- toward the chosen landing, letting the native locomotor hop when ready.
    if b and b.components.walkableplatform then
        local radius=b.components.walkableplatform.platform_radius
        local dest=target-pt(x,z)*(radius-.95)
        if d>radius and sq(p,dest)<(reach-.08)^2 and
            TheWorld.Map:GetPlatformAtPoint(dest.x,dest.z)==b and
            TheWorld.Pathfinder:IsClear(p.x,0,p.z,dest.x,0,dest.z,{ignorewalls=false,ignorecreep=true,allowocean=true}) then
            a.stop(a)
            loc:StartHopping(dest.x,dest.z,b)
            print("[Campfire] SEA_HOP",a.key,"on",math.floor(math.sqrt(sq(p,dest))*10))
            return true
        end
    end
    if b and sq(p,target)<(reach+3)^2 then
        loc:RunInDirection(i:GetAngleToPoint(target:Get()))
        a.moving=target
        return true
    end
    return false
end
-- The launch point can be blocked, or too far from the edge after
-- drifting. Inspect the actual shore within one normal jump of the actor.
local function landing(a,boat,dock)
    local i=a.inst
    local p=i:GetPosition()
    local center=boat:GetPosition()
    if sq(p,center)<1.6^2 then return false end
    local loco=i.components.locomotor
    local reach=loco:GetHopDistance()-.22
    local dir=i:GetAngleToPoint(dock.x,0,dock.z)*DEGREES
    local caps={ignorewalls=false,ignorecreep=true,allowocean=true}
    local best,score
    for n=0,20 do
        local angle=dir+math.ceil(n/2)*(n%2==0 and -1 or 1)*PI/18
        for r=reach,2.2,-.55 do
            local q=p+pt(r*math.cos(angle),-r*math.sin(angle))
            local d=sq(q,dock)
            if d<14^2 and (not score or d<score) and dry(q.x,q.z) and not TheWorld.Map:GetPlatformAtPoint(q.x,q.z)
                and TheWorld.Map:IsPassableAtPoint(q:Get()) and not TheWorld.Map:IsGroundTargetBlocked(q) and
                TheWorld.Pathfinder:IsClear(p.x,0,p.z,q.x,0,q.z,caps) and
                (d<1 or TheWorld.Pathfinder:IsClear(q.x,0,q.z,dock.x,0,dock.z,{ignorewalls=false,ignorecreep=true,allowocean=false})) then
                best=q score=d
            end
        end
    end
    if not best then return false end
    a.stop(a)
    loco:SetAllowPlatformHopping(true)
    loco:StartHopping(best.x,best.z,nil)
    print("[Campfire] SEA_BEACH",a.key,math.floor(math.sqrt(score)*10),math.floor(math.sqrt(sq(p,best))*10))
    return true
end
local function oarOut(i)
    local inv=i.components.inventory
    local held=inv:GetEquippedItem(EQUIPSLOTS.HANDS)
    if held and held.components.oar then return held end
    local oar=V.find(i,"oar") or V.find(i,"oar_driftwood")
    if oar and inv:Equip(oar) then return oar end
end
local function stowOar(i)
    local inv=i.components.inventory
    local held=inv:GetEquippedItem(EQUIPSLOTS.HANDS)
    if held and held.components.oar and not inv:IsFull() then
        local item=inv:Unequip(EQUIPSLOTS.HANDS)
        if item then inv:GiveItem(item,nil,i:GetPosition()) end
    end
end
local function stroke(a,b,dest)
    local i=a.inst
    if i:GetCurrentPlatform()~=b or i.sg:HasStateTag("busy") or (a.nextRow or 0)>GetTime() then return false end
    local oar=oarOut(i)
    if not oar then a.problem="得备一支船桨" return false end
    local pos=b:GetPosition()
    local dirX,dirZ,d=unit(pos,dest)
    local phys=b.components.boatphysics
    local speed=phys:GetMoveDirection()
    local forward=speed.x*dirX+speed.z*dirZ
    local crossX,crossZ=speed.x-dirX*forward,speed.z-dirZ*forward
    if d<5 and forward>.8 or forward>1.88 then
        if d>=5 then return false end
        dirX,dirZ=-dirX,-dirZ
    end
    local p=i:GetPosition()
    local target=p+pt(dirX-crossX*2.7,dirZ-crossZ*2.7)*5
    i:FacePoint(target:Get())
    local uses=oar.components.finiteuses
    local before=uses and uses:GetUses()
    if ACTIONS.ROW.fn(BufferedAction(i,nil,ACTIONS.ROW,oar,target)) then
        if oar:IsValid() and before and uses:GetUses()==before then uses:Use(1) end
        a.nextRow=GetTime()+1.07
        i.sg:GoToState("row")
        local v=a.job.voyage
        v.strokes=(v.strokes or 0)+1
        if v.strokes%10==1 then
            print("[Campfire] SEA_ROW",a.key,v.strokes,math.floor(phys:GetVelocity()*100),math.floor(d),before)
        end
        return true
    end
    return false
end
-- Probe only the water and hazards immediately visible from the raft.
-- Keep the route itself for the return rather than cutting through a cape.
local function corridor(b,x,z,distance)
    local p=b:GetPosition()
    local radius=math.max(3.25,b.components.walkableplatform.platform_radius+.25)
    local limit=distance
    for step=4,distance,2 do
        for _,side in ipairs({-radius,0,radius}) do
            local u,v=p.x+step*x-side*z,p.z+step*z+side*x
            if not water(u,v) and TheWorld.Map:GetPlatformAtPoint(u,v)~=b then limit=math.min(limit,step-2) end
        end
        if limit<step then break end
    end
    for _,o in ipairs(TheSim:FindEntities(p.x,0,p.z,distance+4,nil,{"INLIMBO","FX","DECOR","player","campfire_friend","kelp"})) do
        if o~=b and o.Physics and o.Physics:IsActive() and not o.entity:GetParent() and not o:GetCurrentPlatform() and
            (o:HasTag("blocker") or o:HasTag("walkableplatform") or o:HasTag("oceanfishable") or o:HasTag("seastack") or
             o:HasTag("iceberg") or o:HasTag("oceantrawler") or o:HasTag("rock")) then
            local q=o:GetPosition()
            local dx,dz=q.x-p.x,q.z-p.z
            local range=dx*x+dz*z
            if range>0 and math.abs(dx*z-dz*x)<radius+o:GetPhysicsRadius(.5) then
                limit=math.min(limit,range-radius-o:GetPhysicsRadius(.5))
            end
        end
    end
    return limit
end
local function nextLeg(a,b,v)
    local p=b:GetPosition()
    local x,z=unit(v.dock,v.launch)
    local best,grade
    for _,turn in ipairs({0,.33,-.33,.65,-.65,1,-1,1.35,-1.35}) do
        local dx,dz=x*math.cos(turn)-z*math.sin(turn),z*math.cos(turn)+x*math.sin(turn)
        local reachable=corridor(b,dx,dz,26)
        if reachable>12 then
            local d=math.min(19,reachable-4)
            local q=p+pt(dx*d,dz*d)
            local score=d+10*math.cos(turn)
            if not grade or score>grade then grade=score best=q end
        end
    end
    if not best then return false end
    v.trail=v.trail or {}
    v.trail[#v.trail+1]=paper(p)
    v.goal=paper(best)
    return true
end
local function hasPassenger(b)
    for _,player in ipairs(AllPlayers) do
        if player:GetCurrentPlatform()==b and not player:HasTag("playerghost") then return true end
    end
    return false
end
-- Fighting on a small raft requires an actual paddle stroke for each
-- approach. Never let the land pathfinder run after a flying target.
function Sea.steerInFight(a,foe)
    local i,j=a.inst,a.job
    local v=j and j.voyage
    local b=i:GetCurrentPlatform()
    if not v or not b or b~=a.seaBoat or b.cf_sailing~=a.group.session or hasPassenger(b) or not valid(foe) then return false end
    local p,q=b:GetPosition(),foe:GetPosition()
    local dx,dz,range=unit(p,q)
    local radius=b.components.walkableplatform.platform_radius or 3
    local edge=math.max(.55,radius-(b.prefab=="boat" and .53 or .88))
    local point=p+pt(dx,dz)*math.min(edge,math.max(0,range-1.5))
    local here=i:GetPosition()
    local crab=foe.prefab=="crabking"
    local reach=crab and foe:GetPhysicsRadius(1.7)+1.83 or math.sqrt(i.components.combat:CalcAttackRangeSq(foe))
    local separation=math.sqrt(sq(q,here))
    local speed=b.components.boatphysics:GetMoveDirection()
    local drift=speed.x*dx+speed.z*dz
    -- Don't spend the whole interval between two swings rowing. Move
    -- closer to the rail first, then compensate only for real separation.
    if sq(here,point)>.19^2 then
        deckWalk(a,b,point,foe)
    else a.deckWalk=nil a.stop(a) end
    if separation<=reach-.08 or separation<=reach+.04 and drift>=0 then return true end
    if sq(here,point)>.8^2 and range<edge+reach+.5 then return true end
    if drift>.05 and range-edge-reach<drift*.84 then return true end
    if (a.nextRow or 0)<=GetTime() and range>edge+reach-.31 and not TheWorld.Map:IsVisualGroundAtPoint(q:Get()) then
        local look=math.min(16,math.max(6,range))
        if crab and range<13 and TheWorld.Map:IsOceanAtPoint(p.x+dx*4.35,0,p.z+dz*4.35) or
            corridor(b,dx,dz,look)>math.min(4.8,range-1.8) then
            stroke(a,b,q)
        else
            local best,grade
            for _,off in ipairs({.6,-.6,1.1,-1.1,1.53,-1.53}) do
                local x,z=dx*math.cos(off)-dz*math.sin(off),dz*math.cos(off)+dx*math.sin(off)
                local room=corridor(b,x,z,12)
                local score=room+math.cos(off)*6
                if room>=6 and (not grade or score>grade) then best=p+pt(x,z)*5.4 grade=score end
            end
            if best then stroke(a,b,best) end
        end
    end
    return true
end
-- Keep the hull clear of the geysers and face a stationary sea target
-- from the near rail. Row back in if the real weapon cannot reach it.
function Sea.holdRange(a,e,minimum,maximum)
    local i,b=a.inst,a.seaBoat
    if not valid(b) or i:GetCurrentPlatform()~=b or b.cf_sailing~=a.group.session or hasPassenger(b) then return false end
    local p,q=b:GetPosition(),e:GetPosition()
    local x,z,range=unit(p,q)
    local radius=b.components.walkableplatform.platform_radius
    local lead=b.components.boatphysics:GetMoveDirection()
    local drift=x*lead.x+z*lead.z
    local edge=p+pt(x,z)*(radius-.53)
    if sq(i:GetPosition(),edge)>.34^2 then deckWalk(a,b,edge,e)
    else a.deckWalk=nil a.stop(a) end
    if (a.nextRow or 0)>GetTime() then return false end
    if range-drift*3<minimum and drift>-.93 then
        -- If the stern is against land, follow the clearer side instead of
        -- rowing into the beach. Choose only headings with visible water.
        local best,value
        local turn=a.deckTurn or (a.key=="lin" and 1 or -1)
        for _,r in ipairs({0,.56,-.56,1.15,-1.15,1.54,-1.54,1.95,-1.95}) do
            local t=r*turn
            local dx,dz=-x*math.cos(t)+z*math.sin(t),-z*math.cos(t)-x*math.sin(t)
            local room=corridor(b,dx,dz,11)
            local score=math.min(10,room)+math.cos(t)*6+(r>=0 and .65 or 0)
            if room>=5 and (not value or score>value) then value=score best=pt(dx,dz) end
        end
        if best then
            local cross=x*best.z-z*best.x
            if math.abs(cross)>.5 then a.deckTurn=cross>0 and -1 or 1 end
            return stroke(a,b,p+best*10)
        end
    elseif range-drift*4>maximum and drift<1.36 then
        if range<16 or corridor(b,x,z,11)>4 then return stroke(a,b,q) end
    elseif (drift<-.22 and range>minimum or drift>.22 and range<maximum) then
        return stroke(a,b,p+pt(x,z)*(drift<0 and 9 or -9))
    end
    return false
end
function Sea.readyToStrike(a,foe,preferred)
    local i=a.inst
    local inv=i.components.inventory
    local hand=inv:GetEquippedItem(EQUIPSLOTS.HANDS)
    local extended=V.usableGear(i,"whip") or V.usableGear(i,"bullkelp_root")
    local distance=math.sqrt(i:GetDistanceSqToInst(foe))
    local c=i.components.combat
    local radius=foe:GetPhysicsRadius(0)
    local reach=c.attackrange+radius
    local weapon=preferred
    if extended and extended.components.weapon and distance>reach-.08 then
        weapon=extended
        reach=reach+(extended.components.weapon.attackrange or 0)
    end
    -- The actual held weapon sets the attack radius. Don't pass a melee
    -- weapon to DoAttack while a whip is lending its longer range.
    if distance>reach or c:InCooldown() then return false end
    if hand and hand.components.oar and not inv:IsFull() then stowOar(i) end
    if weapon and weapon~=hand and weapon.components.equippable then
        if not inv:Equip(weapon) then return false end
    end
    if weapon and inv:GetEquippedItem(EQUIPSLOTS.HANDS)~=weapon then return false end
    return c:CanAttack(foe) and (weapon or true)
end
-- Patch the actual opening before spending unreserved wood on the hull.
-- Never interfere with a boat launched or currently occupied by a player.
function Sea.repair(a,b,now)
    local i=a.inst
    if not valid(b) or i:GetCurrentPlatform()~=b or b.cf_sailing~=a.group.session or b.prefab~="boat" or
        not b.components.health or b.components.health:IsDead() or hasPassenger(b) or a.paused then return false end
    local hp=b.components.health
    local patch=V.find(i,"boatpatch") or V.find(i,"boatpatch_kelp")
    if i.sg:HasStateTag("busy") then return hp:GetPercent()<.53 and (patch or V.count(i,"log")>2 or V.find(i,"boards")) end
    local hull=hp.currenthealth
    if patch and now>=(a.leakSearch or 0) then
        local leak,distance
        local centre=b:GetPosition()
        for _,o in ipairs(TheSim:FindEntities(centre.x,0,centre.z,5,{"boat_leak"},{"INLIMBO"})) do
            local component=o.components.boatleak
            if component and (component.boat==b or o:GetCurrentPlatform()==b) and (o.cf_patchAfter or 0)<=now then
                local sqr=i:GetDistanceSqToInst(o)
                if not distance or sqr<distance then leak,distance=o,sqr end
            end
        end
        if leak then
            if distance>2.33^2 then
                local x,z,range=unit(centre,leak:GetPosition())
                local goal=centre+pt(x,z)*math.min(range,b.components.walkableplatform.platform_radius-.92)
                a.stage="船漏了，先去堵口子"
                deckWalk(a,b,goal,b)
                return true
            end
            a.deckWalk=nil a.stop(a)
            local key=patch.prefab
            local n=V.count(i,key)
            if ACTIONS.REPAIR_LEAK.fn(BufferedAction(i,leak,ACTIONS.REPAIR_LEAK,patch)) and V.count(i,key)<n then
                i.sg:GoToState("harvest")
                print("[Campfire] PATCH_LEAK",a.key,b.GUID,key,n-1,math.floor(hull),math.floor(hp.currenthealth))
                return true
            end
            if valid(leak) then leak.cf_patchAfter=now+.33 end
        else a.leakSearch=now+.18 end
    end
    if hp:GetPercent()<.78 and b.components.repairable and now>=(a.hullAfter or 0) then
        local held=a.suspended and a.suspended.job
        local wood=not (held and (held.directed or held.exact)) and (V.find(i,"boards") or
            V.count(i,"log")>2 and V.find(i,"log") or hp:GetPercent()<.56 and patch)
        if wood and wood.components.repairer then
            a.hullAfter=now+.42
            local k=wood.prefab
            local n=V.count(i,k)
            if ACTIONS.REPAIR.fn(BufferedAction(i,b,ACTIONS.REPAIR,wood)) and hp.currenthealth>hull and V.count(i,k)<n then
                a.deckWalk=nil a.stop(a)
                i.sg:GoToState("harvest")
                print("[Campfire] HULL_MEND",a.key,b.GUID,k,n-1,math.floor(hull),math.floor(hp.currenthealth))
                return true
            end
        end
    end
    return false
end
function Sea.breakOff(a,reason)
    a.deckWalk=nil
    local v=a.job and a.job.voyage
    if v then setBack(a,v,reason) end
    a.stop(a)
end
local function idleBoat(b)
    if not valid(b) or not b.cf_wakeForCrew then return end
    b.cf_wakeForCrew=nil
    b.cf_crewAboard=nil
    b.entity:SetCanSleep(true)
end
function Sea.stranded(a)
    local i=a.inst
    idleBoat(a.seaBoat)
    a.seaBoat=nil a.returnBoat=nil a.driftSince=nil
    i.components.locomotor:SetAllowPlatformHopping(false)
    a.stop(a)
    a.way=nil a.search=nil a.fireSpot=nil a.warm=nil a.lastsafe=nil
    Nav.reset(a)
    local result="我落水了，冲回岸上得先烤干衣服"
    if a.job and a.job.voyage then
        a.job.voyage=nil
        a.finish(a,result)
    end
    a.event=result
    a.seaAgain=GetTime()+125
    a.reviewAt=GetTime()+2.5
    print("[Campfire] SEA_ASHORE",a.key,math.floor(i.cf.wet),math.floor(i.components.health.currenthealth))
end
function Sea.checkWater(a)
    local i=a.inst
    if i.cfInWater or i.sg:HasStateTag("drowning") or i.sg.currentstate.name=="washed_ashore" then return true end
    local co=i.components.drownable
    if not co or i.cf.down or i.components.locomotor.hopping or i.sg:HasStateTag("jumping") or not co:ShouldDrown() then
        a.driftSince=nil
        return false
    end
    local now=GetTime()
    a.driftSince=a.driftSince or now
    -- Boarding and a loaded platform may require a physics frame.
    if now-a.driftSince>.55 then
        a.driftSince=nil
        co:CheckDrownable()
    end
    return true
end
function Sea.depart(a)
    idleBoat(a.seaBoat)
    a.seaBoat=nil
end
function Sea.cancel(a)
    if valid(a.seaBoat) and a.inst and a.inst:IsValid() and a.job and a.job.voyage and
        a.inst:GetCurrentPlatform()==a.seaBoat and a.seaBoat.cf_sailing==a.group.session then
        local v=a.job.voyage
        setBack(a,v,"先把船划回岸边")
        a.returnBoat=v
        return
    end
    if a.inst and a.inst:IsValid() then
        a.inst.components.locomotor:SetAllowPlatformHopping(false)
        stowOar(a.inst)
    end
    idleBoat(a.seaBoat)
    a.seaBoat=nil
end
-- As a passenger, do not walk overboard to reach a tree, pick grass,
-- follow somebody on land, or take the helm of a boat that is not ours.
function Sea.passenger(a)
    local i=a.inst
    local b=i:GetCurrentPlatform()
    if not b or not b.components.boatphysics or a.returnBoat or a.job and a.job.voyage or
        b.cf_sailing==a.group.session and b.cf_harbor and (not b.cf_crewAboard or b.cf_crewAboard==a.key) then return false end
    if not i.sg:HasStateTag("busy") and not i.components.locomotor.hopping then
        a.stop(a)
        if a.job then a.action="mission" end
        if V.dark(i) then V.light(i) end
        if i.components.hunger.current<54 then V.eat(i) end
        if i.components.health:GetPercent()<.64 then V.recover(i,true) end
        if not a.aboardAt then
            print("[Campfire] ABOARD_WAIT",a.key,b.prefab)
            a.aboardAt=GetTime()
        end
        a.stage="我在船上，靠岸再接着干"
        if a.job and a.job.directed and a.aboardJob~=a.job.serial then
            a.aboardJob=a.job.serial
            a.event=a.stage
        end
    end
    return true
end
function Sea.recover(a)
    local old=a.job
    local v=a.returnBoat
    local b=a.inst:GetCurrentPlatform()
    if b and (b.cf_sailing~=a.group.session or b.cf_crewAboard and b.cf_crewAboard~=a.key) then
        a.returnBoat=nil
        return false
    end
    if not v and b and b.cf_sailing==a.group.session and b.cf_harbor and not (old and old.voyage) then
        local g=b.cf_harbor
        v={dock=g.dock,launch=g.launch,strokes=0,boarded=GetTime(),placed=GetTime(),back=true}
        a.returnBoat=v
    end
    if not v then return false end
    if not b and not valid(a.seaBoat) then a.returnBoat=nil return false end
    if not a.inst.sg:HasStateTag("busy") then
        a.job={goal="sail",voyage=v}
        local ok,err=pcall(Sea.step,a,nil,function() a.returnBoat=nil end)
        a.job=old
        if not ok then error(err) end
    end
    return true
end
function Sea.step(a,ops,finish,R)
    local j,g,i=a.job,a.group,a.inst
    if not TheWorld.has_ocean or g.shard~="surface" then return finish(a,"这里只能在地面海边下船") end
    local v=j.voyage or {start=GetTime(),strokes=0}
    j.voyage=v
    if i.sg:HasStateTag("jumping") or i.components.locomotor.hopping then return end
    local current=i:GetCurrentPlatform()
    local b=a.seaBoat
    if current and current.components.boatphysics and current.cf_sailing==g.session and (not current.cf_crewAboard or current.cf_crewAboard==a.key) then
        current.cf_crewAboard=a.key
        b=current a.seaBoat=b
        if not b.cf_wakeForCrew then
            b.cf_wakeForCrew=true b.entity:SetCanSleep(false)
            b.components.walkableplatform:StartUpdating()
        end
        if hasPassenger(b) then a.stop(a) note(a,"船上还有人，等他先下船") return end
        if Sea.repair(a,b,GetTime()) then return end
        if i.components.hunger.current<55 and V.eat(i) then return end
        if i.cf.temperature<9 and (i.cf.torch<=0 or i.cf.lampActive) then V.light(i,true) end
        if V.dark(i) then V.light(i,true) end
    end
    if current and current~=b then return finish(a,"这是别人的船，我先不动") end
    if v.boarded and v.back and not current and dry(i:GetPosition().x,i:GetPosition().z) then
        i.components.locomotor:SetAllowPlatformHopping(false)
        a.stop(a)
        stowOar(i)
        idleBoat(b)
        a.seaBoat=nil
        print("[Campfire] SEA_LAND",a.key,v.strokes,math.floor(v.farthest or 0))
        if j.goal=="raid" then
            local won=(require("campfire_journey").state(g).counters[j.boss] or 0)>(j.startKills or 0)
            j.done=won and 1 or 0
            j.voyage=nil
            a.lootSpot=nil
            return finish(a,won and "海上这场赢了，已经靠岸" or "这趟没打赢，先把船划回来了")
        end
        j.done=1
        return finish(a,"海边探完了，船已靠岸")
    end
    if not valid(b) and v.dock then
        b=FindEntity(i,27,function(o)return o.cf_sailing==g.session and o.components.boatphysics and
            (not o.cf_crewAboard or o.cf_crewAboard==a.key) and o.cf_harbor and sq(o.cf_harbor.dock,v.dock)<1 end,nil,{"INLIMBO"})
        if b then
            a.seaBoat=b
            b.cf_wakeForCrew=true b.entity:SetCanSleep(false)
            b.components.walkableplatform:StartUpdating()
        else return finish(a,"没找到原来那条船，先回岸边看看") end
    end
    if not valid(b) then
        if not kit(a,"oar",ops,R) then return end
        local sturdy=j.goal=="raid"
        local model=sturdy and "boat" or "boat_grass"
        local own=FindEntity(i,32,function(o)
            return o.prefab==model and o.cf_sailing==g.session and o.cf_harbor and
                not hasPassenger(o) and sq(o:GetPosition(),o.cf_harbor.dock)<8.6^2 and
                (not o.components.health or o.components.health:GetPercent()>.55) and
                (not o.cf_crewAboard or o.cf_crewAboard==a.key)
        end,nil,{"INLIMBO","burning"})
        if own and not TheWorld.state.isnight and i.components.hunger.current>=45 and i.cf.temperature>=8 then
            v.dock=own.cf_harbor.dock
            if sq(i:GetPosition(),v.dock)>2.1^2 then Nav.steer(a,Nav.home(a,vec(v.dock))) v.dock=nil return end
            v.launch=paper(own:GetPosition())
            local dx,dz=unit(v.dock,v.launch)
            v.goal=paper(vec(v.launch)+pt(dx,dz)*13)
            v.placed=GetTime() v.reach=j.seaRange or 50
            own.entity:SetCanSleep(false) own.components.walkableplatform:StartUpdating()
            own.cf_wakeForCrew=true own.cf_crewAboard=a.key
            a.seaBoat=own
            print("[Campfire] SEA_REUSE",a.key)
            return
        end
        local item
        if sturdy then item=warship(a,ops,R) else item=kit(a,"boat_grass_item",ops,R) end
        if not item then return end
        if TheWorld.state.isnight or i.components.hunger.current<45 or i.cf.temperature<8 then
            note(a,"等光线和体力合适再出海")
            a.retry=GetTime()+3 return
        end
        Sea.observe(a)
        local q=shore(a)
        if not q then note(a,"沿陆地找海岸") return ops.seek(a,"coast") end
        local p=i:GetPosition()
        if sq(p,q)>2.1^2 then Nav.steer(a,Nav.home(a,vec(q))) return end
        local site=berth(a,item)
        if not site then q.retry=GetTime()+105 a.search=nil return end
        a.stop(a)
        local ok=ACTIONS.DEPLOY.fn(BufferedAction(i,nil,ACTIONS.DEPLOY,item,site.pos))
        if not ok then q.retry=GetTime()+50 return end
        b=FindEntity(i,9,function(o)return o.prefab==model and sq(site.pos,o:GetPosition())<.5 end,nil,{"INLIMBO"})
        if not valid(b) then return finish(a,"船已经放下，等它停稳") end
        b.cf_sailing=g.session
        b.cf_crewAboard=a.key
        b.cf_wakeForCrew=true
        b.entity:SetCanSleep(false)
        b.components.walkableplatform:StartUpdating()
        a.seaBoat=b
        v.dock=paper(p) v.launch=paper(site.pos)
        b.cf_harbor={dock=v.dock,launch=v.launch}
        v.reach=j.seaRange or 50
        v.goal=paper(site.pos+pt(site.dx,site.dz)*math.min(19,site.range-2))
        v.placed=GetTime()
        i.sg:GoToState("build")
        print("[Campfire] SEA_LAUNCH",a.key,b.prefab,math.floor(math.sqrt(sq(p,site.pos))*10))
        return
    end
    if not current then
        if GetTime()-v.placed<1.6 then return end
        if not v.boarded and GetTime()-v.placed>32 then Sea.cancel(a) return finish(a,"没找到稳妥的上船点") end
        if v.boarded and v.back then
            if not v.drifted then v.drifted=GetTime() end
            if GetTime()-v.drifted<1 then return end
            if sq(i:GetPosition(),v.dock)<5.7^2 and dry(v.dock.x,v.dock.z) then
                a.stop(a)
                i.components.locomotor:StartHopping(v.dock.x,v.dock.z,nil)
                v.landing=true
            end
            return
        end
        note(a,"从岸边上船")
        if not hop(a,b) then
            if sq(i:GetPosition(),v.dock)>1.4^2 then Nav.steer(a,vec(v.dock)) end
            if GetTime()-v.placed>22 then return finish(a,"船离岸过远，上不去") end
        end
        return
    end
    v.drifted=nil
    local p=b:GetPosition()
    if (a.seaPick or 0)<GetTime() then
        local plant=FindEntity(i,2.1,function(o)
            return o.prefab=="bullkelp_plant" and not o:HasTag("playerbuilt") and o.components.pickable
                and o.components.pickable:CanBePicked()
        end,nil,{"INLIMBO","FX"})
        if plant and (V.canStack(i,"kelp") or not i.components.inventory:IsFull()) then
            local n=V.count(i,"kelp")
            a.seaPick=GetTime()+1
            if plant.components.pickable:Pick(i) and V.count(i,"kelp")>n then
                a.stop(a)
                i.sg:GoToState("harvest")
                print("[Campfire] SEA_HARVEST",a.key,"kelp",V.count(i,"kelp")-n)
                return
            end
        end
    end
    local away=math.sqrt(sq(p,v.launch))
    if not v.boarded then
        v.boarded=GetTime()
        i.components.locomotor:SetAllowPlatformHopping(false)
        a.stop(a)
        print("[Campfire] SEA_ON",a.key,b.prefab)
    end
    v.farthest=math.max(v.farthest or 0,away)
    local elapsed=GetTime()-v.boarded
    local limit=v.reach or 50
    if not v.back and j.goal=="raid" and require("campfire_raid").onDeck(a,b,v) then return end
    if not v.back and (elapsed>40+limit*2 or TheWorld.state.isdusk or TheWorld.state.isnight or
        i.components.hunger.current<43 or i.cf.temperature<9 or i.components.health:GetPercent()<.65 or
        b.components.health and b.components.health:GetPercent()<.8 or v.strokes>175) then
        setBack(a,v,"趁还有体力和光线先返航")
    end
    if not v.back then
        -- The three-unit waypoint tolerance can leave the final stroke
        -- short of the requested distance. Finish it on the surveyed line.
        local distance=math.sqrt(sq(p,v.goal))
        local goalRange=math.sqrt(sq(v.goal,v.launch))
        local tolerance=away<limit and goalRange>=limit and math.min(3,math.max(.85,goalRange-limit-.35)) or 3
        if away>=limit or distance<tolerance and not nextLeg(a,b,v) then setBack(a,v,"沿着来路返航") end
    end
    if v.back and v.trail then
        while #v.trail>0 and sq(p,v.trail[#v.trail])<5^2 do table.remove(v.trail) end
    end
    local goal=v.back and (v.trail and v.trail[#v.trail] or v.launch) or v.goal
    if v.back then
        note(a,"划回出发的岸边")
        if sq(p,v.dock)<10^2 then
            if hop(a,nil,v.dock) or landing(a,b,v.dock) then
                v.landing=true return
            end
            local x,z=unit(p,v.dock)
            local edge=p+pt(x,z)*math.max(2.25,b.components.walkableplatform.platform_radius-.77)
            if sq(i:GetPosition(),edge)>.72^2 then deckWalk(a,b,edge,b) return end
            local now=GetTime()
            if not v.approachPoint or sq(v.approachPoint,p)>1.7^2 then
                v.approachPoint=paper(p)
                v.beachStart=now
            end
            if v.retryDock and now<v.retryDock.untiltime then
                goal=v.retryDock
            elseif now-(v.beachStart or now)>6.5 then
                v.retryDock=nil
                v.beachStart=now
                v.attempts=(v.attempts or 0)+1
                local side=v.attempts%2==1 and 1 or -1
                for _,shift in ipairs({side,-side}) do
                    local r=p+pt(-x*2-z*shift*4,-z*2+x*shift*4)
                    if TheWorld.Map:IsOceanAtPoint(r.x,0,r.z) then
                        v.retryDock={x=r.x,z=r.z,untiltime=now+4.8}
                        goal=v.retryDock
                        print("[Campfire] SEA_REALIGN",a.key,v.attempts,math.floor(math.sqrt(sq(p,v.dock))*10))
                        break
                    end
                end
            else goal=v.dock end
        end
    else note(a,"沿岸划船探路") end
    stroke(a,b,goal)
end
return Sea
