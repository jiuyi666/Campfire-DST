-- The real straw roll owns the sleeping tick, the hunger cost and consumption.
-- Nothing here awards health. Orders and danger can always wake a companion.
local Vitals=require("campfire_vitals")
local Survival=require("campfire_survival")
local Craft=require("campfire_craft")
local Rest={}
local function danger(a)
    local i=a.inst
    if i.cf.down or a.paused or a.hazard or a.caution or a.prey or a.bell or a.duel or a.request
        or a.group.passage or a.fishing or a.drops or i.cf.temperature<9 or i.cf.temperature>50 then return true end
    return FindEntity(i,14,function(o)
        if o:HasTag("epic") then return true end
        return o.components.combat and o.components.combat.target==i
    end,{"_combat"},{"INLIMBO","campfire_friend","player","companion"})~=nil
end
function Rest.wake(a)
    local n=a.doze
    if not n then return end
    a.doze=nil
    local i=a.inst
    if not i or not i:IsValid() then return end
    local bed=i.sleepingbag
    if bed and bed:IsValid() and bed.components.sleepingbag then bed.components.sleepingbag:DoWakeUp(true) end
    if i.sg and not i.cf.down and i.sg:HasStateTag("bedroll") then i.sg:GoToState("idle") end
    print("[Campfire] REST_END",a.key,n.hp,math.floor(i.components.health.currenthealth),n.hunger,math.floor(i.components.hunger.current))
    a.napAfter=GetTime()+100
    a.stage=nil
end
function Rest.check(a)
    local n,i=a.doze,a.inst
    if not n then return false end
    if not i.sleepingbag or not i.sleepingbag:IsValid() or not i.sg:HasStateTag("bedroll") or
        TheWorld.state.isday or TheWorld.state.israining or danger(a) or Vitals.dark(i) or
        i.components.hunger.current<56 or i.components.health:GetPercent()>.88 and i.cf.spirit>i.cf.maxspirit*.58 or GetTime()>n.limit then
        Rest.wake(a)
        return false
    end
    return true
end
function Rest.try(a)
    local i,job=a.inst,a.job
    local state=TheWorld.state
    -- A first prototype restores 15 sanity. Keep the decision to lie down
    -- through the build animation if rest is still useful and safe.
    local limit=(a.laidBed or 0)>GetTime() and .55 or .4
    if state.isday or state.isdusk and i.components.health:GetPercent()>.62 or state.israining or a.group.shard=="caves" or a.pending or a.suspended or a.target or
        a.action=="stay" or a.action=="escort" or a.action=="guard" or job and (job.directed or job.emergency or job.engaged) or
        i.components.health:GetPercent()>=.65 and i.cf.spirit>=i.cf.maxspirit*limit or i.components.hunger.current<80 or (a.napAfter or 0)>GetTime() or
        danger(a) or i.sg:HasStateTag("busy") then return false end
    local f=Survival.inspect(a.group)
    local pit=f.camp
    if not pit or not pit:IsValid() or not i:IsNear(pit,10) or not pit.components.fueled or pit.components.fueled:GetPercent()<.23 then return false end
    if TheWorld.net and TheWorld.net.components.clock and (TheWorld.net.components.clock:GetTimeUntilPhase("day") or 0)<23 then return false end
    local bed=Vitals.find(i,"bedroll_straw")
    if not bed then
        if Vitals.count(i,"cutgrass")>=11 and Craft.possible(i,"bedroll") and Craft.execute(a,"bedroll",true) then a.laidBed=GetTime()+18 return true end
        return false
    end
    if not bed.components.sleepingbag or bed.components.sleepingbag:InUse() or not i.components.sleepingbaguser:ShouldSleep() then return false end
    if not a.approach(a,pit,2.2) then a.stage="回火边铺草席" return true end
    a.stop(a)
    if Vitals.dark(i) then return false end
    if not ACTIONS.SLEEPIN.fn(BufferedAction(i,nil,ACTIONS.SLEEPIN,bed)) or i.sleepingbag~=bed then return false end
    a.laidBed=nil
    a.doze={hp=math.floor(i.components.health.currenthealth),hunger=math.floor(i.components.hunger.current),limit=GetTime()+80}
    a.stage=i.cf.spirit<i.cf.maxspirit*.4 and "铺草席睡一觉缓缓精神" or "铺草席休息养伤"
    i.sg:GoToState("sleeping")
    print("[Campfire] REST_START",a.key,a.doze.hp,a.doze.hunger)
    return true
end
return Rest
