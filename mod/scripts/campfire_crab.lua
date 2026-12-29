-- Sea encounters use the original trader, ice wall and combat components.
-- Only ordinary gems brought by the crew may be used. Never spend a pearl
-- or finish a stranger's partially filled sockets.
local V=require("campfire_vitals")
local S=require("campfire_survival")
local Crab={}
-- Native ice projectiles can go to sleep at creation outside human camera
-- range, before the weapon receives its launch callback. Scope the wake-up
-- to one synchronous cast. Target checks, flight and impact are native.
local casting
function Crab.flight(o)
    local actor=casting
    if not actor or not actor:IsValid() or not actor:HasTag("campfire_friend") then return end
    o.entity:SetCanSleep(false)
    o:DoTaskInTime(o.prefab=="voidcloth_boomerang_proj" and 5 or 1.6,function(shot) shot.entity:SetCanSleep(true) end)
end
local colours={"bluegem","redgem","purplegem","orangegem","greengem","yellowgem"}
local function gems(i)
    local n=0
    for _,k in ipairs(colours) do n=n+V.count(i,k) end
    return n
end
-- The crew needs enough actual casts to clear ice and finish the fight.
-- Recheck on arrival in case a tool was broken or handed off in transit.
local function budget(i)
    local n=0
    local function add(o)
        if o and o.prefab=="voidcloth_boomerang" and not o:HasTag("broken") and o.components.finiteuses then
            n=n+math.max(0,o.components.finiteuses:GetUses())
        end
    end
    local inv=i.components.inventory
    add(inv:GetEquippedItem(EQUIPSLOTS.HANDS))
    for _,o in pairs(inv.itemslots) do add(o) end
    return n
end
Crab.budget=budget
local minCasts=255
local function waitForKit(a,reason)
    local j=a.job
    if a.problem~=reason then
        a.problem=reason a.event=reason a.notice=reason
        a.reviewAt=GetTime()+1
        print("[Campfire] CRAB_SHORT",a.key,budget(a.inst),gems(a.inst),reason)
    end
    a.stage=reason
    a.stop(a)
    j.offshoreWait=j.offshoreWait or GetTime()
    if not j.directed or GetTime()-j.offshoreWait>=55 then j.defer=reason end
    a.retry=GetTime()+3
    return false
end
local function packWeapon(a,ops,R)
    local i,j=a.inst,a.job
    if budget(i)>=minCasts then j.offshoreWait=nil return true end
    local weapon="voidcloth_boomerang"
    local nextCount=V.count(i,weapon)+1
    if R.supplies(a,weapon,nextCount,ops)==false then return false end
    local recipe=AllRecipes[weapon]
    if not recipe then return waitForKit(a,"这个世界没法做虚空回旋镖，宝石先留着") end
    local bench=R.nearest(a,{"shadowforge"})
    local missing
    for _,part in ipairs(recipe.ingredients) do
        if V.count(i,part.type)<part.amount then
            if R.supplies(a,part.type,part.amount,ops)==false then return false end
            missing=missing or {key=part.type,amount=part.amount-V.count(i,part.type)}
        end
    end
    if missing then
        a.need=missing.key a.deficit=missing.amount
        return waitForKit(a,"回旋镖不够，做下一把缺"..missing.amount.."份"..V.label(missing.key).."，宝石先留着")
    end
    if not bench then
        local sites=a.group.land and a.group.land.shadowforge
        if sites and next(sites) then
            j.findForgeUntil=j.findForgeUntil or GetTime()+132
            if GetTime()<j.findForgeUntil then
                R.route(a,{"shadowforge"},"暗影术基座",ops)
                return false
            end
        end
        return waitForKit(a,"没找到能做回旋镖的暗影术基座，先不下海")
    end
    if not R.near(a,bench,3) then return false end
    local C=require("campfire_craft")
    if not C.possible(i,"voidthrow",true) and not R.room(a,1,{voidcloth=true,horrorfuel=true,voidcloth_boomerang=true}) then return false end
    local before=budget(i)
    if C.execute(a,"voidthrow",true,true) and budget(i)>before then
        a.need=nil a.deficit=nil a.problem=nil j.offshoreWait=nil
        print("[Campfire] CRAB_CRAFT",a.key,before,budget(i))
    else return waitForKit(a,"基座没法做这把回旋镖，先留着宝石") end
    return false
end
function Crab.prepare(a,ops,R)
    local i,j=a.inst,a.job
    if not packWeapon(a,ops,R) then return false end
    local count=gems(i)
    if count>=9 then
        if not j.stowedGems then
            j.stowedGems=true
            print("[Campfire] CRAB_READY",a.key,count)
        end
        return true
    end
    local now=GetTime()
    if (j.gemReview or 0)<now then
        a.problem="帝王蟹还缺"..(9-count).."颗普通宝石"
        j.gemReview=now+64
        a.reviewAt=math.min(a.reviewAt or math.huge,now+2)
    end
    a.stage="先带够九颗普通宝石，再去找帝王蟹"
    for _,k in ipairs(colours) do
        if S.stock(a.group,k) and ops.fromCamp(a,k,V.count(i,k)+9-count) then return false end
    end
    for _,k in ipairs(colours) do
        if ops.closest(a,k,26) then ops.acquire(a,k) return false end
    end
    R.obtain(a,"bluegem",V.count(i,"bluegem")+1,ops)
    return false
end
function Crab.awaken(a,e,sea)
    local i,j=a.inst,a.job
    local v=j.voyage
    if not v or e.prefab~="crabking" then return false end
    if e:HasTag("epic") and e:HasTag("hostile") then
        if e.sg:HasStateTag("inert") or e.sg.currentstate.name=="inert_pst" or e.sg.currentstate.name=="socket" then
            a.stage="宝石镶好了，等帝王蟹浮起来"
            a.stop(a)
            return true
        end
        return false
    end
    local before=e.socketed and #e.socketed or 0
    if before>0 and (v.seal~=e.GUID or v.offered~=before) then
        sea.breakOff(a,"有别人放的宝石，先不碰")
        return true
    end
    if budget(i)<minCasts then
        sea.breakOff(a,"回旋镖撑不完全场，先不交宝石")
        return true
    end
    if not e.components.trader or gems(i)<9-before then
        sea.breakOff(a,"没带够宝石，先回去凑齐")
        return true
    end
    if not i:IsNear(e,e:GetPhysicsRadius(1.7)+2.1) then
        a.stage="调整船头靠近帝王蟹"
        sea.steerInFight(a,e)
        return true
    end
    a.stop(a)
    if i.sg:HasStateTag("busy") or (v.offerAt or 0)>GetTime() then return true end
    if e.sg.currentstate.name=="socket" and not e.sg:HasStateTag("inert") then return true end
    for _,k in ipairs(colours) do
        local item=V.find(i,k)
        if item and item:HasTag("gem") and not item:HasTag("irreplaceable") then
            local n=V.count(i,k)
            i:FacePoint(e.Transform:GetWorldPosition())
            if e.components.trader:AcceptGift(i,item,1) and V.count(i,k)==n-1 and e.socketed and #e.socketed==before+1 then
                v.seal=e.GUID v.offered=before+1 v.offerAt=GetTime()+.65
                a.stage="给帝王蟹镶宝石 "..v.offered.."/9"
                print("[Campfire] CRAB_GEM",a.key,e.GUID,k,v.offered,gems(i))
                i.sg:GoToState("harvest")
            else
                sea.breakOff(a,"没能确认宝石入槽，先收手")
            end
            return true
        end
    end
    sea.breakOff(a,"剩下的宝石不能用，先撤")
    return true
end
-- Interrupt the spell with a real ice staff. Observe the projectile and
-- the native frozen state. Never apply cold or stop a spell directly.
function Crab.interrupt(a,e)
    local i,d=a.inst,a.duel
    local frozen=e.components.freezable
    if not e.sg or not frozen or not e.components.health or e.components.health:IsDead() or
        not e:HasTag("epic") or e:HasTag("notarget") then return false end
    local state=e.sg.currentstate.name
    if frozen:IsFrozen() or not (state=="cast_pre" or state=="cast_loop") then
        if d.iceShots and frozen:IsFrozen() then
            print("[Campfire] CRAB_FREEZE",a.key,d.iceShots,math.floor(e.components.health.currenthealth))
        end
        d.iceShots=nil d.iceBegin=nil
        return false
    end
    if (d.iceBegin or GetTime())+6<GetTime() or (d.iceShots or 0)>=6 then return false end
    local staff=V.usableGear(i,"icestaff")
    if not staff or not staff.components.weapon then return false end
    local combat=i.components.combat
    local reach=combat.attackrange+(staff.components.weapon.attackrange or 0)+e:GetPhysicsRadius(0)
    if not i:IsNear(e,reach) then return false end
    if i.sg:HasStateTag("busy") or combat:InCooldown() or (d.nextFreeze or 0)>GetTime() then return true end
    local inv=i.components.inventory
    if inv:GetEquippedItem(EQUIPSLOTS.HANDS)~=staff and not inv:Equip(staff) then return false end
    if inv:GetEquippedItem(EQUIPSLOTS.HANDS)~=staff or not combat:CanAttack(e) then return false end
    d.iceBegin=d.iceBegin or GetTime()
    a.deckWalk=nil a.stop(a)
    i:FacePoint(e.Transform:GetWorldPosition())
    local uses=staff.components.finiteuses:GetUses()
    -- Ice shots follow the caster for their initial animation frame.
    -- Enter the swing first. Changing states after launch would cancel it.
    i.sg:GoToState("attack")
    combat:StartAttack()
    casting=i
    local ok,reason=pcall(combat.DoAttack,combat,e,staff)
    casting=nil
    if not ok then error(reason) end
    d.iceShots=(d.iceShots or 0)+1
    d.nextFreeze=GetTime()+.54
    a.stage="冰魔杖打断帝王蟹施法"
    print("[Campfire] CRAB_STAFF",a.key,state,d.iceShots,uses)
    return true
end
-- A returnable ranged weapon buys time to row clear. Cast only if it
-- is equipped, in range and ready to release another native projectile.
function Crab.ranged(a,e,sea)
    local i,d=a.inst,a.duel
    local b=a.seaBoat
    local tool=V.usableGear(i,"voidcloth_boomerang")
    if not tool or not b or not b:IsValid() or not tool.components.weapon then return false end
    local state=e.sg.currentstate.name
    local castingNow=state=="cast_pre" or state=="cast_loop"
    local ice=e:HasTag("icewall")
    local need=castingNow or e.components.health:GetPercent()<.96 or d.throwing
    if not need then return false end
    d.throwing=true
    local target=e
    if e:HasTag("notarget") then
        local best=math.huge
        for _,wall in ipairs(e.keystones or {}) do
            if wall:IsValid() and not wall:IsInLimbo() and wall.components.health and not wall.components.health:IsDead() then
                local dist2=i:GetDistanceSqToInst(wall)
                if dist2<best then target=wall best=dist2 end
            end
        end
        if target==e then a.stop(a) return true end
    end
    local dist=math.sqrt(i:GetDistanceSqToInst(target))
    local min,max=15.45,16.85
    if ice then min,max=14.35,16.65 end
    if sea.holdRange(a,e,min,max) then return true end
    if not ice and e.components.health:GetPercent()>.875 and b:IsNear(e,14.6) and
        not d.openWaterAt then d.openWaterAt=GetTime() end
    if d.openWaterAt and GetTime()-d.openWaterAt<21 and not ice and b:IsNear(e,14.6) then return true end
    local combat=i.components.combat
    local inv=i.components.inventory
    if i.sg:HasStateTag("busy") or combat:InCooldown() then return true end
    if inv:GetEquippedItem(EQUIPSLOTS.HANDS)~=tool and not inv:Equip(tool) then return false end
    if inv:GetEquippedItem(EQUIPSLOTS.HANDS)~=tool or not tool.components.weapon:CanRangedAttack() then return true end
    if not combat:CanAttack(target) then
        if not castingNow and dist>14 then sea.holdRange(a,e,13.95,15.1) end
        return true
    end
    a.deckWalk=nil a.stop(a) i:FacePoint(target.Transform:GetWorldPosition())
    i.sg:GoToState("attack")
    combat:StartAttack()
    casting=i
    local before=tool.components.finiteuses:GetUses()
    local ok,problem=pcall(combat.DoAttack,combat,target,tool)
    casting=nil
    if not ok then error(problem) end
    a.stage=target==e and "从船舷远攻帝王蟹" or "用回旋镖破冰墙"
    d.shots=(d.shots or 0)+1
    if d.shots%15==1 or target~=e then
        print("[Campfire] DECK_THROW",a.key,target.prefab,d.shots,before,math.floor(dist*10))
    end
    return true
end
-- The closest intact segment is enough to open a real breach. Do not
-- target unrelated structures, other players' crews or passive animals.
function Crab.guard(a,e,sea,weapon)
    local i,d=a.inst,a.duel
    local p=i:GetPosition()
    local target,score
    for _,o in ipairs(TheSim:FindEntities(p.x,0,p.z,13,{"_combat"},{"INLIMBO","player","NOCLICK","FX","campfire_friend"})) do
        if o.components.health and not o.components.health:IsDead() then
            local wall=e:HasTag("notarget") and o.prefab=="crabking_icewall" and o:IsNear(e,10)
            local claw=o.prefab=="crabking_claw" and
                (o.components.combat.target==i or o.components.combat.target==a.seaBoat or o:IsNear(a.seaBoat,5))
            if (wall or claw) and not (o.components.follower and o.components.follower:GetLeader()) then
                local value=i:GetDistanceSqToInst(o)+(wall and 0 or 20)
                if not score or value<score then target,score=o,value end
            end
        end
    end
    if not target then
        if e:HasTag("notarget") then a.stage="观察冰墙，找能打穿的地方" a.stop(a) return true end
        return false
    end
    a.stage=target.prefab=="crabking_icewall" and "敲开船头的冰墙" or "先解决贴船的蟹钳"
    weapon=sea.readyToStrike(a,target,weapon)
    if not weapon then sea.steerInFight(a,target) return true end
    local hp=target.components.health.currenthealth
    local c=i.components.combat
    a.stop(a) i:FacePoint(target.Transform:GetWorldPosition())
    c:StartAttack()
    c:DoAttack(target,weapon)
    if not target:IsValid() or target.components.health.currenthealth<hp then
        d.last=GetTime()
        if not target:IsValid() or target.components.health:IsDead() then print("[Campfire] CRAB_CLEAR",a.key,target.prefab) end
    end
    if i:IsValid() and not i.cf.down then i.sg:GoToState("attack") end
    return true
end
return Crab
