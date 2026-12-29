-- Only the group's own unoccupied containers can take unattended deposits.
-- Keep a real slot for catching, harvesting and processing food. Equipment,
-- charged lights, quest cargo and the player's delivery are not disposal slots.
local Vitals=require("campfire_vitals")
local Survival=require("campfire_survival")
local Pack={}
local priority={"fossil_piece","shadowheart","spoiled_food","petals","nitre","moonrocknugget","stinger","beefalowool","horn","marble","orangegem","yellowgem","greengem",
    "redgem","bluegem","gears","goldnugget","rocks","seeds","trap","birdtrap","hammer","shovel","fishingrod","tophat",
    "cutstone","transistor","papyrus","cutreeds","spidergland","silk","charcoal","pigskin","livinglog","purplegem",
    "nightmarefuel","petals_evil","thulecite_pieces","thulecite","rope","boards","acorn","twiggy_nut","pinecone"}
local quick={spoiled_food=true,petals=true,nitre=true,moonrocknugget=true,stinger=true,rocks=true,twiggy_nut=true,pinecone=true}
local expendable={trap=true,birdtrap=true,shovel=true,hammer=true,charcoal=true,cutreeds=true,seeds=true}
local keepByGoal={
    flinger={gears=true,transistor=true,ice=true,goldnugget=true,rocks=true,cutstone=true},coolpack={nitre=true,cutgrass=true,pickaxe=true},coolpit={nitre=true,rocks=true,goldnugget=true,transistor=true,cutstone=true},camp={rocks=true,log=true},science={goldnugget=true,rocks=true},lab={rocks=true,goldnugget=true,boards=true,cutstone=true,transistor=true},
    nursery={shovel=true,spoiled_food=true,poop=true,guano=true,dug_sapling=true,dug_grass=true},
    umbrella={pigskin=true,silk=true,hammer=true},football={pigskin=true,hammer=true,rope=true},heatrock={pickaxe=true,rocks=true},rod={goldnugget=true,cutstone=true,rocks=true},chest={boards=true},pot={charcoal=true,rocks=true,cutstone=true,pinecone=true},
    magic={tophat=true,rabbit=true,silk=true,boards=true,trap=true},shadow={livinglog=true,purplegem=true,nightmarefuel=true,petals_evil=true,shovel=true},
    fuelgem={petals_evil=true,nightmarefuel=true},livewood={livinglog=true,shovel=true},purple={purplegem=true,redgem=true,bluegem=true,shovel=true},
    fish={fishingrod=true,silk=true},surfnturf={fishingrod=true,silk=true},fishsticks={fishingrod=true,silk=true},heal={fishingrod=true,blue_cap=true,spidergland=true,acorn=true,shovel=true},hunt={trap=true},trapstock={trap=true},earmuffs={trap=true,rabbit=true},garden={seeds=true,farm_plow_item=true,farm_hoe=true},
    pighouse={boards=true,pigskin=true,rocks=true,cutstone=true,hammer=true},boards={boards=true},gold={goldnugget=true},charcoal={charcoal=true,pinecone=true},
    pigskin={pigskin=true,hammer=true},dumplings={birdtrap=true,cutreeds=true,seeds=true,silk=true,goldnugget=true,papyrus=true},
    trailmix={acorn=true},fridge={gears=true,goldnugget=true,rocks=true,cutstone=true},lantern={lightbulb=true,rope=true},
    raid={marble=true,pigskin=true,nightmarefuel=true},
    ancient={thulecite=true,thulecite_pieces=true},descend={livinglog=true,nightmarefuel=true,thulecite=true,thulecite_pieces=true},
    crown={thulecite=true,thulecite_pieces=true,nightmarefuel=true},mail={thulecite=true,thulecite_pieces=true,nightmarefuel=true},club={thulecite=true,thulecite_pieces=true,nightmarefuel=true,livinglog=true},
}
local function safe(a,key,j)
    if not j then return true end
    if (key=="atrium_key" or key=="fossil_piece" or key=="shadowheart") and j.goal=="raid" then return false end
    if j.goal=="raid" and j.boss=="crabking" and (key=="bluegem" or key=="redgem" or key=="purplegem" or
        key=="greengem" or key=="orangegem" or key=="yellowgem") then return false end
    if j.goal=="raid" and j.voyage and (key=="boards" or key=="boat_item" or key=="oar" or key=="oar_driftwood") then return false end
    if j.goal=="raid" and j.boss=="stalker_atrium" and (key=="goldnugget" or key=="purplegem" or key=="purpleamulet") then return false end
    if j.goal=="raid" and (key=="axe" and (j.boss=="toadstool" or j.boss=="toadstool_dark") or key=="hammer" and
        (j.boss=="beequeen" or j.boss=="daywalker") or key=="pickaxe" and not j.battleReady or key=="flint" or
        key=="meat" or key=="pigskin") then return false end
    if j.goal=="raid" and j.boss=="toadstool_dark" and
        (key=="seeds" or key=="papyrus" or key=="cutreeds" or key=="birdtrap" or key=="pumpkin" or key=="canary" or
        key=="canary_poisoned" or key=="silk" or (key=="goldnugget" and not a.inst.cf.cageKit)) then return false end
    if j.goal=="assist" and j.offer and j.offer.name==key then return false end
    if j.fetchGem and a.group.shard=="surface" and key=="shovel" and not j.directed then return true end
    if j.goal=="shadow" and key=="shovel" and a.group.shard=="surface" and not j.fetchGem and
        Vitals.count(a.inst,"livinglog")>=3 and (Vitals.count(a.inst,"purplegem")>=1 or
        Vitals.count(a.inst,"redgem")>=1 and Vitals.count(a.inst,"bluegem")>=1) then return true end
    if require("campfire_delivery").goods[j.goal]==key or (keepByGoal[j.goal] and keepByGoal[j.goal][key]) then return false end
    if j.kitDish and keepByGoal[j.kitDish] and keepByGoal[j.kitDish][key] then return false end
    if j.fieldTool==key or j.goal==key then return false end
    return true
end
local function canMove(a,key,b,protect)
    if a.justTaken and (a.justTaken[key] or 0)>GetTime() or (protect and protect[key]) or a.need==key or key==a.inst.cf_orderFood or
        not safe(a,key,a.job) or a.suspended and not safe(a,key,a.suspended.job) then return false end
    if key=="fossil_piece" or key=="shadowheart" then
        return a.group.shard=="surface" and not (a.job and (a.job.goal=="descend" or a.job.directed or a.job.goal=="raid")) and
            not (a.suspended and a.suspended.job and (a.suspended.job.directed or a.suspended.job.goal=="raid"))
    end
    if key=="trap" and (b.trap or 0)<=1 and not (a.job and
       (a.job.project or a.job.goal=="descend" or a.job.goal=="lantern" or a.job.goal=="raid")) then return false end
    if key=="spidergland" and (a.inst.components.health:GetPercent()<.8 or a.group.lin and a.group.man) then return false end
    if key=="nitre" and (TheWorld.state.issummer or TheWorld.state.isspring and (TheWorld.state.remainingdaysinseason or 21)<=6)
        and not a.inst.cf.coolKit and (b.nitre or 0)<=4 then return false end
    if key=="pinecone" and (not b.log or b.log<2) then return false end
    if key=="redgem" or key=="bluegem" then
        local plan=a.suspended and a.suspended.job or a.job
        if plan and plan.goal=="shadow" and not b.purplegem then return false end
        return true
    end
    if key=="livinglog" or key=="purplegem" or key=="petals_evil" or key=="nightmarefuel" then
        local j=a.job
        -- Keep the active recipe's ingredients (checked in safe). A gem
        -- scout does not need to carry the team's living logs and fuel.
        return a.group.shard=="surface" and j and not j.directed and not j.emergency and
            (not j.project or j.goal=="magic" or j.goal=="silk" or j.goal=="purple" or
                j.goal=="livewood" or j.goal=="fuelgem" or j.goal=="winterstock" or j.goal=="garden")
    end
    if key=="fishingrod" and TheWorld.state.isspring and not (a.job and a.job.project) then return false end
    return true
end
-- If both packs are in reach, the less burdened traveller can carry
-- surplus ore or a spare tool for a while. This never spends an order.
function Pack.relay(a,other,transfer)
    local i=a.inst
    local now=GetTime()
    if (a.sharedLoadAt or 0)>now or not other or other.paused or other.inst.cf.down or
        not i:IsNear(other.inst,2.45) or i.components.hunger.current<40 or other.inst.components.hunger.current<40 or
        not i.components.inventory:IsFull() or other.duel or other.hazard or other.caution or other.fishing or
        a.duel or a.prey or a.hazard or a.suspended or other.suspended or
        not a.job or a.job.emergency or a.job.directed or other.job and (other.job.directed or other.job.emergency) then return false end
    local out=other.inst.components.inventory
    if out:GetNumSlots()-out:NumItems()<4 then return false end
    local bag=Vitals.bag(i)
    for _,k in ipairs({"gears","moonrocknugget","bluegem","redgem","silk","marble","goldnugget","rocks","nitre"}) do
        if bag[k] and bag[k]<=20 and canMove(a,k,bag) and (k~="redgem" and k~="bluegem" or bag.purplegem) then
            local item=Vitals.find(i,k)
            if item and out:CanAcceptCount(item,bag[k])>=bag[k] and transfer(a,other,k,bag[k])>0 then
                a.sharedLoadAt=now+15 other.sharedLoadAt=now+65
                print("[Campfire] DIVIDE_LOAD",a.key,other.key,k,bag[k])
                return true
            end
        end
    end
    return false
end
local function deposit(a,chest,item)
    local i=a.inst
    if not i:IsNear(chest,2.2) then
        a.stage="回箱子腾出背包"
        a.approach(a,chest,2.15)
        return true
    end
    local inv,box=i.components.inventory,chest.components.container
    local name=item.prefab
    local n=item.components.stackable and item.components.stackable:StackSize() or 1
    if box:IsOpen() or box:CanAcceptCount(item,n)<n then return false end
    local _,before=box:Has(name,1)
    local piece=inv:RemoveItem(item,true)
    if not piece then return false end
    box:GiveItem(piece,nil,i:GetPosition(),false)
    local _,after=box:Has(name,1)
    if after-before<n and piece:IsValid() and not piece.components.inventoryitem:IsHeld() then inv:GiveItem(piece,nil,i:GetPosition()) end
    if after<=before then return false end
    print("[Campfire] STOW",a.key,name,after-before)
    a.stop(a)
    i.sg:GoToState("harvest")
    a.sortAt=GetTime()+.7
    return true
end
local tripGoals={descend=true,ancient=true,crown=true,mail=true,club=true,thule=true}
function Pack.departing(a)
    local j=a.job
    return a.group.shard=="surface" and j and not j.emergency and not j.kitDish and
        (tripGoals[j.goal] or j.fetchGem or j.fetchFuel or j.provisioned or a.group.passage and not j.directed)
end
-- At home make space for provisions before taking a trip. Only use a
-- team box with capacity. Do not discard a good weapon or last spare light.
-- Include every usable spare vest, but count a helmet only if it can
-- actually protect the wearer now. Use the same total when packing or
-- stowing so the two decisions cannot undo each other every few seconds.
function Pack.shell(i,b,omit)
    local total=(b.armor_pct or 0)+math.min(65,b.footballhat_pct or b.ruinshat_pct or 0)
    for _,o in pairs(i.components.inventory.itemslots) do
        if o~=omit and o.components.armor and o.components.equippable and o.components.equippable.equipslot==EQUIPSLOTS.BODY then
            total=total+math.ceil(o.components.armor:GetPercent()*100)
        end
    end
    return total
end
local function travelSpace(a,b,protect,free,range)
    if free>1 or not Pack.departing(a) or a.suspended or a.inst.cf_orderFood or
        a.duel or a.prey or a.lootSpot or a.hazard or a.target or a.job.exact then return false end
    local i=a.inst
    local best,rank
    for _,obj in pairs(i.components.inventory.itemslots) do
        local k=obj.prefab
        local priority
        if k=="trap" or k=="fishingrod" or k=="hammer" or k=="shovel" then priority=1
        elseif k=="axe" and (b.log or 0)>=3 and (b.flint or 0)>0 and b.twigs>=4 then priority=2
        elseif k=="spear" and obj.components.finiteuses and
            ((b.spear_uses or 0)-obj.components.finiteuses:GetUses()>=125 or b.ruins_bat and (b.ruins_bat_uses or 0)>=90) then
            priority=3+obj.components.finiteuses:GetUses()/200
        elseif k=="footballhat" and (b.footballhat or 0)>1 and obj.components.armor then
            priority=2+obj.components.armor:GetPercent()*.4
        elseif k=="armorwood" and (b.armor_pct or 0)>=66 and obj.components.armor and Pack.shell(i,b,obj)>=125 then
            priority=5+obj.components.armor:GetPercent()
        elseif k=="umbrella" and not TheWorld.state.israining and not TheWorld.state.isspring then priority=6
        elseif k=="torch" and obj.components.fueled and b.lantern and (b.torch or 0)>=2 and
            (b.lantern_pct or 0)>40 and (b.grass or 0)>=4 and obj.components.fueled:GetPercent()<.55 and
            Vitals.reserveSeconds(i)-obj.components.fueled.currentfuel>=235 and not TheWorld.state.iswinter then priority=6.5
        elseif k=="monstermeat" and b.food>1 and (b.ice or 0)<3 then priority=7 end
        if priority and (not rank or priority<rank) and canMove(a,k,b,protect) then
            local n=obj.components.stackable and obj.components.stackable:StackSize() or 1
            local box=Survival.store(a.group,nil,obj,n)
            if box and i:IsNear(box,math.min(range,110)) then best={box=box,item=obj} rank=priority end
        end
    end
    if best then
        if i:IsNear(best.box,2.2) then print("[Campfire] TRAVEL_SPACE",a.key,best.item.prefab,free) end
        return deposit(a,best.box,best.item)
    end
    return false
end
-- A pack can be full even if every stack looks useful. Eat a small
-- single serving first, or separate travel tools from the load for a siege.
local function consolidate(a,b,protect,urgent,range)
    local i,j=a.inst,a.job
    if not urgent or not j or j.emergency and i.components.hunger.current<17 or a.suspended and a.suspended.job and a.suspended.job.directed then return false end
    local inv=i.components.inventory
    if b.lantern and b.lightbulb and not (j.goal=="lantern" or j.directed) and canMove(a,"lightbulb",b,protect) and Vitals.topUp(i,i) then
        a.stop(a)
        i.sg:GoToState("harvest")
        return true
    end
    if (b.food>2 or (j.goal=="magic" or j.goal=="shadow" or j.goal=="ancient" or j.goal=="thule" or j.goal=="fuelgem" or Pack.departing(a)) and b.food>1 and i.components.hunger.current<99) and not i.cf_cookingOrder and not j.exact then
        local best,value,quantity
        local hunger=i.components.hunger
        for _,item in pairs(inv.itemslots) do
            local k=item.prefab
            local n=item.components.stackable and item.components.stackable:StackSize() or 1
            if n==1 and Vitals.edible(item) and canMove(a,k,b,protect) and k~="blue_cap" and k~="surfnturf" and k~="fishsticks" and k~="trailmix"
                and k~="perogies" and k~="dragonpie" and k~="honeyham" and k~="bonestew" and k~="bunnystew" then
                local amount=item.components.edible:GetHunger(i)
                if amount>0 and amount<=150-hunger.current+1 and (not value or amount<value) then
                    best,value,quantity=item,amount,n
                end
            end
        end
        if best and quantity==1 then
            local name=best.prefab
            if Vitals.eat(i,best) then a.stop(a) print("[Campfire] SNACK_SLOT",a.key,name) return true end
        end
    end
    if (j.goal=="magic" or j.goal=="shadow" or j.goal=="fuelgem" or j.goal=="livewood" or j.goal=="lantern") and not j.emergency and not i.cf_orderFood and not j.exact then
        -- Live rabbits each need a slot. Store bulky spare ingredients and
        -- a worn pickaxe before leaving the camp to collect the last rabbit.
        for _,k in ipairs({"monstermeat","pickaxe","fishingrod","hammer","shovel"}) do
            if b[k] and canMove(a,k,b,protect) and (k~="pickaxe" or (b.pickaxe_uses or 34)<=5) then
                local item=Vitals.find(i,k)
                local box=item and Survival.store(a.group,nil,item,b[k])
                if box and i:IsNear(box,range) then return deposit(a,box,item) end
            end
        end
    end
    local raid=j.goal=="raid"
    local travelling=j.goal=="shadow" or j.goal=="descend" or j.goal=="ancient" or j.goal=="fuelgem" or j.goal=="lantern"
    if not (raid or travelling) or j.engaged or j.exact or j.kitDish then return false end
    if j.goal=="descend" and a.group.shard=="surface" and not j.directed and
        i.components.inventory:IsFull() and not a.target and (not TheWorld.state.iswinter or (b.log or 0)>=2) then
        for _,k in ipairs({"axe","fishingrod","shovel","umbrella"}) do
            if b[k] and canMove(a,k,b,protect) and (k~="umbrella" or not TheWorld.state.israining) then
                local obj=Vitals.find(i,k)
                local box=obj and Survival.store(a.group,nil,obj,1)
                if box and i:IsNear(box,32) then return deposit(a,box,obj) end
            end
        end
    end
    local list=raid and {"trap","armorwood","spear","hammer","shovel","axe","pickaxe","fishingrod","goldnugget","flint","log"}
        or {"trap","fishingrod","armorwood","hammer","shovel","goldnugget"}
    for _,k in ipairs(list) do
        local spare=(k~="spear" or b.hambat or b.ruins_bat or b.nightsword) and
            (k~="armorwood" or b.wearing_ruins or b.wearing_marble) and
            (k~="log" or b.log and b.log>=3 and b.grass>=4 and b.twigs>=4 and not TheWorld.state.iswinter) and
            (k~="axe" or b.log and b.log>1 and not TheWorld.state.iswinter) and
            (k~="shovel" or j.goal~="shadow" or b.purplegem and b.livinglog and b.livinglog>=3)
        if b[k] and spare and canMove(a,k,b,protect) then
            local item=Vitals.find(i,k)
            if item then
                local n=item.components.stackable and item.components.stackable:StackSize() or 1
                local dest=Survival.store(a.group,nil,item,n)
                if dest and i:IsNear(dest,range) then
                    if a.target then a.stop(a) end
                    return deposit(a,dest,item)
                end
            end
        end
    end
    return false
end
-- Unload the second expedition kit only on local errands. A usable
-- weapon, equipped protection and a charged light stay with the survivor.
local away={raid=true,herd=true,assist=true,shadow=true,ascend=true,descend=true,ancient=true,thule=true,
    crown=true,mail=true,club=true,lantern=true,blade=true,armor=true,spear=true,guard=true}
local function unloadKit(a,b,protect,urgent,free,range)
    local j=a.job
    local i=a.inst
    if free>1 or not j or Pack.departing(a) or not urgent and (free>0 or j.goal=="chest" and (b.log or b.boards)) or a.group.shard~="surface" or
        a.group.passage or a.duel or a.prey or a.bell or a.caution or a.hazard or a.target or
        (away[j.goal] and not (j.goal=="shadow" and not j.fetchGem and not j.fetchFuel)) or j.replacingSpear or j.replacingArmor or j.provisioned or j.exact or
        a.suspended and a.suspended.job and (away[a.suspended.job.goal] or a.suspended.job.directed) then return false end
    local inv=i.components.inventory
    local light=Vitals.reserveSeconds(i)
    local candidate,rank
    for _,o in pairs(inv.itemslots) do
        local k=o.prefab
        local score
        if k=="spear" and (b.spear or 0)>1 and o.components.finiteuses then
            local uses=o.components.finiteuses:GetUses()
            if (b.spear_uses or 0)-uses>=48 then score=uses end
        elseif k=="torch" and (b.torch or 0)>1 and TheWorld.state.isday and
            i.cf.temperature>=19 and o.components.fueled and j.goal~="torch" then
            local fuel=o.components.fueled.currentfuel
            if light-fuel>=57 then score=140+fuel end
        elseif k=="armorwood" and o.components.armor and (b.armor_pct or 0)>=40 then
            score=230+o.components.armor:GetPercent()
        elseif k=="lantern" and o.components.fueled and o.components.fueled:IsEmpty() and not b.lightbulb and light>=57 then
            score=330
        end
        if score and (not rank or score<rank) and canMove(a,k,b,protect) then
            local dest=Survival.store(a.group,nil,o,1)
            if dest and i:IsNear(dest,math.min(range,urgent and 60 or 16)) then
                candidate={item=o,box=dest} rank=score
            end
        end
    end
    if candidate then return deposit(a,candidate.box,candidate.item) end
    return false
end
function Pack.step(a,slots,protect,urgent)
    local i=a.inst
    local inv=i.components.inventory
    local free=inv:GetNumSlots()-inv:NumItems()
    if free>=slots or a.duel or a.bell or a.prey or a.drops or a.fishing or a.hazard or i.cf.down or
        i.sg:HasStateTag("busy") or not urgent and (a.target or a.request or a.action=="stay" or a.action=="escort" or a.action=="guard"
        or a.job and a.job.directed or (a.sortAt or 0)>GetTime()) then return false end
    local b=Vitals.bag(i)
    local chest=Survival.store(a.group)
    local emergency=i.components.hunger.current<28 or i.cf.temperature<8 or Vitals.dark(i)
    local range=emergency and 8 or urgent and 280 or free==0 and 80 or 11
    if not emergency and travelSpace(a,b,protect,free,range) then return true end
    if chest and i:IsNear(chest,range) then
        for _,key in ipairs(priority) do
            if b[key] and canMove(a,key,b,protect) then
                local item=Vitals.find(i,key)
                local n=item and item.components.stackable and item.components.stackable:StackSize() or 1
                local destination=item and Survival.store(a.group,nil,item,n)
                if destination and i:IsNear(destination,range) then
                    if a.target then a.stop(a) end
                    return deposit(a,destination,item)
                end
            end
        end
    end
    local hungry=a.job and a.job.goal=="food" and not a.job.directed and i.components.hunger.current<55
    local assembling=a.job and not a.suspended and not emergency and
        (Pack.departing(a) or a.job.goal=="shadow" or a.job.goal=="purple" or a.job.goal=="magic" or a.job.goal=="fuelgem" or a.job.goal=="livewood")
    -- A real empty hand is one extra slot. Keep all ingredients and tools,
    -- even when a longer job has been paused for a foraging break.
    if urgent and free==0 and not a.target and (hungry or assembling) and
        not inv:GetEquippedItem(EQUIPSLOTS.HANDS) and b.spear and not a.job.exact and not a.job.fromBag and
        canMove(a,"spear",b,protect) then
        local spear=Vitals.find(i,"spear")
        if spear and inv:Equip(spear) and inv:GetEquippedItem(EQUIPSLOTS.HANDS)==spear then
            a.stop(a)
            i.sg:GoToState("harvest")
            a.stage="把矛拿在手里，空出一个格子"
            print("[Campfire] HAND_SPACE",a.key,a.job.goal,Vitals.count(i,"spear"),inv:GetNumSlots()-inv:NumItems())
            return true
        end
    end
    if hungry and urgent and free==0 and not a.target and not i.cf_orderFood and
        not i.cf_cookingOrder and not a.job.forPot and not (a.suspended and a.suspended.job and a.suspended.job.directed) then
        -- Spend one end of a stack only if it will actually buy a food slot.
        if b.ice==1 and i.components.hunger.current<=27 and i.cf.temperature>=20 and
            not TheWorld.state.iswinter and not i.cf.lampActive and not Vitals.mustCook(i) and
            canMove(a,"ice",b,protect) and Vitals.coolSnack(i) then
            print("[Campfire] SNACK_SLOT",a.key,"ice")
            return true
        end
        if not i.cf.lampActive and i.cf.torch<=0 and (b.torch or 0)>=2 and
            not TheWorld.state.isday and canMove(a,"torch",b,protect) and Vitals.light(i,true) then
            print("[Campfire] USE_SHORT_TORCH",a.key,math.floor(i.cf.torch))
            return true
        end
    end
    if chest and unloadKit(a,b,protect,urgent,free,range) then return true end
    if consolidate(a,b,protect,urgent,range) then return true end
    if not emergency and not a.suspended and a.job and not a.job.directed and free<slots and not a.target then
        -- A spare torch can stay in our own chest. Leave one charged light
        -- on the traveller. Check the actual fuel rather than the item count.
        local weakest,seconds
        for _,torch in pairs(inv.itemslots) do
            if torch.prefab=="torch" and torch.components.fueled then
                local left=torch.components.fueled.currentfuel
                if not seconds or left<seconds then weakest=torch seconds=left end
            end
        end
        if weakest and (b.torch or 0)>1 and Vitals.reserveSeconds(i)-seconds>=50 and
            not Pack.departing(a) and TheWorld.state.isday and not TheWorld.state.iswinter and not TheWorld:HasTag("cave") and
            canMove(a,"torch",b,protect) then
            local box=Survival.store(a.group,nil,weakest,1)
            if box and i:IsNear(box,28) then return deposit(a,box,weakest) end
            if urgent and free<=1 and i.cf.torch<=0 and not i.cf.lampActive and
                (TheWorld.state.isdusk or seconds<=15) and Vitals.light(i,true) then
                print("[Campfire] USE_SHORT_TORCH",a.key,math.floor(seconds))
                return true
            end
        end
        -- Retire the most worn spare before offloading rare ingredients.
        for _,o in pairs(inv.itemslots) do
            local k=o.prefab
            local armor=k=="armorwood" and o.components.armor and o.components.armor:GetPercent()<=.24 and (b.armor_pct or 0)>65 and not Pack.departing(a)
            local tool=(k=="axe" or k=="pickaxe" or k=="spear") and o.components.finiteuses and
                o.components.finiteuses:GetUses()<=7 and (b[k] or 0)>1
            if (armor or tool) and canMove(a,k,b,protect) then
                local box=Survival.store(a.group,nil,o,1)
                if box and i:IsNear(box,22) then return deposit(a,box,o) end
                if urgent and free==0 and a.group.shard=="surface" then
                    local item=inv:DropItem(o,true,false,i:GetPosition())
                    if item then
                        item.cf_skip=GetTime()+180
                        print("[Campfire] PUT_ASIDE",a.key,k,1)
                        return true
                    end
                end
            end
        end
    end
    if free>0 then return false end
    local home=a.group.home
    local p=i:GetPosition()
    local close=home and (p.x-home.x)^2+(p.z-home.z)^2<12^2
    if not close and not emergency and not urgent then return false end
    -- Last resort for low-value, replaceable minerals. Do not delete items.
    for _,key in ipairs(priority) do
        local critical=emergency and urgent and expendable[key] and (key~="trap" or (b.trap or 0)>1)
        if (quick[key] or critical) and b[key] and canMove(a,key,b,protect) then
            local item=Vitals.find(i,key)
            if item then
                local dropped=inv:DropItem(item,true,false,p)
                if dropped then
                    dropped.cf_skip=GetTime()+90
                    print("[Campfire] PUT_ASIDE",a.key,key,b[key])
                    return true
                end
            end
        end
    end
    return false
end
-- A starvation break must keep the previous order intact. Only put a spare
-- in a real team chest. If both hands and the bag are full away from home,
-- set down inexpensive flint only while equipped to work and under duress.
function Pack.foodSpace(a)
    local i,j=a.inst,a.job
    local now=GetTime()
    if not j or j.goal~="food" or j.directed or not j.emergency or i.cf.down then return end
    if i.sg:HasStateTag("busy") or a.duel or a.prey or a.hazard or a.fishing or a.drops then return end
    if a.target then a.stop(a) end
    local b=Vitals.bag(i)
    local h=i.components.hunger.current
    if b.food>0 and Vitals.eat(i) then return end
    local radius=math.max(28,math.min(215,(h-5)*15))
    for _,k in ipairs({"flint","rocks","trap","shovel","hammer","fishingrod","armorwood","axe","pickaxe"}) do
        if b[k] and (k~="armorwood" or (b.armor_pct or 0)>50) and
            (k~="axe" or (b.log or 0)>=3) and (k~="pickaxe" or not TheWorld.state.iswinter) and
            canMove(a,k,b) then
            local item=Vitals.find(i,k)
            local n=item and item.components.stackable and item.components.stackable:StackSize() or 1
            local chest=item and Survival.store(a.group,nil,item,n)
            if chest and i:IsNear(chest,radius) and not require("campfire_navigation").obstructed(a,chest:GetPosition()) and deposit(a,chest,item) then return end
        end
    end
    if h<29 and (b.flint or 0)>0 and b.flint<=5 and b.axe and b.pickaxe and b.spear and
        canMove(a,"flint",b) and not (a.suspended and a.suspended.job and a.suspended.job.directed) then
        local item=i.components.inventory:DropItem(Vitals.find(i,"flint"),true,false,i:GetPosition())
        if item then
            item.cf_skip=now+110
            print("[Campfire] PUT_ASIDE",a.key,"flint",b.flint)
            return
        end
    end
    if (j.spaceCheck or 0)<=now then
        j.spaceCheck=now+7
        a.problem="肚子饿了，身上没位置，得找队友分一口或先收纳"
        a.reviewAt=math.min(a.reviewAt or math.huge,now+.4)
        print("[Campfire] FOOD_SPACE",a.key,math.floor(h))
    end
    a.retry=now+.65
end
return Pack
