-- Read the enemy's visible swing and attack timing. A player's own attack
-- has to finish before the next run. Step out early and wait at bait range.
local Vitals=require("campfire_vitals")
local Kite={}
local styles={
    deerclops={wind=1.46,range=10.35,lead=.53},
    bearger={wind=1.105,range=7.95,lead=.38},
    moose={wind=.79,lead=.47},
    leif={wind=1.18,lead=.55},
    spiderqueen={wind=.93,lead=.47},
}
local function close(a,e)
    local i=a.inst
    local d,now=a.duel,GetTime()
    local dist=math.sqrt(i:GetDistanceSqToInst(e))
    if d and (d.closing~=e or now-(d.followAt or 0)>.8 or dist+.18<(d.bestRange or math.huge)) then
        d.followSince=now
        d.bestRange=dist
        d.closing=e
        d.detour=nil
    end
    if d then d.followAt=now end
    if d and now-(d.followSince or now)>.58 then
        if not d.detour or now>d.detourUntil or i:GetPosition():DistSq(d.detour)<.5 then
            local p=e:GetPosition()
            local face=e:GetAngleToPoint(i.Transform:GetWorldPosition())*DEGREES
            local side=(a.key=="lin" and 1 or -1)
            local offset=FindWalkableOffset(p,face+side*1.35,math.max(1.8,e:GetPhysicsRadius(.8)+1.45),16,true,true)
            if offset then
                d.detour=p+offset
                d.detourUntil=now+1.9
                d.bestRange=dist
            end
        end
        if d.detour then
            if (d.flankAfter or 0)<now then
                i.components.locomotor:GoToPoint(d.detour,nil,true)
                d.flankAfter=now+.45
                a.moving=d.detour
            end
            return
        end
    end
    if i:IsNear(e,15) then
        i.components.locomotor:RunInDirection(i:GetAngleToPoint(e.Transform:GetWorldPosition()))
        a.moving=e
    else a.approach(a,e,3.15) end
end
local function sprout(a,e,now)
    local d,i=a.duel,a.inst
    local axe=Vitals.find(i,"axe") or Vitals.find(i,"goldenaxe")
    if not axe and not Vitals.canmake(i,"axe") then return end
    local saved=d.sprout
    local function ready(o)
        return o and o:IsValid() and not o:IsInLimbo() and o.components.workable
            and o.components.workable:CanBeWorked() and o.components.workable:GetWorkAction()==ACTIONS.CHOP
            and (not o._link or o._link==e) and (not a.blocked[o.GUID] or a.blocked[o.GUID]<now)
    end
    if ready(saved) and (d.cutUntil or 0)>now then return saved,axe end
    if saved then
        if ready(saved) then a.blocked[saved.GUID]=now+8 end
        d.sprout=nil
    end
    if (d.lookForSprouts or 0)>now then return end
    d.lookForSprouts=now+.4
    local peer=a.group[a.key=="lin" and "man" or "lin"]
    local partner=peer and peer.duel and peer.duel.sprout
    local p=e:GetPosition()
    local best,dist
    for _,o in ipairs(TheSim:FindEntities(p.x,0,p.z,32,{"mushroomsprout"},{"INLIMBO","burnt","fire","burning"})) do
        if o~=partner and ready(o) and (not d.centre or o:GetPosition():DistSq(d.centre)<(TUNING.TOADSTOOL_DEAGGRO_DIST-3)^2) then
            local delta=i:GetDistanceSqToInst(o)
            if not best or delta<dist then best=o dist=delta end
        end
    end
    if best then
        d.sprout=best
        d.cutUntil=now+12
        return best,axe
    end
end
-- Stay inside the mushroom clearing. Backing straight away from a slam
-- on its outer edge breaks pursuit. Pick a safe point on the same ring.
local function skirt(a,e,hazard,c,radius)
    local i,d=a.inst,a.duel
    local middle=d.centre
    if not middle then c.dodge(a,hazard) return end
    local p=i:GetPosition()
    local origin=hazard:GetPosition()
    local angle=hazard:GetAngleToPoint(p:Get())*DEGREES
    local side=a.key=="lin" and 1 or -1
    local limit=(TUNING.TOADSTOOL_DEAGGRO_DIST or 25)-2.5
    local best,score
    for _,offset in ipairs({0,.32,-.32,.64,-.64,.96,-.96,1.28,-1.28,1.57,-1.57,1.9,-1.9,2.3,-2.3,3.14}) do
        local theta=angle+side*offset
        local q=origin+Vector3(radius*math.cos(theta),0,-radius*math.sin(theta))
        local centreDist=q:DistSq(middle)
        local value=centreDist*.065+p:DistSq(q)
        if centreDist<limit*limit and (not score or value<score) and
            TheWorld.Map:IsPassableAtPoint(q:Get()) and TheWorld.Pathfinder:IsClear(p.x,0,p.z,q.x,0,q.z,{ignorewalls=false,ignorecreep=true,allowocean=false}) then
            best=q score=value
        end
    end
    if not best then c.dodge(a,hazard)
    elseif p:DistSq(best)<.32 then a.stop(a)
    else i.components.locomotor:RunInDirection(i:GetAngleToPoint(best:Get())) a.moving=hazard end
end
local function toad(a,e,c,now,state,dist,touch,strike)
    local i,d=a.inst,a.duel
    local co=e.components.combat
    local target=co.target
    local center=d.centre
    local edge=center and i:GetPosition():DistSq(center)>(TUNING.TOADSTOOL_DEAGGRO_DIST-4)^2
    if state=="pound_pre" or state=="pound" or state=="pound_pst" and now-d.changed<.48 then
        if dist<9.35 or edge then skirt(a,e,e,c,9.9) else a.stop(a) end
        return true
    end
    if state~="mushroombomb" and (d.scanBomb or 0)<=now then
        d.scanBomb=now+.2
        d.bomb=FindEntity(i,4.25,function(o)
            return o.prefab=="mushroombomb" or o.prefab=="mushroombomb_dark"
        end,nil,{"INLIMBO","player","campfire_friend"})
    end
    if d.bomb and d.bomb:IsValid() and i:IsNear(d.bomb,4.1) then skirt(a,e,d.bomb,c,5) return true end
    -- When the target is lost, actually land another blow to re-engage.
    -- Keep one person fighting if the partner is cutting a sprout.
    local peer=a.group[a.key=="man" and "lin" or "man"]
    local together=peer and peer.prey==e and peer.duel and peer.duel.boss and not peer.inst.cf.down
    local lead=together and target==i
    local tooFar=center and e:GetPosition():DistSq(center)>11*11
    local anchor=lead and tooFar or not target or edge
    if anchor then
        d.sprout=nil
        if strike(a,e) then d.landed=true
        elseif dist>touch-.15 then close(a,e)
        elseif tooFar and center and now-(d.changed or now)>.38 then
            i.components.locomotor:RunInDirection(i:GetAngleToPoint(center:Get())) a.moving=e
        else a.stop(a) end
        return true
    end
    local mushroom,axe=sprout(a,e,now)
    if mushroom then
        if not axe then
            if Vitals.make(i,"axe") then
                i.sg:GoToState("build")
                print("[Campfire] MADE",a.key,"axe")
            end
            return true
        end
        a.stage="砍掉连着蟾蜍的蘑菇树"
        if not i:IsNear(mushroom,2.1) then close(a,mushroom) return true end
        local w=mushroom.components.workable
        local n=w:GetWorkLeft()
        a.stop(a)
        i:FacePoint(mushroom.Transform:GetWorldPosition())
        i.sg:GoToState("axe")
        w:WorkedBy(i,a.key=="lin" and 1.35 or 1)
        if axe:IsValid() then axe.components.finiteuses:Use(1) end
        if not mushroom:IsValid() or not w:CanBeWorked() or w:GetWorkLeft()<n then
            d.last=now d.cutUntil=now+9
        end
        if not mushroom:IsValid() or not w:CanBeWorked() or w:GetWorkLeft()<=0 then
            d.sprout=nil d.lookForSprouts=0
            print("[Campfire] SEVER",a.key,e.prefab,e.level or 0,math.floor(e.components.health.currenthealth))
        end
        return true
    end
    a.stage=e.prefab=="toadstool_dark" and "迎战悲惨的毒菌蟾蜍" or "迎战毒菌蟾蜍"
    if i.components.hunger.current<40 and Vitals.eat(i) then return true end
    if strike(a,e) then d.landed=true
    elseif dist>touch-.15 then close(a,e)
    else a.stop(a) end
    return true
end
-- The two flying bosses lock one victim at the start of the swing. Only
-- that victim needs to finish the dodge. Both leave room before the next
-- windup because the boss is free to switch targets between attacks.
local function flying(a,e,c,now,state,cd,dist,range,touch,strike)
    local i,d=a.inst,a.duel
    local co=e.components.combat
    local bee=a.job.boss=="beequeen"
    local warn=bee and .57 or .63
    local launch=math.sqrt(co:CalcAttackRangeSq(i))-.04
    local safe=range+.78
    local lead=co.target==i
    local target=e.sg and e.sg.statemem and e.sg.statemem.target or co.target
    local aim=target==i
    local age=now-(d.changed or now)
    if a.inspectDuel and (d.trace or 0)<34 then
        d.trace=(d.trace or 0)+1
        print("[Campfire] KITE_FRAME",a.key,math.floor(now*30),state,math.floor(cd*30),math.floor(dist*10),
            math.floor(launch*10),math.floor(range*10),aim,lead,i.sg.currentstate.name)
    end
    if a.inspectDuel and d.lastTell~=d.changed and state=="attack" then
        d.lastTell=d.changed
        print("[Campfire] WINDUP",a.key,e.prefab,state,math.floor(dist*10),math.floor(cd*10),d.hits,aim)
    end
    if state=="attack" and age<warn and aim then
        local armour=i.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY)
        if armour and armour.prefab=="armormarble" and i.components.health:GetPercent()>.66 and
            armour.components.armor:GetPercent()>.13 and dist<touch+.15 and
            (Vitals.find(i,"perogies") or Vitals.find(i,"trailmix")) and not e.enraged and strike(a,e) then
            d.landed=true return true
        end
        if dist<safe then c.dodge(a,e) else a.stop(a) end
        return true
    end
    if state:find("pound",1,true) or state:find("slam",1,true) then
        if dist<11 then c.dodge(a,e) else a.stop(a) end
        return true
    end
    if state=="transform_fire" or state=="transform" or e.components.health:IsInvincible() then
        if dist<8 then c.dodge(a,e) else a.stop(a) end
        return true
    end
    local body=i.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY)
    if body and body.prefab=="armormarble" and i.components.health:GetPercent()>.62 and
        (Vitals.find(i,"perogies") or Vitals.find(i,"trailmix")) and not e.enraged then
        if not d.armoured then
            d.armoured=true
            print("[Campfire] ARMOURED",a.key,e.prefab)
        end
        if strike(a,e) then d.landed=true
        elseif dist>touch-.18 then close(a,e)
        else a.stop(a) end
        return true
    end
    local far=d.centre and e:GetPosition():DistSq(d.centre) or 0
    if far>16^2 and (not d.orbit or now>=d.orbit) then
        d.recentre=now+math.min(4,math.sqrt(far)/5)
        d.orbit=now+6
    end
    if (d.recentre or 0)>now and far>7^2 then
        if i:GetPosition():DistSq(d.centre)>2^2 then
            i.components.locomotor:RunInDirection(i:GetAngleToPoint(d.centre:Get()))
            a.moving=e
            return true
        end
        d.recentre=nil
    end
    if d.add and d.add:IsValid() and (d.count or 0)>2 and cd>1.1 and i:IsNear(d.add,3.1) and strike(a,d.add) then return true end
    if state=="attack" and not aim and cd>.69 then
        if strike(a,e) then d.landed=true else close(a,e) end
        return true
    end
    local passive=(state=="spawnguards" or state=="screech") and age<.56
        or state=="stunned" or state=="sleep" or state=="frozen" or state=="lavae"
    if co.target and not passive and cd<=(bee and .82 or .86) then
        if dist>launch+1.05 then close(a,e)
        elseif dist<launch-.22 or cd>.14 and dist<launch+.25 then c.dodge(a,e)
        elseif cd==0 and dist>launch+.14 then a.stop(a)
        elseif not lead then
            if dist>launch then close(a,e) else a.stop(a) end
        else
            -- Run across the approach rather than pulling a fast flyer
            -- straight out of its territory. The victim can accelerate away
            -- without first reversing direction as the attack starts.
            local centre=d.centre or e:GetPosition()
            d.centre=centre
            local pos=i:GetPosition()
            local away=i:GetAngleToPoint(e.Transform:GetWorldPosition())+180
            local bend=dist>launch+.42 and 101 or bee and 74 or 60
            local choice,score=nil,-math.huge
            for _,side in ipairs({1,-1}) do
                local heading=away+bend*side
                local p=pos+Vector3(math.cos(heading*DEGREES)*3.2,0,-math.sin(heading*DEGREES)*3.2)
                if TheWorld.Map:IsPassableAtPoint(p:Get()) then
                    local value=-p:DistSq(centre)+(side==d.side and 65 or 0)
                    if value>score then score=value choice=side end
                end
            end
            if choice then
                d.side=choice
                i.components.locomotor:RunInDirection(away+bend*choice)
                a.moving=e
            else c.dodge(a,e) end
        end
        return true
    end
    if strike(a,e) then d.landed=true return true end
    if dist>touch-.13 then close(a,e) else a.stop(a) end
    return true
end
-- A daywalker leaps in a straight line once the crouch begins. Run across
-- that line instead of racing it backwards, then use its recovery frames.
local function sidestep(a,e,c,angle)
    local i=a.inst
    local p=i:GetPosition()
    for _,r in ipairs({0,25,-25,180,145,215}) do
        local dir=angle+r
        local endpt=p+Vector3(math.cos(dir*DEGREES)*4.6,0,-math.sin(dir*DEGREES)*4.6)
        if TheWorld.Map:IsPassableAtPoint(endpt:Get()) and
            TheWorld.Pathfinder:IsClear(p.x,0,p.z,endpt.x,0,endpt.z,{ignorewalls=false,ignorecreep=true,allowocean=false}) then
            i.components.locomotor:RunInDirection(dir)
            a.moving=e
            return
        end
    end
    c.dodge(a,e)
end
local function daywalker(a,e,c,now,state,cd,dist,touch,strike)
    local d,i=a.duel,a.inst
    local target=e.components.combat.target
    local lead=target==i
    local facing=e.Transform:GetRotation()
    local age=e.sg:GetTimeInState()
    local rotation=(e:GetAngleToPoint(i.Transform:GetWorldPosition())-facing+540)%360-180
    local delta=math.abs(rotation)
    local side=delta<3 and (a.key=="man" and -1 or 1) or (rotation>=0 and 1 or -1)
    local leap=state=="attack_pounce_pre" or state=="attack_pounce" and age<.49
    local slam=state=="attack_slam_pre" or state=="attack_slam" and age<.96
    if leap and dist<13 and (delta<108 or dist<3.25) or slam and dist<11 then
        if not d.crossUntil or d.crossUntil<now then
            d.crossDir=facing+side*(slam and 115 or 92)
            d.crossUntil=now+(slam and .75 or .52)
        end
        sidestep(a,e,c,d.crossDir)
        return true
    end
    local exhausted=state:find("tired",1,true)~=nil
    if not exhausted and lead and (cd<=.73 or state=="taunt" or state=="run") and dist<7.5 then
        local angle=i:GetAngleToPoint(e.Transform:GetWorldPosition())
        sidestep(a,e,c,angle+(a.key=="lin" and 1 or -1)*(dist<3.3 and 130 or 95))
        return true
    end
    if not lead and not exhausted and cd<=.65 and dist<4 and delta<95 then
        sidestep(a,e,c,facing+side*100)
        return true
    end
    if strike(a,e) then d.landed=true
    elseif dist>touch-.1 then close(a,e)
    else a.stop(a) end
    return true
end
-- The ancient guardian keeps turning while it paws the ground. Make room
-- first, then cross its final heading instead of racing its charge.
local function guardian(a,e,c,now,state,cd,dist,range,touch,strike)
    local d,i=a.duel,a.inst
    local age=e.sg:GetTimeInState()
    local facing=e.Transform:GetRotation()
    local rotation=(e:GetAngleToPoint(i.Transform:GetWorldPosition())-facing+540)%360-180
    local delta=math.abs(rotation)
    local side=delta<6 and (a.key=="man" and -1 or 1) or rotation>0 and 1 or -1
    local lead=e.components.combat.target==i
    local function pass(angle,duration)
        if not d.crossUntil or now>d.crossUntil then
            d.crossDir=angle
            d.crossUntil=now+duration
        end
        sidestep(a,e,c,d.crossDir)
    end
    local function punish()
        if strike(a,e) then d.landed=true
        elseif dist>touch-.11 then close(a,e)
        else a.stop(a) end
        return true
    end
    if state=="run_start" then
        if not lead and delta>70 then return punish() end
        if age<.74 and not d.chargeCover and (d.nextCoverScan or 0)<now then
            d.nextCoverScan=now+.36
            local p=i:GetPosition()
            local best
            for _,pillar in ipairs(TheSim:FindEntities(p.x,0,p.z,9,{"charge_barrier"},{"INLIMBO","burning","burnt"})) do
                local q=pillar:GetPosition()
                local v=q-e:GetPosition()
                local length=math.sqrt(v.x*v.x+v.z*v.z)
                if length>3.6 and length<17 then
                    local goal=q+v*(2.9/length)
                    local cost=math.sqrt(p:DistSq(goal))
                    if TheWorld.Map:IsPassableAtPoint(goal:Get()) and cost<(1.62-age)*5.25 and (not best or cost<best) then
                        d.chargeCover={goal=goal,untiltime=now+2.5-age,wall=pillar}
                        best=cost
                    end
                end
            end
            if d.chargeCover and a.inspectDuel then print("[Campfire] GUARD_COVER",a.key,d.chargeCover.wall.prefab) end
        end
        if d.chargeCover and d.chargeCover.wall:IsValid() and d.chargeCover.untiltime>now then
            if i:GetPosition():DistSq(d.chargeCover.goal)<.83^2 then a.stop(a)
            else require("campfire_navigation").steer(a,d.chargeCover.goal) end
            return true
        end
        if age<1.38 and dist<12.6 then c.dodge(a,e)
        elseif age>=1.31 then pass(facing+side*92,.92)
        else a.stop(a) end
        return true
    end
    if state=="run" or state=="runningattack" and age<.13 or state=="run_stop" and age<.22 then
        if d.chargeCover and now<d.chargeCover.untiltime and d.chargeCover.wall:IsValid() and
           i:GetPosition():DistSq(d.chargeCover.goal)<1.7^2 and dist>4.7 then a.stop(a)
        elseif delta<107 and dist<22 or dist<range+1 then pass(facing+side*90,.39)
        else close(a,e) end
        return true
    end
    d.chargeCover=nil
    if state=="leap_attack_pre" then
        if age<.49 then return punish() end
        pass(facing+side*93,.89)
        return true
    end
    if state=="leap_attack" then pass(facing+side*92,.35) return true end
    if state=="stomp" and age>.35 and age<2.5 and dist<10 then c.dodge(a,e) return true end
    if (state=="bite" or state=="attack") and age<.59 and dist<range+1.3 and lead then c.dodge(a,e) return true end
    if state:find("stun",1,true) and dist<touch then d.guardStunned=true end
    if state=="idle" and lead and cd<.35 and dist<range+.8 then
        c.dodge(a,e)
        return true
    end
    return punish()
end
-- Mutated attacks can keep hitting after a single dodge. Move out of
-- the whole flurry before trying to recover attack time.
local function mutated(a,e,c,now,state,cd,dist,touch,strike)
    local i,d=a.inst,a.duel
    local age=now-(d.changed or now)
    local face=e:GetAngleToPoint(i.Transform:GetWorldPosition())
    local angle=math.abs((e.Transform:GetRotation()-face+180)%360-180)
    local aim=i:GetAngleToPoint(e.Transform:GetWorldPosition())
    local side=aim+(a.key=="lin" and 98 or -98)
    local function out(r)
        if dist<r then c.dodge(a,e) else a.stop(a) end
        return true
    end
    if e.prefab=="mutatedwarg" then
        if state=="flamethrower_pre" or state=="flamethrower_loop" then
            if dist<4.2 then return out(7.8) end
            if angle<122 and dist<13 then sidestep(a,e,c,side) else a.stop(a) end
            return true
        end
        if (state=="attack" and age<.6 or state=="attack_icing" and age<1.1 or cd>0 and cd<.58) and angle<105 then return out(6.8) end
    elseif e.prefab=="mutatedbearger" then
        if state:sub(1,12)=="attack_combo" or state=="attack" then
            local window=state=="attack_combo1" and 1.14 or 1.01
            local lead=e.components.combat.target==i
            if age<window then
                -- Its swipe is frontal. The target draws the combo
                -- outwards while the second fighter stays on its flank.
                if angle>=110 then
                    if strike(a,e) then d.landed=true
                    elseif dist>touch-.24 then close(a,e) else a.stop(a) end
                    return true
                end
                if lead and angle<48 and dist>4.1 and age>.33 then return out(9.1) end
                local delta=(face-e.Transform:GetRotation()+180)%360-180
                local turn=math.abs(delta)<9 and (a.key=="lin" and 1 or -1) or delta>0 and 1 or -1
                if dist>12 and not lead then close(a,e)
                elseif dist>8.8 and lead then a.stop(a)
                else sidestep(a,e,c,aim-turn*(dist>5 and 61 or 98)) end
                return true
            end
        end
        if state=="pound" and age<1.74 then return out(10.4) end
    elseif e.prefab=="mutateddeerclops" then
        if state:find("lance",1,true) or state:find("laser",1,true) or state:find("beam",1,true) then
            if angle<120 and dist<17 then sidestep(a,e,c,side) return true end
        elseif state=="attack" and age<1.38 or cd>0 and cd<.46 then
            if angle<112 then sidestep(a,e,c,side) return true end
        end
    else return false end
    if strike(a,e) then d.landed=true
    elseif dist>math.max(1.5,touch-.31) then close(a,e)
    else a.stop(a) end
    return true
end
local function lunar(a,e,c,now,state,cd,dist,touch,strike)
    local i,d=a.inst,a.duel
    local age=now-(d.changed or now)
    local aim=i:GetAngleToPoint(e.Transform:GetWorldPosition())
    local facing=e:GetAngleToPoint(i.Transform:GetWorldPosition())
    local flank=math.abs((e.Transform:GetRotation()-facing+180)%360-180)
    local side=a.key=="lin" and 1 or -1
    local heading=aim+side*95
    local phase=e.prefab
    local function clear(r)
        if dist<r then c.dodge(a,e) else a.stop(a) end
        return true
    end
    if phase=="alterguardian_phase1" or phase=="alterguardian_phase1_lunarrift" then
        if state=="roll_start" or state=="roll" then
            if dist<4.8 or dist<15 and flank<59 then sidestep(a,e,c,heading)
            else a.stop(a) end
            return true
        elseif state=="tantrum" or state=="tantrum_pre" then return clear(6.2) end
    elseif phase=="alterguardian_phase2" then
        if state=="spin_pre" or state=="spin_loop" then
            if dist<7.2 then c.dodge(a,e)
            elseif dist<13 and flank<51 then sidestep(a,e,c,heading)
            else a.stop(a) end
            return true
        end
        if state=="atk_spike" and age<1.82 then sidestep(a,e,c,heading) return true end
        if (state=="atk_chop" and age<.84 or cd>0 and cd<.47 and e.components.combat.target==i) then return clear(6.7) end
    elseif phase=="alterguardian_phase3" then
        if state=="atk_stab" and age<1.64 then return clear(5.15) end
        if (state=="atk_beam" or state=="atk_sweep") and flank<115 and dist<16 then
            sidestep(a,e,c,heading)
            return true
        end
        if state=="atk_traps" and age<2.6 and dist<8 then sidestep(a,e,c,heading) return true end
    else return false end
    if strike(a,e) then d.landed=true
    elseif dist>math.max(1.6,touch-.32) then close(a,e)
    else a.stop(a) end
    return true
end
-- A beam damages players continuously and restores health to the robot.
-- React to the visible warning circle and keep a way back to the fight.
function Kite.orbital(a,e,c,now)
    local i,d=a.inst,a.duel
    local p=i:GetPosition()
    if (d.beamScan or 0)<=now then
        d.beamScan=now+.13
        d.rings={}
        for _,o in ipairs(TheSim:FindEntities(p.x,0,p.z,16,{"FX"},{"INLIMBO"})) do
            if o.prefab=="wagboss_beam_fx" then d.rings[#d.rings+1]=o end
        end
    end
    if not d.rings or not d.rings[1] then return false end
    local closest,dsq,warning
    local circles={}
    for _,ring in ipairs(d.rings) do
        if ring:IsValid() and not ring:IsInLimbo() then
            local centre=ring:GetPosition()
            local dist=centre:DistSq(p)
            if not dsq or dist<dsq then closest,dsq=ring,dist end
            if ring.AnimState:IsCurrentAnimation("beam_pre") and dist<6.6^2 then warning=true end
            circles[#circles+1]=centre
        end
    end
    if not closest then return false end
    local enemy=e:GetPosition()
    local avoid=warning or dsq<5.6^2
    if not avoid and p:DistSq(enemy)<10^2 then
        for _,q in ipairs(circles) do if q:DistSq(enemy)<4.4^2 then avoid=true break end end
    end
    if not avoid then return false end
    if i.sg:HasStateTag("busy") then return true end
    if (d.beamNotice or 0)<now then
        d.beamNotice=now+6
        print("[Campfire] AVOID_BEAM",a.key,#circles,math.floor(10*math.sqrt(dsq)))
    end
    local best,angle
    local side=a.key=="lin" and 1 or -1
    local base=closest:GetAngleToPoint(p:Get())+side*15
    for n=0,15 do
        local heading=base+side*22.5*n
        local delta=Vector3(math.cos(heading*DEGREES),0,-math.sin(heading*DEGREES))
        local target=p+delta*5
        local nextp=p+delta*1.6
        local safety=100
        for _,q in ipairs(circles) do
            safety=math.min(safety,math.sqrt(q:DistSq(target))+math.sqrt(q:DistSq(nextp))*.8)
        end
        local score=math.min(safety,13)-math.abs(math.sqrt(target:DistSq(enemy))-6)*.45
        if (not best or score>best) and TheWorld.Map:IsPassableAtPoint(target:Get()) and
            not TheWorld.Map:IsGroundTargetBlocked(target) and
            TheWorld.Pathfinder:IsClear(p.x,0,p.z,target.x,0,target.z,{ignorewalls=false,ignorecreep=true,allowocean=false}) then
            best,angle=score,heading
        end
    end
    if not angle then c.dodge(a,closest)
    elseif dsq>6^2 and not warning and i.components.health:GetPercent()<.76 and Vitals.recover(i,true) then return true
    elseif dsq>6^2 and not warning and p:DistSq(enemy)>6^2 then a.stop(a)
    else
        i.components.locomotor:RunInDirection(angle)
        a.moving=closest
    end
    return true
end
local function machine(a,e,c,now,state,cd,dist,touch,strike)
    local i,d=a.inst,a.duel
    local age=e.sg and e.sg:GetTimeInState() or 0
    local face=e.Transform:GetRotation()
    local away=e:GetAngleToPoint(i.Transform:GetWorldPosition())
    local flank=math.abs((away-face+540)%360-180)
    local side=a.key=="lin" and 1 or -1
    local function gap(radius)
        if dist<radius then sidestep(a,e,c,away+side*12) else a.stop(a) end
        return true
    end
    if e.prefab=="wagboss_robot" then
        -- Both of the machine's feet hit all around it. Get outside the
        -- entire circle during the repeating kicks, not just the first one.
        if state=="tantrum_pre" or state=="tantrum_loop" then return gap(5.25) end
        if state=="stomp" and age<1.05 or state=="taunt" and age<.57 then return gap(4.75) end
        if state=="leap_pre" or state=="leap" or state=="leap_pst" and age<.27 then
            -- A jump tracks its target until impact. Open the gap while
            -- both feet are still on the ground. The second player moves
            -- away from the projected landing instead of circling into it.
            local lead=e.components.combat.target
            if lead==i or not lead and flank<60 then
                if state=="leap_pre" then
                    d.leapSide=away
                    if dist>13 then a.stop(a) return true end
                end
                sidestep(a,e,c,dist<2 and (d.leapSide or away) or away)
            elseif lead and lead:IsValid() then
                if state=="leap_pre" and age<.74 and flank>=60 and strike(a,e) then return true end
                if i:IsNear(lead,6) then sidestep(a,e,c,lead:GetAngleToPoint(i.Transform:GetWorldPosition()))
                elseif dist<5.1 then sidestep(a,e,c,away+side*23)
                elseif dist>9 and state=="leap" then close(a,e)
                else a.stop(a) end
            else return gap(6.4) end
            return true
        end
        if state=="leap_pst" then d.leapSide=nil end
        if state=="missiles" or state=="missiles_idle" or state=="missiles_pre2" or state=="missiles_hit" then
            if dist>touch+.45 then
                sidestep(a,e,c,away+side*125)
                return true
            end
        end
    elseif require("campfire_scion").move(a,e,c,now,state,dist,touch,strike) then
        return true
    end
    if i.components.health:GetPercent()<.7 and (d.healAt or 0)<now and not i.sg:HasStateTag("busy") then
        d.healAt=now+1.5
        if Vitals.recover(i,true) then return true end
    end
    if strike(a,e) then d.landed=true
    elseif dist>touch-.3 then close(a,e)
    else a.stop(a) end
    return true
end
function Kite.step(a,e,c,now,state,telegraph,cd,dist,range,touch,strike)
    local j,d=a.job,a.duel
    if j.boss=="wagboss_robot" or j.boss=="alterguardian_phase4_lunarrift" then
        return machine(a,e,c,now,state,cd,dist,touch,strike)
    end
    if j.boss=="sharkboi" then
        local age=now-(d.changed or now)
        local i=a.inst
        -- The fin is invulnerable. When it stops to dig, three actual
        -- hits can interrupt the dive and expose the shark on the ice.
        if state=="dive_dig_pre" or state=="dive_dig_loop" or state=="dive_dig_hit" or state=="dive_dig_stun" then
            if strike(a,e) then
                d.landed=true
                if state~="dive_dig_stun" then print("[Campfire] ICE_INTERRUPT",a.key,state,d.hits) end
            elseif dist>math.max(1.45,touch-.28) then close(a,e)
            else a.stop(a) end
        elseif state=="torpedo" or state=="torpedo_pre" or state=="dive_jump" or state=="dive_jump_pre" then
            if dist<10 then sidestep(a,e,c,i:GetAngleToPoint(e.Transform:GetWorldPosition())+(a.key=="man" and -96 or 96))
            else a.stop(a) end
        elseif (state=="attack1" or state=="attack2" or state=="attack3") and age<.9 or state=="ice_summon" and age<1.5 then
            if dist<6.3 then c.dodge(a,e) else a.stop(a) end
        elseif strike(a,e) then d.landed=true
        elseif dist>math.max(1.5,touch-.24) then close(a,e)
        else a.stop(a) end
        return true
    end
    if j.boss=="mutateddeerclops" or j.boss=="mutatedwarg" or j.boss=="mutatedbearger" then
        return mutated(a,e,c,now,state,cd,dist,touch,strike)
    end
    if j.boss=="alterguardian_phase1" or j.boss=="alterguardian_phase1_lunarrift" then return lunar(a,e,c,now,state,cd,dist,touch,strike) end
    if j.boss=="minotaur" then return guardian(a,e,c,now,state,cd,dist,range,touch,strike) end
    if j.boss=="daywalker" then return daywalker(a,e,c,now,state,cd,dist,touch,strike) end
    if j.boss=="eyeofterror" or j.boss=="twinofterror1" or j.boss=="twinofterror2" then
        local i=a.inst
        local charging=string.find(state,"charge",1,true) or string.find(state,"dash",1,true)
        local heading=e:GetAngleToPoint(i.Transform:GetWorldPosition())
        local delta=math.abs((heading-e.Transform:GetRotation()+180)%360-180)
        if charging and delta<65 and dist<13 then
            local angle=i:GetAngleToPoint(e.Transform:GetWorldPosition())+(a.key=="lin" and 92 or -92)
            local v=i:GetPosition()+Vector3(math.cos(angle*DEGREES)*3,0,-math.sin(angle*DEGREES)*3)
            if TheWorld.Map:IsPassableAtPoint(v:Get()) then
                i.components.locomotor:RunInDirection(angle)
                a.moving=e
            else c.dodge(a,e) end
        elseif telegraph and delta<75 and dist<range+.7 and now-d.changed<.72 and not charging then
            c.dodge(a,e)
        elseif strike(a,e) then d.landed=true
        elseif dist>touch-.15 then close(a,e)
        else a.stop(a) end
        return true
    end
    if j.boss=="antlion" then
        local i=a.inst
        local facing=i:GetAngleToPoint(e.Transform:GetWorldPosition())
        if state=="summonspikes" and now-(d.changed or now)<.93 then
            local steer=a.key=="lin" and 1 or -1
            local heading=facing+steer*(dist<3.3 and 100 or 77)
            i.components.locomotor:RunInDirection(heading)
            a.moving=e
        elseif strike(a,e) then d.landed=true
        elseif dist>touch-.16 then close(a,e)
        else a.stop(a) end
        return true
    end
    if j.boss=="toadstool" or j.boss=="toadstool_dark" then return toad(a,e,c,now,state,dist,touch,strike) end
    if j.boss=="dragonfly" or j.boss=="beequeen" then return flying(a,e,c,now,state,cd,dist,range,touch,strike) end
    local style=styles[j.boss]
    if not style then return false end
    local co=e.components.combat
    local actor=a.inst
    local safe=style.range or range+1.35
    local bait=math.sqrt(co:CalcAttackRangeSq(actor))-.38
    local engaged=co.target~=nil
    local age=now-(d.changed or now)
    local wind=state=="pound" and 1.24 or style.wind
    local preempt=engaged and not telegraph and cd>0 and cd<style.lead
    if d.lastTell~=d.changed then
        d.lastTell=d.changed
        if telegraph and a.inspectDuel then
            print("[Campfire] WINDUP",a.key,e.prefab,state,math.floor(dist*10),math.floor(cd*10),d.hits)
        end
    end
    if not telegraph and not engaged and not d.landed then
        if strike(a,e) then d.landed=true else close(a,e) end
        return true
    end
    if (telegraph and age<wind) or preempt or (d.reposition or 0)>now then
        if dist<(preempt and math.min(safe,bait+.8) or safe) then c.dodge(a,e) else a.stop(a) end
        return true
    end
    -- The pound doesn't start a regular swipe cooldown. Never step back in
    -- before the last ring has passed. If the target pauses, tempt it again.
    if cd<=.001 and engaged and not telegraph and d.landed then
        if dist>bait then close(a,e)
        elseif dist<bait-.95 then c.dodge(a,e)
        else a.stop(a) end
        return true
    end
    if cd>style.lead+(j.boss=="bearger" and .12 or .32) or not engaged or not d.landed then
        if strike(a,e) then d.landed=true return true end
        if dist>touch-.16 then close(a,e) else a.stop(a) end
    else
        if dist<bait then c.dodge(a,e)
        elseif dist>bait+.65 then close(a,e)
        else a.stop(a) end
    end
    return true
end
return Kite
