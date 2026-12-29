-- A defeated avenger regenerates unless the exposed spirit is actually
-- captured. Only the game's capture action may replace the empty cage.
local V=require("campfire_vitals")
local Craft=require("campfire_craft")
local S=require("campfire_survival")
local Journey=require("campfire_journey")
local L={}
local function valid(e)return e and e:IsValid() and not e:IsInLimbo() end
local function empty(i)return V.find(i,"gestalt_cage") end
local function carrier(a)
    local m=a.group[a.key=="man" and "lin" or "man"]
    return m and not m.paused and m.inst:IsValid() and not m.inst.cf.down and not m.request and
        m.job and m.job.boss=="alterguardian_phase1_lunarrift" and a.inst:IsNear(m.inst,34) and empty(m.inst) and m
end
function L.ready(a,ops,R)
    local i,j=a.inst,a.job
    if empty(i) or carrier(a) then return true end
    if ops.fromCamp(a,"gestalt_cage",1) then return false end
    local cage=FindEntity(i,25,function(o)
        local inv=o.prefab=="gestalt_cage" and o.components.inventoryitem
        return inv and not o.cf_delivered and not inv.owner and inv.canbepickedup
    end,{"_inventoryitem"},{"INLIMBO","FX","NOCLICK"})
    if cage then
        a.stage="先捡空的捕捉笼"
        if R.near(a,cage,1.55) and V.makeRoom(i,1) and ACTIONS.PICKUP.fn(BufferedAction(i,cage,ACTIONS.PICKUP)) then
            i.sg:GoToState("harvest")
        end
        return false
    end
    if Craft.possible(i,"gestaltcage") then Craft.execute(a,"gestaltcage",true) return false end
    a.problem="仇灵倒地后还会复苏，要先拿到空的幻灵捕获机"
    a.event=a.problem a.stage=a.problem
    if j.directed then
        if not j.cageTold then a.notice=a.problem j.cageTold=true end
        a.retry=GetTime()+5
    else
        j.defer=a.problem S.failed(a,"raid")
    end
    return false
end
function L.capture(a,e,c)
    local i,j=a.inst,a.job
    if not valid(e) or e.prefab~="alterguardian_phase1_lunarrift" or not e.sg or not e.components.health or
        e.components.health.currenthealth>1 then return false end
    local stage=e.sg.currentstate.name
    if stage=="captured" or (Journey.state(a.group).counters[j.boss] or 0)>(j.startKills or 0) then
        c.release(a) a.stop(a) j.engaged=nil return true
    end
    if stage~="death_lunar" and stage~="death_lunar_loop" then return false end
    if i.sg:HasStateTag("busy") then return true end
    local cage=empty(i)
    if not cage then
        a.stage="给搭档留位置，等他收笼"
        if i:IsNear(e,3) then c.dodge(a,e) else a.stop(a) end
        if not carrier(a) then c.release(a) j.engaged=nil end
        return true
    end
    local spirit=e.sg.statemem.gestalt
    local capturable=valid(spirit) and spirit.PARENT==e and spirit.components.gestaltcapturable
    if not capturable or not capturable:IsEnabled() or capturable:GetLevel()~=3 then
        a.stop(a) a.stage="等仇灵露出来再收笼"
        return true
    end
    if not (e.cfCrewHits and e.cfCrewHits[a.group.session]) then
        c.release(a) j.engaged=nil j.defer="这一场我们没参与，不去抢笼子"
        return true
    end
    a.stage="趁仇灵还没复苏，用笼子捕捉"
    if not i:IsNear(spirit,.98) then a.approach(a,spirit,.66) return true end
    a.stop(a)
    local p=i:GetPosition()
    local prior={}
    for _,item in ipairs(TheSim:FindEntities(p.x,0,p.z,4,nil,{"INLIMBO"})) do
        if item.prefab=="gestalt_cage_filled3" then prior[item.GUID]=true end
    end
    local used=cage.GUID
    if not ACTIONS.POUNCECAPTURE.fn(BufferedAction(i,spirit,ACTIONS.POUNCECAPTURE,cage)) then return true end
    if cage:IsValid() or not e:IsValid() or e.sg.currentstate.name~="captured" then return true end
    local reward=FindEntity(i,2.5,function(o)return o.prefab=="gestalt_cage_filled3" and not prior[o.GUID] end,nil,{"INLIMBO"})
    if not reward then return true end
    a.duel.caughtGuardian=e.GUID
    print("[Campfire] LUNAR_CAPTURE",a.key,e.GUID,used,reward.GUID)
    Journey.mark(a,j.boss,"defeat",e)
    if reward.components.inventoryitem and reward.components.inventoryitem.canbepickedup and
        i.components.inventory:CanAcceptCount(reward,1)>0 and
        ACTIONS.PICKUP.fn(BufferedAction(i,reward,ACTIONS.PICKUP)) then
        print("[Campfire] LUNAR_CAGE",a.key,reward.GUID,V.count(i,"gestalt_cage_filled3"))
    end
    i.sg:GoToState("harvest")
    c.release(a) j.engaged=nil
    return true
end
return L
