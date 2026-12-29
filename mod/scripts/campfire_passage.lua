-- Rally at a live, paired worldmigrator. Independent parties cross by
-- shard handoff. In follow mode the captain takes the team through.
local Nav=require("campfire_navigation")
local Vitals=require("campfire_vitals")
local Passage={}
local function active(e)
    return e and e:IsValid() and e.components.worldmigrator and
        e.components.worldmigrator:IsLinked() and e.components.worldmigrator:IsActive()
end
function Passage.cancel(g)
    if not g.passage then return end
    g.passage=nil
    for _,k in ipairs({"lin","man"}) do
        local a=g[k]
        if a then
            a.stop(a) a.atPortal=nil a.stage=nil a.next=GetTime()+.6
            Nav.reset(a)
        end
    end
end
function Passage.blocker(g)
    for _,k in ipairs({"lin","man"}) do
        if g[k] and (g[k].inst.cf.down or g[k].paused) then return g[k] end
    end
end
function Passage.request(a,e)
    if Passage.blocker(a.group) then return false end
    local call=a.group.fightCall and require("campfire_raid").current(a.group)
    if call and a.group.shard=="surface" and call.who~=a.key and a.job and not a.job.directed and not a.job.emergency and
        (call.phase=="combat" or TheWorld.state.isnight or TheWorld.state.isdusk) then
        a.group.tripDelay=math.max(a.group.tripDelay or 0,GetTime()+65)
        a.job.provisioned=nil
        if a.job.goal=="descend" then a.job.postpone=true else a.job.fetchGem=nil a.job.fetchFuel=nil end
        a.event="搭档在地面准备打首领，先别带队下洞"
        a.reviewAt=GetTime()
        if a.target then a.stop(a) end
        print("[Campfire] DELAY_GATE",a.key,call.id)
        return true
    end
    if not active(e) or not a.inst:IsNear(e,3.5) then return false end
    local g=a.group
    if not g.passage then
        local pt=e:GetPosition()
        g.passage={gate=e,who=a.key,goal=a.job and a.job.goal,x=pt.x,z=pt.z,deadline=GetTime()+240,
            escaping=g.shard=="caves" and a.job and (a.job.evacuating or a.job.goal=="food" and a.job.emergency) or false}
        print("[Campfire] RALLY",a.key,g.shard,e.prefab,e.components.worldmigrator.id)
        a.event=g.shard=="surface" and "在洞口等队友" or "找到回地面的出口"
        a.milestone="rally"
    end
    return true
end
function Passage.step(a)
    local g=a.group
    local req=g.passage
    if not req then return false end
    if Passage.blocker(g) or not active(req.gate) or GetTime()>req.deadline or not g[req.who] or g[req.who].inst.cf.down then
        Passage.cancel(g)
        return false
    end
    local exitTrip=req.escaping
    if g.independent and req.retryAt and req.retryAt>GetTime() then return false end
    if g.independent and require("campfire_trip").underAttack(a) then a.atPortal=nil return false end
    if a.drops or a.bell or a.duel or a.request or a.prey and not exitTrip or a.job and a.job.emergency and not exitTrip and not
        (g.shard=="caves" and (req.goal=="food" or a.job.goal=="food" or a.job.evacuating)) then return false end
    if exitTrip and a.prey then require("campfire_combat").release(a) end
    if a.key~=req.who and (a.action=="stay" or a.job and a.job.directed and a.job.goal~=req.goal and not exitTrip) then return false end
    if a.inst.sg:HasStateTag("busy") then return true end
    if g.journey and g.journey.active and g.shard=="surface" and
        not require("campfire_research").packed(a) and not req.notified then
        a.atPortal=nil
        if not a.job then
            require("campfire_missions").start(a,{goal="descend",text="一起备好下洞的物资"})
        end
        if not a.job.directed then
            if a.job.postpone then
                g.tripDelay=GetTime()+170
                Passage.cancel(g)
                return false
            end
            if a.action=="wood" or a.action=="mine" then return false end
            a.stage="下洞前备好装备和照明"
            require("campfire_missions").packTravel(a)
            return true
        end
    end
    if a.target then a.stop(a) if a.job then a.action="mission" end end
    if exitTrip and Vitals.dark(a.inst) then Vitals.light(a.inst) end
    if not exitTrip and not req.notified and g.shard=="caves" and g.journey and g.journey.active
        and require("campfire_research").exitBulb(a) then return true end
    if not a.inst:IsNear(req.gate,3.4) then
        a.atPortal=nil
        a.stage="跟队友在洞口会合"
        return not a.approach(a,req.gate,3.25)
    end
    a.atPortal=true
    a.stop(a)
    a.stage=g.independent and (g.shard=="surface" and "在洞口等搭档，齐了就下去" or "在出口集合，准备回地面") or
        (g.shard=="surface" and "已到洞口，等你下洞" or "在出口等你回地面")
    if not req.notified then
        local count=0
        for _,k in ipairs({"lin","man"}) do
            local mate=g[k]
            if mate then
                if mate.paused or mate.inst.cf.down or not mate.atPortal or not mate.inst:IsNear(req.gate,3.45) then return true end
                count=count+1
            end
        end
        req.notified=true
        req.deadline=GetTime()+120
        local m=req.gate.components.worldmigrator
        if require("campfire_trip").offer(g,req) then return true end
        if g.independent then
            req.firstFailed=req.firstFailed or GetTime()
            if GetTime()-req.firstFailed<24 then
                req.notified=nil req.retryAt=GetTime()+.8
                a.stage="确认队友和洞口都安全，再过洞"
                return true
            end
            a.stage="还没接通另一层，等你过洞一起走"
        end
        if a.notify then a.notify(g.owner,a.stage.."。穿过这个出入口时我们一起走。") end
        print("[Campfire] PORTAL_READY",g.session,g.shard,m.id,m.linkedWorld,m.receivedPortal,count)
    end
    return true
end
function Passage.arrived(saved,g)
    if not saved or saved.shard==g.shard then return end
    local p=g.landing or g.owner:GetPosition()
    local zone=g.shard
    g.entry={x=p.x,z=p.z}
    print("[Campfire] LANDED",g.session,zone,math.floor(p.x),math.floor(p.z))
    local tour=saved.crossing
    require("campfire_gates").arrive(g,tour)
    local home=zone=="surface"
    if home and tour and tour.escaping then g.tripDelay=GetTime()+270 end
    for _,k in ipairs({"lin","man"}) do
        local s=saved[k]
        if s and s.job then
            local job=s.job
            local diversion=tour and tour.who~=k and not job.directed and not job.evacuating and
                not (s.suspended and s.suspended.job and s.suspended.job.directed)
            if diversion and not home and (job.goal=="lantern" or job.fetchGem or job.fetchFuel and (job.goal=="fuelgem" or job.goal=="shadow")) then
                diversion=false
            end
            local surfaceJob=job.goal=="magic" or job.goal=="livewood" or job.goal=="purple" and not job.fetchGem or job.goal=="fridge" or
                (job.goal=="shadow" or job.goal=="fuelgem") and not job.fetchFuel and not job.fetchGem
            local caveJob=job.goal=="ancient" or job.goal=="thule" or job.goal=="club" or job.goal=="mail" or job.goal=="crown"
            local changed=not job.directed and not job.emergency and (not home and surfaceJob or home and caveJob and tour and tour.escaping)
            if job.goal=="herd" or changed or (diversion and not (job.goal=="ascend" and home or job.goal=="descend" and not home)) or
                (not job.directed and not job.project and not job.emergency) then
                s.job=nil s.action=nil s.task="" s.suspended=nil s.aim=nil
            else
                job.origin={x=p.x,z=p.z} job.attempts=0
                job.gateTrail=nil job.entryChoice=nil job.normalGate=nil
                job.plot=nil job.farmSite=nil job.waitingUntil=nil job.exitUntil=nil job.provisioned=nil
                if job.project then job.reviewUntil=GetTime()+285 end
                if s.suspended and s.suspended.job then
                    s.suspended.job.origin={x=p.x,z=p.z} s.suspended.job.attempts=0
                end
            end
        end
    end
end
return Passage
