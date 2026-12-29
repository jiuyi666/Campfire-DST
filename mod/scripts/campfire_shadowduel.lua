-- Two different shadow encounters. Follow the facing of the wind-up,
-- leaving a path for the second survivor on the opposite side. Do not
-- chase an active teleport, a beam or the far end of a portal attack.
local Duel={}
local V=require("campfire_vitals")
local function move(a,e,c,angle)
    local i=a.inst
    local p=i:GetPosition()
    local side=a.key=="lin" and 1 or -1
    for _,offset in ipairs({0,22,-22,43,-43,78,-78,135,-135,180}) do
        local theta=angle+offset*side
        local endpt=p+Vector3(3.15*math.cos(theta*DEGREES),0,-3.15*math.sin(theta*DEGREES))
        if TheWorld.Map:IsPassableAtPoint(endpt:Get()) and not TheWorld.Map:IsGroundTargetBlocked(endpt) and
            TheWorld.Pathfinder:IsClear(p.x,0,p.z,endpt.x,0,endpt.z,{ignorewalls=false,ignorecreep=true,allowocean=false}) then
            i.components.locomotor:RunInDirection(theta)
            a.moving=e
            return true
        end
    end
    c.dodge(a,e)
    return true
end
local function recover(a,e,now)
    local f=a.inst.components.health
    if (f:GetPercent()<.76 or f.maxhealth-f.currenthealth>=40) and (a.duel.healAt or 0)<=now and V.recover(a.inst,true) then
        a.duel.healAt=now+.77
        return true
    end
end
function Duel.step(a,e,c,now,state,cd,dist,touch,strike)
    local i,d=a.inst,a.duel
    local face=e.Transform:GetRotation()
    local away=e:GetAngleToPoint(i.Transform:GetWorldPosition())
    local delta=(away-face+540)%360-180
    local flank=math.abs(delta)
    local side=flank>20 and flank<160 and (delta>0 and 1 or -1) or a.key=="lin" and 1 or -1
    local age=e.sg:GetTimeInState()
    local function escape(r,turn)
        if dist<r then return move(a,e,c,away+side*(turn or 0)) end
        if not recover(a,e,now) then a.stop(a) end
        return true
    end
    if e.prefab=="shrouden" then
        if state=="teleport_loop" or state=="teleport_pre" then
            if e.components.combat.target~=i and dist>6 then
                if recover(a,e,now) then return true end
                if dist>9 then return move(a,e,c,away+side*159) end
                a.stop(a)
                return true
            end
            if dist<14 then
                if not d.shadeRun or now>(d.shadeTill or 0) then d.shadeRun=away d.shadeTill=now+1.6 end
                return move(a,e,c,d.shadeRun)
            end
            return escape(12)
        elseif state=="teleport_pst" and age<.97 then
            return escape(5.2)
        elseif state=="optic_blast_pre" or state=="optic_blast_appear" or state=="optic_blast_loop" or state=="optic_blast_pst" and age<.78 then
            if dist<10 then return move(a,e,c,away+side*6) end
            if dist>14 and e.components.combat.target~=i then return move(a,e,c,away+155*side) end
            return escape(10)
        elseif state=="attack" or state=="attack_loop" then
            -- From close up, circle around the shoulder instead of trying
            -- to force a way through the enemy's collision radius.
            if flank<114 then
                if dist>9.2 then
                    if recover(a,e,now) then return true end
                    if dist>12 then return move(a,e,c,away+side*151) end
                    a.stop(a)
                    return true
                end
                if dist>=4.3 and flank<52 then return move(a,e,c,away) end
                return move(a,e,c,away+side*103)
            end
            if flank<144 and dist>touch then return move(a,e,c,away+side*126) end
        elseif state~="attack_pst" and not state:find("taunt",1,true) and cd<1.06 and d.hits>0 and
            (e.components.combat.target==i or state=="hit" and not e.components.combat.target) and dist<12 then
            return escape(9.25,2)
        end
    else
        -- Once she can counter, a fresh attack during an open idle stance
        -- provokes a ring of vines. Wait for her swing, then go behind.
        if state=="vine_counterattack" and age<1.39 or state=="hit" and e.canvinecounter then
            return escape(8.2,2)
        elseif state=="attack" and age<1.54 then
            -- The first minion runs straight ahead and the next two are
            -- four units to either side. Slip in tight before the split.
            if flank<150 and age<1.44 then
                return move(a,e,c,away+side*(dist>1.9 and 125 or 96))
            end
            if e.canvinecounter and age>1.26 then return move(a,e,c,away+side*103) end
        elseif e.canvinecounter and (not e.sg:HasStateTag("busy") or e.sg:HasStateTag("caninterrupt") or
            e.ismodeswitching or state=="attack" and age>1.56 or state=="vine_counterattack" and age>1.63) then
            -- Don't trigger another thicket during the closing frames of
            -- her previous one. Let her commit to the next directed swipe.
            if recover(a,e,now) then return true end
            if dist>2.24 then return move(a,e,c,away+side*148) end
            return move(a,e,c,away+side*100)
        elseif cd<.31 and state=="idle" and dist<5 and e.components.combat.target==i then
            return move(a,e,c,away+side*102)
        end
    end
    if e.components.health:IsInvincible() or e.sg:HasStateTag("noattack") then return escape(5.5) end
    if recover(a,e,now) then return true end
    if e.prefab=="shrouden" and i.components.health:GetPercent()<.6 then
        if recover(a,e,now) then return true end
        if dist<8 then return move(a,e,c,away) end
    end
    if e.prefab=="charlie_boss" and (e.canvinecounter or e.ismodeswitching) and
        (not e.sg:HasStateTag("busy") or e.sg:HasStateTag("caninterrupt") or
            e.ismodeswitching and e.sg:HasStateTag("canforcecounter")) then
        return move(a,e,c,away+side*(dist>2.5 and 139 or 97))
    end
    if strike(a,e) then d.landed=true return true end
    if dist>touch-.19 then
        if dist>12 then a.approach(a,e,3) else move(a,e,c,away+180) end
    else a.stop(a) end
    return true
end
return Duel
