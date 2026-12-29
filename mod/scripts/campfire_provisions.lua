-- Report the sources the team really has and keep the promise suspended while
-- improvised food, traps or a camp meal can address hunger.
local Vitals=require("campfire_vitals")
local Survival=require("campfire_survival")
local Hunt=require("campfire_hunt")
local Garden=require("campfire_garden")
local Menu=require("campfire_menu")
local Kitchen=require("campfire_kitchen")
local Combat=require("campfire_combat")
local Fishing=require("campfire_fishing")
local Research=require("campfire_research")
local Nav=require("campfire_navigation")
local Provisions={}
-- Record only opportunities the pair actually saw. Never chase a creature
-- through unexplored fog by keeping a live reference to it.
local prey={tallbird=true,spider=true,frog=true,bat=true,koalefant_summer=true,koalefant_winter=true}
function Provisions.note(a)
    local g=a.group
    local p=a.inst:GetPosition()
    local memory=g.huntingGrounds or {}
    g.huntingGrounds=memory
    local now=GetTime()
    for k,s in pairs(memory) do
        if now-s.at>1600 then memory[k]=nil end
    end
    for _,o in ipairs(TheSim:FindEntities(p.x,0,p.z,35,{"_combat"},{"INLIMBO","NOCLICK","player","companion","burning"})) do
        if prey[o.prefab] and o.components.health and not o.components.health:IsDead() and
            not (o.components.follower and o.components.follower:GetLeader()) then
            local q=o:GetPosition()
            local k=o.prefab..math.floor(q.x/25)..","..math.floor(q.z/25)
            local old=memory[k]
            memory[k]={x=q.x,z=q.z,kind=o.prefab,at=now,retry=old and old.retry}
        end
    end
end
local function huntTrail(a)
    local i=a.inst
    local now=GetTime()
    local s=a.huntJourney
    if s and (now>s.untiltime or i:GetPosition():DistSq(s.point)<16*16) then
        a.huntJourney=nil s=nil
    end
    if not s then
        local best,d
        local p=i:GetPosition()
        local cold=TheWorld.state.iswinter
        local prepared=Vitals.canLight(i) or i.cf.torch>36 or Vitals.find(i,"heatrock")
        local limit=cold and not prepared and 105 or 275
        for _,v in pairs(a.group.huntingGrounds or {}) do
            local r=math.sqrt((v.x-p.x)^2+(v.z-p.z)^2)
            local score=r+(v.kind=="tallbird" and 0 or v.kind=="spider" and 70 or 34)+(now-v.at)*.12
            if (v.retry or 0)<now and r>18 and r<limit and (not d or score<d) then d=score best=v end
        end
        if not best then return false end
        best.retry=now+190
        s={point=Vector3(best.x,0,best.z),untiltime=now+math.min(75,12+d/4)}
        a.huntJourney=s
        print("[Campfire] PREY_TRAIL",a.key,best.kind,math.floor(d))
    end
    a.stage="回到见过猎物的地方"
    Nav.steer(a,Nav.home(a,s.point))
    return true
end
local function chestFood(a)
    local cold=Survival.fridge(a.group)
    local item=cold and cold.components.container:FindItem(function(o) return Vitals.edible(o) and Survival.available(cold,o.prefab)>0 end)
    if item then return item,cold end
    for _,chest in ipairs(Survival.stores(a.group)) do
        local available=chest.components.container:FindItem(function(f) return Vitals.edible(f) and Survival.available(chest,f.prefab)>0 end)
        if available then return available,chest end
    end
end
local function safeCount(i) return i and (i.components.stackable and i.components.stackable:StackSize() or 1) or 0 end
-- Divide edible stocks in the camp as well as face to face. Take food
-- from our own closed containers only, never the player's delivery.
function Provisions.roadFood(a,b,ops)
    local i,j,g,now=a.inst,a.job,a.group,GetTime()
    if not g.home or g.shard~="surface" or g.passage or a.request or a.pending or a.suspended or
        a.lootSpot or a.target or a.prey or a.hazard or a.duel or a.bell or a.drops or a.fishing or a.buildSpot or
        a.action=="stay" or a.action=="guard" or a.action=="escort" or not a.automatic or
        i.cf_orderFood or i.cf_cookingOrder or (a.roadFoodAfter or 0)>now or
        i:GetPosition():DistSq(Vector3(g.home.x,0,g.home.z))>19*19 or Vitals.dark(i) or
        j and (j.directed or j.emergency or j.exact or j.engaged or j.joint or j.chess or j.voyage or j.goal=="stew" or
            j.goal=="assist" or j.goal=="rescuecrew" or j.goal=="food" or j.goal=="hunt" or j.goal=="fish") then return false end
    if b.food==0 and i.components.hunger.current<115 then
        local meal,box=chestFood(a)
        if meal and i:IsNear(box,19) and not Nav.obstructed(a,box:GetPosition()) and
            i.components.inventory:CanAcceptCount(meal,1)>0 then
            local calories=meal.components.edible:GetHunger(i)
            if calories>0 then
                local k=meal.prefab
                local n=math.min(safeCount(meal),math.clamp(math.ceil(47/calories),1,5))
                if ops.fromCamp(a,k,n) then
                    if Vitals.count(i,k)>0 then
                        a.roadFoodAfter=now+46
                        print("[Campfire] ROAD_FOOD",a.key,k,Vitals.count(i,k))
                    end
                    return true
                end
            end
        end
    elseif b.food>=10 and i.components.hunger.current>=54 and not TheWorld.state.isnight then
        for _,k in ipairs({"berries_juicy","berries","carrot","corn","tomato","cave_banana","acorn_cooked","cookedsmallmeat","meatballs","bunnystew"}) do
            local item=b[k] and b[k]>=9 and Vitals.find(i,k)
            if item and Vitals.edible(item) and item.components.stackable and not (a.justTaken and (a.justTaken[k] or 0)>now) then
                for _,box in ipairs(Survival.stores(g,true)) do
                    local c=box.components.container
                    local before=Survival.available(box,k)
                    local amount=math.min(safeCount(item)-5,16-before,math.floor(b[k]*.6),c:CanAcceptCount(item,16))
                    if amount>=3 and not (box.cf_reserved and box.cf_reserved[k]) and i:IsNear(box,16) and
                        not Nav.obstructed(a,box:GetPosition()) then
                        if not a.approach(a,box,2.1) then a.stage="给营地留点能直接吃的" return true end
                        local piece=item.components.stackable:Get(amount)
                        if not piece then return false end
                        c:GiveItem(piece,nil,i:GetPosition(),false)
                        if piece:IsValid() and not piece.components.inventoryitem:IsHeld() then i.components.inventory:GiveItem(piece,nil,i:GetPosition()) end
                        local delta=Survival.available(box,k)-before
                        if delta>0 then
                            a.roadFoodAfter=now+85
                            print("[Campfire] FOOD_CACHE",a.key,k,delta,Vitals.count(i,k))
                            a.stop(a) i.sg:GoToState("harvest")
                            return true
                        end
                    end
                end
            end
        end
    end
    a.roadFoodAfter=now+4
    return false
end
local function holds(i,key) return Vitals.find(i,key)~=nil end
local function needHeat(i)
    return i.cf.temperature<12 and i.cf.torch<25 or Vitals.dark(i)
end
function Provisions.describe(a,state)
    local i=a.inst
    local b=state.bag
    local j=a.job
    local food=chestFood(a)
    local prey=Combat.opportunity(a)
    local raw=Vitals.mustCook(i)
    state.emergency=j and j.emergency==true or false
    state.provisions={safeMeals=b.food,stored=safeCount(food),raw=raw and safeCount(raw) or 0,prey=prey or "",
        drySeconds=j and j.goal=="food" and j.emptyAt and math.floor(GetTime()-j.emptyAt) or 0,
        lastCatch=j and j.caughtForMeal or 0,approach=a.castWalk and "fish" or a.huntJourney and "huntFood" or "",
        danger=needHeat(i) and "低温或缺光" or state.life.hunger<32 and "快饿坏了" or "",
        winterSupplies="草"..b.grass.." 枝"..b.twigs.." 木"..(b.log or 0).." 暖石"..(b.heatrock or 0)}
    if not j or j.goal=="food" or j.emergency then
        local choices={"continue","scout","gather"}
        local function option(key,ok) if ok then table.insert(choices,key) end end
        local other=a.group[a.key=="lin" and "man" or "lin"]
        option("campStock",food)
        option("trap",state.hunt.ready>0 or state.hunt.free or b.rabbit)
        option("fish",state.pond and state.pond.reachable and (b.fishingrod or (b.silk or 0)>=2 or Survival.stock(a.group,"fishingrod")))
        option("garden",state.garden.ripe>0)
        option("askMate",other and other.inst and other.inst:IsValid() and not other.inst.cf.down and Vitals.bag(other.inst).food>1)
        option("cook",raw or state.kitchen.ready or state.kitchen.meat and state.kitchen.owned)
        option("huntFood",(prey or Research.nearest(a,{"tracks","den","silkbeast"})) and b.armor_pct and b.spear)
        option("reheat",needHeat(i) and Survival.inspect(a.group).camp)
        state.survivalMethods=choices
    end
end
local rawFoods={"meat","smallmeat","froglegs","drumstick","batwing","acorn","cactus_meat"}
local emergencyFoods={"monstermeat","cookedmonstermeat","cutlichen","ice"}
local function nearbyFood(a,ops)
    local closest,name
    for _,key in ipairs(rawFoods) do
        local o=ops.closest(a,key)
        if o then
            local d=a.inst:GetDistanceSqToInst(o)
            if not closest or d<closest then name,closest=key,d end
        end
    end
    if name then return name end
    if a.inst.components.hunger.current<24 then
        for _,key in ipairs(emergencyFoods) do
            if key~="ice" and ops.closest(a,key) then return key end
        end
    end
end
local function helpers(a)
    local mate=a.group[a.key=="lin" and "man" or "lin"]
    if mate and mate.inst and mate.inst:IsValid() and not mate.inst.cf.down and not mate.paused and not mate.inst.cf_cookingOrder
        and not mate.duel and not mate.bell and not (mate.job and (mate.job.directed or mate.job.goal=="ice" and mate.job.delivery))
        and not (mate.suspended and mate.suspended.job and mate.suspended.job.directed) and a.inst:IsNear(mate.inst,15) then return mate end
end
local sides={"ice","red_cap","green_cap","acorn","berries","berries_juicy","carrot"}
local function spareIce(a)
    local mate=helpers(a)
    local own=Menu.plan(a,"stew")
    for _,key in ipairs(sides) do
        local chest=Survival.stock(a.group,key)
        if Menu.accept(own,key) then
            if mate and holds(mate.inst,key) and (not Vitals.foods[key] or Vitals.bag(mate.inst).food>3) then return mate,key end
            if chest and chest.components.container:Has(key,1) then return chest,key end
        end
    end
end
-- Allow time to get three fillers for a single catch, but only on
-- a known short route with enough food, light and warmth to get back.
local function winter(a)
    local w=TheWorld.state
    return a.group.shard=="surface" and (w.iswinter or w.isautumn and (w.remainingdaysinseason or 20)<=7)
end
local function kitchenStock(g,key)
    local n=0
    for _,box in ipairs(Survival.stores(g,true)) do n=n+Survival.available(box,key) end
    return n
end
-- Make short ice stops before hunger becomes urgent. No remembered
-- coordinates are used here. A missing or mined-out patch ends the stop.
function Provisions.iceStop(a,ops)
    local i,j=a.inst,a.job
    local spring=TheWorld.state.isspring and a.group.shard=="surface" and (TheWorld.state.elapseddaysinseason or 0)<=7
    if not (winter(a) or spring) or not j or j.directed or j.goal=="ice" or j.goal=="torch" or j.goal=="raid" or j.goal=="rescuecrew"
        or j.goal=="fuel" or j.goal=="winterstock" or j.goal=="sail" or j.goal=="nursery" or j.engaged or j.dawn or j.collectGame
        or a.request or a.target or a.drops or a.fishing or a.bell or a.prey or a.lootSpot or a.duel or a.group.passage
        or a.suspended and a.suspended.job and a.suspended.job.directed or i.cf_cookingOrder or i.cf_orderFood or
        (a.iceScan or 0)>GetTime() or i.cf.temperature<13 or i.components.hunger.current<43 or
        TheWorld.state.isnight or not Kitchen.pot(a,false) then return false end
    a.iceScan=GetTime()+1
    local n=Vitals.count(i,"ice")
    local group=a.group
    local reserve=not Survival.inspect(group).flinger and (Survival.fridge(group) or Survival.stock(group,"gears") or Vitals.find(i,"gears"))
    local goal=reserve and 30 or group.lin and group.man and 24 or 18
    if n>=(reserve and 16 or 12) or n+kitchenStock(group,"ice")>=goal then return false end
    if not Vitals.canStack(i,"ice") and i.components.inventory:GetNumSlots()-i.components.inventory:NumItems()<2 then return false end
    local loose=ops.closest(a,"ice",16)
    local deposit=not loose and ops.closest(a,"glacier",17)
    local pick=deposit and Vitals.find(i,"pickaxe")
    if not loose and (not pick or not pick.components.finiteuses or pick.components.finiteuses:GetUses()<5) then return false end
    local source=loose or deposit
    if Nav.obstructed(a,source:GetPosition()) then return false end
    a.forKitchenIce=true
    a.stage="顺手给锅里备冰"
    print("[Campfire] ICE_STOP",a.key,j.goal,source.prefab,n)
    ops.acquire(a,loose and "ice" or "glacier")
    if loose and a.target then a.detour="ice" end
    return true
end
-- Only leave actual ice in our group's closed cache. A serving in the
-- gathering actor's bag and any directed delivery remain untouched.
function Provisions.leaveIce(a,keep)
    local i,g,j=a.inst,a.group,a.job
    if not (winter(a) or TheWorld.state.isspring and g.shard=="surface") or not j or j.directed or j.goal=="flinger" or a.suspended or i.cf_orderFood or i.cf_cookingOrder or
        a.duel or a.lootSpot or a.prey or a.request or a.target or i.components.hunger.current<28 then return false end
    local item=Vitals.find(i,"ice")
    local n=Vitals.count(i,"ice")-keep
    if not item or n<3 then return false end
    local home=Kitchen.pot(a,false)
    if not home or not i:IsNear(home,23) then return false end
    local boxes=Survival.stores(g,true)
    local fridge=Survival.fridge(g)
    local reserve=not Survival.inspect(g).flinger and (fridge or Survival.stock(g,"gears") or Vitals.find(i,"gears"))
    local goal=reserve and 30 or g.lin and g.man and 24 or 18
    for _,box in ipairs(boxes) do
        local c=box.components.container
        local owned=Survival.available(box,"ice")
        local amount=math.min(goal-kitchenStock(g,"ice"),n,c:CanAcceptCount(item,n),safeCount(item))
        if amount>=3 and not (box.cf_reserved and box.cf_reserved.ice) and i:IsNear(box,21) and
            not Nav.obstructed(a,box:GetPosition()) then
            if not a.approach(a,box,2.1) then a.stage="把配锅的冰放回营地" return true end
            local part=amount<safeCount(item) and item.components.stackable:Get(amount) or i.components.inventory:RemoveItem(item,true)
            if not part then return false end
            c:GiveItem(part,nil,i:GetPosition(),false)
            if part:IsValid() and not part.components.inventoryitem:IsHeld() then i.components.inventory:GiveItem(part,nil,i:GetPosition()) end
            local delta=Survival.available(box,"ice")-owned
            if delta<=0 then return false end
            print("[Campfire] ICE_CACHE",a.key,delta,owned+delta,box.prefab)
            a.event="给营地做饭留了"..delta.."块冰"
            a.stop(a)
            i.sg:GoToState("harvest")
            return true
        end
    end
    return false
end
local function thawSeason(a)
    return winter(a) or (TheWorld.state.isspring and a.group.shard=="surface")
end
local function iceForDinner(a)
    local i=a.inst
    local hunger=i.components.hunger.current
    if not thawSeason(a) or hunger<30 or i.cf.temperature<10 or
        not (holds(i,"pickaxe") or holds(i,"goldenpickaxe")) or
        not (holds(i,"smallmeat") or holds(i,"monstermeat") or holds(i,"froglegs") or holds(i,"meat") or holds(i,"fishmeat_small")) or
        (a.failedDinnerUntil or 0)>GetTime() then return false end
    local p=i:GetPosition()
    local radius=math.min(230,math.max(55,(hunger-17)*5))
    if not Vitals.canLight(i) and i.cf.torch<40 then radius=math.min(radius,TheWorld.state.isday and 70 or 24) end
    for _,q in pairs(a.group.areas and a.group.areas.glacier or {}) do
        if q.available and GetTime()-q.seen<1700 and (q.x-p.x)^2+(q.z-p.z)^2<radius^2 then return true end
    end
    return false
end
function Provisions.preferPot(a)
    local i=a.inst
    if i.cf_cookingOrder or i.components.hunger.current<10 or a.duel or a.bell or a.target or a.drops then return false end
    if a.job and (a.job.directed or a.job.goal=="stew" or a.job.goal=="hunt" or a.job.goal=="earmuffs") then return false end
    if holds(i,"bunnystew") or holds(i,"meatballs") or holds(i,"bonestew") or holds(i,"jammypreserves") or holds(i,"ratatouille") then return false end
    local meat=holds(i,"smallmeat") or holds(i,"meat") or holds(i,"monstermeat") or holds(i,"froglegs") or holds(i,"drumstick") or holds(i,"fishmeat_small")
    if not meat and not (holds(i,"ice") or holds(i,"dragonfruit")) then return false end
    local pot=Kitchen.pot(a,false)
    local distance=(TheWorld.state.isspring or TheWorld.state.iswinter) and math.min(320,i.components.hunger.current*6) or 54
    if not pot or not i:IsNear(pot,distance) or pot.components.container:IsOpen() or not pot.components.container:IsEmpty() then return false end
    local c=pot.components.stewer
    if c:IsDone() or c:IsCooking() then return pot.cf_prepared==a.group.session and pot.cf_chef==a.key end
    return Menu.plan(a,"stew").plan~=nil or meat and (i:IsNear(pot,25) and spareIce(a)~=nil or iceForDinner(a)
        or thawSeason(a) and kitchenStock(a.group,"ice")>=3 and i.components.hunger.current>=19)
end
local function cook(a,ops)
    local pot=Kitchen.pot(a,false)
    if not pot or not a.inst:IsNear(pot,320) then a.job.forPot=nil return false end
    local c=pot.components.stewer
    if (c:IsDone() or c:IsCooking()) and (pot.cf_prepared~=a.group.session or pot.cf_chef and pot.cf_chef~=a.key) then return false end
    if not c:IsDone() and not c:IsCooking() then
        local m=Menu.plan(a,"stew")
        if m.t.meat==0 and not m.plan then a.job.forPot=nil return false end
        if m.t.meat==0 and m.plan and m.t.ice>=3 and winter(a) and not a.job.directed and
            a.inst.components.hunger.current>36 and (a.nextBowl or 0)<GetTime() and not a.target and
            not a.inst.components.inventory:IsFull() and a.inst.cf.temperature>12 then
            local trap=Hunt.ready(a)
            if trap and a.inst:IsNear(trap,85) and not Nav.obstructed(a,trap:GetPosition()) and
                (TheWorld.state.isday or a.inst.cf.torch+Vitals.reserveSeconds(a.inst)>55) then
                a.nextBowl=GetTime()+35
                a.job.collectGame="harvest" a.job.forPot=true
                print("[Campfire] ICE_FOR_CATCH",a.key,m.t.ice)
                return true
            end
        end
        if m.t.fish>0 and m.t.fill<2 and (not m.plan or m.waste>0) and
            a.inst.components.hunger.current>=31 and not Vitals.dark(a.inst) and
            not a.inst.components.inventory:IsFull() and (not a.target or a.job.lookingSide) and
            (a.job.sideUntil or math.huge)>GetTime() then
            if ops.sideDish(a,m) then
                a.job.sideUntil=a.job.sideUntil or GetTime()+13
                a.job.lookingSide=true
                a.job.forPot=true
                return true
            end
        end
        if a.job.lookingSide then
            if a.target then a.stop(a) end
            a.job.lookingSide=nil
        end
        if m.plan and m.waste>0 and a.inst.components.hunger.current>33 and (a.job.saveTries or 0)<5 then
                a.job.saveTries=(a.job.saveTries or 0)+1
                local try={need="filler",view=m.view,t=m.t}
                for _,k in ipairs({"ice","berries","berries_juicy","acorn","red_cap","green_cap","carrot"}) do
                    if Menu.accept(try,k) and ops.fromCamp(a,k,Vitals.count(a.inst,k)+3) then return true end
                end
                if ops.closest(a,"glacier",15) and (holds(a.inst,"pickaxe") or Vitals.canmake(a.inst,"pickaxe")) then
                    ops.resource(a,"ice",Vitals.count(a.inst,"ice")+3)
                    return true
                end
        end
        if not m.plan then
            local have=Vitals.count(a.inst,"ice")
            if m.t.fill<3 and thawSeason(a) and kitchenStock(a.group,"ice")>0 and a.inst.components.hunger.current>18 then
                local i,j=a.inst,a.job
                if not i:IsNear(pot,24) and not Nav.unsafe(a,pot:GetPosition()) then
                    j.forPot=true a.stage="带猎物回去，箱里还有冰"
                    a.approach(a,pot,3)
                    return true
                elseif i:IsNear(pot,24) then
                    if not Vitals.canStack(i,"ice") and i.components.inventory:IsFull() and
                        require("campfire_pack").step(a,1,{meat=true,smallmeat=true,monstermeat=true},true) then return true end
                    if ops.fromCamp(a,"ice",have+math.max(1,3-m.t.fill)) then j.forPot=true return true end
                end
            end
            if iceForDinner(a) and m.t.fill<3 and not (ops.closest(a,"ice") or ops.closest(a,"glacier")) and ops.area(a,"glacier",230) then
                local j=a.job
                j.dinnerSince=j.dinnerSince or GetTime()
                if GetTime()-j.dinnerSince<62 then
                    j.forPot=true
                    a.stage="肉先留着，顺路挖冰凑锅"
                    ops.resource(a,"ice",have+math.max(1,3-m.t.fill))
                    return true
                end
                a.failedDinnerUntil=GetTime()+100
                j.forPot=nil
            end
            local source,side=spareIce(a)
            if source and a.inst.components.hunger.current>=17 and a.inst:IsNear(pot,35) then
                local n=math.max(1,3-m.t.fill)
                if source.inst then
                    local mate=source
                    if not a.approach(a,mate.inst,2.3) then
                        if a.inst:IsNear(mate.inst,5) then mate.waitfor=GetTime()+1 end
                        a.stage="和队友凑配料"  a.job.forPot=true
                        return true
                    end
                    local added=ops.transfer(mate,a,side,math.min(n,Vitals.count(mate.inst,side)))
                    mate.waitfor=nil
                    if added>0 then
                        a.job.forPot=true
                        print("[Campfire] SHARED_POT",mate.key,a.key,added,side)
                        a.stop(a)
                        return true
                    end
                elseif ops.fromCamp(a,side,Vitals.count(a.inst,side)+n) then a.job.forPot=true return true end
            end
            -- A reachable glacier supplies all three cheap slots. Don't cross
            -- the whole clearing for two mushrooms while the ice is beside us.
            local mineHere=thawSeason(a) and a.inst.components.hunger.current>18 and
                (holds(a.inst,"pickaxe") or holds(a.inst,"goldenpickaxe") or Vitals.canmake(a.inst,"pickaxe")) and
                ops.closest(a,"glacier",a.inst.components.hunger.current>=35 and 30 or 13)
            if mineHere and have<3 and not ops.closest(a,"ice") then
                a.job.forPot=true a.stage="先凿旁边的冰给肉配锅"
                ops.resource(a,"ice",3)
                return true
            end
            if a.inst.components.hunger.current>23 and (TheWorld.state.iswinter or a.job.method=="cook") then
                for _,key in ipairs({"ice","red_cap","green_cap","acorn","mushroom"}) do
                    if (key=="mushroom" or Menu.accept(m,key)) and ops.closest(a,key) then
                        a.job.forPot=true a.stage="采集便宜的锅料"
                        ops.acquire(a,key)
                        return true
                    end
                end
            end
            if a.inst.components.hunger.current>20 and (TheWorld.state.iswinter or a.job.method=="cook") and
                (ops.closest(a,"ice") or ops.closest(a,"glacier") or a.inst.components.hunger.current>42 and ops.area(a,"glacier",175)) and
                (holds(a.inst,"pickaxe") or holds(a.inst,"goldenpickaxe") or Vitals.canmake(a.inst,"pickaxe")) then
                a.job.forPot=true
                a.stage="用冰给这份肉配锅"
                ops.resource(a,"ice",have+math.max(1,3-m.t.fill))
                return true
            end
            a.job.forPot=nil
            return false
        end
    end
    a.job.forPot=true
    if pot.components.container:IsOpen() or not pot.components.container:IsEmpty() then return false end
    Kitchen.step(a,function() end,function(actor,result)
        actor.stop(actor) actor.result=result actor.lastKitchen=GetTime() actor.job.forPot=nil
        actor.job.sideUntil=nil actor.job.saveTries=nil actor.job.caughtForMeal=nil
    end)
    return true
end
local function resetTrap(a,result)
    a.stop(a)
    a.result=result
    a.job.collectGame=nil a.job.checked=nil a.job.place=nil
    a.huntHole=nil a.huntDeadline=nil a.lastHuntCheck=GetTime()+8
    a.job.attempts=0
    a.reviewAt=GetTime()+2
end
-- Prefer a cooked bowl to the tiny hunger gain from raw ice. During
-- winter, one spider plus three fillers can cover most of a day.
local function seekProtein(a,b,ops)
    local i,j=a.inst,a.job
    local h=i.components.hunger.current
    local now=GetTime()
    if i.cf_orderFood or i.cf_cookingOrder or a.duel or a.drops or a.lootSpot or
        not TheWorld.state.iswinter or a.group.shard~="surface" or b.food>0 or b.monstermeat or
        Vitals.mustCook(i) or (a.nextProtein or 0)>now then return false end
    local pot=Kitchen.pot(a,false)
    if not pot or not i:IsNear(pot,260) then return false end
    if a.target and a.target.prefab~="dirtpile" and not a.webWalk and not j.webMeal then return false end
    if i:IsNear(pot,35) and not a.prey and not j.trackLead then
        for _,k in ipairs({"monstermeat","cookedmonstermeat","smallmeat","meat","froglegs","batwing"}) do
            local box=Survival.stock(a.group,k)
            if box and Survival.available(box,k)>0 and i:IsNear(box,32) then
                if i.components.inventory:IsFull() and not Vitals.canStack(i,k) and
                    require("campfire_pack").step(a,1,{ice=true},true) then return true end
                if ops.fromCamp(a,k,1) then return true end
            end
        end
    end
    if h<28 or i.components.health:GetPercent()<.71 or not b.spear or (b.armor_pct or 0)<25 or
       needHeat(i) or i.cf.temperature<10 or (a.suspended and a.suspended.job and a.suspended.job.directed) then
        j.webMeal=nil
        if a.target and a.target.prefab=="dirtpile" then a.stop(a) end
        return false
    end
    local web=a.prey and a.researchPrey==a.prey and a.prey:IsValid() and a.prey:HasTag("spider")
    if web then Combat.harvest(a,a.prey,ops) return true end
    if a.prey or ops.closest(a,"food") then return false end
    local nearby=Research.nearest(a,{"silkbeast","den"})
    if nearby and (j.webMeal or j.method=="huntFood" or (b.ice or 0)>=3 or h<54) and
        (b.ice or 0)>=1 and i:IsNear(pot,178) and not j.trackLead then
        if j.webMeal and now>j.webMeal then
            j.webMeal=nil a.webWalk=nil a.nextProtein=now+42
            if a.target then a.stop(a) end
            return false
        end
        if not j.webMeal then
            j.webMeal=now+48
            print("[Campfire] WINTER_WEB",a.key,nearby.prefab,b.ice)
        end
        if Research.webFood(a,ops) then return true end
    end
    j.webMeal=nil
    if h>=44 and (j.method=="huntFood" or j.trackLead or j.attempts>=2) and
       (j.trackLead or Research.nearest(a,{"tracks"}) or a.target and a.target.prefab=="dirtpile") and
       (TheWorld.state.isday or Vitals.reserveSeconds(i)+i.cf.torch>=76) and
       (not a.group.trackChef or a.group.trackChef==a.key or (a.group.trackUntil or 0)<now) and Hunt.tracks(a,ops,false) then
        a.group.trackChef=a.key a.group.trackUntil=now+24
        return true
    end
    return false
end
-- Once a trip to the pond has started, follow it between perception
-- updates. A new target, a change of method or a real hazard can end it.
local function fishDinner(a,b,ops,h,now)
    local i,j=a.inst,a.job
    if j.forPot or i.cf_orderFood or i.cf_cookingOrder or a.hazard or a.target or a.prey or
        a.duel or a.lootSpot or a.bell or h<12 or i.cf.temperature<8 or i.cf.temperature>55 or
        Vitals.dark(i) or (j.pondAfter or 0)>now then return false end
    local live=(b.pondeel or 0)+(b.pondfish or 0)
    local catch=(b.fishmeat_small or 0)+(b.eel or 0)
    if live>0 then return Fishing.step(a,ops,Research,true) end
    if not b.fishingrod then return false end
    local other=a.group[a.key=="lin" and "man" or "lin"]
    local share=other and other.inst and other.inst:IsValid() and not other.inst.cf.down and not other.paused and
        other.inst.components.hunger.current<55 and Vitals.bag(other.inst).food==0
    local ordered=j.method=="fish"
    local started=j.pondRun and now<j.pondRun
    local dry=j.emptyAt and now-j.emptyAt or 0
    if catch>0 then
        if not j.anglingUntil or now>j.anglingUntil or h<30 or catch>=(share and 4 or 2) or
            i.components.inventory:IsFull() or (b.ice or 0)>=3 and not share then return false end
    elseif Vitals.mustCook(i) or b.food>0 then return false
    elseif not (started or ordered or a.fishingTo or dry>=24 and TheWorld.state.isspring or
        dry>=42 and h<50 or h<27) then return false end
    if not started and not ordered and not a.fishingTo and catch==0 and ops.closest(a,"food",23) then return false end
    local info=Fishing.describe(a)
    if not info or not info.reachable or catch>0 and not info.near or
        (info.left or 10)<=1 and catch>0 and h>24 then return false end
    if not started and not ordered and not info.near and h<22 and info.distance>(h-7)*10 then return false end
    if not started then
        j.pondRun=now+math.min(125,48+info.distance/3)
        a.huntJourney=nil
        a.way=nil a.search=nil
        print("[Campfire] POND_PLAN",a.key,ordered and "fish" or "reserve",math.floor(h),info.distance,math.floor(dry))
    end
    if Fishing.step(a,ops,Research,true) then return true end
    j.pondRun=nil j.pondAfter=now+15 a.castWalk=nil
    return false
end
function Provisions.step(a,ops)
    local i=a.inst
    local j=a.job
    if j.directed or j.goal~="food" then return false end
    local h=i.components.hunger.current
    local b=Vitals.bag(i)
    local now=GetTime()
    if b.food>0 or Vitals.mustCook(i) or b.rabbit or b.monstermeat or h>(j.lastHunger or h)+2 then
        j.emptyAt=nil
    else
        j.emptyAt=j.emptyAt or now
        if not j.mealReview and now-j.emptyAt>28 then
            j.mealReview=true a.reviewAt=math.min(a.reviewAt or math.huge,now+.1)
        end
    end
    if not j.emptyAt then j.mealReview=nil end
    j.lastHunger=h
    if b.food>0 and not j.collectGame and not j.forPot then
        if not Provisions.preferPot(a) then return false end
        j.forPot=true
    end
    if j.collectGame or holds(i,"rabbit") then
        Hunt.step(a,ops.supply,resetTrap,j.collectGame~="place")
        return true
    end
    if seekProtein(a,b,ops) then return true end
    if a.prey then
        if Combat.findFood(a,{need="anyMeat",t={monster=0}},ops) then return true end
    end
    if h<54 and not b.fishingrod and not TheWorld.state.iswinter and not j.forPot and not Vitals.mustCook(i)
        and not a.target and Survival.stock(a.group,"fishingrod") and Fishing.describe(a) and not ops.closest(a,"food") then
        if i.components.inventory:IsFull() and require("campfire_pack").step(a,1,{fishingrod=true},true) then return true end
        if ops.fromCamp(a,"fishingrod",1) then
            print("[Campfire] FISH_RESERVE",a.key)
            return true
        end
    end
    if fishDinner(a,b,ops,h,now) then return true end
    if j.method=="fish" and not b.fishingrod and not j.forPot and not Vitals.mustCook(i) and h>20 and
        Fishing.step(a,ops,Research,true) then return true end
    if i.cf_cookingOrder and h>22 then return false end
    if (a.lastKitchen or 0)+5<now and cook(a,ops) then return true end
    if h<20 and Vitals.ration(i) then return true end
    if h<48 and not a.target and not a.prey and (TheWorld.state.iswinter or i.cf.temperature<12) and
       not Vitals.canLight(i) and i.cf.torch<32 and not ops.closest(a,"food") and not Vitals.mustCook(i) then
        local nextItem=b.grass<2 and "cutgrass" or b.twigs<2 and "twigs"
        if nextItem and ops.closest(a,nextItem) then a.rawKey=nextItem ops.acquire(a,nextItem) return true end
    end
    if Vitals.mustCook(i) then
        local pit=Survival.inspect(a.group).camp
        if h<42 and pit and pit:IsValid() and i:IsNear(pit,36) and pit.components.fueled:IsEmpty() and
            not Survival.hasFuel(a.group) and not holds(i,"log") and not holds(i,"pinecone") and not holds(i,"twiggy_nut")
            and not holds(i,"twigs") and not holds(i,"cutgrass") and not a.duel and not a.prey and not a.lootSpot and
            (not a.target or a.rawKey) and not ops.closest(a,"food",15) and i.cf.temperature<60 then
            local k=a.target and a.rawKey or nil
            if not k then
                for _,fuel in ipairs({"log","pinecone","twiggy_nut","twigs","cutgrass"}) do
                    if ops.closest(a,fuel,24) then k=fuel break end
                end
            end
            if k and (Vitals.canStack(i,k) or not i.components.inventory:IsFull()) then
                a.rawKey=k
                a.stage="手上有吃的，先捡一份柴烤熟"
                ops.acquire(a,k)
                return true
            end
            if b.axe and ops.closest(a,"chop",21) and not i.components.inventory:IsFull() and h>=9 then
                a.stage="先砍树把这顿饭烤熟"
                ops.acquire(a,"chop")
                return true
            end
        end
        if pit and pit:IsValid() and (not pit.components.fueled:IsEmpty() or Survival.hasFuel(a.group)
                or holds(i,"log") or holds(i,"pinecone") or holds(i,"twigs") or holds(i,"cutgrass")) then
            if not i:IsNear(pit,2.2) and i:IsNear(pit,300) then
                a.stage="回去烤食物"
                if a.target then a.stop(a) end
                a.approach(a,pit,2.1)
                return true
            end
        end
    end
    if (a.rawKey and a.target) then
        ops.acquire(a,a.rawKey)
        if not a.target then a.rawKey=nil end
        return true
    end
    if a.target then return false end
    if a.huntJourney and b.spear and b.armor_pct and h>8 and i.components.health:GetPercent()>.7 and
        not Vitals.mustCook(i) and not ops.closest(a,"food") then
        if Combat.findFood(a,{need="anyMeat",t={monster=0}},ops) then a.huntJourney=nil return true end
        if huntTrail(a) then return true end
    else a.huntJourney=nil end
    if now<(a.provisionScan or 0) then return false end
    a.provisionScan=now+1.8
    local source,box=chestFood(a)
    local method=j.method
    if source and (i:IsNear(box,65) or method=="campStock" or h<33 and i:IsNear(box,235)) then
        if ops.fromCamp(a,source.prefab,Vitals.count(i,source.prefab)+3) then
            a.provisionScan=0
            return true
        end
    end
    local field={}
    Garden.describe(a,field)
    if field.garden and field.garden.ripe>0 and not field.garden.busy and (method=="garden" or j.attempts>=2 or h<45) then
        if Garden.takeReady(a) then a.provisionScan=0 return true end
    end
    if ops.closest(a,"food") and (h<30 or method~="trap" and method~="huntFood") then return false end
    local info=Hunt.observe(a)
    if info.ready>0 then
        local trap=Hunt.ready(a)
        if trap and (i:IsNear(trap,140) or j.attempts>3 or method=="trap") then
            j.collectGame="harvest"
            return true
        end
    end
    if not Vitals.mustCook(i) then
        if h<40 and i.cf.spirit>=45 and (b.shovel or 0)>0 then
            local mushroom=Research.nearest(a,{"bluepatch"})
            if mushroom and i:IsNear(mushroom,25) and Vitals.makeRoom(i,1) then
                Research.work(a,mushroom,ops)
                return true
            end
        end
        if (b.ice or 0)>=3 and h>15 and Kitchen.pot(a,false) and not Menu.plan(a,"stew").plan then
            for _,key in ipairs({"red_cap","green_cap","mushroom"}) do
                if ops.closest(a,key) then a.rawKey=key ops.acquire(a,key) return true end
            end
        end
        if ops.closest(a,"cactus_meat") then
            a.rawKey="cactus_meat" ops.acquire(a,"cactus_meat") return true
        end
        local key=nearbyFood(a,ops)
        if key then a.rawKey=key ops.acquire(a,key) if not a.target then a.rawKey=nil end return true end
    end
    if b.armor_pct and b.spear and i.components.health:GetPercent()>.7 and not a.bell and h>9 and
        (method=="huntFood" or j.attempts>=1 or TheWorld.state.iswinter) then
        local label=Combat.opportunity(a)
        if label and (label~="落单蜘蛛" or Kitchen.pot(a,false) or h<42) then
            if Combat.findFood(a,{need="anyMeat",t={monster=0}},ops) then return true end
        end
        if h<53 and not Vitals.mustCook(i) and (method=="huntFood" or j.attempts>1) and huntTrail(a) then return true end
    end
    if h>10 and not Vitals.mustCook(i) and not j.collectGame and (j.pondAfter or 0)<now and
        (b.fishingrod or (b.silk or 0)>=2 or b.pondfish or b.pondeel) and
        (method=="fish" or h<55 or TheWorld.state.isspring) and Fishing.step(a,ops,Research,true) then
        if a.fishingTo or a.castWalk then j.pondRun=now+110 end
        return true
    end
    if h<32 and not Vitals.mustCook(i) and TheWorld.state.iswinter and not i.cf_cookingOrder and
        not holds(i,"ice") and ops.closest(a,"glacier") and not needHeat(i) and
        (holds(i,"pickaxe") or (Vitals.canmake(i,"pickaxe") and b.twigs>=4)) then
        a.stage="挖冰垫肚子"
        ops.resource(a,"ice",2)
        return true
    end
    if (method=="trap" or info.traps<3) and info.free and info.traps<10 and
        (holds(i,"trap") or b.grass>=8 and b.twigs>=4) and h>32 then
        j.collectGame="place"
        return true
    end
    return false
end
return Provisions
