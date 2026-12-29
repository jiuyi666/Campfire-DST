-- Keep the squad's cage separate from other people's birds and traps.
-- The birdcage trader, not the companion, determines whether an egg is produced.
local Vitals=require("campfire_vitals")
local Survival=require("campfire_survival")
local Birds={}
local function valid(e) return e and e:IsValid() and not e:IsInLimbo() end
local function owned(a,name,field,range)
    local j=a.job
    local special=j and j.boss=="toadstool_dark" and a.group.shard=="surface" and (name=="scarecrow" or name=="birdtrap")
    local h=special and a.landmarks.canaryField or a.group.home or a.inst:GetPosition()
    for _,o in ipairs(TheSim:FindEntities(h.x,0,h.z,range or 16,nil,{"INLIMBO","burning","burnt"})) do
        if o.prefab==name and o[field]==a.group.session then return o end
    end
end
local function findBird(a,cage)
    if not cage then return Vitals.find(a.inst,"canary") end
    return a.inst.components.inventory:FindItem(function(o)
        return o.components.occupier and not o:HasTag("bird_mutant") and not o:HasTag("bird_mutant_rift") and
            cage.components.occupiable:CanOccupy(o)
    end)
end
local function capture(a,cage,ops,research)
    local inst=a.inst
    local inv=inst.components.inventory
    local plot=not cage and a.landmarks.canaryField
    if plot and a.toRelease then
        local v=a.toRelease
        if v:IsValid() and v.components.inventoryitem and v.components.inventoryitem.owner==inst then
            local p=Vector3(plot.tx,0,plot.tz)
            if inst:GetPosition():DistSq(p)<11^2 then
                local off=FindWalkableOffset(p,p.x>plot.x and 0 or PI,15,24,true,true)
                if off then require("campfire_navigation").steer(a,p+off) return end
            end
            inv:DropItem(v,true,false,inst:GetPosition())
            print("[Campfire] RELEASE_BIRD",a.key,v.prefab)
        end
        a.toRelease=nil
    end
    local trap=owned(a,"birdtrap","cf_trap",22)
    if not trap then
        local held=Vitals.find(inst,"birdtrap")
        if not held then
            if not ops.tech(a,1) then return end
            if not research.obtain(a,"silk",4,ops) then return end
            if not ops.equipment(a,"birdtrap") then return end
            return
        end
        if not Vitals.find(inst,"seeds") then
            a.stage="找捕鸟用的种子"
            if not ops.fromCamp(a,"seeds",1) then ops.acquire(a,"seeds") end
            return
        end
        if plot then
            local spot=Vector3(plot.tx,0,plot.tz)
            if inst:GetPosition():DistSq(spot)>2.5^2 then
                require("campfire_navigation").steer(a,spot)
                return
            end
        elseif not Survival.arrive(a,"camp") then return end
        a.stage="放捕鸟器"
        local p=inst:GetPosition()
        local delta=plot and Vector3(plot.tx-p.x,0,plot.tz-p.z) or FindWalkableOffset(p,math.random()*2*PI,1.8,16,true,true)
        if not delta then a.retry=GetTime()+2 return end
        trap=inv:DropItem(held,true,false,p+delta)
        if not valid(trap) then return end
        trap.cf_trap=a.group.session
        trap.cf_deployed=GetTime()
        print("[Campfire] BIRD_TRAP",a.key,trap.GUID)
    end
    local net=trap.components.trap
    if not net then return end
    if net:IsSprung() then
        if not a.approach(a,trap,2.1) then return end
        if not research.room(a,1) then return end
        local carried={}
        if not cage then for _,v in pairs(inv.itemslots) do carried[v]=true end end
        net:Harvest(inst)
        if not cage then
            -- Only release the newly caught bird, never a player's gift.
            for _,v in pairs(inv.itemslots) do
                if not carried[v] and v.prefab~="canary" and v.components.occupier and v:HasTag("bird") then
                    a.toRelease=v
                    break
                end
            end
        end
        local bird=findBird(a,cage)
        if bird then print("[Campfire] BIRD_CAUGHT",a.key,bird.prefab) end
        inst.sg:GoToState("harvest")
        a.stop(a)
        return
    end
    if net:AcceptingBait() then
        local seed=Vitals.find(inst,"seeds")
        if not seed then
            a.stage="找种子给捕鸟器上饵"
            if not ops.fromCamp(a,"seeds",1) then ops.acquire(a,"seeds") end
            return
        end
        if not a.approach(a,trap,2.1) then return end
        if ACTIONS.BAIT.fn(BufferedAction(inst,trap,ACTIONS.BAIT,seed)) and net:IsBaited() then
            print("[Campfire] BIRD_BAIT",a.key,trap.GUID)
            trap.cf_deployed=GetTime()
            trap.cf_remote=trap:IsAsleep() and not trap._sleeptask or nil
            a.birdLookout=nil
            inst.sg:GoToState("harvest")
            return
        end
    end
    a.stage="等鸟落进捕鸟器"
    if not trap.cf_deployed then trap.cf_deployed=GetTime() end
    if net:IsBaited() and GetTime()-trap.cf_deployed<40 then
        -- Step out of sight. A trap that already went to sleep empty before
        -- baiting gets its ordinary offscreen check once when the crew leaves.
        if inst:IsNear(trap,24) then
            local p=trap:GetPosition()
            if not a.birdLookout then
                local relative=FindWalkableOffset(p,(a.key=="man" and .6 or 3.7)+math.random(),27,20,true,true)
                if relative then a.birdLookout=p+relative end
            end
            if a.birdLookout then
                a.stage="离开捕鸟器，等鸟来吃种子"
                require("campfire_navigation").steer(a,a.birdLookout)
                return
            end
        elseif trap.cf_remote and trap:IsAsleep() and not trap._sleeptask and trap.OnEntitySleep then
            local p=trap:GetPosition()
            if #TheSim:FindEntities(p.x,0,p.z,23,{"campfire_friend"},{"INLIMBO"})==0 then
                trap.cf_remote=nil
                trap:OnEntitySleep()
                print("[Campfire] BIRD_OUT_OF_SIGHT",a.key,trap.GUID)
            end
        end
    end
    if GetTime()-trap.cf_deployed>55 and not net:IsSprung() then
        if not a.approach(a,trap,2) then return end
        if inv:CanAcceptCount(trap,1)>0 and ACTIONS.PICKUP.fn(BufferedAction(inst,trap,ACTIONS.PICKUP)) then
            a.stage="换个位置设捕鸟器"
            inst.sg:GoToState("harvest")
        end
        return
    end
    a.retry=GetTime()+2.5
end
function Birds.egg(a,ops,research,findMeat)
    local i=a.inst
    if ops.closest(a,"bird_egg") then ops.acquire(a,"bird_egg") return end
    local cage=owned(a,"birdcage","cf_coop")
    if not cage then
        if not ops.tech(a,2) then return end
        if not research.room(a,1,{cutreeds=true,goldnugget=true,seeds=true}) then return end
        ops.equipment(a,"birdcage")
        return
    end
    local co=cage.components.occupiable
    if not co then a.problem="鸟笼暂时不能用" a.retry=GetTime()+3 return end
    if not co:IsOccupied() then
        local bird=findBird(a,cage)
        if not bird then return capture(a,cage,ops,research) end
        a.stage="把捕到的鸟放进鸟笼"
        if not a.approach(a,cage,2.1) then return end
        local species=bird.prefab
        if ACTIONS.STORE.fn(BufferedAction(i,cage,ACTIONS.STORE,bird)) then
            print("[Campfire] BIRD_HOUSED",a.key,species)
            i.sg:GoToState("harvest")
        end
        return
    end
    if (cage.cf_feeding or 0)>GetTime() then
        a.stage="等鸟下蛋"
        return
    end
    local food
    for _,name in ipairs({"monstermeat","cookedmonstermeat","smallmeat","cookedsmallmeat","froglegs","batwing","drumstick","meat","cookedmeat"}) do
        local held=Vitals.find(i,name)
        if held and cage.components.trader:WantsToAccept(held,i,1) then food=held break end
    end
    if not food then
        if ops.closest(a,"monstermeat") then return ops.acquire(a,"monstermeat") end
        a.stage="找能喂鸟的肉"
        return findMeat(a,{need="anyMeat",amount=1,label="喂鸟的肉",t={monster=0,meat=0,amount={}},view={recipe="换蛋"}})
    end
    a.stage="给鸟喂肉换蛋"
    if not a.approach(a,cage,2.12) then return end
    local name=food.prefab
    if cage.components.trader:AcceptGift(i,food,1) then
        cage.cf_feeding=GetTime()+4
        print("[Campfire] BIRD_FEED",a.key,name)
        a.stop(a)
        i.sg:GoToState("harvest")
    else
        a.problem="这只鸟不肯吃，得换个食物"
        a.retry=GetTime()+4
    end
end
local function pause(a,message)
    a.problem=message a.stage=message
    a.retry=GetTime()+3
    a.stop(a)
end
-- A grass tile only attracts robins. Find ordinary crow habitat in
-- walking range and place both structures inside the lure radius.
local function plotFor(a)
    local p=a.inst:GetPosition()
    local best,score
    for _,r in ipairs({4,9,14,19,25,31}) do
        for k=1,20 do
            local angle=k*TWOPI/20
            local pt=p+Vector3(math.cos(angle)*r,0,-math.sin(angle)*r)
            local tile=TheWorld.Map:GetTileAtPoint(pt:Get())
            if tile~=WORLD_TILES.GRASS and TheWorld.Map:IsAboveGroundAtPoint(pt:Get()) and
                TheWorld.Map:IsPassableAtPoint(pt:Get()) and not TheWorld.Map:IsGroundTargetBlocked(pt) then
                local value=r+((tile==WORLD_TILES.FOREST or tile==WORLD_TILES.SAVANNA) and 20 or 0)
                if not score or value<score then
                    local offset=FindWalkableOffset(pt,angle,4.5,16,true,true)
                    if offset then
                        local spot=pt+offset
                        if #TheSim:FindEntities(spot.x,0,spot.z,3,nil,{"INLIMBO","FX"},{"tree","structure","wall"})==0 then
                            best={x=spot.x,z=spot.z,tx=pt.x,tz=pt.z}
                            score=value
                        end
                    end
                end
            end
        end
    end
    return best
end
local function field(a,ops,research)
    local i=a.inst
    if Vitals.find(i,"canary_poisoned") or Vitals.find(i,"canary") then return true end
    local craft=require("campfire_craft")
    if not owned(a,"scarecrow","cf_coop",20) then
        if i.cf.scareKit then
            local plot=a.landmarks.canaryField or plotFor(a)
            if not plot then a.stage="去有乌鸦的地面找诱捕点" ops.seek(a,"birdsite") return false end
            a.landmarks.canaryField=plot
            local spot=Vector3(plot.x,0,plot.z)
            if i:GetPosition():DistSq(spot)>3.1^2 then
                a.stage="把稻草人放在金丝雀能落脚的地方"
                local nav=require("campfire_navigation")
                nav.steer(a,nav.home(a,spot))
            elseif not craft.placeLure(a,spot) then a.landmarks.canaryField=nil end
            return false
        end
        if not Vitals.find(i,"pumpkin") then
            if ops.fromCamp(a,"pumpkin",1) then return false end
            if ops.closest(a,"pumpkin") then ops.acquire(a,"pumpkin") return false end
            if require("campfire_garden").takeReady(a) then return false end
            if ops.growPumpkin then ops.growPumpkin(a) end
            return false
        end
        if not ops.tech(a,1) or not ops.supply(a,"scarecrow") or not Survival.arrive(a,"scarecrow") then return false end
        if not craft.packLure(a) then pause(a,"先备齐做稻草人的材料") end
        return false
    end
    capture(a,nil,ops,research)
    return false
end
function Birds.canary(a,ops,research)
    local j,i=a.job,a.inst
    if Vitals.find(i,"canary_poisoned") then return true end
    local craft=require("campfire_craft")
    if a.group.shard=="surface" then
        if not i.cf.cageKit then
            if not ops.tech(a,2) or not ops.supply(a,"birdcage") or not Survival.arrive(a,"birdcage") then return false end
            if not craft.packCage(a) then pause(a,"准备鸟笼还缺材料或二本") end
            return false
        end
        return field(a,ops,research)
    end
    local cage=owned(a,"birdcage","cf_coop",22)
    if not cage then
        if i.cf.cageKit then
            a.stage="在洞里放下预制鸟笼"
            craft.placeCage(a)
        else
            a.problem="得先回地面做好鸟笼，带来金丝雀"
            research.portal(a,ops,false)
        end
        return false
    end
    local shelf=cage.components.shelf
    if shelf and shelf.cantakeitem and shelf.itemonshelf and shelf.itemonshelf.prefab=="canary_poisoned" then
        if not research.room(a,1) or not a.approach(a,cage,2.1) then return false end
        if ACTIONS.TAKEITEM.fn(BufferedAction(i,cage,ACTIONS.TAKEITEM)) and Vitals.find(i,"canary_poisoned") then
            a.stop(a) i.sg:GoToState("harvest")
            print("[Campfire] CANARY_READY",a.key,cage.GUID)
        end
        return false
    end
    local co=cage.components.occupiable
    if not co then pause(a,"这只鸟笼目前用不了") return false end
    local bird=co:GetOccupant()
    if bird then
        if bird.prefab~="canary" then pause(a,"鸟笼已经有别的鸟了") return false end
        local spawner=TheWorld.components.toadstoolspawner
        if not spawner or not spawner:IsEmittingGas() then
            j.defer="洞里目前没有毒气，等蟾蜍恢复再来"
            return false
        end
        pause(a,"先守着鸟笼，等洞里的毒气起效")
        return false
    end
    local carried=Vitals.find(i,"canary")
    if not carried then research.portal(a,ops,false) return false end
    if not a.approach(a,cage,2.12) then return false end
    if co:CanOccupy(carried) and ACTIONS.STORE.fn(BufferedAction(i,cage,ACTIONS.STORE,carried)) then
        a.stop(a) i.sg:GoToState("harvest")
        print("[Campfire] CANARY_CAGED",a.key,cage.GUID)
    end
    return false
end
function Birds.release(a,cap)
    local i=a.inst
    if cap._dark and cap._dark:value() then return true end
    local bird=Vitals.find(i,"canary_poisoned")
    if not bird then return false end
    a.stage="把金丝雀放到蘑菇边"
    if not a.approach(a,cap,1.95) then return false end
    a.stop(a)
    local p=cap:GetPosition()
    bird.entity:SetCanSleep(false)
    local item=i.components.inventory:DropItem(bird,true,false,p)
    if item and item:IsValid() then
        item.cf_releasedByCrew=true
        item.entity:SetCanSleep(false)
        item:DoTaskInTime(.15,function(v) if v:IsValid() then require("campfire_activity").activate(v) end end)
        item:DoTaskInTime(15,function(v) if v:IsValid() then v.cf_releasedByCrew=nil v.entity:SetCanSleep(true) end end)
        i.sg:GoToState("harvest")
        a.job.releasedAt=GetTime()
        print("[Campfire] CANARY_DROP",a.key,cap.GUID,math.floor(10*math.sqrt(i:GetDistanceSqToInst(cap))))
    end
    return false
end
return Birds
