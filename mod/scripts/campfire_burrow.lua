-- The giant worm's controller has INLIMBO and is never a target. The game
-- exposes mounds that relay our normal melee hits to that controller.
local Burrow={}
local function present(e) return e and e:IsValid() and not e:IsInLimbo() end
function Burrow.kind(k)return k=="worm_boss" or k=="worm_boss_shadow" end
function Burrow.controller(piece)
    local w=present(piece) and piece:HasTag("worm_boss_dirt") and piece.worm
    if w and w:IsValid() and Burrow.kind(w.prefab) and w.components.health then return w end
end
-- A prefab is positioned only after its post-init callback. If this shard
-- has no active party, leave even that first tick entirely to the game.
local crew=setmetatable({},{__mode="k"})
function Burrow.attach(agent)
    crew[agent.inst]=agent
    agent.inst:ListenForEvent("onremove",function(i) crew[i]=nil end)
end
local function active(i,a)
    return present(i) and not a.paused and i.cf and not i.cf.down
end
local function nearby(o)
    for i,a in pairs(crew) do
        if active(i,a) then
            if i:IsNear(o,41) then return true end
            for _,chunk in ipairs(o.chunks or {}) do
                if present(chunk.dirt_start) and i:IsNear(chunk.dirt_start,41) or
                   present(chunk.dirt_end) and i:IsNear(chunk.dirt_end,41) then return true end
            end
        end
    end
end
-- Use one release callback for creation, rediscovery and target changes.
-- A swallowed companion still needs the native animation to finish.
local function release(o)
    if (o.cf_burrowUntil or 0)>GetTime() or nearby(o) then
        o:DoTaskInTime(1,release)
        return
    end
    o.cf_burrowUntil=nil
    o.entity:SetCanSleep(true)
end
local function watch(e,first)
    if not e or not e:IsValid() or e.cf_motionUntil then return end
    local expires=GetTime()+(first and 0 or 3)
    if e.cf_burrowUntil then e.cf_burrowUntil=math.max(e.cf_burrowUntil,expires) return end
    if not first and e.entity:IsAwake() then return end
    e.cf_burrowUntil=expires
    e.entity:SetCanSleep(false)
    e:DoTaskInTime(first and 0 or 1,release)
end
function Burrow.created(e)
    if not TheWorld or not TheWorld.ismastersim then return end
    for i,a in pairs(crew) do
        if active(i,a) then watch(e,true) return end
    end
end
local function danger(e,w)
    local x=e.chunk
    if not x or not w then return true end
    if w.head and x.head==w.head or w.tail and x.tail==w.tail then return false end
    return not x.ease or x.ease>=.5
end
function Burrow.find(i,id,root)
    local p=i:GetPosition()
    local best,score
    for _,e in ipairs(TheSim:FindEntities(p.x,0,p.z,37,{"worm_boss_dirt"},{"INLIMBO","FX","player"})) do
        local w=Burrow.controller(e)
        if w and w.prefab==id and not w.components.health:IsDead() and (not root or root==w) then
            watch(w) watch(e)
            if e.chunk then watch(e.chunk.head) watch(e.chunk.tail) end
            if not e:HasTag("notarget") and not e:HasTag("NOCLICK") and e.components.combat and e.components.combat:CanBeAttacked(i) then
                local d=math.sqrt(i:GetDistanceSqToInst(e))
                local value=d+(danger(e,w) and 6 or 0)
                if d>=3 and d<=3.3 then value=value-6 end
                if not score or value<score then best,score=e,value end
            end
        end
    end
    return best
end
function Burrow.focus(a,now)
    local d=a.duel
    local boss=d.worm
    if not boss or not boss:IsValid() or boss.components.health:IsDead() then return end
    local current=Burrow.controller(a.prey)
    if current==boss and (d.scanBurrow or 0)>now and not a.prey:HasTag("notarget") then return a.prey end
    d.scanBurrow=now+.25
    local e=Burrow.find(a.inst,boss.prefab,boss)
    if e and e~=a.prey then
        print("[Campfire] WORM_MOVE",a.key,boss.GUID,e.GUID,math.floor(boss.components.health.currenthealth))
        a.prey=e
    end
    return e
end
function Burrow.fight(a,e,c,strike)
    local i,d=a.inst,a.duel
    if i.sg:HasStateTag("busy") then return end
    local w=Burrow.controller(e)
    if not w or w~=d.worm or w.components.health:IsDead() then return end
    if GetTime()-d.last>42 then
        a.job.engaged=nil
        return c.fallback(a,"找不到能打的部位，先退出虫群")
    end
    local reach=math.sqrt(i.components.combat:CalcAttackRangeSq(e))
    local spiky=danger(e,w)
    local gap=(spiky and TUNING.DEFAULT_ATTACK_RANGE+.5 or TUNING.WORM_BOSS_EAT_CREATURE_RANGE)+i:GetPhysicsRadius(.45)
    local nearest=FindEntity(i,2.82,function(o)
        return o:HasTag("notarget") or o~=e and (o.worm and danger(o,o.worm))
    end,{"worm_boss_dirt"},{"INLIMBO","FX"})
    if nearest then c.dodge(a,nearest) return end
    if spiky and reach<gap+.22 then
        a.stage="等带刺的虫身钻过去"
        if i:IsNear(e,4.4) then c.dodge(a,e) elseif not i:IsNear(e,8) then a.approach(a,e,6) else a.stop(a) end
        return
    end
    local head=e.chunk and e.chunk.head
    if present(head) and head.sg and (head.sg:HasStateTag("attack") or head.sg:HasStateTag("devouring")) then
        c.dodge(a,e)
        return
    end
    if i:IsNear(e,gap+.07) then
        local angle=e:GetAngleToPoint(i.Transform:GetWorldPosition())
        local p=i:GetPosition()
        local q=p+Vector3(math.cos(angle*DEGREES)*1.35,0,-math.sin(angle*DEGREES)*1.35)
        if TheWorld.Map:IsPassableAtPoint(q:Get()) then i.components.locomotor:RunInDirection(angle) a.moving=e
        else c.dodge(a,e) end
        return
    end
    a.stage="绕开虫刺，打钻出地面的部位"
    if not strike(a,e) then
        if i:GetDistanceSqToInst(e)>reach^2 then
            if i:IsNear(e,5.2) then
                i.components.locomotor:RunInDirection(i:GetAngleToPoint(e.Transform:GetWorldPosition())) a.moving=e
            else a.approach(a,e,math.max(1.8,reach-.12)) end
        else a.stop(a) end
    end
end
return Burrow
