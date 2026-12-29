-- Fish only at a hole we have physically reached. The normal casting
-- projectile, hooked fish, tension and world manager own all encounter rolls.
local V=require("campfire_vitals")
local Ice={}
local function valid(o)return o and o:IsValid() and not o:IsInLimbo() end
-- Inactive regions otherwise freeze a cast in mid-air. Let the game's
-- own projectile move and release it once it leaves this rod or lands.
local function activeLine(i,rod,o)
    if not o or not o:IsValid() or o.cf_lineGuard then return end
    o.cf_lineGuard=true
    o.entity:SetCanSleep(false)
    local function check(e)
        local tackle=rod:IsValid() and rod.components.oceanfishingrod
        if not i:IsValid() or i.cf.down or not e:IsNear(i,25) or e:IsInLimbo() or
            (not e:HasTag("projectile") and not (tackle and tackle.target==e)) then
            e.cf_lineGuard=nil
            e.entity:SetCanSleep(true)
        else e:DoTaskInTime(.5,check) end
    end
    o:DoTaskInTime(.5,check)
end
local function stow(a)
    local inv=a.inst.components.inventory
    local held=inv:GetEquippedItem(EQUIPSLOTS.HANDS)
    if held and held.prefab=="oceanfishingrod" and not inv:IsFull() then
        local rod=inv:Unequip(EQUIPSLOTS.HANDS)
        if rod then inv:GiveItem(rod,nil,a.inst:GetPosition()) end
    end
end
function Ice.cancel(a)
    local f=a.iceFishing
    if not f then return end
    local i=a.inst
    a.iceFishing=nil
    if i and i:IsValid() then
        i:RemoveEventCallback("fishcaught",f.caught)
        i:RemoveEventCallback("oceanfishing_stoppedfishing",f.stopped)
        if f.rod and f.rod:IsValid() then
            local c=f.rod.components.oceanfishingrod
            if c and c.target then c:StopFishing("interrupted") end
        end
        if not i.cf.down and i.sg.currentstate.name=="angling" then i.sg:GoToState("idle") end
        stow(a)
    end
end
function Ice.tick(a)
    local i,f,j,now=a.inst,a.iceFishing,a.job,GetTime()
    if not f then return false end
    if j~=f.job or a.paused or a.request or a.hazard or i.cf.down or i.cf.temperature<6 or i.components.hunger.current<46
        or V.dark(i) or not valid(f.hole) or not f.rod:IsValid() or i.components.inventory:GetEquippedItem(EQUIPSLOTS.HANDS)~=f.rod or
        i.sg.currentstate.name~="angling" or f.finished or now>f.untiltime then
        Ice.cancel(a)
        if j==f.job then j.nextLook=now+.65 end
        return false
    end
    local tackle=f.rod.components.oceanfishingrod
    local o=tackle and tackle.target
    if not o or not o:IsValid() then
        if now>f.started+1.6 then Ice.cancel(a) end
        return true
    end
    activeLine(i,f.rod,o)
    if o:HasTag("projectile") then return true end
    if o:HasTag("fishinghook") then
        if now>f.started+2 and not o:IsNear(f.hole,2.1) then Ice.cancel(a) end
        return true
    end
    if o.components.oceanfishable then
        a.stage="冰洞里有鱼咬钩了"
        if o:HasTag("oceanfishing_catchable") and o.components.oceanfishable:IsCloseEnoughToCatch() and not o:HasTag("partiallyhooked") then
            tackle:CatchFish()
        elseif (f.reel or 0)<=now and not tackle:IsLineTensionHigh() then
            f.reel=now+.72
            ACTIONS.OCEAN_FISHING_REEL.fn(BufferedAction(i,nil,ACTIONS.OCEAN_FISHING_REEL,f.rod))
        end
    end
    return true
end
function Ice.step(a,hole,ops,R)
    local i,j=a.inst,a.job
    local inv=i.components.inventory
    local other=a.group[a.key=="lin" and "man" or "lin"]
    if other and not other.paused and other.job and other.job.boss=="sharkboi" and
        not other.inst.cf.down and other.iceFishing and i:IsNear(other.inst,16) then
        a.stop(a) a.stage="守着搭档钓鱼，留意冰下动静" return
    end
    local rod=inv:GetEquippedItem(EQUIPSLOTS.HANDS)
    if not (rod and rod.components.oceanfishingrod) then rod=V.find(i,"oceanfishingrod") end
    if not rod then
        if ops.fromCamp(a,"oceanfishingrod",1) then return end
        if ops.closest(a,"oceanfishingrod") then ops.acquire(a,"oceanfishingrod") return end
        if other and other.job and other.job.boss=="sharkboi" and not other.inst.cf.down and V.find(other.inst,"oceanfishingrod") then
            a.stage="留在附近接应钓鱼的搭档"
            a.approach(a,other.inst,5)
            return
        end
        if not i.cf.learned.oceanfishingrod and not require("campfire_survival").inspect(a.group).science and
            not require("campfire_survival").inspect(a.group).lab then
            a.problem="冰洞得用海钓竿。出发前先在一本做一支，或者带竿过来"
            a.event=a.problem a.retry=GetTime()+7
            if not j.directed then j.defer=a.problem end
            return
        end
        R.construct(a,"oceanrod",ops)
        return
    end
    if not R.near(a,hole,3.48) then return end
    if not V.makeRoom(i,1) then a.stage="海钓前给鱼腾个位置" return end
    if inv:GetEquippedItem(EQUIPSLOTS.HANDS)~=rod and not inv:Equip(rod) then return end
    a.stop(a)
    i:FacePoint(hole.Transform:GetWorldPosition())
    i.sg:GoToState("angling")
    local now=GetTime()
    local f={rod=rod,hole=hole,job=j,started=now,untiltime=now+43}
    a.iceFishing=f
    f.caught=function(_,data)
        if a.iceFishing~=f or not data or not data.fish or not data.fish:IsValid() then return end
        activeLine(i,rod,data.fish)
        f.finished=true
        j.iceFish=(j.iceFish or 0)+1
        a.knownAfter=0
        print("[Campfire] ICE_FISH",a.key,j.iceFish,data.fish.prefab)
    end
    f.stopped=function() f.finished=true end
    i:ListenForEvent("fishcaught",f.caught)
    i:ListenForEvent("oceanfishing_stoppedfishing",f.stopped)
    if ACTIONS.OCEAN_FISHING_CAST.fn(BufferedAction(i,hole,ACTIONS.OCEAN_FISHING_CAST,rod,hole:GetPosition())) then
        activeLine(i,rod,rod.components.oceanfishingrod.target)
        a.stage="往冰洞里抛竿"
        print("[Campfire] ICE_CAST",a.key,hole.GUID,math.floor(math.sqrt(i:GetDistanceSqToInst(hole))*10))
    else Ice.cancel(a) j.nextLook=now+1 end
end
return Ice
