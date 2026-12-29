-- Only protect the crew's own camp. Do not disturb somebody else's
-- buildings, fireplaces, lit torches, wildfires in the distance or a grove
-- being used to make charcoal. Costs and damage are applied by the game.
local V=require("campfire_vitals")
local S=require("campfire_survival")
local Hearth=require("campfire_hearth")
local Watch={}
local function ours(g,o)
    return g.session and o and o:IsValid() and not o:IsInLimbo() and
        (o.cf_guarded==g.session or o.cf_store==g.session or o.cf_kitchen==g.session or o.cf_coop==g.session)
end
local function danger(g,o)
    if not ours(g,o) or o:HasTag("burnt") or not o.components.burnable then return end
    if o.components.burnable:IsBurning() then return "flame" end
    if o.components.burnable:IsSmoldering() then return "smoke" end
end
local function ice(a)
    local j=a.suspended and a.suspended.job or a.job
    if a.inst.cf_cookingOrder or a.inst.cf_orderFood or j and (j.kitDish or j.directed and
        (j.goal=="ice" or j.goal=="flinger" or j.goal=="fishsticks" or j.goal=="bunnystew")) then return end
    local item=V.find(a.inst,"ice")
    return item and item:HasTag("frozen") and item or nil
end
local function clear(a)
    if a.extinguish then
        local o=a.extinguish
        if o:IsValid() and o.cf_firefighter==a.inst then o.cf_firefighter=nil end
        a.extinguish=nil a.extinguishDue=nil a.stage=nil
    end
    return false
end
local function maintain(a)
    local i,g=a.inst,a.group
    if a.target or a.suspended or a.job and (a.job.directed or a.job.emergency or a.job.voyage) or
        a.action=="stay" or a.action=="escort" or a.action=="guard" or not TheWorld.state.issummer then return false end
    local machine=S.inspect(g).flinger
    if not ours(g,machine) or not i:IsNear(machine,12) or not machine.components.fueled or
        machine.components.fueled:GetPercent()>.24 or not machine.components.machine or
        not (machine.components.machine:IsOn() or machine.components.fueled:IsEmpty()) or
        (machine.cf_serviceAfter or 0)>GetTime() then return false end
    local fuel=Hearth.fuel(a,machine,false)
    if not fuel or fuel.prefab=="log" and V.count(i,"log")<3 then return false end
    if not a.approach(a,machine,2.05) then return true end
    machine.cf_serviceAfter=GetTime()+4
    local before=machine.components.fueled.currentfuel
    if ACTIONS.ADDFUEL.fn(BufferedAction(i,machine,ACTIONS.ADDFUEL,fuel)) and machine.components.fueled.currentfuel>before then
        i.sg:GoToState("harvest")
        print("[Campfire] PUMP_FUEL",a.key,math.floor(machine.components.fueled:GetPercent()*100))
        return true
    end
    return false
end
function Watch.step(a)
    local i,g,now=a.inst,a.group,GetTime()
    if g.shard~="surface" or not g.home or a.duel or a.prey or a.bell or a.hazard or a.caution or a.request or
        a.fishing or a.drops or a.lootSpot or a.paused or i.cf.down or i:GetCurrentPlatform() or
        i.components.health.currenthealth<32 or i.components.hunger.current<10 or i.cf.temperature>64 or
        i.cf.temperature<6 or V.dark(i) then return clear(a) end
    if i.sg:HasStateTag("busy") then return false end
    local p=i:GetPosition()
    if (p.x-g.home.x)^2+(p.z-g.home.z)^2>48^2 then return clear(a) end
    if not a.extinguish and (a.fireReview or 0)>now then return false end
    a.fireReview=now+.74
    local frost=ice(a)
    local target=a.extinguish
    local mode=danger(g,target)
    if target and (not mode or (a.extinguishDue or 0)<now or mode=="flame" and not frost) then
        a.stop(a)
        return clear(a)
    end
    if not target then
        local score
        for _,o in ipairs(TheSim:FindEntities(p.x,0,p.z,34,nil,{"INLIMBO","burnt","FX"},{"smolder","fire","burning"})) do
            local risk=danger(g,o)
            local worker=o.cf_firefighter
            if risk and (risk=="smoke" or frost) and
                (not worker or not worker:IsValid() or worker==i or (o.cf_fireLease or 0)<now) and
                (not a.blocked or (a.blocked[o.GUID] or 0)<now) then
                local d=i:GetDistanceSqToInst(o)
                local value=(risk=="flame" and 0 or 9)+math.sqrt(d)
                if (not score or value<score) and (a.action~="stay" or d<2.4^2) then
                    score,target,mode=value,o,risk
                end
            end
        end
        if not target then return maintain(a) end
        if a.target then
            a.stop(a)
            if a.job then a.action="mission" end
        end
        a.extinguish=target a.extinguishDue=now+8
        a.event=mode=="flame" and "家里的建筑着了，我拿冰去灭火" or "营地有东西冒烟，我去扑掉"
        print("[Campfire] FIRE_SEEN",a.key,target.prefab,mode,math.floor(math.sqrt(i:GetDistanceSqToInst(target))))
    end
    target.cf_firefighter=i target.cf_fireLease=now+1.8
    a.stage=mode=="flame" and "用冰灭火" or "扑灭营地里的火星"
    if not a.approach(a,target,2.25) then return true end
    a.stop(a)
    local use=mode=="flame" and frost or nil
    if mode=="flame" and not use then return clear(a) end
    local act=use and ACTIONS.MANUALEXTINGUISH or ACTIONS.SMOTHER
    local before=V.count(i,"ice")
    local ok=act.fn(BufferedAction(i,target,act,use))
    if ok and target:IsValid() and not danger(g,target) then
        a.event="把营地的火扑掉了"
        require("campfire_experience").note(a,"fire",use and "我用冰救下了着火的建筑" or "看到冒烟，我赶紧把火星扑掉了",target.prefab)
        print("[Campfire] FIRE_OUT",a.key,target.prefab,mode,before-V.count(i,"ice"),math.floor(i.components.health.currenthealth))
        if not i.cf.down then i.sg:GoToState("harvest") end
    end
    clear(a)
    return true
end
return Watch
