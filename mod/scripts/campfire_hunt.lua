-- Trapping uses the actual trap component and its catches. Never harvest another player's traps.
local Vitals=require("campfire_vitals")
local Hunt={}
local omit={"INLIMBO","NOCLICK","FX","fire","burning"}
local function valid(e) return e and e:IsValid() and not e:IsInLimbo() end
local function openHole(e)
    return valid(e) and e.prefab=="rabbithole" and not TheWorld.state.isspring and
        (not e.iscollapsed or not e.iscollapsed:value()) and e:IsOnValidGround()
end
local function keyFor(e)
    local p=e:GetPosition()
    return tostring(math.floor(p.x*2)).."_"..tostring(math.floor(p.z*2))
end
local function register(g,e)
    g.traps=g.traps or {}
    local p=e:GetPosition()
    local key=keyFor(e)
    if e.cf_trapKey and e.cf_trapKey~=key then g.traps[e.cf_trapKey]=nil end
    e.cf_trapKey=key
    g.trapRefs=g.trapRefs or {}
    g.trapRefs[key]=e
    g.traps[key]={x=p.x,z=p.z}
end
-- Keep a small map of warrens that either teammate physically passed.
function Hunt.note(a)
    if TheWorld.state.isspring then return end
    local p=a.inst:GetPosition()
    local known=a.group.warrens or {}
    a.group.warrens=known
    for _,e in ipairs(TheSim:FindEntities(p.x,0,p.z,38,nil,omit)) do
        if openHole(e) then
            local pt=e:GetPosition()
            known[keyFor(e)]={x=pt.x,z=pt.z}
        end
    end
end
local function remembered(a)
    if TheWorld.state.isspring then return end
    local p=a.inst:GetPosition()
    local h=a.group.home or p
    local best,score
    for key,pt in pairs(a.group.warrens or {}) do
        local d=(pt.x-p.x)^2+(pt.z-p.z)^2
        local base=(pt.x-h.x)^2+(pt.z-h.z)^2
        local worth=d+.6*base
        if d<320*320 and base<260*260 and (not score or worth<score) then
            local e,used
            for _,v in ipairs(TheSim:FindEntities(pt.x,0,pt.z,2.3,nil,omit)) do
                if openHole(v) and keyFor(v)==key then e=v end
                if v.prefab=="trap" then used=true end
            end
            if not e then a.group.warrens[key]=nil
            elseif not used and not a.claims[e] and not (a.blocked and (a.blocked[e.GUID] or 0)>GetTime()) then
                best,score=e,worth
            end
        end
    end
    return best
end
local function scan(a)
    local g=a.group
    local holes,traps={},{}
    local p=a.inst:GetPosition()
    local found={}
    for _,e in ipairs(TheSim:FindEntities(p.x,0,p.z,32,nil,omit)) do
        if e.prefab=="trap" and e.components.trap then
            table.insert(traps,e)
            if e.cf_trap==g.session then register(g,e) end
        elseif openHole(e) then table.insert(holes,e) end
    end
    local baited,best,distance=0,nil,math.huge
    for _,e in ipairs(holes) do
        local used=false
        for _,trap in ipairs(traps) do if e:IsNear(trap,2.25) then used=true break end end
        if not used and not a.claims[e] then
            local d=a.inst:GetDistanceSqToInst(e)
            if d<distance then best,distance=e,d end
        end
    end
    local count,uses,worn=0,0,0
    local seen={}
    for k,known in pairs(g.traps or {}) do
        local ref=g.trapRefs and g.trapRefs[k]
        local trap=valid(ref) and ref.cf_trap==g.session and not ref.components.inventoryitem:IsHeld() and ref or nil
        for _,e in ipairs(TheSim:FindEntities(known.x,0,known.z,1.5,nil,{"INLIMBO","FX","fire","burning"})) do
            if trap then break end
            if e.prefab=="trap" and e.cf_trap==g.session and e.components.trap and not e.components.inventoryitem:IsHeld() then
                trap=e
                break
            end
        end
        if trap and not seen[trap] then
            seen[trap]=true
            count=count+1
            local remaining=trap.components.finiteuses and trap.components.finiteuses:GetUses() or 0
            uses=uses+remaining
            if remaining<=2 then worn=worn+1 end
            if trap.components.trap:IsSprung() and not a.claims[trap] and not (a.blocked and (a.blocked[trap.GUID] or 0)>GetTime()) then
                table.insert(found,trap)
                baited=baited+1
            end
        else
            g.traps[k]=nil
            if g.trapRefs then g.trapRefs[k]=nil end
        end
    end
    if not best and count<10 and baited==0 then best=remembered(a) end
    if (TheWorld.state.iswinter or TheWorld.state.isautumn and TheWorld.state.seasonprogress>.5) and count<10 and baited==0 and a.group.home then
        local h=a.group.home
        local position=best and best:GetPosition()
        if not position or (position.x-h.x)^2+(position.z-h.z)^2>120^2 then best=remembered(a) or best end
    end
    local function cost(e)
        local dist=math.sqrt(a.inst:GetDistanceSqToInst(e))
        if g.home and (TheWorld.state.iswinter or a.inst.components.hunger.current<37) then
            local p=e:GetPosition()
            dist=dist+.72*math.sqrt((p.x-g.home.x)^2+(p.z-g.home.z)^2)
        end
        return dist
    end
    table.sort(found,function(l,r) return cost(l)<cost(r) end)
    return {holes=#holes,free=best~=nil,traps=count,uses=uses,worn=worn,ready=baited,distance=found[1] and math.floor(math.sqrt(a.inst:GetDistanceSqToInst(found[1]))) or 0,
        warren=best and math.floor(math.sqrt(a.inst:GetDistanceSqToInst(best))) or 0},best,found[1]
end
function Hunt.observe(a)
    local info=scan(a)
    return info
end
function Hunt.ready(a)
    local _,_,trap=scan(a)
    return trap
end
local function approach(a,target)
    if a.target~=target then
        a.stop(a)
        a.target=target
        a.claims[target]=a
        a.huntDeadline=GetTime()+16+math.sqrt(a.inst:GetDistanceSqToInst(target))/3.8
        a.trapBest=math.huge a.trapMoved=GetTime()
    end
    local d=a.inst:GetDistanceSqToInst(target)
    if d+2<(a.trapBest or math.huge) then a.trapBest=d a.trapMoved=GetTime()
    elseif GetTime()-(a.trapMoved or GetTime())>10 then
        a.blocked[target.GUID]=GetTime()+70
        a.huntDeadline=0
        return false
    end
    return a.approach(a,target,1.4)
end
-- In spring a spare rabbit trap can catch an attacking frog or spider.
-- Drop it on real ground within reach. The trap still needs to catch a
-- moving animal, and only its own harvest callback produces any food.
function Hunt.guard(a,e)
    local i=a.inst
    if not valid(e) or not e:HasTag("canbetrapped") or e:HasTag("untrappable") or
        not (e.prefab=="frog" or e.prefab=="spider" or e.prefab=="spider_warrior") or
        not e.components.combat or e.components.combat.target~=i or not i:IsNear(e,5.5) or
        e.components.follower and e.components.follower:GetLeader() or i:GetCurrentPlatform() or
        not (TheWorld.state.isspring or a.inst.components.health:GetPercent()<.65) or
        (a.trapGuard or 0)>GetTime() or i.sg:HasStateTag("busy") or a.duel or a.job and (a.job.directed or a.job.goal=="trapstock") or
        a.suspended and a.suspended.job and a.suspended.job.directed or a.group.shard~="surface" then return false end
    local item=Vitals.find(i,"trap")
    if not item or not item.components.trap or not item.components.trap:IsFree() then return false end
    local p=i:GetPosition()
    if not TheWorld.Map:IsPassableAtPoint(p:Get()) or TheWorld.Map:IsGroundTargetBlocked(p) or
        FindEntity(i,1.85,function(o) return o.prefab=="trap" or o:HasTag("fire") end,nil,omit) then return false end
    local approach=e:GetPosition()-p
    if approach:LengthSq()>.04 then
        local q=p+approach:GetNormalized()*math.min(1.25,math.sqrt(approach:LengthSq())*.7)
        if TheWorld.Map:IsPassableAtPoint(q:Get()) and not TheWorld.Map:IsGroundTargetBlocked(q) then p=q end
    end
    local placed=i.components.inventory:DropItem(item,true,false,p)
    if not valid(placed) then return false end
    placed.entity:SetCanSleep(false)
    placed:DoTaskInTime(8,function(t) t.entity:SetCanSleep(true) end)
    placed.cf_trap=a.group.session
    register(a.group,placed)
    a.trapGuard=GetTime()+18
    a.event=e.prefab=="frog" and "用备用陷阱挡住追来的青蛙" or "把备用陷阱放在蜘蛛追过来的路上"
    print("[Campfire] FIELD_TRAP",a.key,e.prefab,placed.GUID)
    return true
end
function Hunt.step(a,supply,finish,onlyCollect)
    local inst,job=a.inst,a.job
    local inv=inst.components.inventory
    local rabbit=Vitals.find(inst,"rabbit")
    if rabbit and not job.keepRabbits then
        if ACTIONS.MURDER.fn(BufferedAction(inst,nil,ACTIONS.MURDER,rabbit)) then
            inst.sg:GoToState("harvest")
            print("[Campfire] GAME",a.key,Vitals.count(inst,"smallmeat"))
            return finish(a,"收到了小肉，回去烤熟就能吃")
        end
        return finish(a,"没能处理猎物")
    end
    if job.checked then return finish(a,"检查了自家的陷阱") end
    if a.target and a.huntDeadline and GetTime()>a.huntDeadline then
        if a.blocked then a.blocked[a.target.GUID]=GetTime()+34 end
        a.huntDeadline=nil
        return finish(a,"暂时到不了陷阱")
    end
    if not job.place or not valid(a.huntHole) then
        local info,hole,trap=scan(a)
        if valid(a.target) and a.target.prefab=="trap" and a.target.components.trap:IsSprung() then trap=a.target end
        if trap then
            a.stage="收陷阱"
            if not approach(a,trap) then return end
            if trap.cf_trap~=a.group.session or not trap.components.trap:IsSprung() then return finish(a,"陷阱已经空了") end
            local previous=trap:GetPosition()
            local last=trap.components.finiteuses and trap.components.finiteuses:GetUses()<=1
            trap.components.trap:Harvest(inst)
            if last and not TheWorld.state.isspring then
                local spare=Vitals.find(inst,"trap")
                if spare and not FindEntity(inst,2.45,function(o) return o.prefab=="trap" and o:GetPosition():DistSq(previous)<1.15 end,nil,omit) then
                    local placed=inv:DropItem(spare,true,false,previous)
                    if valid(placed) then
                        placed.cf_trap=a.group.session
                        register(a.group,placed)
                        print("[Campfire] TRAP_REPLACED",a.key,placed.GUID)
                    end
                elseif not spare then print("[Campfire] TRAP_WORN",a.key) end
            end
            job.checked=true
            a.stop(a)
            inst.sg:GoToState("harvest")
            print("[Campfire] CHECKTRAP",a.key)
            return
        end
        if onlyCollect or not hole or info.traps>=10 then return finish(a,"附近没有合适的空兔洞") end
        a.huntHole=hole
        job.place=true
    end
    local hole=a.huntHole
    if not openHole(hole) then return finish(a,"这个兔洞已经封了") end
    local item=Vitals.find(inst,"trap")
    if not item then
        if not supply(a,"trap") or not a.job then return end
        item=Vitals.make(inst,"trap")
        if not item then return finish(a,"还做不了陷阱") end
        a.stop(a)
        inst.sg:GoToState("build")
        print("[Campfire] MADE",a.key,"trap")
        return
    end
    a.stage="布置陷阱"
    if a.claims[hole] and a.claims[hole]~=a then return finish(a,"伙伴已在这个洞口布置了") end
    if not approach(a,hole) then return end
    local p=hole:GetPosition()
    for _,e in ipairs(TheSim:FindEntities(p.x,0,p.z,2.25,nil,omit)) do
        if e.prefab=="trap" then return finish(a,"洞口已经有陷阱") end
    end
    local placed=inv:DropItem(item,true,false,p)
    if not valid(placed) then return finish(a,"陷阱没能放下") end
    placed.cf_trap=a.group.session
    register(a.group,placed)
    inst.sg:GoToState("harvest")
    print("[Campfire] TRAP",a.key,math.floor(p.x),math.floor(p.z))
    return finish(a,"兔洞口放了陷阱，等有收获再来")
end
-- Follow visible footprints only. A claw mark warns a hungry cook that the
-- next mound might lead to a monster. A commissioned warg hunt can press on.
local function clue(a,raid)
    local p=a.inst:GetPosition()
    local lead=a.job.trackLead
    if lead and GetTime()>lead.expiry then lead=nil a.job.trackLead=nil end
    local best,dist
    for _,o in ipairs(TheSim:FindEntities(p.x,0,p.z,TUNING.HUNT_SPAWN_DIST+.25,{"dirtpile"},omit)) do
        if o.prefab=="dirtpile" and o.components.activatable and o.components.activatable.inactive and
            (not a.claims[o] or a.claims[o]==a) and (a.blocked[o.GUID] or 0)<GetTime() then
            local q=o:GetPosition()
            local d=lead and ((q.x-lead.x)^2+(q.z-lead.z)^2) or a.inst:GetDistanceSqToInst(o)
            if not dist or d<dist then best=o dist=d end
        end
    end
    if best and not raid then
        local spot=best:GetPosition()
        for _,e in ipairs(TheSim:FindEntities(spot.x,0,spot.z,10,nil,{"INLIMBO"})) do
            if e.prefab=="animal_track" and e.AnimState and (e.AnimState:IsCurrentAnimation("clawed1") or
                e.AnimState:IsCurrentAnimation("clawed2") or e.AnimState:IsCurrentAnimation("clawed3")) then
                a.blocked[best.GUID]=GetTime()+180
                a.job.trackLead=nil
                a.event="爪印不对劲，换条路找肉"
                print("[Campfire] TRACK_RISK",a.key)
                return
            end
        end
    end
    return best,lead
end
function Hunt.tracks(a,ops,raid)
    local j,i=a.job,a.inst
    if not j or a.group.shard~="surface" or a.prey or a.duel or a.drops or a.bell or
        not TheWorld.components.hunter or i.cf.temperature<8 or Vitals.dark(i) or
        i.components.hunger.current<36 or i.components.health:GetPercent()<.73 then return false end
    if not raid and TheWorld.state.isdusk and not TheWorld.state.isfullmoon and
        i.cf.torch+Vitals.reserveSeconds(i)<68 and not Vitals.canmake(i,"torch") then
        if a.target and a.target.prefab=="dirtpile" then a.stop(a) end
        if Vitals.count(i,"cutgrass")<2 then ops.resource(a,"cutgrass",3) else ops.resource(a,"twigs",3) end
        return true
    end
    local pile,lead=clue(a,raid)
    if not pile and not lead then
        -- Revisit only a trail we actually passed. Never use the hunter
        -- component to read a hidden destination or force an animal.
        local known=a.group.land and a.group.land.tracks
        local now=GetTime()
        if known then
            local best,dist
            for key,p in pairs(known) do
                local point=Vector3(p.x,0,p.z)
                local d=i:GetPosition():DistSq(point)
                if d<30^2 or now-(p.time or 0)>TUNING.TOTAL_DAY_TIME*1.6 then known[key]=nil
                elseif d<260^2 and (not dist or d<dist) and (p.retry or 0)<now then best,dist=p,d end
            end
            if best then
                if a.target then a.stop(a) end
                local N=require("campfire_navigation")
                a.stage="回到上次见过土堆的地方"
                N.steer(a,N.home(a,Vector3(best.x,0,best.z)))
                return true
            end
        end
        return false
    end
    if not raid and not require("campfire_combat").prepare(a,ops,false) then return true end
    if not pile then
        local spot=Vector3(lead.x,0,lead.z)
        if i:GetPosition():DistSq(spot)<9^2 then j.trackLead=nil return false end
        local N=require("campfire_navigation")
        a.stage="顺脚印往前找"
        N.steer(a,N.home(a,spot))
        return true
    end
    if a.target~=pile then
        if a.target then a.stop(a) end
        a.target=pile a.claims[pile]=a a.trackingUntil=GetTime()+20
    end
    if (a.trackingUntil or 0)<GetTime() then
        a.blocked[pile.GUID]=GetTime()+80 a.stop(a) j.trackLead=nil
        return false
    end
    a.stage="查看可疑土堆"
    if not a.approach(a,pile,1.65) then return true end
    local p=pile:GetPosition()
    a.stop(a)
    local ok,result=pcall(function() return pile.components.activatable:DoActivate(i) end)
    if not ok then error(result) end
    j.trackLead=nil
    for _,e in ipairs(TheSim:FindEntities(p.x,0,p.z,.8,nil,{"INLIMBO"})) do
        if e.prefab=="animal_track" then
            local angle=(e.Transform:GetRotation()+90)*DEGREES
            local range=TUNING.HUNT_SPAWN_DIST
            j.trackLead={x=p.x+math.cos(angle)*range,z=p.z-math.sin(angle)*range,expiry=GetTime()+19}
            j.tracks=(j.tracks or 0)+1
            print("[Campfire] TRACK_PRINT",a.key,j.tracks)
            break
        end
    end
    if not j.trackLead then print("[Campfire] TRACK_LOST",a.key) end
    i.sg:GoToState("harvest")
    a.knownAfter=0
    return true
end
return Hunt
