-- Pair the game's sanity-driven shadow population with companions, without
-- adding a player slot, notifying the world of a login or changing its spawner.
-- The host is a local event receiver. Its instance of the native component
-- uses the game's own population rules, cooldowns, positions and drops.
local Shadows={}
local host
local function valid(e) return e and e:IsValid() end
-- The game's land/sea swap is broadcast to the world. Only its own
-- spawner may look up a player there. Route our creatures' original event
-- to the receiver that registered this owner. Human swaps are untouched.
local function routeChange(e,method)
    local native=e[method]
    if not native then return end
    e[method]=function(entity,...)
        local who=entity.spawnedforplayer
        entity.spawnedforplayer=nil
        local result=native(entity,...)
        if valid(entity) then entity.spawnedforplayer=who end
        return result
    end
end
local function coast(e)
    if not valid(e) or e.prefab~="terrorbeak" or not e.ExchangeWithOceanTerror then return end
    local t=e.components.combat.target
    if not valid(t) or t~=e.cf_shadowOwner then e.followtosea=true return end
    local x,y,z=t.Transform:GetWorldPosition()
    -- Distant dedicated regions can lack a visual tile even on dry ground.
    e.followtosea=t:GetCurrentPlatform()~=nil or TheWorld.Map:IsOceanAtPoint(x,y,z)
end
local function update(creature)
    if not valid(creature) or not creature.cf_shadowOwner then return end
    local i=creature.cf_shadowOwner
    if valid(i) and i.cf.down and creature.components.combat and creature.components.combat.target==i then
        creature.components.combat:DropTarget()
    end
    if not valid(i) or i.cf.down or i.cf_shadowWatching~=creature.cf_shadowSession or creature.wantstodespawn or
        not i:IsNear(creature,48) or creature.components.health and creature.components.health:IsDead() then
        creature.cf_shadowOwner=nil
        if not valid(i) or i.cf.down or i.cf_shadowWatching~=creature.cf_shadowSession then creature.wantstodespawn=true end
        creature.entity:SetCanSleep(true)
        return
    end
    coast(creature)
    local fight=creature.components.combat
    if fight and not fight.target and i.components.sanity:IsCrazy() and i:IsNear(creature,TUNING.SHADOWCREATURE_TARGET_DIST)
        and fight:CanTarget(i) and fight:ShouldAggro(i) then
        fight:SuggestTarget(i)
    end
    creature:DoTaskInTime(.8,update)
end
local function track(owner,e)
    if not valid(e) or e.cf_shadowOwner or e.spawnedforplayer~=owner or e.wantstodespawn then return end
    e.cf_shadowOwner=owner
    e.cf_shadowSession=owner.cf_shadowWatching
    e.entity:SetCanSleep(false)
    routeChange(e,"ExchangeWithOceanTerror")
    routeChange(e,"ExchangeWithTerrorBeak")
    if e.prefab=="terrorbeak" then
        e:ListenForEvent("newcombattarget",coast)
        coast(e)
    end
    e:DoTaskInTime(.2,update)
    print("[Campfire] SANITY_ENCOUNTER",owner.prefab,e.prefab,math.floor(owner.components.sanity.current))
end
local function exchange(source,data)
    local prev=data and data.ent
    local nextEntity=data and data.exchangedent
    if source~=TheWorld or not valid(host) or not prev or not prev.cf_shadowSession or not valid(nextEntity) then return end
    local who=prev.cf_shadowOwner
    if not valid(who) or who.cf_shadowWatching~=prev.cf_shadowSession then
        nextEntity.wantstodespawn=true
        return
    end
    prev.spawnedforplayer=who
    host:PushEvent("ms_exchangeshadowcreature",data)
    prev.spawnedforplayer=nil
    track(who,nextEntity)
    print("[Campfire] SANITY_SWAP",who.prefab,prev.prefab,nextEntity.prefab)
end
function Shadows.init()
    if valid(host) or not TheWorld or not TheWorld.ismastersim or #AllPlayers>0 or GetGameModeProperty("no_sanity") then return end
    local w=CreateEntity()
    w.persists=false
    w:AddComponent("shadowcreaturespawner")
    local model=w.components.shadowcreaturespawner
    local spawn=model.SpawnShadowCreature
    if type(spawn)~="function" then w:Remove() return end
    -- The only caller is the original component's scheduled population update.
    -- Waking occurs after creation, just as for a spider leaving a den.
    model.SpawnShadowCreature=function(self,owner,record)
        if not valid(owner) or not owner.cf_shadowWatching or not record then return end
        spawn(self,owner,record)
        for _,e in ipairs(record.ents or {}) do
            track(owner,e)
        end
    end
    w:ListenForEvent("ms_exchangeshadowcreature",exchange,TheWorld)
    host=w
    print("[Campfire] SHADOW_RULES","native")
end
function Shadows.leave(i)
    if not i or not i.cf_shadowWatching then return end
    i.cf_shadowWatching=nil
    if valid(host) then host:PushEvent("ms_playerleft",i) end
end
function Shadows.watch(a)
    local i=a.inst
    if not valid(i) or not valid(host) then return end
    if a.paused or i.cf.down then Shadows.leave(i) return end
    if not i.cf_shadowWatching then
        i.cf_shadowWatching={}
        host:PushEvent("ms_playerjoined",i)
    end
end
function Shadows.attach(a)
    local i=a.inst
    i:ListenForEvent("onremove",Shadows.leave)
    i:ListenForEvent("cf_down",Shadows.leave)
    i:DoPeriodicTask(2,function() Shadows.watch(a) end)
end
return Shadows
