-- Movement during the two wakeful phases. Read the visible stance and
-- nearby hazards. All movement, damage, knockback, aggro and boss resets
-- are left to the installed game.
local Scion={}
local Vitals=require("campfire_vitals")
local util=require("prefabs/wagboss_util")

local function point(p,dir,d)
    return p+Vector3(math.cos(dir*DEGREES)*d,0,-math.sin(dir*DEGREES)*d)
end
local function cracked(pt)
    return util.HasFissure(util.TileCoordsToId(TheWorld.Map:GetTileCoordsAtPoint(pt:Get())))
end
local function passable(p,q)
    return TheWorld.Map:IsPassableAtPoint(q:Get()) and not TheWorld.Map:IsGroundTargetBlocked(q) and
        TheWorld.Pathfinder:IsClear(p.x,0,p.z,q.x,0,q.z,{ignorewalls=false,ignorecreep=true,allowocean=false})
end
local function drift(a,e,c,dir,allow)
    local i=a.inst
    local p=i:GetPosition()
    local best,score
    for _,turn in ipairs({0,21,-21,40,-40,68,-68,95,-95,145,-145,180}) do
        local angle=dir+turn
        local q=point(p,angle,3.7)
        if passable(p,q) then
            local cost=math.abs(turn)
            if cracked(q) then cost=cost+63 end
            if cracked(point(p,angle,1.35)) then cost=cost+42 end
            if allow then cost=cost+allow(q) end
            if not score or cost<score then score,best=cost,angle end
            if cost<=0 then break end
        end
    end
    if best then i.components.locomotor:RunInDirection(best) a.moving=e
    else c.dodge(a,e) end
    return true
end
local function cover(a,e,c,away,dist)
    local i,d=a.inst,a.duel
    local p,q=i:GetPosition(),e:GetPosition()
    if not d.covering then
        print("[Campfire] NOVA_RUN",a.key,math.floor(dist))
        d.covering=true
    end
    local safe=util.IsSupernovaBlockedAtXZ(q.x,q.z,p.x,p.z,util.FindSupernovaBlockersNearXZ(p.x,p.z))
    local field=TheWorld.Map:IsPointInWagPunkArenaAndBarrierIsUp(q:Get())
    if (safe or not field and dist>util.SupernovaNoArenaRange+.65) and not cracked(p) then
        if i.components.health:GetPercent()<.77 and Vitals.recover(i,true) then return true end
        a.stop(a)
        return true
    end
    local nearest,best
    for _,w in ipairs(TheSim:FindEntities(p.x,0,p.z,28,{"lunarsupernovablocker"},{"INLIMBO"})) do
        local centre=w:GetPosition()
        local pos=point(centre,e:GetAngleToPoint(centre:Get()),math.min(3.45,w:GetPhysicsRadius(.7)+1))
        local distance=p:DistSq(pos)
        if (not best or distance<best) and TheWorld.Map:IsPassableAtPoint(pos:Get()) and not cracked(pos) and
            util.IsSupernovaBlockedAtXZ(q.x,q.z,pos.x,pos.z,{w}) then
            nearest,best=pos,distance
        end
    end
    if nearest then
        if not d.coverAt or GetTime()>=d.coverAt then
            i.components.locomotor:GoToPoint(nearest,nil,true)
            a.moving=nearest d.coverAt=GetTime()+.37
        end
        return true
    end
    return drift(a,e,c,away)
end

local function escapeSlam(a,e,c,face,away,flank,dist,age,side)
    if age>2.65 then return false end
    local q=e:GetPosition()
    local left,right=point(q,face+45,3),point(q,face-45,3)
    local p=a.inst:GetPosition()
    local function risk(pt)
        local near=math.sqrt(math.min(pt:DistSq(left),pt:DistSq(right)))
        return math.max(0,6.1-near)*45
    end
    if flank>149 and risk(p)==0 and not cracked(p) then return false end
    if dist>9.1 and not cracked(p) then a.stop(a) return true end
    -- While targeted, use the early part of the wind-up to leave the
    -- whole arc. Once the boss stops turning, run out of the nearer palm.
    local turn=(away-face+540)%360-180
    local edge=turn>0 and 1 or -1
    if math.abs(turn)<8 then edge=side end
    local dir=away+edge*(flank>53 and 46 or 5)
    if age>1.12 and flank>109 then dir=face+180 end
    if age>1.5 and age<2.59 and flank>136 and risk(p)==0 and not cracked(p) then
        a.stop(a) return true
    end
    return drift(a,e,c,dir,risk)
end

function Scion.move(a,e,c,now,state,dist,touch,strike)
    local d,i=a.duel,a.inst
    local face=e.Transform:GetRotation()
    local away=e:GetAngleToPoint(i.Transform:GetWorldPosition())
    local turn=(away-face+540)%360-180
    local flank=math.abs(turn)
    local side=a.key=="lin" and 1 or -1
    local age=e.sg and e.sg:GetTimeInState() or 0
    local lead=e.components.combat.target==i
    local p=i:GetPosition()
    if state=="supernova" and age>1.32 or state=="supernova_charging" or state=="supernova_burst_pre"
        or state=="supernova_burst_loop" then
        return cover(a,e,c,away,dist)
    end
    if d.covering then d.covering=nil d.coverAt=nil end
    if state=="dash_pre" then
        -- Early tracking is too strong to circle in place. Open a gap,
        -- then cut across the charge once its turn rate starts to decay.
        if (lead or flank<43) and age<.36 and dist<=touch and strike(a,e) then return true end
        if not lead and flank>65 then
            if age<.98 and dist<=touch and strike(a,e) then return true end
            if dist<5.55 then return drift(a,e,c,away) end
            a.stop(a)
            return true
        end
        if age<1.87 then
            d.dashSide=flank>15 and (turn>0 and 1 or -1) or side
            if dist<11.5 then return drift(a,e,c,away) end
            a.stop(a) return true
        end
        return drift(a,e,c,face+(d.dashSide or side)*81)
    elseif state=="dash_loop" or state=="dash_pst" and age<.25 then
        local lateral=dist*math.abs(math.sin(turn*DEGREES))
        if flank>104 and dist>5.3 then
            -- Follow the actual dash instead of losing aggro off screen.
            return drift(a,e,c,face)
        end
        local escape=flank>6 and (turn>0 and 1 or -1) or d.dashSide or side
        if lateral<5.2 then return drift(a,e,c,face+escape*82) end
        return drift(a,e,c,face+escape*8)
    elseif state=="slam" and escapeSlam(a,e,c,face,away,flank,dist,age,side) then
        return true
    end
    if cracked(p) or dist>touch and dist<=9 and cracked(point(p,away+180,1.4)) then
        return drift(a,e,c,away+side*104)
    end
    return false
end
return Scion
