-- A native hunt normally starts near a registered player. This private
-- receiver follows the same cooldown, region exclusions, clues and rolls
-- for the companions, without announcing any login to the game world.
local Tracking={}
local host
local listeners=setmetatable({},{__mode="k"})
local function inRange(pile)
    for i in pairs(listeners) do
        if i:IsValid() and i.cf_tracking and not i.cf.down and i:IsNear(pile,TUNING.MAX_DIRT_DISTANCE) then return true end
    end
end
-- The native hunter's occupancy scan checks only AllPlayers. For this
-- local receiver only, a companion within the same radius also counts.
-- The original update still handles cooldowns, rain and expired trails.
local function keepDirt(h)
    if not h or not h.lastdirt or not h.lastdirt:IsValid() or not inRange(h.lastdirt) then return false end
    if not h.lastdirttime or not h.trackspawned or h.trackspawned<1 then return true end
    local wet=TheWorld.state.wetness>15 or TheWorld.state.israining
    return GetTime()-h.lastdirttime<=(wet and .75 or 1.25)*TUNING.SEG_TIME
end
local function valid(e) return e and e:IsValid() end
local function registerDirt(w,pile)
    local use=pile.components.activatable
    if not use or not use.OnActivate or pile.cf_huntHost then return end
    pile.cf_huntHost=w
    local investigate=use.OnActivate
    use.OnActivate=function(o,doer,...)
        if valid(w) and o.cf_huntHost==w and valid(doer) and o:IsValid() then
            -- The world's own component ignores a pile it did not register.
            -- Only this receiver knows the current trail and its next node.
            w.components.hunter:OnDirtInvestigated(o:GetPosition(),doer)
            print("[Campfire] FIELD_TRACK",doer.prefab,o.GUID)
        end
        return investigate(o,doer,...)
    end
    print("[Campfire] HUNT_TRAIL",pile.GUID)
end
function Tracking.init()
    if valid(host) or not TheWorld or not TheWorld.ismastersim or not TheWorld.components.hunter or
        TheWorld:HasTag("cave") or #AllPlayers>0 then return end
    local w=CreateEntity()
    w.persists=false
    local periodic=w.DoPeriodicTask
    w.DoPeriodicTask=function(self,delay,fn,initial,record,...)
        if type(record)=="table" then
            return periodic(self,delay,function(receiver,h,...)
                if not keepDirt(h) then return fn(receiver,h,...) end
            end,initial,record,...)
        end
        return periodic(self,delay,fn,initial,record,...)
    end
    local listen=w.ListenForEvent
    w.ListenForEvent=function(self,event,handler,source)
        if source==TheWorld and (event=="ms_playerjoined" or event=="ms_playerleft") then
            return listen(self,event,handler)
        end
        if event=="onremove" and source and source.prefab=="dirtpile" then registerDirt(w,source) end
        return listen(self,event,handler,source)
    end
    w:AddComponent("hunter")
    host=w
end
local function leave(i)
    if i.cf_tracking and valid(host) then host:PushEvent("ms_playerleft",i) end
    listeners[i]=nil
    i.cf_tracking=nil
end
function Tracking.attach(a)
    local i=a.inst
    if not valid(host) or not valid(i) then return end
    if not i.components.areaaware then i:AddComponent("areaaware") end
    i:ListenForEvent("onremove",leave)
    i:ListenForEvent("cf_down",leave)
    i:ListenForEvent("huntlosttrail",function()
        if a.job then
            a.job.trackLead=nil
            a.event="追丢了脚印，得换条路"
            a.reviewAt=math.min(a.reviewAt or math.huge,GetTime()+2)
        end
    end)
    i:ListenForEvent("huntbeastnearby",function()
        a.event="脚印到这儿断了，猎物应该就在附近"
        a.knownAfter=0
        if a.job and a.job.goal=="raid" and a.job.boss=="warg" then
            a.job.followed=(a.job.followed or 0)+1
            a.job.checkPreyAfter=GetTime()+22
        end
        print("[Campfire] HUNT_NEAR",a.key)
    end)
    i:DoPeriodicTask(2,function()
        if a.paused or i.cf.down or not valid(host) then leave(i)
        elseif not i.cf_tracking then
            i.cf_tracking=true
            listeners[i]=true
            host:PushEvent("ms_playerjoined",i)
        end
    end)
end
return Tracking
