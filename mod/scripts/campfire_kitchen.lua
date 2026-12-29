-- Ask the local stewer for the recipe and harvest only meals cooked by this squad.
local Vitals=require("campfire_vitals")
local Survival=require("campfire_survival")
local cooking=require("cooking")
local Kitchen={}
local Menu=require("campfire_menu")
local function mine(a,e)
    return e.cf_prepared==a.group.session and (not e.cf_chef or e.cf_chef==a.key or not a.group[e.cf_chef])
end
local function usable(a,e)
    local co=e.components
    return co.stewer and co.container and not co.container:IsOpen() and co.container:IsEmpty()
        and not co.stewer:IsDone() and not co.stewer:IsCooking() and not e:HasTag("burnt")
end
function Kitchen.pot(a,directed)
    local home=a.group.home
    local p=home or a.inst:GetPosition()
    local best,rank
    for _,e in ipairs(TheSim:FindEntities(p.x,0,p.z,13,nil,{"INLIMBO","burnt","burning"})) do
        if e.prefab=="cookpot" and e.components.stewer and e.components.container then
            local own=e.cf_kitchen==a.group.session
            if own or directed and not e.cf_kitchen or mine(a,e) then
                local r=mine(a,e) and 5 or usable(a,e) and (own and 4 or 3) or own and 2 or 1
                if not rank or r>rank then best,rank=e,r end
            end
        end
    end
    return best
end
-- A question never moves a real item. Use the hosting world's current
-- AllRecipes and the same four-slot selector that will feed the pot.
local function guide(a,state)
    local k=state.recipeKey
    if state.requested~="recipe" or not k or k=="" then return end
    local info={key=k}
    state.guide=info
    if k=="available" then
        info.dishes={}
        for _,id in ipairs({"soup","meatballs","surfnturf","fishsticks","dumplings","bunnystew","trailmix"}) do
            local m=Menu.plan(a,id)
            if m.plan and m.expected==Menu.products[id] then table.insert(info.dishes,Menu.names[m.expected]) end
        end
    elseif Menu.products[k] then
        return k
    elseif AllRecipes[k] then
        local recipe=AllRecipes[k]
        info.parts={}
        for _,p in ipairs(recipe.ingredients or {}) do info.parts[p.type]=(info.parts[p.type] or 0)+p.amount end
        local s=recipe.level or {}
        info.tier=(s.ANCIENT or 0)>=4 and "五本" or (s.MAGIC or 0)>=3 and "四本" or (s.MAGIC or 0)>0 and "三本" or
            (s.SCIENCE or 0)>=2 and "二本" or (s.SCIENCE or 0)>=1 and "一本" or ""
        info.known=a.inst.cf.learned[k] and not recipe.nounlock or false
        local nearby=FindEntity(a.inst,9,function(e)
            local lab=e.components.prototyper
            if not lab or not lab.trees then return false end
            for key,level in pairs(s) do
                if type(level)=="number" and level>(lab.trees[key] or 0) then return false end
            end
            return true
        end,nil,{"INLIMBO","burnt","burning"})
        info.near=nearby~=nil
    end
end
function Kitchen.describe(a,state)
    local order=guide(a,state) or Menu.products[state.requested] and state.requested or a.job and a.job.goal
    local e=Kitchen.pot(a,Menu.products[order])
    local m=Menu.plan(a,order)
    state.ingredients=m.view
    state.kitchen={owned=e~=nil,meat=m.t.meat>0,fill=m.plan and 3 or math.min(3,m.t.fill)}
    if e then
        state.kitchen.dish=Menu.names[m.expected] or ""
        state.kitchen.cooking=e.components.stewer:IsCooking()
        state.kitchen.ready=e.components.stewer:IsDone() and mine(a,e)
        state.kitchen.available=usable(a,e)
    end
end
local function moveMeal(a,e,m)
    local inv,co=a.inst.components.inventory,e.components
    local stewer,box=co.stewer,co.container
    if stewer:IsCooking() or stewer:IsDone() or box:IsOpen() or not box:IsEmpty() then
        print("[Campfire] POT_BUSY",stewer:IsCooking(),stewer:IsDone(),box:IsOpen(),box:IsEmpty())
        return false
    end
    local plan=m.plan
    local expected=#plan==4 and cooking.CalculateRecipe("cookpot",plan) or "incomplete"
    if not Menu.names[expected] or expected~=m.expected then
        print("[Campfire] POT_MENU",table.concat(plan,","),expected)
        return false
    end
    local added={}
    for i,key in ipairs(plan) do
        local item=Vitals.find(a.inst,key)
        if not item or not box:CanTakeItemInSlot(item,i) then print("[Campfire] POT_ITEM",key,i) break end
        local unit=inv:RemoveItem(item,false)
        if not unit then break end
        if not box:GiveItem(unit,i,a.inst:GetPosition(),false) then
            if unit:IsValid() and not unit.components.inventoryitem:IsHeld() then inv:GiveItem(unit) end
            break
        end
        table.insert(added,unit)
    end
    if #added==4 and stewer:CanCook() then
        e.cf_prepared=a.group.session
        e.cf_chef=a.key
        stewer:StartCooking(a.inst)
        print("[Campfire] COOKPOT",a.key,table.concat(plan,","),stewer.product)
        a.inst.sg:GoToState("build")
        return true
    end
    print("[Campfire] POT_ROLLBACK",#added,box:GetNumSlots())
    for _,unit in ipairs(added) do
        if unit:IsValid() and unit.components.inventoryitem.owner==e then
            inv:GiveItem(box:RemoveItem(unit,true),nil,a.inst:GetPosition())
        end
    end
    return false
end
local function busy(a,text,finish)
    if not Menu.products[a.job.goal] then return finish(a,text) end
    if a.problem~=text then
        a.problem=text
        a.event=text
        a.reviewAt=GetTime()+1
        print("[Campfire] POT_WAIT",a.key,text)
    end
    a.stage=text
    a.retry=GetTime()+3
    a.stop(a)
end
function Kitchen.step(a,gather,finish,build)
    local inst,j=a.inst,a.job
    local wanted=Menu.products[j.goal] or j.kitDish and Menu.products[j.kitDish] or nil
    local e=Kitchen.pot(a,j.directed or wanted and j.goal~="heal" and j.goal~="raid")
    if not e then
        if build then return build() end
        return finish(a,"还没有自己的烹饪锅")
    end
    local stewer=e.components.stewer
    local m=Menu.plan(a,j.goal)
    if e.components.container:IsOpen() then return busy(a,"有人在用锅",finish) end
    if not (stewer:IsDone() or stewer:IsCooking()) then
        if not e.components.container:IsEmpty() then return busy(a,"锅里有东西，先不动别人的食材",finish) end
        if not m.plan then
            -- Save an inexpensive fourth ingredient on the outward trip.
            -- Searching after dark with four big cuts is too late.
            if j.goal=="soup" and m.t.fill<math.min(2,math.max(1,j.target-(j.produced or 0))) and
                (m.need=="large" or m.need=="protein") and not a.target and not a.prey and not a.lootSpot and not a.duel and
                not a.hazard and not a.fishing and not a.group.passage and inst.components.hunger.current>=49 and
                inst.components.inventory:GetNumSlots()-inst.components.inventory:NumItems()>=2 and not TheWorld.state.isnight and
                (j.trySideAfter or 0)<=GetTime() then
                j.trySideAfter=GetTime()+6
                if gather({t=m.t,need="filler",label="回去炖汤能省肉的配菜",amount=1,near=true,byRoad=true,view=m.view}) then
                    j.prepSide=GetTime()+8
                    return
                end
            end
            if j.prepSide and a.target and GetTime()<=j.prepSide and m.t.fill<2 and
                gather({t=m.t,need="filler",label="带回去炖汤的配菜",amount=1,near=true,byRoad=true,view=m.view}) then return end
            j.prepSide=nil
            return gather(m)
        end
        -- A legal recipe may still waste an entire cut of meat. Look for a local
        -- substitute before spending it. Do not chase fillers indefinitely.
        if j.goal=="soup" and not j.noMonster and m.t.monster==0 and (j.extraTries or 0)<4 and
            (not inst.components.inventory:IsFull() or Vitals.canStack(inst,"monstermeat")) and
            gather({t=m.t,need="monsterSwap",label="能省下一块大肉的怪物肉",amount=1,near=true,view=m.view}) then return end
        if m.waste>0 and (j.extraTries or 0)<5 then
            if gather({t=m.t,need=m.expected=="trailmix" and "cheapfruit" or "filler",label="便宜的配料",amount=1,near=true,view=m.view}) then return end
            local full=Vitals.find(inst,"meat") or Vitals.find(inst,"cookedmeat")
            local fresh=full and (not full.components.perishable or full.components.perishable:GetPercent()>.25)
            if j.goal=="soup" and fresh and not inst.components.inventory:IsFull() and inst.components.hunger.current>42 and
                not a.group.passage and not a.prey and not a.hazard then
                local clock=TheWorld.net and TheWorld.net.components.clock
                local left=clock and clock:GetTimeUntilPhase("day")
                if TheWorld.state.isnight and left and left>0 and left<=42 and inst.cf.torch+Vitals.reserveSeconds(inst)>left+10 and
                    inst.components.hunger.current>=56 and inst.cf.temperature>14 and inst.cf.temperature<50 and inst.cf.spirit>=35 then
                    a.stage="天快亮了，留着这块肉再找一份配菜"
                    a.stop(a)
                    return
                end
                if not j.stretchUntil and not TheWorld.state.isnight then
                    j.stretchUntil=GetTime()+((j.cheap or j.method=="saveMeat") and 66 or 32)
                    print("[Campfire] SAVE_MEAT",a.key,j.produced or 0,m.waste)
                end
                if not TheWorld.state.isnight and j.stretchUntil and GetTime()<j.stretchUntil then
                    gather({t=m.t,need="filler",label="可替代额外大肉的配料",amount=1,view=m.view})
                    return
                end
            end
        end
    elseif not mine(a,e) then
        return busy(a,"锅里是别人煮的，留给他",finish)
    end
    a.need=nil a.deficit=nil a.problem=nil
    if a.target then a.stop(a) end
    a.stage="回营做饭"
    if not a.approach(a,e,2.1) then return end
    if stewer:IsDone() then
        local product=stewer.product
        if not Vitals.find(inst,product) and not Vitals.makeRoom(inst,1) then return busy(a,"腾个空位再来拿",finish) end
        local before=product and Vitals.count(inst,product) or 0
        if stewer:Harvest(inst) then
            e.cf_prepared=nil e.cf_chef=nil
            local gained=(product and Vitals.count(inst,product) or 0)-before
            print("[Campfire] SERVE",a.key,product,gained)
            inst.sg:GoToState("harvest")
            local kind=Menu.names[product]
            if kind and gained>0 then
                require("campfire_experience").note(a,"meal",kind,product,gained)
                j.extraTries=nil j.stretchUntil=nil
                if not wanted or product==wanted then
                    a.milestone="meal"
                    return finish(a,kind.."出锅了",gained,product)
                end
                a.result="先收了上回的"..kind
                return
            end
            return busy(a,"刚才这锅没收到菜，得重新备料",finish)
        end
        return busy(a,"这锅还没好",finish)
    end
    if stewer:IsCooking() then
        a.stage="等"..(Menu.names[stewer.product] or "饭").."出锅"
        a.stop(a)
        return
    end
    if not moveMeal(a,e,m) then return busy(a,"锅里有东西或食材不够",finish) end
end
return Kitchen
