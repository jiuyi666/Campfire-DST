-- Freshwater fishing uses the same pond population, bite timer, actions,
-- hook timing and rod wear as the local game. No synthetic fish or loot.
local Vitals=require("campfire_vitals")
local Nav=require("campfire_navigation")
local Fishing={}
local types={pond=true,pond_mos=true,pond_cave=true}
local function water(e)
    local f=e and e:IsValid() and not e:IsInLimbo() and types[e.prefab] and e.components.fishable
    return f and not f:IsFrozenOver() and f:GetFishPercent()>0 and not e:HasTag("burning")
end
local function tag(e)
    local p=e:GetPosition()
    return math.floor(p.x)..":"..math.floor(p.z)
end
function Fishing.note(a)
    if (a.waterAt or 0)>GetTime() then return end
    local g=a.group
    local p=a.inst:GetPosition()
    g.ponds=g.ponds or {}
    a.waterAt=GetTime()+2.2
    local near,ds
    for _,e in ipairs(TheSim:FindEntities(p.x,0,p.z,39,nil,{"INLIMBO","FX","player","campfire_friend"})) do
        if types[e.prefab] and e.components.fishable then
            local pos=e:GetPosition()
            local valid=water(e)
            local k=tag(e)
            g.ponds[k]={x=pos.x,z=pos.z,kind=e.prefab,left=e.components.fishable.fishleft,seen=GetTime(),retry=valid and 0 or GetTime()+78}
            local d=p:DistSq(pos)
            if valid and (not a.blocked or (a.blocked[e.GUID] or 0)<GetTime()) and (not ds or d<ds) then near,ds=e,d end
        end
    end
    a.pondNear=near
end
local function destination(a)
    local p=a.inst:GetPosition()
    local known,d
    for k,q in pairs(a.group.ponds or {}) do
        local dist=(p.x-q.x)^2+(p.z-q.z)^2
        if (q.retry or 0)<=GetTime() and (not a.skipPond or (a.skipPond[k] or 0)<=GetTime()) and dist>28^2 and dist<435^2 and
            not (TheWorld.state.iswinter and q.kind~="pond_cave") and (not d or dist<d) then
            known,d=q,dist
        end
    end
    return known,d
end
-- Share one travel budget between the model and the actual walk.
local function viable(a,d)
    local i=a.inst
    local h=i.components.hunger.current
    if h<8 or i.cf.temperature<5 or i.cf.temperature>=57 or a.cooling then return false end
    local warm=i.cf.temperature>=10 or Vitals.find(i,"heatrock") or i.cf.torch>55
    local lit=TheWorld.state.isday or i.cf.torch+Vitals.reserveSeconds(i)>d/4+30
    local reach=TheWorld.state.isspring and warm and lit and math.min(295,math.max(95,(h-10)*12)) or 130
    return d<=reach and (lit or d<=35)
end
function Fishing.describe(a)
    Fishing.note(a)
    local pond=a.pondNear
    if water(pond) then
        local d=math.sqrt(a.inst:GetDistanceSqToInst(pond))
        return {near=true,distance=math.floor(d),left=pond.components.fishable.fishleft,reachable=viable(a,d)}
    end
    local known,d=destination(a)
    if known then
        local dist=math.sqrt(d)
        return {known=true,distance=math.floor(dist),left=known.left,
            reachable=viable(a,dist) and not Nav.unsafe(a,known),seenAgo=math.floor(GetTime()-(known.seen or 0))}
    end
end
local function stow(i,rod)
    local inv=i.components.inventory
    if rod and rod:IsValid() and inv:GetEquippedItem(EQUIPSLOTS.HANDS)==rod and not inv:IsFull() then
        local held=inv:Unequip(EQUIPSLOTS.HANDS)
        if held and held:IsValid() then inv:GiveItem(held,nil,i:GetPosition()) end
    end
end
function Fishing.cancel(a)
    local f=a.fishing
    if not f then return end
    a.fishing=nil
    local i,rod=a.inst,f.rod
    i:RemoveEventCallback("fishingnibble",f.nibble)
    local tool=rod and rod:IsValid() and rod.components.fishingrod
    if tool and tool:IsFishing() then
        if tool:HasHookedFish() then tool:Release()
        elseif tool:HasCaughtFish() then tool:Collect()
        else tool:StopFishing() end
    end
    if i:IsValid() then
        stow(i,rod)
        if not i.cf.down and i.sg:HasStateTag("fishing") then i.sg:GoToState("idle") end
    end
end
local function clean(a)
    local i=a.inst
    local fish=Vitals.find(i,"pondfish") or Vitals.find(i,"pondeel")
    if not fish then return false end
    local k=fish.prefab
    if ACTIONS.MURDER.fn(BufferedAction(i,nil,ACTIONS.MURDER,fish)) then
        print("[Campfire] CLEAN_FISH",a.key,k)
        i.sg:GoToState("harvest")
        a.lastKitchen=0
        return true
    end
    return false
end
function Fishing.tick(a)
    local f=a.fishing
    if not f then return false end
    local i,rod,e=a.inst,f.rod,f.pond
    local tool=rod and rod:IsValid() and rod.components.fishingrod
    if not tool or not i:IsValid() or not a.job or a.job~=f.job or a.paused or i.cf.down or a.hazard or
       not e:IsValid() or GetTime()>f.untiltime or i.cf.temperature<5 or i.cf.temperature>=57 or Vitals.dark(i) or
       not i:IsNear(e,6) or not tool:IsFishing() then
        Fishing.cancel(a)
        return false
    end
    if tool:HasCaughtFish() and GetTime()>=(f.pickup or 0) then
        local fish=tool.caughtfish
        local kind=fish and fish.prefab
        tool:Collect()
        Fishing.cancel(a)
        if not fish or not fish:IsValid() or not i:IsNear(fish,2.2) then return false end
        if not fish.components.inventoryitem:IsHeld() then
            ACTIONS.PICKUP.fn(BufferedAction(i,fish,ACTIONS.PICKUP))
        end
        if fish:IsValid() and fish.components.inventoryitem.owner==i then
            local j=a.job
            if j.goal=="fish" then j.catches=(j.catches or 0)+1 end
            if j.goal=="food" then
                j.caughtForMeal=(j.caughtForMeal or 0)+1
                j.anglingUntil=GetTime()+23
            end
            a.waterAt=0
            print("[Campfire] LANDED_FISH",a.key,kind,e.components.fishable.fishleft,
                rod:IsValid() and rod.components.finiteuses:GetUses() or 0)
            a.noProgress=GetTime()
            a.problem=nil
            if not (j.goal=="fish" and j.directed) then clean(a) else i.sg:GoToState("harvest") end
            a.event="刚从池塘钓到一条鱼"
            return true
        end
        return false
    end
    if tool:HasHookedFish() and GetTime()>=(f.reel or 0) then
        ACTIONS.REEL.fn(BufferedAction(i,e,ACTIONS.REEL,rod))
        f.pickup=GetTime()+.55
        a.stage="把鱼拉上岸"
        return true
    end
    if f.bite and GetTime()>=f.bite and not tool:HasCaughtFish() and not tool:HasHookedFish() then
        i.sg:AddStateTag("nibble")
        ACTIONS.REEL.fn(BufferedAction(i,e,ACTIONS.REEL,rod))
        f.reel=GetTime()+.35
        f.bite=nil
        a.stage="鱼咬钩了，收线"
        return true
    end
    return true
end
function Fishing.step(a,ops,research,voluntary)
    local i=a.inst
    if a.fishing then return true end
    if i.cf.temperature>=57 or i.cf.temperature<5 or a.cooling then
        if voluntary then return false end
        a.stage="先离开水边调整体温"
        if a.job.directed then a.retry=GetTime()+2 end
        return true
    end
    if not (a.job.goal=="fish" and a.job.directed) and clean(a) then return true end
    Fishing.note(a)
    local pond=water(a.fishingTo) and a.fishingTo or a.pondNear
    local distant=not water(pond) and destination(a)
    local inv=i.components.inventory
    local rod=inv:GetEquippedItem(EQUIPSLOTS.HANDS)
    if not rod or not rod.components.fishingrod then rod=Vitals.find(i,"fishingrod") end
    if a.job.goal=="fish" and a.job.directed and pond and pond.prefab=="pond_cave" then
        a.problem="这里是洞穴，只有鳗鱼。回到地表再钓池塘鱼。"
        a.retry=GetTime()+8
        return true
    end
    if not water(pond) and not distant then
        if voluntary then return false end
        a.stage=TheWorld.state.iswinter and "等池塘解冻，找没有结冰的水边" or "寻找池塘"
        ops.seek(a,"pond")
        return true
    end
    if not rod then
        if ops.fromCamp(a,"fishingrod",1) then return true end
        if voluntary and (Vitals.count(i,"silk")<2 or Vitals.count(i,"twigs")<2) then return false end
        if not ops.tech(a,1) then return true end
        if not research.obtain(a,"silk",2,ops) then return true end
        ops.equipment(a,"rodFish")
        return true
    end
    if not water(pond) then
        if voluntary then
            local pos=i:GetPosition()
            local d=math.sqrt((distant.x-pos.x)^2+(distant.z-pos.z)^2)
            local h=i.components.hunger.current
            if not viable(a,d) or Nav.unsafe(a,distant) then a.castWalk=nil return false end
            if not a.castWalk or a.castWalk.x~=distant.x or a.castWalk.z~=distant.z then
                a.castWalk={x=distant.x,z=distant.z,untiltime=GetTime()+d/3.5+24,best=d,progress=GetTime()}
                print("[Campfire] POND_RETURN",a.key,math.floor(d),math.floor(h))
            elseif GetTime()>a.castWalk.untiltime or GetTime()-a.castWalk.progress>16 then
                a.castWalk=nil
                a.skipPond=a.skipPond or {}
                a.skipPond[math.floor(distant.x)..":"..math.floor(distant.z)]=GetTime()+105
                return false
            elseif d<a.castWalk.best-3 then
                a.castWalk.best=d a.castWalk.progress=GetTime()
            end
        end
        a.stage="回之前见过的池塘"
        Nav.steer(a,Nav.home(a,Vector3(distant.x,0,distant.z)))
        return true
    end
    a.castWalk=nil
    if (a.blocked[pond.GUID] or 0)>GetTime() then a.fishingTo=nil a.waterAt=0 return false end
    if a.fishingTo~=pond then
        a.fishingTo=pond
        a.fishingDeadline=GetTime()+20+math.sqrt(i:GetDistanceSqToInst(pond))/4
    end
    if GetTime()>a.fishingDeadline then
        a.skipPond=a.skipPond or {} a.skipPond[tag(pond)]=GetTime()+50
        a.blocked[pond.GUID]=GetTime()+50 a.fishingTo=nil a.waterAt=0
        return false
    end
    a.stage="到池塘边抛竿"
    if not a.approach(a,pond,math.max(3.8,pond:GetPhysicsRadius(0)+1.6)) then return true end
    if not Vitals.makeRoom(i,1) then a.problem="钓鱼要留一个空格" return false end
    if inv:GetEquippedItem(EQUIPSLOTS.HANDS)~=rod and not inv:Equip(rod) then return false end
    a.stop(a)
    i:FacePoint(pond.Transform:GetWorldPosition())
    i.sg:GoToState("angling")
    local f={job=a.job,pond=pond,rod=rod,untiltime=GetTime()+42}
    f.nibble=function() if a.fishing==f then f.bite=GetTime()+.16 end end
    a.fishing=f
    a.fishingTo=nil
    i:ListenForEvent("fishingnibble",f.nibble)
    if ACTIONS.FISH.fn(BufferedAction(i,pond,ACTIONS.FISH,rod)) then
        a.stage="等鱼上钩"
        rod.components.fishingrod:WaitForFish()
        print("[Campfire] CAST",a.key,pond.prefab,pond.components.fishable.fishleft)
    else Fishing.cancel(a) end
    return true
end
return Fishing
