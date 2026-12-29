local Vitals=require("campfire_vitals")
local Survival=require("campfire_survival")
local Journey=require("campfire_journey")
local Craft={}
Craft.products={spear="spear",armor="armorwood",chest="treasurechest",science="researchlab",pit="firepit",lab="researchlab2",rod="lightning_rod"}
Craft.products.plow="farm_plow_item"
Craft.products.hoe="farm_hoe"
Craft.products.heatrock="heatrock"
Craft.products.umbrella="umbrella"
Craft.products.bedroll="bedroll_straw"
Craft.products.strawhat="strawhat"
Craft.products.goldaxe="goldenaxe" Craft.products.goldpick="goldenpickaxe" Craft.products.multitool="multitool_axe_pickaxe"
local structures={chest=true,science=true,pit=true,lab=true,rod=true}
Craft.products.pot="cookpot" structures.pot=true
Craft.products.charts="seafaring_prototyper" structures.charts=true
Craft.products.flinger="firesuppressor" structures.flinger=true
Craft.products.hull="boat_item"
Craft.products.boards="boards"
for key,value in pairs({magic="researchlab4",shadow="researchlab3",crown="ruinshat",mail="armorruins",club="ruins_bat",hat="tophat",
    shovel="shovel",hammer="hammer",purple="purplegem",fuelgem="nightmarefuel",thule="thulecite",football="footballhat",
    amulet="purpleamulet",blade="nightsword",hambat="hambat",marble="armormarble",lantern="lantern",razor="razor"}) do Craft.products[key]=value end
structures.magic=true structures.shadow=true
Craft.products.coolpit="coldfirepit" structures.coolpit=true
Craft.products.voidthrow="voidcloth_boomerang"
Craft.products.fieldwarm="campfire" structures.fieldwarm=true
Craft.products.fieldcool="coldfire" structures.fieldcool=true
local repeatable={boards=true,purple=true,fuelgem=true,thule=true}
Craft.products.gestaltcage="gestalt_cage"
Craft.products.bell="beef_bell"
Craft.products.birdcage="birdcage" structures.birdcage=true
Craft.products.scarecrow="scarecrow" structures.scarecrow=true
Craft.products.birdtrap="birdtrap"
Craft.products.rodFish="fishingrod" Craft.products.oceanrod="oceanfishingrod"
Craft.products.fridge="icebox" structures.fridge=true
Craft.products.pighouse="pighouse" structures.pighouse=true
-- Construction places the result on the ground. Carrying enough materials
-- back to the station is valid even before the prototype is unlocked.
function Craft.onGround(action) return structures[action] or action=="camp" or action=="fire" end
local function source(inst,recipe)
    if not recipe or not recipe.level then return end
    local needed=false
    for _,n in pairs(recipe.level) do if type(n)=="number" and n>0 then needed=true break end end
    if not needed then return end
    return FindEntity(inst,9,function(entity)
        local station=entity.components.prototyper
        if not station or not station.trees then return false end
        for kind,level in pairs(recipe.level) do
            if type(level)=="number" and level>0 and (station.trees[kind] or 0)<level then return false end
        end
        return true
    end,nil,{"INLIMBO","burning","burnt"})
end
local function allowed(inst,recipe)
    if not recipe or recipe.builder_tag and not inst:HasTag(recipe.builder_tag) then return false end
    if not recipe.nounlock and inst.cf.learned[recipe.name] then return true end
    for _,level in pairs(recipe.level or {}) do
        if type(level)=="number" and level>0 then return source(inst,recipe)~=nil end
    end
    return true
end

-- A worn top hat still belongs to its wearer. It may be used by their
-- Prestihatitator recipe, but it is not available for trading or storage.
function Craft.wornHat(inst)
    local item=inst.components.inventory:GetEquippedItem(EQUIPSLOTS.HEAD)
    if item and item.prefab=="tophat" then return item end
end
local function usable(inst,k)
    return Vitals.count(inst,k)+(k=="tophat" and Craft.wornHat(inst) and 1 or 0)
end
local function ingredients(inst,recipe,cost)
    if not recipe or not allowed(inst,recipe) then return false end
    for _,part in ipairs(recipe.ingredients) do
        local amount=part.amount
        if part.type=="boards" or part.type=="rope" or part.type=="cutstone" or part.type=="transistor" or part.type=="papyrus" then
            local have=math.min(amount,math.max(0,Vitals.count(inst,part.type)-(cost[part.type] or 0)))
            for index=1,amount-have do
                if not ingredients(inst,AllRecipes[part.type],cost) then return false end
            end
            amount=have
        end
        cost[part.type]=(cost[part.type] or 0)+amount
        if cost[part.type]>usable(inst,part.type) then return false end
    end
    return true
end

function Craft.possible(inst,action,spare)
    local name=Craft.products[action]
    if not name then return false end
    if not structures[action] then
        if not spare and not repeatable[action] and Vitals.find(inst,name) then return action=="armor" end
    end
    if not spare and action=="armor" and inst.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY) then return false end
    local costs={}
    if not ingredients(inst,AllRecipes[name],costs) then return false end
    if not structures[action] and inst.components.inventory:IsFull() and not Vitals.canStack(inst,name) then
        -- An ingredient stack being fully consumed makes a real slot for
        -- its product. Four petals in the last slot can still become fuel.
        local space=false
        for k,n in pairs(costs) do
            if n>0 and Vitals.count(inst,k)==n then space=true break end
        end
        if not space then return false end
    end
    return costs
end

local Nav=require("campfire_navigation")
local obstacles={"structure","tree","wall","fire","player","multiplayer_portal","MINE_workable","blocker"}
local function free(p,kind)
    if not TheWorld.Map:IsAboveGroundAtPoint(p:Get()) or not TheWorld.Map:IsPassableAtPoint(p:Get())
        or TheWorld.Map:IsGroundTargetBlocked(p) then return false end
    for _,e in ipairs(TheSim:FindEntities(p.x,0,p.z,3.35,nil,{"INLIMBO","FX","stump"},obstacles)) do
        local gap=(e:HasTag("structure") or e:HasTag("multiplayer_portal")) and 2.85 or
            (kind=="pit" and e:HasTag("tree")) and 3.2 or e:HasTag("wall") and 1.4 or 1.96
        if e:GetPosition():DistSq(p)<gap*gap then return false end
    end
    return true
end
-- Pick a legal site around the camp, keep the choice while walking, check it again at build time.
local function site(agent,action)
    local inst,now=agent.inst,GetTime()
    local pos=inst:GetPosition()
    local s=agent.buildSpot
    if s and (s.kind~=action or s.untiltime<now or not free(s.p,action)) then
        agent.lastSite=s.p
        agent.buildSpot=nil
        s=nil
    end
    if not s then
        local home=agent.group.home
        local base=action=="fieldcool" and pos or home and Vector3(home.x,0,home.z) or pos
        local proto=Survival.tech[action] and source(inst,AllRecipes[Craft.products[action]])
        local lab=proto and proto:GetPosition()
        local heading=agent.searchHeading or (agent.key=="lin" and .35 or 3.4)
        local best,score
        -- Prefer separate clusters with a clear line to the flingo. Use
        -- actual spread radii of nearby plants and structures, not a hard
        -- radius that would make a cramped base impossible to expand.
        local hazards={}
        local protect=action=="flinger"
        local fixed=action~="pit" and action~="coolpit" and action~="rod" and action~="fieldcool" and action~="fieldwarm"
        if fixed then
            for _,o in ipairs(TheSim:FindEntities(base.x,0,base.z,21,nil,{"INLIMBO","FX","burnt","stump"},{"tree","structure","burnable","flammable"})) do
                local propagation=o.components.propagator
                if o.components.burnable or propagation or o.prefab=="firesuppressor" then
                    local own=o.cf_guarded==agent.group.session and agent.group.session~=nil
                    hazards[#hazards+1]={p=o:GetPosition(),gap=(propagation and propagation.propagaterange or 6)+.45,
                        machine=o.prefab=="firesuppressor" and own,own=own}
                end
            end
        end
        for _,r in ipairs({3.4,5.6,7.6,9.6,11.8,1.4}) do
            local n=math.ceil(PI*r)
            for i=0,n-1 do
                local angle=heading+2*PI*i/n
                local p=base+Vector3(r*math.cos(angle),0,-r*math.sin(angle))
                local d=math.sqrt(pos:DistSq(p))
                local value=r*.5+d*.35-2*math.cos(heading-angle)
                if fixed then
                    for _,h in ipairs(hazards) do
                        local sep=math.sqrt(p:DistSq(h.p))
                        if (protect and h.own or h.machine) and sep>(TUNING.FIRE_DETECTOR_RANGE or 15)-1 then value=value+45 end
                        if not protect and not h.machine and sep<h.gap then
                            value=value+math.min(9,(h.gap-sep)*(h.own and 2.7 or 1.3))
                        end
                    end
                end
                if agent.lastSite and agent.lastSite:DistSq(p)<6 then value=value+20 end
                if (not score or value<score) and (not lab or lab:DistSq(p)<7.2*7.2) and free(p,action) then
                    score,best=value,p
                end
            end
        end
        if not best then return nil,"需要更开阔的地方搭建" end
        s={kind=action,p=best,untiltime=now+13}
        agent.buildSpot=s
    end
    if pos:DistSq(s.p)>3.4*3.4 then
        agent.stage="去开阔处搭"..(Survival.label[action] or "火坑")
        Nav.steer(agent,s.p)
        return nil
    end
    agent.stop(agent)
    inst:FacePoint(s.p:Get())
    agent.buildSpot=nil
    agent.lastSite=nil
    return s.p
end

-- A prepared structure has been paid for, but is not a placed building
-- or an inventory item. This mirrors the game's single buffered recipe.
local function prepare(a,kind,slot,marker)
    local i=a.inst
    if i.cf[slot] then return true end
    local cost=Craft.possible(i,kind)
    if not cost then return false end
    local parts={}
    for k,n in pairs(cost) do
        if n>0 then
            i.components.inventory:ConsumeByName(k,n)
            table.insert(parts,k.."="..n)
        end
    end
    table.sort(parts)
    i.cf.learned[Craft.products[kind]]=true
    i.cf[slot]=true
    i.sg:GoToState("build")
    a.stop(a)
    print("[Campfire] "..marker,a.key,table.concat(parts,","))
    return true
end
function Craft.packWarm(a) return prepare(a,"fieldwarm","warmKit","WARM_PACKED") end
function Craft.packCool(a) return prepare(a,"fieldcool","coolKit","COOL_PACKED") end
function Craft.packCage(a) return prepare(a,"birdcage","cageKit","CAGE_PACKED") end
function Craft.packLure(a) return prepare(a,"scarecrow","scareKit","LURE_PACKED") end
function Craft.placeLure(a,pt)
    local i=a.inst
    if not i.cf.scareKit or i:GetPosition():DistSq(pt)>3.5^2 or not free(pt,"scarecrow") then return false end
    local o=SpawnPrefab("scarecrow")
    if not o then return false end
    i.cf.scareKit=false
    o.Transform:SetPosition(pt:Get())
    o:PushEvent("onbuilt",{builder=i})
    Survival.built(a,"scarecrow",o)
    i.sg:GoToState("build")
    return true
end
function Craft.placeCage(a)
    local i=a.inst
    if not i.cf.cageKit then return false end
    local pos,why=site(a,"birdcage")
    if not pos then a.problem=why return false end
    local cage=SpawnPrefab("birdcage")
    if not cage then return false end
    i.cf.cageKit=false
    cage.Transform:SetPosition(pos:Get())
    cage:PushEvent("onbuilt",{builder=i})
    Survival.built(a,"birdcage",cage)
    i.sg:GoToState("build")
    print("[Campfire] CAGE_PLACED",a.key,cage.GUID)
    return true
end
function Craft.execute(agent,action,subtask,spare)
    local inst=agent.inst
    local inv=inst.components.inventory
    local function failed(reason)
        if subtask then
            agent.result=reason
            agent.problem=reason
            agent.buildSpot=nil
            agent.stage=reason
            agent.retry=GetTime()+2.5
            agent.reviewAt=math.min(agent.reviewAt or math.huge,GetTime()+4)
            return false
        end
        return agent.finish(agent,reason)
    end
    local carried=not spare and action=="armor" and Vitals.find(inst,"armorwood")
    if carried then
        inv:Equip(carried)
        if subtask then return true end
        return agent.finish(agent,"已装备木甲")
    end
    local packed=action=="fieldcool" and inst.cf.coolKit
    local costs=packed and {} or Craft.possible(inst,action,spare)
    if not costs then return failed("配方尚未解锁或原料不够") end
    local position=inst:GetPosition()
    if structures[action] then
        local reason
        position,reason=site(agent,action)
        if not position then
            if reason then return failed(reason) end
            return false
        end
    end
    local name=Craft.products[action]
    local created=SpawnPrefab(name)
    if not created then return failed("未生成物品，材料已保留") end
    local receipt=(action=="voidthrow" or action=="flinger" or action=="charts" or action=="hull" or action=="magic" or action=="shadow" or action=="mail" or action=="club" or action=="crown") and {} or nil
    for material,amount in pairs(costs) do
        local before=receipt and usable(inst,material)
        local n=amount
        if material=="tophat" and n>0 and Craft.wornHat(inst) then
            local hat=inv:Unequip(EQUIPSLOTS.HEAD)
            if hat then hat:Remove() n=n-1 end
        end
        if n>0 then inv:ConsumeByName(material,n) end
        if receipt and amount>0 then table.insert(receipt,material.."="..(before-usable(inst,material))) end
    end
    if receipt then
        table.sort(receipt)
        print("[Campfire] TECH_COST",agent.key,name,table.concat(receipt,","))
    end
    local recipe=AllRecipes[name]
    if not recipe.nounlock and not inst.cf.learned[name] then
        -- Only a real, first-time craft near the required station counts as
        -- prototyping. No bonus for free recipes or implicit subingredients.
        local station=source(inst,recipe)
        if station and inst.components.sanity then
            local before=inst.components.sanity.current
            local book={inst=inst,AddRecipe=function(_,k) inst.cf.learned[k]=true end}
            require("components/builder").UnlockRecipe(book,name)
            print("[Campfire] PROTOTYPE",agent.key,name,math.floor(inst.components.sanity.current-before+.5))
        end
        inst.cf.learned[name]=true
    end
    if costs.rope then inst.cf.learned.rope=true end
    if costs.boards then inst.cf.learned.boards=true end
    if costs.cutstone then inst.cf.learned.cutstone=true end
    if costs.transistor then inst.cf.learned.transistor=true end
    if structures[action] then
        if packed then inst.cf.coolKit=false end
        created.Transform:SetPosition(position:Get())
        created:PushEvent("onbuilt",{builder=inst})
        if action=="pit" and not agent.group.home then agent.group.home={x=position.x,z=position.z} end
        if action=="fieldcool" or action=="coolpit" then agent.cooler=created end
        Survival.built(agent,action,created)
        Journey.mark(agent,name,"build",created)
    else
        inv:GiveItem(created,nil,position)
        if action=="armor" and not spare then inv:Equip(created) end
        if action=="crown" or action=="mail" or action=="club" then Journey.mark(agent,name,"equip",created) end
    end
    inst.sg:GoToState("build")
    if subtask then
        print("[Campfire] MADE",agent.key,name)
        agent.stop(agent)
        return true
    end
    agent.finish(agent,"已做好"..(Survival.label[action=="pit" and "camp" or action] or name))
end

function Craft.refuel(agent)
    local inst=agent.inst
    if agent.lastStoke and GetTime()-agent.lastStoke<3 then
        agent.lastStoke=nil
        return agent.finish(agent,"火已经续上了")
    end
    local target=FindEntity(inst,14,function(entity)
        return (entity.prefab=="firepit" or entity.prefab=="campfire") and entity.components.fueled and entity.components.fueled:GetPercent()<.7
    end,nil,{"INLIMBO"})
    local fuel=Vitals.find(inst,"log")
    if not target or not fuel then return agent.finish(agent,"没有需要添柴的火堆，或缺少木头") end
    if not agent.approach(agent,target,2) then return end
    if not target.components.fueled:CanAcceptFuelItem(fuel) then return agent.finish(agent,"无法添柴") end
    local single=inst.components.inventory:RemoveItem(fuel,false)
    if target.components.fueled:TakeFuelItem(single,inst) then
        inst.sg:GoToState("harvest")
        agent.finish(agent,"已加一根木头")
    else
        if single:IsValid() then inst.components.inventory:GiveItem(single) end
        agent.finish(agent,"添柴失败")
    end
end

return Craft
