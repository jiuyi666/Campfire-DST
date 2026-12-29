-- One repair project for the whole party. Remember position and observed
-- progress across trips. Never rely on a GUID surviving a shard reload.
local Vitals=require("campfire_vitals")
local Journey=require("campfire_journey")
local Workshop={}
local function same(p,q) return p and q and (p.x-q.x)^2+(p.z-q.z)^2<1 end
local function data(g)
    g.caveTrail=g.caveTrail or {cells={},peak=0}
    return g.caveTrail
end
function Workshop.score(g,e,d)
    local saved=g.caveTrail and g.caveTrail.repair
    if same(saved,e:GetPosition()) then return d-20000 end
    local w=e.components.workable
    return d-1500*math.max(0,(w and w:GetWorkLeft() or 1)-1)
end
function Workshop.remember(g,e)
    local map=data(g)
    local p=e:GetPosition()
    local w=e.components.workable
    if w and w.maxwork and w.maxwork>0 and (not map.repair or same(map.repair,p)) then
        map.repair={x=p.x,z=p.z,missing=math.max(0,w.maxwork-w:GetWorkLeft())}
    end
    return map.repair
end
function Workshop.confirm(a,e)
    if not e or not e:IsValid() or e.prefab~="ancient_altar" or not a.inst:IsNear(e,5) then return false end
    local trees=e.components.prototyper and e.components.prototyper.trees
    if not trees or (trees.ANCIENT or 0)<4 then return false end
    local map=data(a.group)
    local p=e:GetPosition()
    map.complete={x=p.x,z=p.z}
    map.station={x=p.x,z=p.z}
    map.repair=nil
    Journey.mark(a,"ancient_altar","visit",e)
    return true
end
function Workshop.retry(a,e)
    local map=data(a.group)
    local saved=map.repair
    if not saved then return end
    if e and same(saved,e:GetPosition()) then
        Workshop.remember(a.group,e)
        return
    end
    if a.inst:GetPosition():DistSq(Vector3(saved.x,0,saved.z))>24^2 then return saved end
    -- The target can be claimed by the teammate, blocked temporarily, or
    -- replaced by the game. Drop stale memory only after looking nearby.
    for _,o in ipairs(TheSim:FindEntities(saved.x,0,saved.z,1,nil,{"INLIMBO","FX"})) do
        if o.prefab=="ancient_altar_broken" or o.prefab=="ancient_altar" then
            if o.prefab=="ancient_altar" then
                map.complete={x=saved.x,z=saved.z}
                map.repair=nil
            end
            if a.blocked and (a.blocked[o.GUID] or 0)>GetTime() then
                a.retry=GetTime()+1.5
                return "blocked"
            end
            return saved
        end
    end
    map.repair=nil
end
function Workshop.pay(a,e)
    local map=data(a.group)
    local p=e:GetPosition()
    local job=Workshop.remember(a.group,e)
    if not same(job,p) or not e.components.repairable then return false end
    local i=a.inst
    local piece=Vitals.find(i,"thulecite")
    local chip=Vitals.find(i,"thulecite_pieces")
    local amount=chip and chip.components.repairer and chip.components.repairer.workrepairvalue
    if amount and amount>0 and (not piece or job.missing<TUNING.REPAIR_THULECITE_WORK) then piece=chip end
    if not piece or not i:IsNear(e,4) then return false end
    local k,uid=piece.prefab,e.GUID
    local n=Vitals.count(i,k)
    if not e.components.repairable:Repair(i,piece) or Vitals.count(i,k)~=n-1 then return false end
    if k=="thulecite" then print("[Campfire] REPAIR_ALTAR",a.key,1) end
    if e:IsValid() then
        job=Workshop.remember(a.group,e)
    else
        for _,new in ipairs(TheSim:FindEntities(p.x,0,p.z,1,nil,{"INLIMBO","FX"})) do
            if Workshop.confirm(a,new) then job={missing=0} break end
        end
    end
    print("[Campfire] ALTAR_PAID",a.key,uid,math.floor(p.x),math.floor(p.z),k,job.missing)
    return true
end
return Workshop
