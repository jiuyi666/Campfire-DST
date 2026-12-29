-- Persistent camp objectives. Only observed resources are used. The game inventory pays for every build.
local Vitals=require("campfire_vitals")
local Nav=require("campfire_navigation")
local Survival={}
local skip={"INLIMBO","burning","burnt","FX","NOCLICK"}
local structures={researchlab="science",researchlab2="lab",firepit="camp",treasurechest="chest",lightning_rod="rod"}
local projects={science=true,lab=true,camp=true,chest=true,rod=true}
projects.pot=true projects.magic=true projects.shadow=true
projects.scarecrow=true structures.scarecrow="scarecrow"
projects.birdcage=true structures.birdcage="birdcage"
projects.fridge=true structures.icebox="fridge"
structures.researchlab4="magic" structures.researchlab3="shadow"
structures.cookpot="pot"
structures.seafaring_prototyper="charts" projects.charts=true
structures.firesuppressor="flinger" projects.flinger=true
structures.coldfirepit="coolpit" projects.coolpit=true
structures.pighouse="pighouse"
local tech={armor=true,spear=true,chest=true,lab=true,rod=true}
local tasks={science="科学机器",lab="炼金引擎",camp="火坑",chest="储物箱",rod="避雷针",armor="木甲",spear="长矛"}
tech.goldaxe=true tech.goldpick=true tasks.goldaxe="黄金斧" tasks.goldpick="黄金镐" tasks.multitool="多用斧镐"
tech.plow=true tech.hoe=true tech.heatrock=true
tech.pot=true tasks.pot="烹饪锅"
tech.charts=true tech.hull=true tasks.charts="智囊团" tasks.hull="木船套装"
tech.umbrella=true tasks.umbrella="雨伞"
tech.coolpit=true tasks.coolpit="冷火坑" tasks.fieldcool="冷火"
tech.scarecrow=true tasks.scarecrow="稻草人"
tech.birdcage=true tech.birdtrap=true tasks.birdcage="鸟笼" tasks.birdtrap="捕鸟器"
tech.rodFish=true tasks.rodFish="淡水钓竿"
tech.fridge=true tasks.fridge="冰箱"
tech.flinger=true tasks.flinger="雪球发射器"
for _,id in ipairs({"magic","shadow","hat","shovel","fuelgem","purple","football","blade","amulet","oceanrod","hambat","marble","lantern"}) do tech[id]=true end
for id,label in pairs({magic="灵子分解器",shadow="暗影操控器",hat="高礼帽",shovel="铲子",hammer="锤子",fuelgem="噩梦燃料",purple="紫宝石",
    football="橄榄球头盔",oceanrod="海钓竿",amulet="梦魇护符",blade="暗夜剑",hambat="火腿棒",marble="大理石甲",lantern="提灯",crown="铥矿皇冠",mail="铥矿甲",club="铥矿棒"}) do tasks[id]=label end
tech.pighouse=true tech.boards=true
tech.bell=true tasks.bell="牛铃"
tasks.pighouse="猪人小屋" tasks.boards="木板"
tasks.plow="耕地机" tasks.hoe="锄头" tasks.garden="菜地" tasks.heatrock="暖石" tasks.strawhat="草帽"
local function valid(entity) return entity and entity:IsValid() and not entity:IsInLimbo() end
local function point(group)
    return group.home and Vector3(group.home.x,0,group.home.z) or group.owner:GetPosition()
end
function Survival.inspect(group,force)
    if not force and group.campScan and group.campScan>GetTime() then return group.facilities end
    local base=point(group)
    local facility={}
    group.lockers={}
    for _,e in ipairs(TheSim:FindEntities(base.x,0,base.z,13,nil,skip)) do
        local name=structures[e.prefab]
        if name=="chest" and e:IsOnValidGround() and e.cf_store==group.session then table.insert(group.lockers,e) end
        if name and e:IsOnValidGround() and (not facility[name] or (name=="chest" or name=="fridge") and e.cf_store==group.session or name=="pot" and e.cf_kitchen==group.session) then facility[name]=e end
    end
    group.facilities=facility
    group.campScan=GetTime()+3
    return facility
end
function Survival.establish(group)
    if group.home then return end
    local nearby=Survival.inspect(group,true)
    local root=nearby.lab or nearby.science or nearby.camp
    local pos=root and root:GetPosition() or group.owner:GetPosition()
    if not TheWorld.Map:IsAboveGroundAtPoint(pos:Get()) then return end
    group.home={x=pos.x,z=pos.z}
    group.campScan=nil
end
function Survival.arrive(agent,kind)
    if agent.buildSpot and (agent.buildSpot.kind==kind or agent.buildSpot.kind=="pit" and kind=="camp")
        and agent.buildSpot.untiltime>GetTime() then return true end
    local group=agent.group
    local base=point(group)
    local facilities=Survival.inspect(group)
    local lab=facilities.lab or facilities.science
    if kind=="hull" then lab=facilities.charts end
    if kind=="shadow" or kind=="purple" or kind=="fuelgem" or kind=="blade" or kind=="amulet" then lab=facilities.shadow or facilities.magic end
    if tech[kind] and valid(lab) then base=lab:GetPosition() end
    local pos=agent.inst:GetPosition()
    if pos:DistSq(base)<12 then return true end
    agent.stage="回营地·"..(tasks[kind] or "备料")
    if GetTime()>=(agent.returnPath or 0) then
        if agent.target then agent.stop(agent) end
        local delta=FindWalkableOffset(base,agent.key=="lin" and .4 or 3.5,1.8,16,true,true)
        Nav.steer(agent,Nav.home(agent,delta and base+delta or base))
        agent.returnPath=GetTime()+1.6
    end
    return false
end
function Survival.built(agent,kind,entity)
    if kind=="pit" then kind="camp" end
    local group=agent.group
    group.campScan=nil
    if not projects[kind] and kind~="pighouse" then return end
    group.built=group.built or {}
    group.built[kind]=true
    if kind~="camp" and kind~="coolpit" and kind~="rod" then entity.cf_guarded=group.session end
    if kind=="chest" or kind=="fridge" then entity.cf_store=group.session end
    if kind=="pot" then entity.cf_kitchen=group.session end
    if kind=="birdcage" or kind=="scarecrow" then entity.cf_coop=group.session end
    local pos=entity:GetPosition()
    print("[Campfire] BUILT",agent.key,kind,math.floor(pos.x),math.floor(pos.z))
    agent.milestone=kind
    agent.mood=agent.key=="man" and "开心" or "得意"
end
function Survival.failed(agent,kind)
    agent.cooldown=agent.cooldown or {}
    agent.cooldown[kind]=GetTime()+(projects[kind] and 50 or 25)
    agent.intent=nil
end
-- Pass observations to the player model. Nothing here ranks or picks a task.
local recipes={science="researchlab",camp="firepit",chest="treasurechest",lab="researchlab2",rod="lightning_rod",spear="spear",armor="armorwood"}
recipes.pot="cookpot" recipes.coolpit="coldfirepit"
recipes.fridge="icebox" recipes.flinger="firesuppressor"
local refine={rope=true,boards=true,cutstone=true,transistor=true,papyrus=true}
local function expand(inst,kind,amount,cost)
    for _,part in ipairs(AllRecipes[kind].ingredients) do
        local key=part.type
        local total=part.amount*amount
        if refine[key] then
            local held=math.min(total,math.max(0,Vitals.count(inst,key)-(cost[key] or 0)))
            if held<total then expand(inst,key,total-held,cost) end
            total=held
        end
        cost[key]=(cost[key] or 0)+total
    end
end
function Survival.cost(inst,kind)
    local cost={}
    expand(inst,kind,1,cost)
    return cost
end
local function trim(sentence,len)
    return sentence and #sentence<=len and sentence or ""
end
function Survival.goal(agent)
    if not agent or agent.paused or agent.inst.cf.down then return "" end
    if agent.request and agent.request.goal~="chat" and agent.request.goal~="status" then return agent.request.goal end
    return agent.job and agent.job.goal or agent.action or ""
end
-- A delivery in a shared chest is reserved until it is taken away.
-- Never count that stack as communal supplies, even after a reload.
function Survival.available(e,k)
    local _,n=e.components.container:Has(k,1)
    if e.cf_reserved and e.cf_reserved[k] then
        if n==0 then e.cf_reserved[k]=nil end
        return 0
    end
    return n or 0
end
function Survival.stores(g,withFood)
    Survival.inspect(g)
    local out={}
    if withFood then local cold=Survival.fridge(g) if cold then out[1]=cold end end
    for _,e in ipairs(g.lockers or {}) do
        local c=valid(e) and e.cf_store==g.session and e.components.container
        if c and not c.readonlycontainer and not c:IsOpen() and not e:HasTag("burning") and not e:HasTag("burnt") then table.insert(out,e) end
    end
    return out
end
function Survival.store(g,key,item,amount)
    local candidate
    for _,e in ipairs(Survival.stores(g)) do
        local c=e.components.container
        if key then
            if Survival.available(e,key)>0 then return e end
        elseif item then
            if Survival.available(e,item.prefab)>=0 and not (e.cf_reserved and e.cf_reserved[item.prefab]) and c:CanAcceptCount(item,amount or 1)>=(amount or 1) then
                if c:Has(item.prefab,1) then return e end
                candidate=candidate or e
            end
        elseif not c:IsFull() then return e
        else candidate=candidate or e end
    end
    return candidate
end
function Survival.canExpand(g)
    local team=Survival.stores(g)
    if #team==0 or #team>=4 or #team~=#(g.lockers or {}) then return false end
    for _,e in ipairs(team) do if not e.components.container:IsFull() then return false end end
    return true
end
function Survival.fridge(g)
    local e=Survival.inspect(g).fridge
    if valid(e) and e.cf_store==g.session and e.components.container and not e.components.container:IsOpen() then return e end
end
function Survival.stock(g,k)
    local cold=Survival.fridge(g)
    if cold and Survival.available(cold,k)>0 then return cold end
    return Survival.store(g,k)
end
local coldKeep={ice=5,smallmeat=1,monstermeat=1,meat=2,fishmeat_small=1,berries=4,carrot=4,acorn=2,meatballs=2,bunnystew=2,
    bonestew=1,perogies=3,trailmix=3,green_cap=1,red_cap=1,lightbulb=4}
function Survival.chill(a)
    local now=GetTime()
    if a.target or a.drops or a.duel or a.suspended or a.pending or a.request or not a.automatic or a.bell or
        a.job and (a.job.directed or a.job.emergency or a.job.goal=="raid" or a.job.goal=="ice" or a.job.goal=="stew" or
           a.job.goal=="food" or a.job.goal=="lantern" or a.job.goal=="assist") or
        a.inst.components.hunger.current<59 or a.inst.cf.temperature<11 or (a.lastChill or 0)>now then return false end
    local f=Survival.fridge(a.group)
    if not f or not a.inst:IsNear(f,13) then return false end
    local box=f.components.container
    local inv=a.inst.components.inventory
    for _,key in ipairs({"ice","meat","smallmeat","monstermeat","fishmeat_small","meatballs","bunnystew","lightbulb","berries","carrot","acorn","red_cap","green_cap"}) do
        local stack=Vitals.find(a.inst,key)
        if stack and stack.components.stackable and key~=a.inst.cf_orderFood and not (f.cf_reserved and f.cf_reserved[key]) then
            local n=math.min(stack.components.stackable:StackSize()-coldKeep[key],box:CanAcceptCount(stack,24))
            if n>0 and (not Vitals.edible(stack) or Vitals.bag(a.inst).food>=4) then
                if not a.approach(a,f,2.2) then return true end
                local item=stack.components.stackable:Get(n)
                local _,before=box:Has(key,1)
                local saved=box:GiveItem(item,nil,a.inst:GetPosition(),false)
                local _,after=box:Has(key,1)
                if not saved and item:IsValid() and not item.components.inventoryitem:IsHeld() then inv:GiveItem(item) end
                a.lastChill=now+3
                if after>before then
                    a.inst.sg:GoToState("harvest")
                    a.stop(a)
                    print("[Campfire] CHILL",a.key,key,after-before,after)
                    return true
                end
            end
        end
    end
    a.lastChill=now+3
    return false
end
local reserve={log=4,rocks=5,flint=3,goldnugget=0,twigs=5,cutgrass=5,seeds=4,carrot=4,spidergland=1,
    ice=6,nitre=0,acorn=2,red_cap=1,green_cap=1,pinecone=2,twiggy_nut=0,moonrocknugget=0,marble=0}
function Survival.hasFuel(group)
    for _,key in ipairs({"log","pinecone","twiggy_nut"}) do if Survival.store(group,key) then return true end end
    return false
end
function Survival.spare(inst,box,automatic)
    local keep,stacks={},{}
    for name,n in pairs(reserve) do keep[name]=automatic and n or 0 end
    if automatic and (TheWorld.state.iswinter or TheWorld.state.temperature<12) then
        keep.log=6 keep.twigs=6 keep.cutgrass=7 keep.acorn=4
    end
    local inv=inst.components.inventory
    for slot=1,inv:GetNumSlots() do
        local item=inv:GetItemInSlot(slot)
        if item and keep[item.prefab]~=nil then
            local n=item.components.stackable and item.components.stackable:StackSize() or 1
            local held=math.min(n,keep[item.prefab])
            keep[item.prefab]=keep[item.prefab]-held
            if n>held and box:CanTakeItemInSlot(item) then
                local move=math.min(n-held,box:CanAcceptCount(item,n-held))
                if move>0 then table.insert(stacks,{item=item,n=move}) end
            end
        end
    end
    return stacks
end
local function energy(inst,stacks,exclude,locker)
    local total=0
    for _,item in pairs(stacks or {}) do
        if item.prefab~=exclude and Vitals.edible(item) and (not locker or Survival.available(locker,item.prefab)>0) then
            local n=item.components.stackable and item.components.stackable:StackSize() or 1
            local value=item.components.edible:GetHunger(inst)
            total=total+math.max(0,value)*n
        end
    end
    return math.floor(total)
end
function Survival.describe(agent,state)
    local group,inst=agent.group,agent.inst
    local have=Survival.inspect(group)
    local now=GetTime()
    local inv=inst.components.inventory
    state.coalAllowed=group.allowCoal
    state.grove=#(group.fuelPlots or {})
    state.freeSlots=inv:GetNumSlots()-inv:NumItems()
    local ration=energy(inst,inv.itemslots,inst.cf_orderFood)
    local stored=0
    for _,locker in ipairs(Survival.stores(group,true)) do
        if locker then stored=stored+energy(inst,locker.components.container.slots,nil,locker) end
    end
    local nightLight=Vitals.reserveSeconds(inst)+inst.cf.torch
    local rate=(agent.key=="lin" and 57 or 62)
    state.stock={readyHunger=ration,storedHunger=stored,minutes=math.floor((inst.components.hunger.current+ration)*8/rate),
        light=math.floor(nightLight),isLamp=inst.cf.lampActive==true}
    state.aim=agent.aim or ""
    state.wish=agent.wish or ""
    state.recent=agent.recent or {}
    state.ghost=agent.owner:HasTag("playerghost")
    local owner=agent.owner
    if not state.ghost and inst:IsNear(owner,18) and owner.components.health and owner.components.hunger then
        state.captain={hp=math.floor(owner.components.health:GetPercent()*100),satiety=math.floor(owner.components.hunger:GetPercent()*100)}
    end
    local world=TheWorld.state
    if world.remainingdaysinseason~=nil then state.stock.seasonLeft=world.remainingdaysinseason end
    state.daylight=world.phase.." 时段已过"..math.floor((world.timeinphase or 0)*100).."%"
    local clock=TheWorld.net and TheWorld.net.components.clock
    if clock and not TheWorld:HasTag("cave") then
        local left=clock:GetTimeUntilPhase(world.isnight and "day" or "night")
        if left then state.daylight=(world.isnight and "离天亮" or "离天黑")..math.floor(left).."秒" end
    end
    state.interval=group.interval or 55
    state.cooldown={}
    if now<(group.fedUntil or 0) then table.insert(state.cooldown,"share") end
    for key,untiltime in pairs(agent.cooldown or {}) do
        if untiltime>now then table.insert(state.cooldown,key) end
    end
    local camp={have={},needs={},distance=math.floor(math.sqrt(inst:GetPosition():DistSq(point(group))))}
    for key,entity in pairs(have) do
        if valid(entity) then table.insert(camp.have,key) end
    end
    if valid(have.camp) and have.camp.components.fueled then camp.fire=math.floor(100*have.camp.components.fueled:GetPercent()) end
    if valid(have.coolpit) and have.coolpit.components.fueled then camp.coolFire=math.floor(100*have.coolpit.components.fueled:GetPercent()) end
    if valid(have.flinger) and have.flinger.components.fueled then
        camp.flingerFuel=math.floor(have.flinger.components.fueled:GetPercent()*100)
        camp.flingerOn=have.flinger.components.machine and have.flinger.components.machine:IsOn() or false
    end
    camp.expand=Survival.canExpand(group)
    for _,locker in ipairs(Survival.stores(group,true)) do
        camp.storage=camp.storage or {}
        local box=locker.components.container
        if locker.prefab=="treasurechest" then
            camp.canStore=camp.canStore or #Survival.spare(inst,box,true)>0
            camp.full=camp.full~=false and box:IsFull()
            camp.ours=true
        end
        for _,stack in pairs(box.slots) do
            if Survival.available(locker,stack.prefab)>0 then
                camp.storage[stack.prefab]=(camp.storage[stack.prefab] or 0)+(stack.components.stackable and stack.components.stackable:StackSize() or 1)
            end
        end
    end
    local stone=Vitals.find(inst,"heatrock")
    if stone and stone.components.temperature then state.life.stone=math.floor(stone.components.temperature:GetCurrent()) end
    state.life.outside=math.floor(world.temperature or 20)
    state.winterIn=world.season=="autumn" and world.remainingdaysinseason or nil
    state.summerIn=world.season=="spring" and world.remainingdaysinseason or nil
    for key,name in pairs(recipes) do
        if (not have[key] or key=="chest" and camp.expand) and (not tech[key] or have.science or have.lab) and not (key=="science" and have.lab)
            and not (key=="spear" and state.bag.spear or key=="armor" and state.bag.armor_pct) then
            local missing={}
            for item,amount in pairs(Survival.cost(inst,name)) do
                local deficit=amount-Vitals.count(inst,item)
                if deficit>0 then missing[item]=deficit end
            end
            camp.needs[key]=missing
        end
    end
    state.campState=camp
    local peer=group[agent.key=="lin" and "man" or "lin"]
    if peer and valid(peer.inst) then
        local near=inst:IsNear(peer.inst,18)
        local heard=near or group.mode~="spatial"
        local main=peer.suspended and peer.suspended.job or peer.job
        state.mate={role=peer.key,near=near,down=heard and peer.inst.cf.down or false,job=heard and (main and main.goal or Survival.goal(peer)) or "",
            boss=heard and main and main.boss or nil,preparing=heard and main and main.prep or nil,
            urgent=heard and peer.job and peer.job.emergency==true or false,
            slots=heard and peer.inst.components.inventory:GetNumSlots()-peer.inst.components.inventory:NumItems() or nil,
            stage=heard and peer.stage or "",aim=heard and trim(peer.aim,100) or "",bag=near and Vitals.bag(peer.inst) or nil,
            said=heard and peer.lastspoken and now-peer.lastspoken<60 and peer.said or ""}
    end
end
Survival.project=projects
Survival.tech=tech
Survival.label=tasks
return Survival
