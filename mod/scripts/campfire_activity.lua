-- Dedicated servers suspend creature AI outside human players' active areas.
-- A nearby companion needs the animal's normal AI, state graph and targeting.
-- Only run these for eligible wild creatures while they are actually nearby.
-- Never set targets, interrupt in-game sleep, change health or issue death events.
local Activity={}
local Journey=require("campfire_journey")
local hasLocalEncounter={malbatross=true,sharkboi=true,stalker=true,stalker_forest=true,stalker_atrium=true,atrium_gate=true,shadow_knight=true,shadow_bishop=true,shadow_rook=true,beequeen=true,dragonfly=true,toadstool=true,toadstool_dark=true,antlion=true,klaus=true,
    eyeofterror=true,twinofterror1=true,twinofterror2=true,minotaur=true,daywalker=true,daywalker2=true}
for _,k in ipairs({"alterguardian_phase1","alterguardian_phase2","alterguardian_phase3","alterguardian_phase1_lunarrift",
    "alterguardian_phase4_lunarrift"}) do hasLocalEncounter[k]=true end
local enabled={grassgekko=true,canary_poisoned=true,shadow_leech=true,koalefant_summer=true,koalefant_winter=true,deer=true,beefalo=true,tallbird=true,spider=true,spider_warrior=true,spider_hider=true,spider_spitter=true,
    spider_dropper=true,spider_healer=true,spider_moon=true,spiderden=true,spiderqueen=true,
    frog=true,bat=true,hound=true,icehound=true,firehound=true,warglet=true,
    knight=true,bishop=true,rook=true,knight_nightmare=true,bishop_nightmare=true,rook_nightmare=true,
    terrorbeak=true,crawlinghorror=true,crawlingnightmare=true,nightmarebeak=true,
    beeguard=true,lavae=true,mossling=true,fruitfly=true,stalker_minion=true,eyeofterror_mini=true,
    bee=true,killerbee=true,tentacle=true,merm=true,mermguard=true,pigman=true}
local function eligible(e)
    if not e:IsValid() or e:IsInLimbo() then return false end
    if e.prefab=="atrium_gate" and e.IsWaitingForStalker then return true end
    if e:HasTag("chess_moonevent") and e:HasTag("sculpture") and e.components.workable and not e:HasTag("playerbuilt") then return true end
    if e.prefab=="canary_poisoned" then return e.cf_releasedByCrew==true and e.sg and e.components.health and not e.components.health:IsDead() end
    if e.prefab=="beefalo" and e.cf_escortBell and e.cf_escortBell:IsValid() and e.cf_escortBell:GetBeefalo()==e and
        e.components.health and not e.components.health:IsDead() and not e:HasTag("domesticated") then return true end
    if e.prefab=="spiderden" and e.components.childspawner and e.components.health then return not e:HasTag("bedazzled") and not e.components.health:IsDead() end
    if e.prefab=="antlion" and e.components.trader and not e.components.combat then return e.sg~=nil end
    if not e.components.combat or not e.components.health or e.components.health:IsDead()
        or not (enabled[e.prefab] or Journey.index[Journey.id(e)]) or not e.sg then return false end
    local co=e.components
    return not (e:HasTag("player") or e:HasTag("domesticated") or e:HasTag("companion") or
        co.follower and co.follower:GetLeader() or co.rideable and (co.rideable:IsBeingRidden() or co.rideable:IsSaddled()))
end
local function release(e,native)
    local lease=e.cf_activeArea
    if not lease then return end
    e.cf_activeArea=nil
    if e.IsAsleep==lease.simulationCheck then e.IsAsleep=lease.original end
    if lease.timer then lease.timer:Cancel() end
    if lease.animation then lease.animation:Cancel() end
    e:RemoveEventCallback("entitywake",lease.wake)
    if native or not e:IsAsleep() or e:IsInLimbo() then return end
    if lease.brain and e.brain==lease.brain then e:_DisableBrain_Internal() end
    if e.components.locomotor then e.components.locomotor:OnEntitySleep() end
    if e.sg and e.sg==lease.sg then SGManager:Hibernate(e.sg) end
    if e.components.combat then e.components.combat:OnEntitySleep() end
    if e:HasTag("chess_moonevent") and e:HasTag("sculpture") and e.OnEntitySleep then
        e:OnEntitySleep()
    elseif hasLocalEncounter[e.prefab] and e.OnEntitySleep and (e.prefab=="atrium_gate" or e.components.health and not e.components.health:IsDead()) then
        e:OnEntitySleep()
    end
end
-- Outside every client's active area the native renderer can leave an animation
-- at frame zero. Advance only a stalled animation by elapsed simulation time.
-- All windups, hits, misses, cooldowns and loot remain in the prefab state graph.
local function animate(e)
    local lease=e.cf_activeArea
    if not lease or e.entity:IsAwake() or not e.sg or not e.AnimState or e:IsInLimbo() then return end
    local sg,anim=e.sg,e.AnimState
    local now=GetTime()
    local t=anim:GetCurrentAnimationTime()
    local total=anim:GetCurrentAnimationLength()
    if not t or not total or total<=0 then return end
    if lease.started~=sg.statestarttime or lease.state~=sg.currentstate or lease.length~=total then
        lease.started=sg.statestarttime lease.state=sg.currentstate lease.length=total
        lease.previous=t lease.sample=now
        return
    end
    local dt=now-lease.sample
    lease.sample=now
    if math.abs(t-lease.previous)>.005 or dt<=0 then lease.previous=t return end
    local nextframe=t+dt
    if nextframe>=total-.002 then
        anim:SetTime(e.cf_releasedByCrew and total or math.max(0,total-.001))
        lease.started=nil
        sg:HandleEvent("animover")
        if e:IsValid() and e.sg==sg and sg.currentstate==lease.state then
            sg:HandleEvent("animqueueover")
            if e:IsValid() and e.sg==sg and sg.currentstate==lease.state then anim:SetTime(0) end
        end
    else
        anim:SetTime(nextframe)
        lease.previous=anim:GetCurrentAnimationTime()
    end
end
local function check(e)
    if not e:IsValid() then return end
    local lease=e.cf_activeArea
    if not lease then return end
    if e.entity:IsAwake() then return release(e,true) end
    if GetTime()>=lease.untiltime or e:IsInLimbo() then return release(e,false) end
    lease.timer=e:DoTaskInTime(1,check)
end
-- Moving bosses with chained animations need the engine's own animation
-- queue and physics. Limit the wake-up to the observed actor and release the
-- simulation lease shortly after the last nearby observer has gone.
local nativeMovement={crabking=true,wagboss_robot=true,alterguardian_phase4_lunarrift=true,malbatross=true,
    shrouden=true,charlie_boss=true,vault_pillar_guard=true}
local function releaseMovement(e)
    if (e.cf_motionUntil or 0)>GetTime() then e:DoTaskInTime(1,releaseMovement) return end
    e.cf_motionUntil=nil
    e.entity:SetCanSleep(true)
end
local function start(e)
    if e.cf_burrowUntil then
        e.cf_burrowUntil=GetTime()+3
        return
    end
    if e.cf_motionUntil then e.cf_motionUntil=GetTime()+5 return end
    if nativeMovement[e.prefab] and not e.cf_activeArea and not e.entity:IsAwake() and eligible(e) then
        e.cf_motionUntil=GetTime()+5
        e.entity:SetCanSleep(false)
        e:DoTaskInTime(1,releaseMovement)
        return
    end
    if e.cf_activeArea then e.cf_activeArea.untiltime=GetTime()+3 return end
    if not e:IsAsleep() or e.sleepstatepending or not eligible(e) then return end
    local lease={untiltime=GetTime()+3,sg=e.sg,combat=e.components.combat,original=rawget(e,"IsAsleep")}
    -- BrainWrangler tests the *simulation* flag on every frame. Starting a
    -- brain alone leaves it frozen in remote regions. Only the observed
    -- instance participates, and the creature's sleeper component is untouched.
    local inherited=e.IsAsleep
    lease.simulationCheck=function(i)
        if i==e and i.cf_activeArea==lease and not i:IsInLimbo() then return false end
        return inherited(i)
    end
    lease.wake=function(i) release(i,true) end
    e.cf_activeArea=lease
    e.IsAsleep=lease.simulationCheck
    e:ListenForEvent("entitywake",lease.wake)
    if (hasLocalEncounter[e.prefab] or e:HasTag("chess_moonevent") and e:HasTag("sculpture")) and e.OnEntityWake then e:OnEntityWake() end
    if e._braindisabled then
        e:_EnableBrain_Internal()
        lease.brain=e.brain
    end
    if e.sg then SGManager:Wake(e.sg) end
    if e.prefab=="spiderden" and e.components.childspawner then e.components.childspawner:OnEntityWake() end
    if lease.combat then lease.combat:OnEntityWake() end
    if e.components.locomotor then e.components.locomotor:OnEntityWake() end
    if e.sg then lease.animation=e:DoPeriodicTask(2*FRAMES,animate) end
    lease.timer=e:DoTaskInTime(1,check)
end
-- Freshly released spiders normally go straight back into a nest if there
-- is no client nearby. Keep only the animals actually released by the native
-- spawner in simulation until the companion has left the web.
local function checkWeb(child)
    if not child:IsValid() then return end
    local guard=child.cf_webActivity
    if not guard then return end
    local e=guard.actor
    if not e:IsValid() or e.cf.down or not child:IsNear(e,28) or child:IsInLimbo() or
        child.components.health and child.components.health:IsDead() or child.components.follower and child.components.follower:GetLeader() then
        child.cf_webActivity=nil
        child.entity:SetCanSleep(true)
    else child:DoTaskInTime(1,checkWeb) end
end
function Activity.watchWeb(a,den)
    local nest=den and den:IsValid() and den.components.childspawner
    if not nest then return end
    for child in pairs(nest.childrenoutside) do
        if child and child:IsValid() and not child.cf_webActivity and child:IsNear(a.inst,24) and
            (child.prefab=="spider" or child.prefab=="spider_warrior") and
            not (child.components.follower and child.components.follower:GetLeader()) then
            child.cf_webActivity={actor=a.inst}
            child.entity:SetCanSleep(false)
            child:DoTaskInTime(1,checkWeb)
            print("[Campfire] WEB_OUT",a.key,child.prefab)
        end
    end
end
-- The stationary channeler has no state graph. Its appearance animation
-- must run before the game's own on-appear listener permits targeting.
local function watchChanneler(o)
    if o.entity:IsAwake() or not o:HasTag("notarget") or not o.AnimState or o.cf_appearing or
        not o.components.health or o.components.health:IsDead() then return end
    local animation="appear"
    if not o.AnimState:IsCurrentAnimation(animation) then return end
    local length=o.AnimState:GetCurrentAnimationLength()
    if not length or length<=0 then return end
    local t=o.AnimState:GetCurrentAnimationTime()
    o.cf_appearing=o:DoTaskInTime(math.max(FRAMES,length-t)+FRAMES,function(e)
        e.cf_appearing=nil
        if e.entity:IsAwake() or e:IsInLimbo() or not e:HasTag("notarget") or e.components.health:IsDead() or
            not e.AnimState:IsCurrentAnimation(animation) or math.abs(e.AnimState:GetCurrentAnimationTime()-t)>.001 then return end
        local p=e:GetPosition()
        if #TheSim:FindEntities(p.x,0,p.z,28,{"campfire_friend"},{"INLIMBO"})==0 then return end
        e.AnimState:SetTime(length)
        e:PushEvent("animover")
    end)
end
function Activity.scan(a)
    local i=a.inst
    if a.paused or not i:IsValid() or i.cf.down then return end
    local p=i:GetPosition()
    if a.job and a.job.goal=="raid" and a.job.boss=="stalker_atrium" then
        for _,e in ipairs(TheSim:FindEntities(p.x,0,p.z,25,nil,{"INLIMBO","FX","campfire_friend","player"})) do
            if e.prefab=="atrium_gate" or e.prefab=="stalker_atrium" or e.prefab=="stalker_minion" then start(e)
            elseif e.prefab=="shadowchanneler" then watchChanneler(e) end
        end
    end
    for _,e in ipairs(TheSim:FindEntities(p.x,0,p.z,23,{"_combat"},{"FX","INLIMBO","player","campfire_friend","wall","NOCLICK"})) do
        if enabled[e.prefab] or Journey.index[Journey.id(e)] then start(e) end
    end
end
function Activity.running(e)
    return not e:IsAsleep() or e.cf_activeArea~=nil
end
Activity.activate=start
-- A hibernating physics body still exposes its native steering velocity
-- but some dedicated servers never integrate it off camera. Take one
-- small collision-checked step only when the body failed to move. Stop
-- as soon as the bell is unlinked or the native simulation wakes up.
local function advanceFollower(e)
    local data=e.cf_bellMovement
    if not data then return end
    if not e:IsValid() or e:IsInLimbo() or not e.cf_escortBell or e.cf_escortBell~=data.bell or
        not data.bell:IsValid() or data.bell:GetBeefalo()~=e or not data.actor:IsValid() or
        e:GetBeefBellOwner()~=data.actor or not data.actor:IsNear(e,32) or
        e.components.health:IsDead() or e.components.rideable and (e.components.rideable:IsBeingRidden() or e.components.rideable:IsSaddled()) then
        e.cf_bellMovement=nil
        return
    end
    local pos,now=e:GetPosition(),GetTime()
    local dt=math.min(2*FRAMES,math.max(0,now-data.time))
    local loco=e.components.locomotor
    if not e.entity:IsAwake() and not e:HasTag("domesticated") and e.sg and e.sg:HasStateTag("moving") and
        loco and loco.wantstomoveforward and (not e.components.sleeper or not e.components.sleeper:IsAsleep()) and
        data.last:DistSq(pos)<.00001 and dt>0 and not e.components.combat.target then
        local vx,_,vz=e.Physics:GetVelocity()
        local speed=math.sqrt(vx*vx+vz*vz)
        if speed>.05 then
            local length=math.min(speed,loco:GetRunSpeed())*dt
            local x,z=pos.x+vx*length/speed,pos.z+vz*length/speed
            local ok=TheWorld.Map:IsAboveGroundAtPoint(x,0,z) and TheWorld.Map:IsPassableAtPoint(x,0,z) and
                TheWorld.Pathfinder:IsClear(pos.x,0,pos.z,x,0,z,{ignorewalls=false,ignorecreep=true,allowocean=false})
            local r=e:GetPhysicsRadius(.5)
            if ok then
                for _,o in ipairs(TheSim:FindEntities(x,0,z,r+2,nil,{"INLIMBO","FX","stump"},{"blocker","wall","structure","tree","boulder","beefalo"})) do
                    if o~=e and o.Physics then
                        local q=o:GetPosition()
                        local after=(x-q.x)^2+(z-q.z)^2
                        if after<(r+o:GetPhysicsRadius(.35))^2 and after<pos:DistSq(q) then ok=false break end
                    end
                end
            end
            if ok then
                e.Transform:SetPosition(x,0,z)
                pos=e:GetPosition()
            end
        end
    end
    data.last=pos data.time=now
    e:DoTaskInTime(2*FRAMES,advanceFollower)
end
function Activity.escort(e,actor,bell)
    if not e or e.prefab~="beefalo" or not e:IsValid() or e:IsInLimbo() or e:GetBeefBellOwner()~=actor then return end
    e.entity:SetCanSleep(false)
    start(e)
    if not e.cf_bellMovement then
        e.cf_bellMovement={last=e:GetPosition(),time=GetTime(),bell=bell,actor=actor}
        e:DoTaskInTime(2*FRAMES,advanceFollower)
    end
end
-- A cap has no creature state graph. Its own animation-completion
-- callback releases the boss only after the last legitimate work action.
function Activity.capHit(cap)
    if not cap:IsValid() or cap.prefab~="toadstool_cap" or cap.entity:IsAwake() or
        not cap.AnimState:IsCurrentAnimation("mushroom_toad_hit") or cap.components.workable and cap.components.workable:CanBeWorked() then return end
    local length=cap.AnimState:GetCurrentAnimationLength()
    if not length or length<=0 or cap.cf_hitFinish then return end
    local t=cap.AnimState:GetCurrentAnimationTime()
    cap.cf_hitFinish=cap:DoTaskInTime(math.max(FRAMES,length-t)+FRAMES,function(o)
        o.cf_hitFinish=nil
        if o.entity:IsAwake() or o:IsInLimbo() or not o.AnimState:IsCurrentAnimation("mushroom_toad_hit") or
            math.abs(o.AnimState:GetCurrentAnimationTime()-t)>.001 then return end
        o.AnimState:SetTime(length)
        o:PushEvent("animover")
        print("[Campfire] CAP_SWING_END",o.GUID)
    end)
end
return Activity
