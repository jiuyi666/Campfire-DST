-- A runtime-only hold for the ordinary all-ghost countdown. Never edit the saved world settings.
-- An explicitly configured instant reset is left alone. Only the master can hold the countdown.
local Continuity={}
local away={}
local held=false
local enabled=true
local localGhost=false
local nextForward=0
local function apply()
    if not TheWorld.ismastershard or not TheWorld.ismastersim then return end
    local reset=TheWorld.components.worldsettings and TheWorld.components.worldsettings:GetSetting("reset_time")
    local needed=enabled and reset and not reset.instant and (reset.time or 0)>0 and (localGhost or next(away)~=nil) or false
    if needed==held then return end
    held=needed
    if held then
        TheWorld:PushEvent("ms_setworldresettime",nil)
    else
        TheWorld:PushEvent("ms_setworldresettime",reset)
    end
    print("[Campfire] WORLD_TIMER",held and "hold" or "restore")
end
function Continuity.remote(shard,active)
    if not enabled or not TheWorld.ismastershard or tostring(shard)==SHARDID.MASTER then return end
    if (away[tostring(shard)]~=nil)~=active then print("[Campfire] WORLD_REMOTE",tostring(shard),active) end
    away[tostring(shard)]=active and GetTime()+30 or nil
    apply()
end
function Continuity.update(groups)
    if not TheWorld.ismastersim or not enabled then return end
    local was=localGhost
    localGhost=false
    for owner,g in pairs(groups) do
        if owner:IsValid() and owner:HasTag("playerghost") then
            if g.departed and g.departed.alive and GetTime()-(g.remoteSeen or 0)<35 then localGhost=true end
            for _,k in ipairs({"lin","man"}) do
                local a=g[k]
                if a and a.inst:IsValid() and not a.inst.cf.down then localGhost=true break end
            end
        end
    end
    if TheWorld.ismastershard then
        for shard,untiltime in pairs(away) do
            if untiltime<=GetTime() then away[shard]=nil end
        end
        apply()
    elseif Continuity.forward and (localGhost~=was or localGhost and GetTime()>=nextForward) then
        if localGhost~=was then print("[Campfire] WORLD_FORWARD",localGhost) end
        nextForward=GetTime()+6
        Continuity.forward(localGhost)
    end
end
function Continuity.init(world,groups,use)
    enabled=use
    held=false
    away={}
    localGhost=false
    nextForward=0
    if not enabled or not world.ismastersim then return end
    print("[Campfire] WORLD_WATCH",world.ismastershard)
    world:DoPeriodicTask(2,function() Continuity.update(groups) end)
end
return Continuity
