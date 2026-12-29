local Vitals = require("campfire_vitals")
local Survival=require("campfire_survival")
local Nav=require("campfire_navigation")
local Craft = require("campfire_craft")
local Combat=require("campfire_combat")
local Provisions=require("campfire_provisions")
local Climate=require("campfire_climate")
local Skills = {}
Skills.labels = {
    wood="砍树",mine="挖矿",forage="捡材料",stock="备物资",eat="进食",fire="生火",torch="举火把",
    fight="战斗",flee="撤退",guard="掩护",rescue="救援",explore="探索",cook="烤食物",home="回营地",
    warm="靠近光源",rest="休息",wave="打招呼",camp="建火坑",cache="整理营地",plant="种树",
    armor="穿木甲",spear="制长矛",science="建科学机器",chest="做箱子",refuel="添柴",lab="建炼金引擎",rod="建避雷针",
    findwood="寻林",findmine="寻矿",findfood="找浆果",
}
local trees = {evergreen=true,evergreen_sparse=true,deciduoustree=true,twiggytree=true,marsh_tree=true}
Skills.labels.garden="照看菜地"
Skills.labels.hunt="收放陷阱"
Skills.labels.pot="建烹饪锅"
Skills.labels.stew="用锅做饭"
Skills.labels.ice="挖冰"
Skills.labels.share="送口粮"
Skills.labels.heatrock="制暖石"
Skills.labels.earmuffs="做兔耳罩"
Skills.labels.strawhat="编草帽"
Skills.labels.coolpit="建冷火坑"
local rocks = {rock1=true,rock2=true,rock_flintless=true,rock_flintless_med=true,rock_flintless_low=true,rock_moon=true}
local ground = {flint=true,rocks=true,twigs=true,cutgrass=true,spidergland=true,log=true,goldnugget=true,carrot=true,seeds=true}
local workloot = {log=true,rocks=true,flint=true,nitre=true,goldnugget=true,twigs=true,pinecone=true,acorn=true,twiggy_nut=true,moonrocknugget=true,marble=true}
workloot.ice=true workloot.charcoal=true
local lights = {campfire=true,firepit=true,coldfire=true,coldfirepit=true,lantern=true,nightlight=true,mushroom_light=true,mushroom_light2=true}
local nofind = {"INLIMBO","NOCLICK","FX","burning"}
local function valid(entity)
    return entity ~= nil and entity:IsValid() and not entity:IsInLimbo()
end
local function available(agent,entity)
    return valid(entity) and not entity:HasTag("burning") and not entity:HasTag("smolder")
        and (agent.job or entity:IsNear(agent.inst,26)) and (not agent.claims[entity] or agent.claims[entity]==agent)
end
local function hasTool(inst, action)
    if action=="wood" then return Vitals.find(inst,"axe") or Vitals.find(inst,"goldenaxe") end
    return Vitals.find(inst,"pickaxe") or Vitals.find(inst,"goldenpickaxe")
end
local function isHostile(agent,entity)
    if not valid(entity) or not entity.components.combat or not entity.components.health or entity.components.health:IsDead()
        or entity:HasTag("player") or entity:HasTag("campfire_friend") or entity:HasTag("companion") or entity:HasTag("wall") or entity:HasTag("structure")
        or entity:HasTag("playerghost") or entity:HasTag("invisible") then return false end
    if entity.cf_shadowOwner and entity.components.combat.target~=agent.inst and
        (entity.cf_shadowOwner~=agent.inst or not agent.inst.components.sanity:IsCrazy()) then return false end
    local leader = entity.components.follower and entity.components.follower:GetLeader()
    if leader and leader:HasTag("player") then return false end
    local target = entity.components.combat.target
    return target==agent.inst or target==agent.owner or (target and target:HasTag("campfire_friend"))
        or entity:HasTag("hostile") or entity:HasTag("monster")
end
local function threat(agent)
    local enemy = agent.attacker
    if isHostile(agent,enemy) and enemy:IsNear(agent.inst,13) then return enemy end
    agent.attacker=nil
    return FindEntity(agent.inst,10,function(entity)
        return isHostile(agent,entity)
    end,{"_combat"},nofind)
end
local function isLight(entity)
    return valid(entity) and lights[entity.prefab] and (not entity.components.fueled or not entity.components.fueled:IsEmpty())
end
local function workable(agent,entity,action)
    if not available(agent,entity) or not entity.components.workable or entity:HasTag("stump") or entity:HasTag("fire") then return false end
    local component = entity.components.workable
    if not component:CanBeWorked() then return false end
    if action=="wood" then return trees[entity.prefab] and (not entity.cf_fuelCrop or entity:HasTag("burnt")) and component:GetWorkAction()==ACTIONS.CHOP end
    return (rocks[entity.prefab] or entity.prefab=="rock_ice" and agent.job and (agent.forKitchenIce or agent.job.goal=="ice" or agent.job.goal=="stew" or agent.job.goal=="food" or agent.inst.cf_cookingOrder)) and component:GetWorkAction()==ACTIONS.MINE
end
local function loose(agent,entity)
    return available(agent,entity) and entity~=agent.owner and ground[entity.prefab] and entity.components.inventoryitem and entity.components.inventoryitem.canbepickedup
        and not entity.components.inventoryitem:IsHeld() and not entity:HasTag("fire")
        and not entity.cf_delivered
end
local function other(agent)
    return agent.group[agent.key=="lin" and "man" or "lin"]
end
local function victim(agent)
    local ally=other(agent)
    if ally and valid(ally.inst) and ally.inst.cf.down and agent.inst:IsNear(ally.inst,18) then return ally.inst end
    if agent.owner:HasTag("playerghost") and agent.inst:IsNear(agent.owner,18) and agent.owner.components.health and agent.owner:IsOnPassablePoint() then return agent.owner end
    for _,player in ipairs(AllPlayers) do
        if player:HasTag("playerghost") and player:IsNear(agent.inst,12) then return player end
    end
end
local function canRescue(inst)
    return Vitals.find(inst,"reviver") or inst.components.health.currenthealth>50 and Vitals.canmake(inst,"reviver")
end
local function cookable(item)
    return item.components.cookable and item.components.edible and item.components.edible:GetHealth()>=0 and not item:HasTag("smallcreature")
end
local function roast(agent)
    local inst=agent.inst
    local food=Vitals.mustCook(inst,true) or inst.components.inventory:FindItem(cookable)
    if not food or not isLight(agent.warm) or not agent.warm.components.cooker then return nil end
    local cooked=food.components.cookable:Cook(agent.warm,inst)
    if not cooked then return nil end
    inst.components.inventory:ConsumeByName(food.prefab,1)
    inst.components.inventory:GiveItem(cooked,nil,inst:GetPosition())
    inst.sg:GoToState("build")
    return cooked.prefab
end
local function findShelter(agent,forHeat)
    return FindEntity(agent.inst,17,function(e)
        return isLight(e) and (not forHeat or e.prefab=="firepit" or e.prefab=="campfire") and not Nav.unsafe(agent,e:GetPosition()) and not Nav.obstructed(agent,e:GetPosition())
    end,nil,{"INLIMBO","FX"})
end

function Skills.observe(agent,counts)
    local inst=agent.inst
    local pos=inst:GetPosition()
    counts.wood,counts.mine,counts.forage,counts.flint,counts.gold=0,0,0,0,0
    counts.seeds=0
    counts.ice,counts.charcoal=0,0
    local radius=agent.key=="man" and 19 or 15
    for _,entity in ipairs(TheSim:FindEntities(pos.x,0,pos.z,radius,nil,nofind,{"CHOP_workable","MINE_workable","_inventoryitem"})) do
        if entity.prefab=="rock_ice" and entity.components.workable and entity.components.workable:CanBeWorked() then counts.ice=counts.ice+1
        elseif entity.prefab=="charcoal" or entity:HasTag("burnt") and workable(agent,entity,"wood") then counts.charcoal=counts.charcoal+1
        elseif workable(agent,entity,"wood") then counts.wood=counts.wood+1
        elseif workable(agent,entity,"mine") then
            counts.mine=counts.mine+1
            if entity.prefab=="rock2" then counts.gold=counts.gold+1 end
        elseif loose(agent,entity) then
            counts.forage=counts.forage+1
            if entity.prefab=="flint" then counts.flint=counts.flint+1 end
            if entity.prefab=="goldnugget" then counts.gold=counts.gold+1 end
            if entity.prefab=="seeds" then counts.seeds=counts.seeds+1 end
            if Vitals.foods[entity.prefab] then counts.food=counts.food+1 end
        end
    end
    local enemy=threat(agent)
    local injured=victim(agent)
    agent.warm=findShelter(agent)
    local options={"wave","rest","guard","explore"}
    local function enable(name,condition)
        if condition then table.insert(options,name) end
    end
    enable("wood",counts.wood>0 and (hasTool(inst,"wood") or Vitals.canmake(inst,"axe")))
    enable("mine",counts.mine>0 and (hasTool(inst,"mine") or Vitals.canmake(inst,"pickaxe")))
    enable("forage",counts.forage>0)
    enable("stock",counts.grass+counts.food+counts.twigs>0)
    enable("eat",Vitals.bag(inst).food>0 and inst.components.hunger:GetPercent()<.96)
    enable("torch",inst.cf.torch<=0 and Vitals.canLight(inst))
    enable("fire",not agent.warm and Vitals.canFire(inst))
    enable("camp",not agent.warm and Craft.possible(inst,"pit"))
    for _,action in ipairs({"spear","armor","science","chest"}) do enable(action,Craft.possible(inst,action)) end
    enable("refuel",FindEntity(inst,14,function(entity)
        return (entity.prefab=="firepit" or entity.prefab=="campfire") and entity.components.fueled and entity.components.fueled:GetPercent()<.7
    end,nil,{"INLIMBO"}))
    enable("cook",agent.warm and agent.warm.components.cooker and (Vitals.mustCook(inst) or inst.components.inventory:FindItem(cookable)))
    enable("warm",agent.warm)
    enable("fight",enemy and not enemy:HasTag("epic"))
    enable("flee",enemy)
    enable("rescue",injured and canRescue(inst))
    enable("home",agent.group.home)
    for _,kind in ipairs({"wood","mine","food","gold","flint","twigs","grass"}) do
        local marker=agent.group.shard..kind
        if counts[kind]>0 then agent.landmarks[marker]={x=pos.x,z=pos.z} end
        local memory=agent.landmarks[marker]
        if memory then
            local distance=pos:DistSq(Vector3(memory.x,0,memory.z))
            if distance<9 and counts[kind]==0 then agent.landmarks[marker]=nil
            elseif distance>25 and distance<3600 and (kind=="wood" or kind=="mine" or kind=="food") then enable("find"..kind,true) end
        end
    end
    enable("cache",FindEntity(inst,12,function(entity) return entity.prefab=="treasurechest" and entity.components.container and not entity.components.container:IsOpen() end,{"_container"}))
    enable("plant",Vitals.find(inst,"pinecone"))
    local life=inst.cf
    return {
        options=options, health=math.floor(inst.components.health.currenthealth), hunger=math.floor(inst.components.hunger.current),
        spirit=math.floor(life.spirit),temperature=math.floor(life.temperature),wet=math.floor(life.wet),torch=math.ceil(life.torch),
        enemy=enemy and enemy.prefab or "",injured=injured and injured.prefab or "",fire=agent.warm and agent.warm.prefab or "",
        dark=Vitals.dark(inst),cave=TheWorld:HasTag("cave"),x=math.floor(pos.x),z=math.floor(pos.z),
    }
end

local function buildFire(agent,forHeat)
    local inst=agent.inst
    local kind="campfire"
    local existing=findShelter(agent,forHeat)
    if existing then agent.warm=existing agent.fireSpot=nil return "附近已有光源" end
    local origin=inst:GetPosition()
    local function safe(pos)
        if Nav.unsafe(agent,pos) or Nav.obstructed(agent,pos) or not TheWorld.Map:IsAboveGroundAtPoint(pos:Get()) or TheWorld.Map:IsGroundTargetBlocked(pos) then return false end
        local area=TheSim:FindEntities(pos.x,0,pos.z,4.2,nil,{"INLIMBO","FX","player","campfire_friend"},{"structure","burnable","tree","wall","flammable","farm_plant"})
        return #area==0
    end
    local point=agent.fireSpot
    if not point or origin:DistSq(point)>22^2 or not safe(point) then
        point=nil
        local angle=math.random()*2*PI
        for _,radius in ipairs({2.8,5.5,8.5,12,16,20}) do
            local delta=FindWalkableOffset(origin,angle,radius,24,true,true,safe)
            if delta then point=origin+delta break end
        end
        if not point or not safe(point) then agent.fireSpot=nil return "附近没有安全生火位置" end
        agent.fireSpot=point
    end
    if origin:DistSq(point)>9 then
        if not agent.nextpath or GetTime()>=agent.nextpath then
            inst.components.locomotor:GoToPoint(point,nil,true)
            agent.nextpath=GetTime()+1.4
        end
        return
    end
    agent.fireSpot=nil
    if not Vitals.canFire(inst) then return "燃料不够，未点火" end
    local fire=SpawnPrefab(kind)
    if not fire then return "没能搭起营火" end
    fire.Transform:SetPosition(point:Get())
    if inst.cf.warmKit then
        inst.cf.warmKit=false
        print("[Campfire] WARM_PLACED",agent.key,fire.GUID)
    elseif not Vitals.pay(inst,kind) then
        fire:Remove()
        return "燃料不够，未点火"
    end
    fire:PushEvent("onbuilt",{builder=inst})
    inst.sg:GoToState("build")
    agent.warm=fire
    return "已生起营火"
end

Skills.campfire=buildFire
local function rescue(agent)
    local target=victim(agent)
    local inst=agent.inst
    if not target or not canRescue(inst) then return agent.finish(agent,"没有可救援目标，或缺救赎之心") end
    if not agent.approach(agent,target,2.2) then return end
    if target:HasTag("playerghost") and not target:IsOnPassablePoint() then return agent.finish(agent,"请先回到陆地") end
    local heart=Vitals.find(inst,"reviver")
    if not heart then
        heart=Vitals.make(inst,"reviver")
        if not heart then return agent.finish(agent,"无法制作救赎之心") end
        inst.components.health:DoDelta(-40,false,"reviver")
    end
    if target.cf then
        if not Vitals.revive(target,inst) then return agent.finish(agent,"同伴已获救") end
    else
        target:PushEvent("respawnfromghost",{source=heart})
        target.components.health:DeltaPenalty(TUNING.REVIVE_HEALTH_PENALTY)
    end
    inst.components.inventory:ConsumeByName("reviver",1)
    inst.sg:GoToState("cheer")
    return agent.finish(agent,"已使用救赎之心救助队友")
end

local function travel(agent,point)
    local inst=agent.inst
    if not point or inst:GetPosition():DistSq(point)<3 then return true end
    if not agent.nextpath or GetTime()>=agent.nextpath then
        inst.components.locomotor:GoToPoint(point,nil,true)
        agent.nextpath=GetTime()+1.3
        agent.moving=point
    end
end

local function avoid(agent,enemy)
    if enemy and Combat.keepLight(agent,enemy) then return end
    local inst=agent.inst
    local pos=inst:GetPosition()
    local heading=(inst:GetAngleToPoint(enemy.Transform:GetWorldPosition())+180)*DEGREES
    local delta=FindWalkableOffset(pos,heading,6,10,true,true)
    if delta then
        inst.components.locomotor:GoToPoint(pos+delta,nil,true)
        agent.moving=enemy
        agent.nextpath=GetTime()+.8
    end
end

local function defend(agent,enemy,escape)
    local inst=agent.inst
    if not enemy then return agent.finish(agent,"周围暂时安全") end
    if enemy.prefab=="beefalo" then
        avoid(agent,enemy)
        return
    end
    if escape or enemy:HasTag("epic") or inst.components.health:GetPercent()<.24 or inst.cf.spirit<10 and not enemy:HasTag("shadowcreature") then
        if inst:IsNear(enemy,9) then avoid(agent,enemy) else agent.finish(agent,"已拉开距离") end
        return
    end
    if not agent.approach(agent,enemy,2.15) then return end
    inst:FacePoint(enemy.Transform:GetWorldPosition())
    if agent.attacktime and GetTime()<agent.attacktime then
        if enemy.sg and enemy.sg:HasStateTag("attack") then avoid(agent,enemy) end
        return
    end
    if not inst.components.combat:CanAttack(enemy) then return end
    agent.attacktime=GetTime()+(agent.key=="lin" and 1.1 or 1.25)
    local spear=Vitals.find(inst,"spear")
    inst.components.combat:StartAttack()
    inst.components.combat:DoAttack(enemy,spear)
    inst.sg:GoToState("attack")
end

local function work(agent,action)
    local inst=agent.inst
    if not workable(agent,agent.target,action) then
        if agent.job then return agent.replan(agent,"重新寻找目标") end
        agent.stop(agent)
        local target=FindEntity(inst,agent.key=="man" and 19 or 15,function(entity)
            return workable(agent,entity,action)
        end,{action=="wood" and "CHOP_workable" or "MINE_workable"},nofind)
        if not target then return agent.finish(agent,"附近没有可工作的目标") end
        agent.target=target
        agent.claims[target]=agent
        agent.deadline=GetTime()+12
    end
    local target=agent.target
    if GetTime()>agent.deadline then
        if agent.job then return agent.replan(agent,"换一个能靠近的目标") end
        return agent.finish(agent,"目标无法靠近")
    end
    if not agent.approach(agent,target,1.95) then return end
    local tool=hasTool(inst,action) or Vitals.make(inst,action=="wood" and "axe" or "pickaxe")
    if not tool then
        if agent.job then return agent.replan(agent,"重新做工具") end
        return agent.finish(agent,"工具不足，需要树枝和燧石")
    end
    inst:FacePoint(target.Transform:GetWorldPosition())
    local drops={}
    local function remember(_,data)
        if data and data.loot and workloot[data.loot.prefab] then table.insert(drops,data.loot) end
        if data and data.loot and data.loot.prefab=="charcoal" then print("[Campfire] COAL_DROP",agent.key,target.GUID,data.loot.GUID) end
    end
    inst:ListenForEvent("loot_prefab_spawned",remember,target)
    local component=target.components.workable
    local units=agent.key=="lin" and 1.35 or 1
    local final=component:GetWorkLeft()<=units
    inst.sg:GoToState(action=="wood" and "axe" or "pick")
    component:WorkedBy(inst,units)
    if target:IsValid() then inst:RemoveEventCallback("loot_prefab_spawned",remember,target) end
    if tool:IsValid() then tool.components.finiteuses:Use(1) end
    agent.deadline=GetTime()+12
    if #drops>0 then
        agent.drops=drops
        agent.pickuptime=GetTime()+.8
        agent.pickupdeadline=GetTime()+12
    end
    if final or not workable(agent,target,action) then
        agent.stop(agent)
        if agent.afterwork(agent) then return end
        agent.action="deliver"
        agent.next=GetTime()+25
        agent.result=action=="wood" and "树已砍倒，正在收木头" or "矿石已凿开，正在收矿"
    end
end

local function forage(agent)
    if not loose(agent,agent.target) then
        agent.stop(agent)
        local radius=agent.key=="man" and 19 or 15
        local target=FindEntity(agent.inst,radius,function(item)
            return item.prefab=="flint" and loose(agent,item)
        end,{"_inventoryitem"},nofind) or FindEntity(agent.inst,radius,function(item) return loose(agent,item) end,{"_inventoryitem"},nofind)
        if not target then return agent.finish(agent,"附近的散落材料已收好") end
        agent.target=target
        agent.claims[target]=agent
        agent.deadline=GetTime()+9
    end
    if GetTime()>agent.deadline then return agent.finish(agent,"没能靠近材料") end
    if agent.approach(agent,agent.target,1.6) then
        local picked=ACTIONS.PICKUP.fn(BufferedAction(agent.inst,agent.target,ACTIONS.PICKUP))
        agent.stop(agent)
        if not picked then return agent.finish(agent,"无法拾取材料") end
        agent.inst.sg:GoToState("harvest")
        agent.collected=agent.collected+1
        if agent.collected>=4 then agent.finish(agent,"收好四份材料，留作制作") end
    end
end

local function cache(agent)
    local inst=agent.inst
    local chest=FindEntity(inst,16,function(entity) return entity.prefab=="treasurechest" and (not agent.automatic or entity.cf_store==agent.group.session) and entity.components.container and not entity.components.container:IsOpen() end,{"_container"})
    if not chest then return agent.finish(agent,"附近没有可存放的箱子") end
    if not agent.approach(agent,chest,1.8) then return end
    local moved=0
    local box=chest.components.container
    local inv=inst.components.inventory
    for _,part in ipairs(Survival.spare(inst,box,agent.automatic)) do
        local item=part.item
        local n=math.min(part.n,box:CanAcceptCount(item,part.n))
        if n>0 then
            local stack=item.components.stackable and n<item.components.stackable:StackSize() and item.components.stackable:Get(n) or inv:RemoveItem(item,true)
            if box:GiveItem(stack,nil,inst:GetPosition(),false) then moved=moved+1
            elseif stack:IsValid() and not stack.components.inventoryitem:IsHeld() then inv:GiveItem(stack) end
        end
    end
    if moved==0 then
        Survival.failed(agent,"cache")
        return agent.finish(agent,box:IsFull() and "箱子放不下了" or "没有多余的材料可存")
    end
    agent.finish(agent,"已存入材料堆数：" .. moved)
end

function Skills.execute(agent,action)
    local inst=agent.inst
    if action=="wood" or action=="mine" then work(agent,action)
    elseif action=="share" then
        if agent.owner:HasTag("playerghost") then return agent.finish(agent,"队长是幽灵，暂时保留食物") end
        if Vitals.bag(inst).food<=1 then return agent.finish(agent,"只剩自己的应急口粮") end
        if agent.automatic and (not inst:IsNear(agent.owner,22) or not agent.owner.components.hunger
            or agent.owner.components.hunger:GetPercent()>=.35 or GetTime()<(agent.group.fedUntil or 0)) then
            return agent.finish(agent,"暂时不用分食")
        end
        if not agent.approach(agent,agent.owner,2) then return end
        local food=inst.components.inventory:FindItem(Vitals.edible)
        if food then
            local portion=inst.components.inventory:DropItem(food,false,false,agent.owner:GetPosition())
            if portion then
                portion.cf_delivered=true
                agent.group.fedUntil=GetTime()+80
                print("[Campfire] SHARE",agent.key,portion.prefab)
                return agent.finish(agent,"给队长留了一份吃的，在脚边")
            end
        end
        agent.finish(agent,"没有合适的食物")
    elseif action=="forage" then forage(agent)
    elseif action=="eat" then
        local food=Vitals.eat(inst)
        agent.finish(agent,food and "吃了"..Vitals.label(food) or "没有合适的食物")
    elseif action=="cook" or action=="warm" then
        agent.warm=findShelter(agent)
        if not agent.warm then return agent.finish(agent,"光源已熄灭") end
        if agent.approach(agent,agent.warm,2.5) then
            if action=="cook" then
                local food=roast(agent)
                agent.finish(agent,food and "烤好了"..Vitals.label(food) or "烹饪失败")
            else agent.finish(agent,"已靠近光源") end
        end
    elseif action=="torch" then agent.finish(agent,Vitals.light(inst) and "已举起火把" or "火把材料不足")
    elseif action=="fire" then
        local result=buildFire(agent)
        if result then agent.finish(agent,result) end
    elseif action=="refuel" then Craft.refuel(agent)
    elseif action=="camp" then Craft.execute(agent,"pit")
    elseif Craft.products[action] then Craft.execute(agent,action)
    elseif action=="rescue" then rescue(agent)
    elseif action=="fight" or action=="flee" then defend(agent,threat(agent),action=="flee")
    elseif action=="guard" then
        local enemy=threat(agent)
        if enemy then defend(agent,enemy,false) else agent.approach(agent,agent.owner,3) end
    elseif action=="rest" then
        if not agent.rested then agent.rested=GetTime()+10 end
        agent.stop(agent)
        if GetTime()>=agent.rested then
            Vitals.morale(inst,7)
            agent.finish(agent,"休息了一会")
        end
    elseif action=="wave" then inst.sg:GoToState("wave") agent.finish(agent,"打过招呼了")
    elseif action=="explore" or action=="home" or string.sub(action,1,4)=="find" then
        if not agent.destination then
            local home=agent.group.home
            local entry=agent.landmarks[agent.group.shard..string.sub(action,5)]
            if entry then agent.destination=Vector3(entry.x,0,entry.z)
            elseif action=="home" and home then agent.destination=Vector3(home.x,0,home.z)
            else
                local pos=inst:GetPosition()
                if not agent.heading then agent.heading=agent.key=="lin" and .5 or 3.65 end
                agent.heading=agent.heading+.63
                local delta=FindWalkableOffset(pos,agent.heading,agent.key=="man" and 18 or 13,16,true,true)
                if delta then agent.destination=pos+delta end
            end
        end
        if action=="home" and agent.destination and inst:GetPosition():DistSq(agent.destination)>5 then
            Nav.steer(agent,Nav.home(agent,agent.destination))
        elseif travel(agent,agent.destination) then agent.finish(agent,"已到达目的地") end
    elseif action=="cache" then cache(agent)
    elseif action=="plant" then
        local pos=inst:GetPosition()
        local delta=FindWalkableOffset(pos,math.random()*2*PI,3,12,true,true)
        local cone=Vitals.find(inst,"pinecone")
        if delta and cone and cone.components.deployable and cone.components.deployable:CanDeploy(pos+delta,nil,inst) then
            local unit=inst.components.inventory:RemoveItem(cone,false)
            if unit.components.deployable:Deploy(pos+delta,inst) then return agent.finish(agent,"已栽下松树") end
            if unit:IsValid() then inst.components.inventory:GiveItem(unit) end
        end
        agent.finish(agent,"不适合种植")
    end
end

local Hearth=require("campfire_hearth")
local takeFuel=Hearth.stoke

-- Thermal emergencies interrupt locomotion for a short time without losing a player's longer objective.
-- When the remembered route crosses a giant, a short fire stop can
-- be safer than reaching the main hearth on the last few seconds of light.
local function fieldHeat(a)
    a.fieldCamp=nil
    local i,w=a.inst,TheWorld.state
    if a.duel or a.caution or a.prey or a.fishing or a.request or a.group.passage or a.action=="stay" or
        a.action=="escort" or a.action=="guard" or TheWorld:HasTag("cave") then return false end
    local night=w.isnight and not w.isfullmoon
    local cold=(w.iswinter or (w.temperature or 20)<7) and i.cf.temperature<17
    if not cold and not w.isdusk and not night then return false end
    local pit=Survival.inspect(a.group).camp
    local range=valid(pit) and math.sqrt(i:GetDistanceSqToInst(pit)) or math.huge
    local blocked=valid(pit) and Nav.obstructed(a,pit:GetPosition())
    if not blocked and (not cold or range<105) then return false end
    local fire=isLight(a.warm) and (a.warm.prefab=="campfire" or a.warm.prefab=="firepit")
    if fire then
        if blocked then a.returnLit=nil a.fieldCamp=true end
        return false
    end
    local paid=Vitals.reserveSeconds(i)+i.cf.torch
    local grass,twigs=Vitals.count(i,"cutgrass"),Vitals.count(i,"twigs")
    local wood=Vitals.count(i,"log")
    local urgent=cold and i.cf.temperature<12 or night and paid<25
    if urgent and Vitals.canFire(i) and (a.buildAfter or 0)<=GetTime() then
        if a.target then a.stop(a) if a.job then a.action="mission" end end
        a.stage="找个安全的地方生火取暖"
        local result=buildFire(a,cold)
        if not result then return true end
        a.buildAfter=GetTime()+12
        if result=="已生起营火" then
            a.returnLit=nil a.retreating=nil
            print("[Campfire] FIELD_FIRE",a.key,math.floor(i.cf.temperature),blocked and "giant" or "distance")
            return true
        end
    end
    if paid<22 and urgent and (grass<2 or twigs<2) and (a.fieldNext or 0)<=GetTime() then
        local k=grass<2 and "cutgrass" or "twigs"
        if wood>=2 and twigs<2 and grass>=2 then k="cutgrass" end
        if require("campfire_missions").nearFuel(a,k,night and paid<6 and 11 or 24) then return true end
        a.fieldNext=GetTime()+1.8
    end
    return false
end
local function lightRoute(a)
    local i,w=a.inst,TheWorld.state
    local clock=TheWorld.net and TheWorld.net.components.clock
    if a.fieldCamp or not clock or not w.isnight and not w.isdusk or TheWorld:HasTag("cave") or w.isfullmoon or a.caution or a.duel or a.prey or
       a.fishing or a.bell or a.request or a.group.passage or a.action=="stay" or a.action=="escort" or a.action=="guard" then
        a.returnLit=nil
        return false
    end
    local before=w.isnight and 0 or clock:GetTimeUntilPhase("night")
    local remaining=w.isnight and clock:GetTimeUntilPhase("day") or nil
    if not before or before>210 then a.returnLit=nil return false end
    local portable=Vitals.reserveSeconds(i)+i.cf.torch
    local grass,twigs=Vitals.count(i,"cutgrass"),Vitals.count(i,"twigs")
    local reserve=math.floor(math.min(grass,twigs)/2)*(TUNING.TORCH_FUEL or 75)
    local budget=portable+reserve
    if budget>=(remaining and remaining+8 or 95) then a.returnLit=nil return false end
    local camp=Survival.inspect(a.group)
    local pit=camp.camp
    if w.issummer or i.cf.temperature>=48 then
        local cool=camp.coolpit
        if not valid(cool) and valid(a.cooler) and isLight(a.cooler) then cool=a.cooler end
        if valid(cool) and Hearth.ready(a,cool) and not Nav.unsafe(a,cool:GetPosition()) and
            (not valid(pit) or i:GetDistanceSqToInst(cool)<=i:GetDistanceSqToInst(pit)+45^2) then pit=cool end
    end
    if not valid(pit) or not Hearth.ready(a,pit) or Nav.unsafe(a,pit:GetPosition()) then a.returnLit=nil return false end
    local range=math.sqrt(i:GetDistanceSqToInst(pit))
    local trip=range/3.7+23+(Nav.obstructed(a,pit:GetPosition()) and 16 or 0)
    local hungry=i.components.hunger.current
    if hungry<19 and before>32 then a.returnLit=nil return false end
    if not a.returnLit and (before+budget>trip+10 or before>0 and range<15 and before>26) then return false end
    if not a.returnLit then
        a.returnLit=GetTime()+math.max(48,trip+55)
        print("[Campfire] LIGHT_ROUTE",a.key,math.floor(range),math.floor(before),math.floor(budget))
        if a.target then a.stop(a) if a.job then a.action="mission" end end
        a.search=nil
        Nav.reset(a)
    end
    if w.isnight and Vitals.dark(i) and not Vitals.light(i) and range>40 then
        if Vitals.canFire(i) then a.returnLit=nil return false end
        local other=a.group[a.key=="lin" and "man" or "lin"]
        if other and valid(other.inst) and other.inst.cf.torch>9 and not other.inst.cf.down and i:IsNear(other.inst,25) then
            a.stage="跟住搭档借光回营"
            a.approach(a,other.inst,1.6)
            return true
        end
    end
    -- Continue a trip to the fuel box even when it lies beyond the
    -- four-unit shelter radius. Otherwise the return path cancels the fetch.
    if range<=19 and pit.components.fueled and (not isLight(pit) or pit.components.fueled:GetPercent()<.14) then
        if Hearth.stoke(a,pit,.24) then return true end
    end
    if range>4 then
        if GetTime()>a.returnLit then a.returnLit=nil return false end
        a.stage="照明不够，趁天亮回营"
        a.deadline=GetTime()+17 a.lastProgress=GetTime()
        Nav.steer(a,Nav.home(a,pit:GetPosition()))
        return true
    end
    if not isLight(pit) then a.returnLit=nil return false end
    a.warm=pit
    local hot=i.cf.temperature>=53 and pit.prefab~="coldfire" and pit.prefab~="coldfirepit"
    if hot and isLight(pit) and not Vitals.dark(i) and range>2.65 and range<4 then
        a.stop(a)
    elseif not a.approach(a,pit,1.85) then return true end
    a.nightSafe=true
    if not w.isnight and before>25 then a.returnLit=nil return false end
    if hungry<35 and Vitals.eat(i) then return true end
    if hungry<32 and Vitals.mustCook(i,true) then return false end
    if hungry<12 then
        if Vitals.ration(i) then return true end
        -- With no torch, chasing a meal tens of tiles into the dark costs
        -- more health than waiting for dawn. Only leave with real light.
        if not w.isnight or Vitals.canLight(i) or i.cf.torch>14 then return false end
    end
    a.stage="在火光里等天亮"
    a.stop(a)
    return true
end
local function shelter(agent)
    local inst,life=agent.inst,agent.inst.cf
    local world=TheWorld.state
    local cold=(world.temperature or 24)<9 or world.iswinter
    local hungry=inst.components.hunger.current
    local preferPot=not agent.fieldCamp and (agent.job and (agent.job.goal=="stew" or agent.job.forPot) and hungry>17 or
        hungry<88 and (agent.lastKitchen or 0)+12<GetTime() and Provisions.preferPot(agent))
    local stressed=life.spirit<life.maxspirit*.43 and not inst.cf_cookingOrder and (Vitals.find(inst,"green_cap") or Vitals.find(inst,"cactus_meat"))
    local mayRoast=stressed and (hungry>=45 and Vitals.canFire(inst) or
        isLight(agent.warm) and agent.warm.components.cooker and inst:IsNear(agent.warm,13))
    local roastLast=hungry<30 and not preferPot and isLight(agent.warm) and agent.warm.components.cooker and inst:IsNear(agent.warm,11)
    local hotMeal=(stressed or (hungry<85 or life.spirit<life.maxspirit*.4) and not preferPot) and Vitals.mustCook(inst,mayRoast or roastLast) or nil
    -- Find the cooking fire even when the nearest light is a lantern.
    if hotMeal and hungry<39 and not cold and life.temperature<59 then
        local hearth=findShelter(agent,true)
        if hearth then agent.warm=hearth end
    end
    local underground=TheWorld:HasTag("cave")
    local night=world.isnight and not world.isfullmoon
    local fire=isLight(agent.warm) and (agent.warm.prefab=="campfire" or agent.warm.prefab=="firepit") and agent.warm
    local stone=Vitals.find(inst,"heatrock")
    local stoneTemp=stone and stone.components.temperature and stone.components.temperature:GetCurrent()
    if agent.job and agent.job.evacuating and TheWorld:HasTag("cave") and life.temperature>3 then
        if Vitals.dark(inst) then Vitals.light(inst) end
        agent.retreating=nil
        agent.reheating=nil
        return false
    end
    local portableHeat=life.lampActive and 0 or life.torch
    if not fire and (cold or life.temperature<9 or agent.reheating) then
        fire=findShelter(agent,true)
        if fire then agent.warm=fire end
    end
    local returningCold=cold and life.temperature<17 and (portableHeat<42 or fire)
    local goalStone=hungry<44 and 19 or 28
    local needsHeat=returningCold or life.temperature<8 and portableHeat<26 or agent.reheating and (life.temperature<24 or stoneTemp and stoneTemp<goalStone)
    -- The underground clock may remain at night all day. Once the
    -- character and stone are warm, light the lamp and keep exploring.
    local portable=underground and (life.torch>15 or Vitals.canLight(inst))
    if portable and not needsHeat and Vitals.dark(inst) then Vitals.light(inst) end
    local needsLight=night and life.torch<35 and not portable
    local keepWatch=needsLight and (cold and not underground or not Vitals.canLight(inst)) and hungry>26 and not agent.request and
        (not agent.job or not agent.job.directed and not agent.job.emergency or not Vitals.canLight(inst))
    local stopOver=cold and hungry>32 and fire and stoneTemp and stoneTemp<18 and (agent.reheating or (agent.warmAgain or 0)<GetTime())
    local darkSoon=night
    local left=0
    if world.isdusk and TheWorld.net and TheWorld.net.components.clock and not TheWorld:HasTag("cave") then
        left=TheWorld.net.components.clock:GetTimeUntilPhase("night") or 0
        darkSoon=left<95
    end
    local reserve=Vitals.reserveSeconds(inst)
    local spareLight=Vitals.canmake(inst,"torch") or reserve>=25
    local canTravel=spareLight and (not cold or not needsHeat or Vitals.canmake(inst,"torch") or Vitals.find(inst,"torch"))
    local seekingFood=agent.job and (agent.job.goal=="food" or agent.job.goal=="hunt")
    local closingIn=seekingFood and hungry<42 and valid(agent.target) and
        (agent.target.prefab=="trap" or agent.target.components.pickable or agent.target.components.inventoryitem)
    local reachFood=closingIn and math.sqrt(inst:GetDistanceSqToInst(agent.target))/5.4 or math.huge
    local chance=closingIn and (not night or life.torch>reachFood+3) and reachFood<
        math.max(portableHeat,life.temperature/.38)+math.min(12,math.max(0,inst.components.health.currenthealth-35)*.16)
    local spareFire=Vitals.canFire(inst)
    local urgentCold=life.temperature<6 or night and not spareLight
    local homePit=cold and Survival.inspect(agent.group).camp or nil
    local closeEnough=valid(homePit) and inst:IsNear(homePit,75) and (life.temperature<14 or darkSoon) and not agent.duel
    if (darkSoon or cold) and (hungry>10 or urgentCold) and (not canTravel and not spareFire or closeEnough) and not fire and
        (not agent.job or not agent.job.directed or life.temperature<12 or night) then
        local pit=Survival.inspect(agent.group).camp
        if valid(pit) and not Nav.unsafe(agent,pit:GetPosition()) and (Hearth.ready(agent,pit) or darkSoon and not night and not spareLight) then
            local distance=math.sqrt(inst:GetDistanceSqToInst(pit))
            local budget=cold and needsHeat and portableHeat or life.torch+reserve
            if not night and life.temperature>4 then
                budget=math.max(budget,(life.temperature-4)/.38)
                if stoneTemp and stoneTemp>14 then budget=math.max(budget,(stoneTemp-12)*1.9) end
            end
            if darkSoon and not night then budget=math.min(budget,math.max(life.torch+reserve,left)) end
            local timeBack=distance/4.5
            if distance>13 and distance<550 and not chance and (budget<timeBack+13 or agent.retreating or closeEnough and needsHeat) then
                if not agent.retreating then
                    print("[Campfire] BACK_BEFORE_DARK",agent.key,math.floor(distance),math.floor(budget))
                    agent.retreating=GetTime()+timeBack+34
                end
                if GetTime()<agent.retreating then
                    Nav.steer(agent,Nav.home(agent,pit:GetPosition()))
                    agent.deadline=GetTime()+14
                    agent.lastProgress=GetTime()
                    return true
                end
            end
        end
    end
    agent.retreating=nil
    if not needsHeat and not needsLight and not hotMeal and not stopOver then
        if agent.reheating then print("[Campfire] WARMED",agent.key,math.floor(life.temperature),math.floor(stoneTemp or -99)) end
        agent.reheating=nil
        return false
    end
    if not fire and (needsHeat or needsLight or hotMeal or stopOver) then
        local pit=Survival.inspect(agent.group).camp
        if valid(pit) and not Nav.obstructed(agent,pit:GetPosition()) and inst:IsNear(pit,16) and pit.components.fueled then
            if isLight(pit) then
                fire=pit
                agent.warm=pit
            elseif takeFuel(agent,pit) then return true end
        end
    end
    if fire then
        if hotMeal and fire.components.cooker and (agent.cookNext or 0)<=GetTime() then
            if not agent.approach(agent,fire,2.2) then return true end
            local food=roast(agent)
            agent.cookNext=GetTime()+1.4
            if food then print("[Campfire] ROAST",agent.key,food) return true end
        end
        if (needsHeat or stopOver) and (hungry>12 or life.temperature<10 or agent.reheating and life.temperature<23) then
            if not agent.reheating then
                agent.reheating=GetTime()
                print("[Campfire] WARMUP",agent.key,math.floor(life.temperature),math.floor(stoneTemp or -99))
            end
            if fire.components.fueled and fire.components.fueled:GetPercent()<(stoneTemp and stoneTemp<25 and .23 or .085) and takeFuel(agent,fire) then return true end
            if GetTime()-agent.reheating<(hungry<44 and 24 or 40) and (life.temperature<24 or stoneTemp and stoneTemp<goalStone) then
                agent.approach(agent,fire,1.95)
                return true
            end
            print("[Campfire] WARMED",agent.key,math.floor(life.temperature),math.floor(stoneTemp or -99))
            agent.reheating=nil
            agent.warmAgain=GetTime()+30
        end
        if needsLight and (keepWatch or not Vitals.canLight(inst)) and life.torch<=32 and (hungry>4 or life.temperature<8) and not agent.request
            and (not agent.job or not agent.job.directed or night) and agent.action~="rescue" and agent.action~="fight" and agent.action~="flee" then
            -- Don't sprint to a distant tree on the last few seconds of an unreplaceable torch.
            -- While staying in the glow use fuel already on hand or a nearby store.
            if fire.components.fueled and fire.components.fueled:GetPercent()<.08 and takeFuel(agent,fire) then return true end
            if not agent.approach(agent,fire,1.85) then return true end
            if not Vitals.dark(inst) then
                agent.deadline=GetTime()+16
                agent.lastProgress=GetTime()
                agent.nightSafe=true
                return true
            end
        end
        if needsLight and Vitals.dark(inst) and (not Vitals.canLight(inst) or not agent.action or agent.action=="rest" or agent.action=="warm") then
            if not agent.approach(agent,fire,1.9) then return true end
            -- LightWatcher must still win if moving closer did not put us in light.
            if Vitals.dark(inst) then Vitals.light(inst) end
        end
    elseif needsLight and not Vitals.canLight(inst) and hungry>20 and not agent.request then
        local pit=Survival.inspect(agent.group).camp
        if valid(pit) and not Nav.obstructed(agent,pit:GetPosition()) and isLight(pit) then
            local d=math.sqrt(inst:GetDistanceSqToInst(pit))
            if d<math.max(32,life.torch*5.2+12) and d/5.2+8>=life.torch then
                agent.approach(agent,pit,1.85)
                return true
            end
        end
        if Vitals.canFire(inst) and (agent.buildAfter or 0)<GetTime() then
            local result=buildFire(agent)
            if not result then return true end
            agent.buildAfter=GetTime()+20
            if result=="已生起营火" then print("[Campfire] BIVOUAC",agent.key) return true end
        end
    elseif (needsHeat or needsLight or hotMeal and (hungry<60 or stressed and life.spirit<life.maxspirit*.32 and Vitals.count(inst,"cutgrass")>=5 and Vitals.count(inst,"log")>=4)) and (agent.buildAfter or 0)<GetTime()
        and (cold or hotMeal or needsHeat) and Vitals.canFire(inst) and (needsHeat or not isLight(agent.warm)) then
        local result=buildFire(agent,needsHeat)
        if not result then return true end
        agent.buildAfter=GetTime()+20
        if result=="已生起营火" then
            print("[Campfire] BIVOUAC",agent.key)
            return true
        end
    end
    if life.temperature<9 and life.torch<=0 and not fire then Vitals.light(inst,not Vitals.dark(inst)) end
    return false
end

function Skills.reflex(agent)
    local inst=agent.inst
    Nav.track(agent)
    agent.nightSafe=nil
    if inst.sg:HasStateTag("busy") or inst.cf.down then return true end
    if not agent.lastsafe or GetTime()>=agent.lastsafe+1 then
        agent.lastsafe=GetTime()
        agent.warm=findShelter(agent)
        if inst.cf.temperature>55 and not agent.cooling then
            agent.shade=FindEntity(inst,12,function(entity)
                return trees[entity.prefab] and not entity:HasTag("stump") and not entity:HasTag("burning")
            end,{"tree"},nofind)
        end
        agent.enemy=threat(agent)
    end
    if not agent.duel and (agent.enemy or agent.hazard or agent.automatic) and Combat.changeArmor(agent) then return true end
    if valid(agent.enemy) and not agent.duel and not agent.caution and not agent.bell and not agent.request and
        require("campfire_hunt").guard(agent,agent.enemy) then
        Combat.fallback(agent,"把追兵引过陷阱")
        agent.caution.enemy=agent.enemy
        return Combat.evade(agent)
    end
    if agent.enemy and valid(agent.enemy) and agent.enemy:HasTag("spider") and not agent.duel and
        agent.enemy:IsNear(inst,10) and not agent.bell and not agent.prey then
        local p=inst:GetPosition()
        local group=0
        for _,o in ipairs(TheSim:FindEntities(p.x,0,p.z,12,{"spider"},{"INLIMBO","player","companion","FX"})) do
            if o.components.combat and o.components.combat.target==inst and o.components.health and not o.components.health:IsDead() then group=group+1 end
        end
        if group>=2 then
            Combat.fallback(agent,"别站在蛛网里挨打，拉开等它们散开")
            agent.caution.enemy=agent.enemy
            agent.webWalk=nil
            return Combat.evade(agent)
        end
    end
    if Combat.intercept(agent,agent.enemy) then return true end
    if agent.lootSpot or agent.hazard or inst.components.sanity:IsCrazy() then
        local incoming=FindEntity(inst,12,function(o)
            return (o:HasTag("shadowcreature") or o:HasTag("nightmarecreature")) and o.components.combat
                and o.components.combat.target==inst and isHostile(agent,o)
        end,{"_combat"},nofind)
        if incoming and incoming~=agent.enemy and Combat.intercept(agent,incoming) then return true end
    end
    local hazard=agent.hazard
    if hazard and (not valid(hazard.entity) or hazard.untiltime<GetTime() or not hazard.entity:IsNear(inst,13)) then agent.hazard=nil hazard=nil end
    if hazard and not agent.duel and hazard.entity~=agent.prey and
        (hazard.entity:HasTag("epic") or hazard.entity:HasTag("tree") or inst.components.health:GetPercent()<.65
        or not Vitals.find(inst,"spear") or not inst.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY)) then
        if agent.job and agent.action=="mission" and agent.target then agent.stop(agent) end
        avoid(agent,hazard.entity)
        return true
    end
    if valid(agent.enemy) and agent.job and agent.job.goal=="raid" and
       require("campfire_journey").id(agent.enemy)==agent.job.boss and inst.components.health:GetPercent()>=.68 and
       inst.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY) then return false end
    if valid(agent.enemy) and agent.enemy:IsNear(inst,5) and agent.action~="fight" and agent.action~="flee" and agent.action~="guard" then
        local target=agent.enemy.components.combat and agent.enemy.components.combat.target
        if target==inst or target==agent.owner or agent.enemy:HasTag("epic") then
            if (agent.enemy.prefab=="tallbird" or agent.enemy.prefab=="beefalo") and not agent.duel then
                if agent.job and (agent.job.goal=="herd" or inst.cf_cookingOrder) and
                    inst.components.health:GetPercent()>.8 and Vitals.find(inst,"spear") and
                    inst.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY) and
                    (agent.prey==agent.enemy or agent.watching==agent.enemy or agent.job.goal=="herd" and agent.job.mark and agent.enemy.cf_huntMark==agent.job.mark) then
                    return false
                end
                Combat.fallback(agent,"先避开迎面追过来的敌人")
                return true
            end
            defend(agent,agent.enemy,inst.components.health:GetPercent()<.38 or agent.enemy:HasTag("epic"))
            return true
        end
    end
    if inst.components.health:GetPercent()<.82 and Vitals.recover(inst) then return true end
    if inst.cf.spirit<inst.cf.maxspirit*.43 and Vitals.soothe(inst,agent.job and agent.job.goal=="raid" and inst.components.health:GetPercent()>.65) then return true end
    local hungry=inst.components.hunger.current
    local winter=TheWorld.state.iswinter or TheWorld.state.isautumn and (TheWorld.state.seasonprogress or 0)>.75
    if (inst.components.hunger:GetPercent()<.42 or winter and hungry<82 and not agent.inst.cf_cookingOrder and
        (Vitals.find(inst,"bunnystew") or Vitals.find(inst,"meatballs") or Vitals.find(inst,"ratatouille") or Vitals.find(inst,"jammypreserves")))
        and not Provisions.preferPot(agent) then
        local food=Vitals.eat(inst)
        if food then
            if not agent.drops and not (agent.job and (agent.action=="wood" or agent.action=="mine")) then agent.stop(agent) end
            agent.result="饿了，吃了"..Vitals.label(food)
            return true
        end
    end
    if inst.components.hunger.current<8 and not (isLight(agent.warm) and inst:IsNear(agent.warm,6) and agent.warm.components.cooker and Vitals.mustCook(inst,true)) and Vitals.ration(inst) then return true end
    if Hearth.thaw(agent) then return true end
    -- A shadow without a light source is no shelter after sunset.
    -- Start the homeward walk before another cycle of waiting for shade.
    local late=TheWorld.state.isnight or TheWorld.state.isdusk
    if late and not TheWorld.state.isfullmoon and inst.cf.temperature>=49 and inst.cf.torch<16 and
        not Vitals.canLight(inst) and not inst.cf.coolKit and not Craft.possible(inst,"fieldcool") and
        lightRoute(agent) then return true end
    if Climate.hot(agent) then return true end
    if fieldHeat(agent) then return true end
    if lightRoute(agent) then return true end
    if shelter(agent) then return true end
    if Vitals.dark(inst) and not Vitals.light(inst) and isLight(agent.warm) then
        agent.approach(agent,agent.warm,2.3)
        return true
    end
    return false
end

return Skills
