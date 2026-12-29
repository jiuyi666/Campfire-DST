local Plans=require("campfire_plans")
local Vitals=require("campfire_vitals")
local Craft=require("campfire_craft")
local Garden=require("campfire_garden")
local Hunt=require("campfire_hunt")
local Kitchen=require("campfire_kitchen")
local Menu=require("campfire_menu")
local Birds=require("campfire_birds")
local Fishing=require("campfire_fishing")
local Hearth=require("campfire_hearth")
local Climate=require("campfire_climate")
local Support=require("campfire_support")
local Pack=require("campfire_pack")
local Combat=require("campfire_combat")
local Provisions=require("campfire_provisions")
local Coal=require("campfire_charcoal")
local Delivery=require("campfire_delivery")
local Survival=require("campfire_survival")
local Research=require("campfire_research")
local Raid=require("campfire_raid")
local Trail=require("campfire_trail")
local Missions={}
local labels={wood="砍树",mine="挖矿",gold="找金矿",lab="建二本",rod="建避雷针",twigs="收树枝",grass="采草",food="找吃的",flint="找燧石",axe="做斧头",pickaxe="做镐",
    torch="做火把",fire="生火",camp="建火坑",spear="做长矛",armor="做木甲",chest="造箱子",science="建科技",refuel="添柴"}
local product={wood="log",mine="rocks",gold="goldnugget",twigs="twigs",grass="cutgrass",food="food",flint="flint",axe="axe",pickaxe="pickaxe"}
local material={cutgrass="草",twigs="树枝",flint="燧石",rocks="石头",log="木头",goldnugget="金块",food="食物",axe="斧头",pickaxe="镐",boards="木板",rope="绳子"}
local recipe={torch="torch",fire="campfire",camp="firepit",spear="spear",armor="armorwood",chest="treasurechest",science="researchlab",lab="researchlab2",rod="lightning_rod"}
labels.coolpit="建冷火坑" recipe.coolpit="coldfirepit" material.nitre="硝石"
labels.garden="照看菜地" labels.heatrock="制暖石" labels.strawhat="编草帽"
labels.hunt="布置陷阱"
labels.pickup="去接材料"
labels.raid="挑战首领"
labels.earmuffs="做兔耳罩"
labels.trailmix="做什锦干果" labels.dumplings="包饺子"
labels.fish="去池塘钓鱼" labels.trapstock="备兔子陷阱"
labels.assist="帮搭档备料"
labels.fishsticks="做炸鱼排" labels.surfnturf="做海鲜牛排"
material.pond="没结冰的池塘" material.glacier="冰矿" material.branches="多枝树" material.birch="桦树"
for id,meta in pairs(require("campfire_journey").index) do material["boss_"..id]=meta.name end
for key,name in pairs({sack="赃物袋",antler="无眼鹿角",sink="落水洞",down="洞口",up="洞穴出口",altar="远古伪科学站",
    broken="残破伪科学站",den="蜘蛛巢",silkbeast="蜘蛛",grave="坟堆",weed="风滚草",head="野外猪头",living="活木树",gems="远古雕像",
    marblerock="大理石",largegame="猎物",fuelstatue="远古雕像",bulb="荧光花",terrarium="盒中泰拉",evil="恶魔花"}) do material[key]=name end
labels.fuel="就近备柴"
labels.pot="建烹饪锅" labels.stew="用锅做饭" labels.ice="挖冰"
labels.boards="制木板" labels.pigskin="找猪皮" labels.pighouse="建猪人小屋" labels.charcoal="收木炭"
labels.soup="煮肉汤" labels.meatballs="做肉丸" labels.bunnystew="煮兔肉炖菜" labels.herd="对付野牛"
for key,value in pairs(Delivery.goods) do product[key]=value end
for key,value in pairs(Delivery.names) do material[key]=value end
material.cutstone="石砖" material.monstermeat="怪物肉" material.meat="大肉" material.smallmeat="小肉"
recipe.pighouse="pighouse"
recipe.pot="cookpot" product.ice="ice" material.ice="冰" material.charcoal="木炭"
recipe.heatrock="heatrock" recipe.strawhat="strawhat"
material.seeds="种子"
material.cutreeds="芦苇" material.egg="鸟蛋" material.nut="桦栗果" material.berry="浆果" material.vegetable="蔬菜"
for k,d in pairs(Menu.info) do material[k]=d.label end
material.large="大肉" material.protein="大肉或小肉" material.anyMeat="肉" material.small="小肉" material.filler="配料"
local defaultAmount={wood=6,mine=5,flint=2,twigs=3,grass=3,food=3,ice=4}
for key,value in pairs(Research.labels) do labels[key]=value end
for key,value in pairs(Research.goods) do product[key]=value end
for key,value in pairs(Research.names) do material[key]=value end
local foods=Vitals.foods
local pick={grass="cutgrass",grassgekko="cutgrass",sapling="twigs",sapling_moon="twigs",berrybush="food",berrybush2="food",berrybush_juicy="food",carrot_planted="food"}
pick.blue_mushroom="food"
pick.reeds="cutreeds"
pick.cave_banana_tree="food"
pick.lichen="food"
pick.red_mushroom="red_cap" pick.green_mushroom="green_cap"
pick.cactus="cactus_meat"
pick.oasis_cactus="cactus_meat"
material.cactus_meat="仙人掌"
local mine={rock1=true,rock2=true,rock_flintless=true,rock_flintless_med=true,rock_flintless_low=true,rock_moon=true}
local trees={evergreen=true,evergreen_sparse=true,twiggytree=true,deciduoustree=true,marsh_tree=true}
local omit={"INLIMBO","FX","NOCLICK","burning","stump","fire","smolder","withered"}
local function valid(entity)
    return entity and entity:IsValid() and not entity:IsInLimbo()
end
local function count(agent,item)
    if item=="food" then return Vitals.bag(agent.inst).food end
    if item=="axe" then return Vitals.count(agent.inst,"axe")+Vitals.count(agent.inst,"goldenaxe") end
    if item=="pickaxe" then return Vitals.count(agent.inst,"pickaxe")+Vitals.count(agent.inst,"goldenpickaxe") end
    return Vitals.count(agent.inst,item)
end
local function peer(agent)
    local friend=agent.group[agent.key=="lin" and "man" or "lin"]
    if friend and valid(friend.inst) and not friend.inst.cf.down and
       (agent.group.mode~="spatial" or agent.inst:IsNear(friend.inst,20)) then return friend end
end
local function setstage(agent,text)
    if agent.stage~=text then
        agent.stage=text
        print("[Campfire] STEP",agent.key,agent.job and agent.job.goal or "-",text)
    end
end
local function itemFor(agent,name)
    if agent.fresh and agent.fresh:IsValid() and agent.fresh.prefab==name and agent.fresh.components.inventoryitem.owner==agent.inst then return agent.fresh end
    if name=="axe" or name=="pickaxe" then return Vitals.find(agent.inst,name) or Vitals.find(agent.inst,"golden"..name) end
    if name=="food" then
        return agent.inst.components.inventory:FindItem(function(i) return i.prefab~=agent.inst.cf_orderFood and Vitals.edible(i) end)
    end
    return Vitals.find(agent.inst,name)
end
local function transfer(giver,receiver,name,amount)
    if giver==receiver or not giver.inst:IsNear(receiver.inst,2.5) then return 0 end
    local taken=0
    local destination=receiver.inst.components.inventory
    for index=1,amount do
        local item=itemFor(giver,name)
        if not item or destination:CanAcceptCount(item,1)<1 then break end
        local unit=giver.inst.components.inventory:RemoveItem(item,false)
        if not unit then break end
        local prefab=unit.prefab
        local before=Vitals.count(receiver.inst,prefab)
        destination:GiveItem(unit,nil,receiver.inst:GetPosition())
        if Vitals.count(receiver.inst,prefab)<=before then
            if valid(unit) and not unit.components.inventoryitem:IsHeld() then giver.inst.components.inventory:GiveItem(unit) end
            break
        end
        taken=taken+1
    end
    if taken>0 then
        local unit=(name=="axe" or name=="pickaxe") and "把" or "份"
        local goods=taken..unit..(material[name] or Vitals.label(name))
        receiver.event=(giver.key=="lin" and "林野" or "小满").."给了我"..goods
        giver.trade="我给了"..(receiver.key=="lin" and "林野" or "小满")..goods
        receiver.trade=receiver.event
        receiver.milestone="trade"
        receiver.tradePending=receiver.trade
        giver.tradePending=giver.trade
        receiver.result=receiver.event
        local what=name=="food" and "口粮" or Vitals.label(name)
        require("campfire_experience").note(giver,"give",what,receiver.key,taken)
        require("campfire_experience").note(receiver,"receive",what,giver.key,taken)
        print("[Campfire] HANDOFF",giver.key,receiver.key,name,taken)
    end
    return taken
end
-- Split a surplus before it spoils. This is not a delivery and never
-- claims another player's ingredient, meal order or emergency reserve.
local function shareHarvest(a,other,now,own,theirs)
    local i,o=a.inst,other.inst
    if (a.splitAfter or 0)>now or (other.splitAfter or 0)>now or own<46 or theirs>88 or
        a.request or other.request or a.target or a.lootSpot or a.bell or a.fishing or other.fishing or
        a.iceFishing or other.iceFishing or o.cf.down or o.sg:HasStateTag("busy") or
        i:GetCurrentPlatform() or o:GetCurrentPlatform() or i.cf_orderFood or o.cf_orderFood or
        a.group.boarding or a.job and (a.job.directed or a.job.exact or a.job.joint or a.job.engaged) or
        a.suspended and a.suspended.job and a.suspended.job.directed or
        other.job and (other.job.directed or other.job.exact or other.job.engaged) or
        other.suspended and other.suspended.job and other.suspended.job.directed or not i:IsNear(o,2.45) then return false end
    if Vitals.bag(o).food>=2 then return false end
    a.splitAfter=now+2
    for _,k in ipairs({"berries_juicy","berries","carrot","corn","tomato","cave_banana","acorn_cooked","cookedsmallmeat","meatballs","bunnystew"}) do
        local stock=count(a,k)
        local reserve=(k=="bunnystew" or k=="meatballs") and 2 or i.cf_cookingOrder and 6 or 4
        if stock>reserve and stock>=reserve+2 then
            local stack=Vitals.find(i,k)
            local n=math.min(6,math.ceil(stock/3),stock-reserve)
            if stack and Vitals.edible(stack) and o.components.inventory:CanAcceptCount(stack,1)>0 then
                local j=a.job
                if j and (j.provisioned or j.goal=="descend" or j.goal=="ancient" or a.group.passage) then
                    local _,budget=Research.hasRations(a)
                    local value=stack.components.edible:GetHunger(i)
                    if value>0 then n=math.min(n,math.floor((budget-(a.group.passage and 114 or 134))/value)) end
                    if n<1 then return false end
                end
                local sent=transfer(a,other,k,n)
                if sent>0 then
                    a.splitAfter=now+85 other.splitAfter=now+85
                    a.milestone="aid" a.mood="开心"
                    a.event="把多带的"..Vitals.label(k).."分给搭档当路粮"
                    print("[Campfire] PACK_LUNCH",a.key,other.key,k,sent,count(a,k))
                    a.stop(a) i.sg:GoToState("harvest")
                    return true
                end
            end
        end
    end
    return false
end
-- A shared pot is a meeting point. Wait only for a real, unclaimed meal
-- already cooking beside the other agent. Never touch a player's dish.
local function waitForLunch(a,other,now)
    local i,w=a.inst,other.inst
    local h=i.components.hunger.current
    local j,k=a.job,other.job
    if h<7 or h>=30 or not i:IsNear(w,19) or i.cf.temperature<9 or i.cf.temperature>52 or
        Vitals.dark(i) or Vitals.mustCook(i) or a.prey or a.pending or a.group.passage or
        not k or k.directed or k.goal~="food" and k.goal~="stew" or other.request or
        a.suspended and a.suspended.job and a.suspended.job.directed or
        other.suspended and other.suspended.job and other.suspended.job.directed or
        j and (j.directed or j.goal~="food") or i.cf_orderFood or w.cf_orderFood or
        count(a,"food")>0 or w.components.hunger.current<math.max(39,h+19) then return false end
    local pot=Kitchen.pot(other,false)
    if not pot or pot.cf_chef~=other.key or pot.cf_prepared~=a.group.session or
        not w:IsNear(pot,5) or not (pot.components.stewer:IsCooking() or pot.components.stewer:IsDone()) then return false end
    local meal=pot.components.stewer.product
    if meal~="bunnystew" and meal~="meatballs" and meal~="bonestew" then return false end
    if a.mealSerial~=k.serial then
        a.mealSerial=k.serial a.mealDue=now+math.min(27,(h-4)*5)
        a.event=(other.key=="lin" and "林野" or "小满").."开锅了，过去等一口"
        print("[Campfire] SHARE_WAIT",a.key,other.key,meal,math.floor(h))
    end
    if now>=(a.mealDue or 0) then return false end
    if a.target then a.stop(a) end
    a.stage="去锅边等搭档的热饭"
    if not i:IsNear(w,2.1) then a.approach(a,w,1.95) else a.stop(a) end
    return true
end
-- Keep a player's hold-position order when a companion relieves hunger.
-- An interrupted food run is different from a directed collection order.
local function holdingPost(a)
    local previous=a.suspended
    return a.action=="stay" and not a.job or previous and previous.action=="stay" and not previous.job
        and a.job and a.job.emergency and a.job.goal=="food"
end
local function noteRelief(a)
    if holdingPost(a) and a.inst.components.hunger.current>=45 then a.fedAtPost=true end
end
-- On the radio a hungry member can ask the better-equipped one to come over.
-- Hold at a safe rendezvous only while the carrier is actually moving toward it.
function Missions.aid(a)
    local inst=a.inst
    local now=GetTime()
    if a.request or a.duel or a.bell or a.drops or inst.sg:HasStateTag("busy") or a.hazard or a.caution or a.lootSpot then return false end
    local other=peer(a)
    if not other or other.paused or other.duel or other.caution or other.bell or other.hazard then a.bring=nil a.expects=nil return false end
    -- At a real rendezvous a partner can refuel the lamp directly, even
    -- when the recipient is out of slots. Never take a reserved ingredient.
    if a.group.journey and a.group.journey.active and inst:IsNear(other.inst,2.45) and
        not other.inst.cf.down and not other.inst.sg:HasStateTag("busy") and not a.target and
        not a.suspended and not other.suspended and not other.request and
        not (a.job and (a.job.directed or a.job.goal=="lantern" or a.job.emergency)) and
        not (other.job and other.job.directed) and
        (a.bulbsAfter or 0)<now and Vitals.find(inst,"lightbulb") then
        local my=Vitals.bag(inst)
        local peerBag=Vitals.bag(other.inst)
        if a.group.shard=="surface" and my.lantern and not peerBag.lantern and
            (a.group.passage or not other.job or other.job.goal=="descend" or other.job.fetchGem or other.job.fetchFuel or
                other.job.goal=="lantern" or other.job.goal=="thule" or other.job.goal=="ancient") then
            local missing=math.max(0,2-(peerBag.lightbulb or 0))
            local spare=Support.spareBulbs(a,other)
            if missing>0 and spare>=missing and transfer(a,other,"lightbulb",missing)>0 then
                a.bulbsAfter=now+8
                a.event="给搭档留够做灯的荧光果"
                a.stop(a)
                inst.sg:GoToState("harvest")
                print("[Campfire] LAMP_LINK",a.key,other.key,missing,count(a,"lightbulb"))
                return true
            end
        end
        if (peerBag.lantern_pct or 100)<33 and not peerBag.lightbulb and my.lantern and
            ((my.lantern_pct or 0)>=40 or (my.lightbulb or 0)>=2) and Vitals.topUp(other.inst,inst) then
            a.bulbsAfter=now+4
            inst.sg:GoToState("harvest")
            a.event="拿荧光果帮搭档把灯续上了"
            other.event="搭档帮我的提灯加了一颗荧光果"
            print("[Campfire] LEND_BULB",a.key,other.key,peerBag.lantern_pct,Vitals.bag(other.inst).lantern_pct)
            return true
        end
    end
    local own=inst.components.hunger.current
    local theirs=other.inst.components.hunger.current
    if waitForLunch(a,other,now) then return true end
    if theirs>=30 and shareHarvest(a,other,now,own,theirs) then return true end
    -- A spare gland is worth more to the injured player than another
    -- harvest. Heal in person, never deduct a reserved delivery to do it.
    if own>=42 and theirs>=28 and not a.suspended and not a.prey and not a.target and
        not (a.job and (a.job.directed or a.job.goal=="rescuecrew" or a.job.goal=="raid" or a.job.emergency)) and
        not other.request and not other.prey and not other.inst.sg:HasStateTag("busy") and
        not other.inst.cf.down and inst.components.health:GetPercent()>.68 and other.inst.components.health:GetPercent()<.58 and
        inst:IsNear(other.inst,16) and (a.careAfter or 0)<=now and not Vitals.dark(inst) and inst.cf.temperature>9 then
        local gland=Vitals.find(inst,"spidergland")
        local reserve=inst.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY) and Vitals.find(inst,"armorwood")
        if reserve and (reserve.components.armor:GetPercent()<.24 or other.inst.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY) or
            other.inst.components.inventory:CanAcceptCount(reserve,1)<1) then reserve=nil end
        if (gland or reserve) and (a.action~="stay" or inst:IsNear(other.inst,2.3)) then
            if not inst:IsNear(other.inst,2.3) then
                if not a.careBegin then a.careBegin=now end
                if now-a.careBegin>6 then a.careBegin=nil a.careAfter=now+18 return false end
                a.stage="去照顾受伤的搭档"
                a.approach(a,other.inst,2.2)
                return true
            end
            a.careBegin=nil
            local hp=other.inst.components.health.currenthealth
            if gland and gland.components.healer and gland.components.healer:Heal(other.inst,inst) then
                a.stop(a)
                inst.sg:GoToState("harvest")
                a.event="亲手用蜘蛛腺体帮搭档处理了伤口"
                other.event="搭档刚用蜘蛛腺体帮我疗伤"
                print("[Campfire] CARE",a.key,other.key,math.floor(other.inst.components.health.currenthealth-hp+.5))
                a.careAfter=now+3
                return true
            elseif reserve and transfer(a,other,"armorwood",1)==1 then
                Combat.changeArmor(other)
                a.careAfter=now+20
                print("[Campfire] COVER_MATE",a.key,other.key)
                return true
            end
        end
    end
    if (a.expects or 0)>now and own<30 and count(a,"food")==0 and not Vitals.dark(inst) and inst.cf.temperature>9 then
        if not Vitals.mustCook(inst) and not Vitals.find(inst,"rabbit") then
            if a.target then
                if a.action=="wood" or a.action=="mine" then a.action="mission" end
                a.stop(a)
            end
            inst.components.locomotor:Stop()
            a.moving=nil
            a.stage="等队友送口粮"
            return true
        end
    end
    local hot=Vitals.find(inst,"bunnystew") or Vitals.find(inst,"meatballs") or Vitals.find(inst,"bonestew")
    local expected=other.mealDue and other.mealDue>=now and a.job and a.job.serial==other.mealSerial
    local lifesaving=hot and hot.prefab~=inst.cf_orderFood and theirs<(expected and 30 or 23) and own>=31 and own>=theirs+15
    if not lifesaving and (own<45 or own<theirs+23) or theirs>=32 or count(other,"food")>0 or other.inst.cf.down
        or a.job and a.job.directed or a.suspended and a.suspended.job and a.suspended.job.directed
        or a.action=="stay" and not inst:IsNear(other.inst,2.4) then a.bring=nil return false end
    local near=inst:IsNear(other.inst,2.45)
    local food=count(a,"food")
    local key,n
    if lifesaving then key=hot.prefab n=1
    elseif food>=1 and (food>=2 or theirs<20 or own>75) then
        key="food" n=math.min(2,math.max(1,food-1))
    elseif theirs<22 then
        if Vitals.find(inst,"smallmeat") then key="smallmeat" n=1
        elseif Vitals.find(inst,"meat") then key="meat" n=1
        elseif count(a,"ice")>0 and other.inst.cf.temperature>=14 and theirs<5 and near and not TheWorld.state.iswinter then
            key="ice" n=math.min(4,count(a,"ice"))
        end
    end
    if not key or other.inst.sg:HasStateTag("busy") then return false end
    if near then
        if (key=="food" or lifesaving) and theirs<30 and other.inst.components.inventory:IsFull() and
            Vitals.feed(inst,other.inst) then
            a.stop(a) other.stop(other)
            if a.job then a.action="mission" end
            if other.job then other.action="mission" end
            a.bring=nil other.expects=nil other.mealDue=nil
            noteRelief(other)
            a.stage=nil other.stage=nil
            a.milestone="aid" a.mood="担心"
            other.event=(a.key=="lin" and "林野" or "小满").."刚匀了我一口吃的"
            a.event="搭档包满了，直接喂了一口"
            print("[Campfire] FOOD_RESCUE",a.key,other.key,"bite",1,math.floor(theirs))
            return true
        end
        if not Vitals.makeRoom(other.inst,1) and not Vitals.canStack(other.inst,key) then
            if other.inst:IsNear(inst,2.45) and theirs<27 then Pack.step(other,1,nil,true) end
            if other.inst.components.inventory:IsFull() and key~="food" then return false end
        end
        local moved=transfer(a,other,key,n)
        a.bring=nil other.expects=nil
        if moved>0 then
            other.mealDue=nil
            a.stop(a)
            if a.job then a.action="mission" end
            a.stage=nil
            if other.target then other.stop(other) if other.job then other.action="mission" end end
            if key=="food" or lifesaving then
                if Vitals.eat(other.inst) then noteRelief(other) end
            else Vitals.ration(other.inst) end
            other.stage=other.job and labels[other.job.goal] or nil
            a.milestone="aid" a.mood="担心"
            print("[Campfire] FOOD_RESCUE",a.key,other.key,key,moved,math.floor(theirs))
            return true
        end
        return false
    end
    if (a.aidLater or 0)>now or a.target and (a.action=="wood" or a.action=="mine") then return false end
    local d=math.sqrt(inst:GetDistanceSqToInst(other.inst))
    if d>math.min(360,140+(32-theirs)*8) then return false end
    if d>12 and (Vitals.dark(inst) and not Vitals.canLight(inst) or inst.cf.temperature<10 and not Vitals.canLight(inst) or
        TheWorld.state.isnight and inst.cf.torch<d/5+6 and not Vitals.canLight(inst)) then return false end
    if inst.cf.temperature<5 and not Vitals.canLight(inst) then return false end
    if not a.bring then
        a.bring={untiltime=now+d/4+16,best=d,last=now}
        a.event=(a.key=="lin" and "小满" or "林野").."快饿倒了，带口粮过去"
    end
    if d+2<a.bring.best then a.bring.best=d a.bring.last=now end
    if now>a.bring.untiltime or now-a.bring.last>10 then a.bring=nil a.aidLater=now+12 other.expects=nil return false end
    if Vitals.dark(inst) or inst.cf.temperature<8 then Vitals.light(inst) end
    if a.target then a.stop(a) end
    a.stage="给"..(other.key=="lin" and "林野" or "小满").."送吃的"
    other.expects=now+1.3
    a.approach(a,other.inst,2.2)
    return true
end

local function teamProgress(a,j)
    local made,delivered=Delivery.progress(a,j),j.delivered or 0
    if j.joint and j.jointId then
        local other=a.group[a.key=="lin" and "man" or "lin"]
        local partner=other and (other.suspended and other.suspended.job or other.job)
        if partner and partner.jointId==j.jointId then
            made=made+Delivery.progress(other,partner)
            delivered=delivered+(partner.delivered or 0)
        elseif other and other.lastOrder and other.lastOrder.jointId==j.jointId then
            made=made+(other.lastOrder.done or 0)
            delivered=delivered+(other.lastOrder.delivered or 0)
        end
    end
    return made,delivered
end
local resume
local function complete(agent,result)
    local job=agent.job
    if not job then return end
    -- A successful short foraging run can finish on the same tick that
    -- supplies arrive. Return to the suspended order before finish clears it.
    if job.emergency and agent.suspended then
        agent.result=result
        agent.event=result
        if job.goal=="heal" then agent.nextFieldHeal=GetTime()+80 end
        print("[Campfire] DETOUR_DONE",agent.key,job.goal,result)
        return resume(agent)
    end
    print("[Campfire] DONE",agent.key,job.goal,result)
    agent.lastjob=job.goal
    agent.lastdone=result
    if job.directed and not job.internalTransit then
        local made,given=teamProgress(agent,job)
        if job.joint and given>=job.joint then
            result=result.."，全队已交齐"..given
            print("[Campfire] JOINT_RECEIPT",job.goal,given,job.joint)
        end
        agent.lastOrder={goal=job.goal,target=job.target,done=Delivery.progress(agent,job),delivered=job.delivered or 0,
            jointId=job.jointId,joint=job.joint,teamMade=made,teamGiven=given,summary=result}
        agent.tradePending=result
    end
    agent.job=nil
    agent.stage=nil
    agent.waitfor=nil
    local tail=job.directed and job.thenOrder
    local accomplished=(not job.exact or job.destination=="keep") and (job.done or 0)>=job.target or
        job.exact and (job.delivered or 0)>=job.target
    agent.finish(agent,result)
    if tail and accomplished and type(tail.goal)=="string" and labels[tail.goal] then
        if tail.goal=="gold" and not tail.fromBag and job.oreOrder then
            local have=Vitals.count(agent.inst,"goldnugget")
            -- Only freshly collected ore left after paying for the first
            -- step may travel with the player's original chain.
            local net=math.max(0,have-job.oreOrder.before-job.oreOrder.stored)
            tail.minedForOrder=math.min(net,job.oreOrder.found)
            if tail.minedForOrder>0 then
                print("[Campfire] CHAIN_ORE",agent.key,job.goal,tail.minedForOrder,have,job.oreOrder.before)
            end
        end
        agent.queued=tail
        agent.event="前一件完成了，接着"..labels[tail.goal]
        print("[Campfire] NEXT_STAGE",agent.key,job.goal,tail.goal,tail.qty or 0)
    end
    agent.next=GetTime()+(job.directed and 10 or 2.4)
    agent.silentuntil=GetTime()+65
end
function Missions.supports(action) return labels[action]~=nil end
local specific={boards=true,pighouse=true,herd=true,soup=true,meatballs=true,bunnystew=true,charcoal=true,pigskin=true,gold=true}
local meals=Menu.products
specific.fish=true
for name in pairs(meals) do specific[name]=true end
function Missions.start(agent,command,restoring)
    local action=command.goal
    local pos=agent.inst:GetPosition()
    local target=tonumber(command.qty) or 0
    if target<=0 then target=defaultAmount[action] or 1 end
    agent.stop(agent)
    agent.forKitchenIce=nil
    agent.unloadDest=nil agent.unloadBest=nil agent.unloadUntil=nil agent.deliveryRetry=nil agent.lastDispatchStep=nil
    agent.job=restoring or {
        goal=action, target=math.min(40,math.max(1,target)), unit=command.unit,done=0,worked=0,
        delivery=command.deliver==true, recipient=command.recipient or "",keep=command.keep==true,makeNew=command.makeNew==true,
        dawn=command.dawn==true and not TheWorld.state.isday, directed=command.directed==true,
        initial=product[action] and count(agent,product[action]) or 0,
        destination=command.destination or "",herdAll=command.herdAll or false,delivered=0,
        noTrade=command.noTrade==true,noMonster=command.noMonster==true,
        method=command.noTrade and command.method=="tradeGold" and "continue" or command.method or "continue",cheap=command.cheap or false,requested=command.qty or 0,
        joint=command.joint,jointId=command.jointId,jointHerd=command.jointHerd,thenOrder=command.thenOrder,
        project=command.project==true,reviewUntil=command.project and GetTime()+(action=="pot" and 700 or 300) or nil,
        startbag=Vitals.bag(agent.inst),origin={x=pos.x,z=pos.z},attempts=0,
    }
    local job=agent.job
    if not restoring and job.directed then
        if (action=="chest" or action=="science" or action=="lab") and job.thenOrder and
            job.thenOrder.goal=="gold" and not job.thenOrder.fromBag then
            job.oreOrder={before=Vitals.count(agent.inst,"goldnugget"),stored=0,found=0}
        elseif action=="gold" and not command.fromBag and (command.minedForOrder or 0)>0 then
            job.initial=math.max(0,job.initial-command.minedForOrder)
        end
    end
    job.serial=job.serial or agent.group.session.."/"..agent.key.."/"..action.."/"..math.floor(GetTime()*30)
    if action=="chest" and not job.directed and not restoring then
        -- Taking timber from a full locker can free one of its slots.
        -- Finish the expansion unless a partner already built it.
        Survival.inspect(agent.group,true)
        if Survival.canExpand(agent.group) then job.extendFrom=#agent.group.lockers end
    end
    if action=="assist" then Support.start(agent) end
    job.delivered=job.delivered or 0
    if command.fromBag and product[action] and not restoring then
        job.fromBag=true
        local amount=job.initial
        job.initial=0
        job.target=(job.requested or 0)>0 and job.requested or math.max(1,amount)
        job.unloading=true
    end
    if job.goal=="herd" then Combat.begin(agent,job,command) end
    if job.goal=="raid" then Raid.begin(agent,job,command) end
    if Research.labels[action] then job.project=true job.reviewUntil=job.reviewUntil or GetTime()+380 end
    -- A tool run or a brief retreat is part of preparing for winter. Let the
    -- owner of a building project finish the trip from the mine to the lab.
    if not job.directed and (action=="heatrock" or action=="earmuffs" or action=="coolpit" or action=="strawhat" or action=="rod" or action=="pot" or action=="lab" or action=="science" or action=="chest") then
        job.project=true
        job.reviewUntil=math.max(job.reviewUntil or 0,GetTime()+(action=="pot" and 880 or 390))
    end
    job.destination=job.destination or ""
    if job.directed and (specific[job.goal] or job.destination=="chest" or
         (job.requested or 0)>0 and (job.destination~="" or job.recipient~="")) and Delivery.goods[job.goal] and job.unit~="trees" then
        job.exact=true
        if job.recipient=="lin" or job.recipient=="man" then job.destination="mate"
        elseif job.destination=="" then job.destination="owner" end
    end
    if not job.fromBag and (meals[job.goal] or job.goal=="boards") then job.produced=job.produced or 0 end
    agent.action="mission"
    if agent.job.directed and meals[action] then
        agent.inst.cf_orderFood=product[action]
        agent.inst.cf_cookingOrder=true
    end
    agent.automatic=not agent.job.directed
    agent.buildSpot=nil
    agent.roadPickup=nil
    agent.way=nil
    agent.lastSite=nil
    agent.before=agent.job.startbag
    agent.next=math.huge
    agent.task=command.text or agent.task or ""
    agent.blocked={}
    agent.search=nil
    agent.routecheck=nil
    agent.noProgress=GetTime()
    agent.reviewAt=GetTime()+78
    agent.detour=nil
    agent.huntHole=nil
    agent.huntDeadline=nil
    agent.inst.entity:SetCanSleep(false)
    setstage(agent,labels[action])
end
function Missions.reconsider(agent,method)
    local job=agent.job
    if not job or not method or method=="continue" or job.noTrade and method=="tradeGold" then return end
    if require("campfire_gates").select(agent,method) or Plans.select(agent,method) then return end
    job.method=method
    job.methodUntil=GetTime()+45
    if method=="scout" then agent.search=nil agent.retry=nil end
    if job.goal=="food" and (method=="trap" or method=="campStock" or method=="garden" or method=="huntFood" or method=="scout") and
        job.pondRun and not agent.fishing and (job.caughtForMeal or 0)==0 then
        job.pondAfter=GetTime()+22 job.pondRun=nil agent.fishingTo=nil agent.castWalk=nil
    elseif method=="fish" then
        job.pondAfter=nil
        agent.huntJourney=nil
    end
    if method=="packFish" or method=="packTrap" or method=="packPlants" then
        job.foodChoice=method job.lunchDue=GetTime()+105
        agent.search=nil agent.way=nil
    end
    if method=="handover" and job.exact and Delivery.carried(agent,job)>0 and job.destination~="keep" then job.unloading=true end
    if method=="waitSupplies" then job.waitingUntil=GetTime()+9 end
    if method=="takeOffer" and agent.need then Missions.offer(agent,agent.need) end
    if method=="eatFirst" or method=="reheat" then agent.requestBreak=method end
    print("[Campfire] TACTIC",agent.key,job.goal,method)
end
function Missions.offer(agent,item)
    local request=agent.job or agent.suspended and agent.suspended.job
    local key=item and item~="" and item or agent.need
    if not key and request and request.goal=="pighouse" then key="pigskin" end
    if not key then return end
    local pos=agent.owner:GetPosition()
    agent.offer={key=key,x=pos.x,z=pos.z,untiltime=GetTime()+110}
    for _,e in ipairs(TheSim:FindEntities(pos.x,0,pos.z,11,{"_inventoryitem"},{"INLIMBO","burning","smolder"})) do
        if e.prefab==key and e.components.inventoryitem and not e.components.inventoryitem:IsHeld() and not e.cf_delivered then agent.offer.seen=true break end
    end
    local got=agent.lastPickup
    if not agent.offer.seen and got and got.item==key and GetTime()-got.at<=12 then
        agent.offer=nil
        agent.event="刚在你脚边捡到了"..got.amount..(key=="pigskin" and "张" or "份")..(material[key] or key)
        print("[Campfire] OFFER_RECEIVED",agent.key,key,got.amount)
        return
    end
    agent.retry=nil
    if agent.job then
        agent.job.waitingUntil=nil
        agent.job.attempts=0
        if not agent.drops and agent.action~="herd" then agent.stop(agent) agent.action="mission" end
    end
    agent.event="玩家说在脚边提供了"..(material[key] or key)
end
function Missions.progress(agent)
    local job=agent.suspended and agent.suspended.job or agent.job
    if not job then
        if agent.lastOrder then return agent.lastOrder.summary end
        return agent.lastdone or ""
    end
    if job.goal=="nursery" then
        return "这趟移栽 "..(job.planted or 0).."/"..(job.batchSize or job.target)
    elseif job.goal=="winterstock" then
        local n=job.stored or {}
        return "这趟已存 "..(n.cutgrass or 0).."草、"..(n.twigs or 0).."枝、"..(n.log or 0).."木"
    elseif job.goal=="sail" and job.voyage then
        return (job.voyage.back and "沿来路返航" or "近岸探路").."，已划"..(job.voyage.strokes or 0).."次桨"
    end
    local progress=Delivery.progress(agent,job)
    local total=teamProgress(agent,job)
    local name=labels[job.goal] or "当前任务"
    return name.." "..progress.."/"..job.target..(job.joint and " 全队"..total.."/"..job.joint or "")..((job.delivered or 0)>0 and " 已交"..job.delivered or "")
        ..(agent.need and " 缺"..(material[agent.need] or agent.need)..(agent.deficit or "") or "")
end
local directions={"E","NE","N","NW","W","SW","S","SE"}
local headings={E=0,NE=PI/4,N=PI/2,NW=3*PI/4,W=PI,SW=5*PI/4,S=3*PI/2,SE=7*PI/4}
local function direction(dx,dz)
    local best,score="E",-math.huge
    for _,k in ipairs(directions) do
        local dot=dx*math.cos(headings[k])-dz*math.sin(headings[k])
        if dot>score then best,score=k,dot end
    end
    return best
end
function Missions.steer(agent,bearing)
    if not headings[bearing] then return end
    if agent.searchHeading~=headings[bearing] then agent.search=nil end
    agent.searchHeading=headings[bearing]
    agent.heading=headings[bearing]-.63
    agent.bearing=bearing
    agent.untilBearing=GetTime()+32
end
local function matches(agent,entity,name)
    if not valid(entity) or entity==agent.owner or entity.cf_delivered or entity.cf_skip and entity.cf_skip>GetTime() then return false end
    if agent.claims[entity] and agent.claims[entity]~=agent then return false end
    if agent.blocked and agent.blocked[entity.GUID] and agent.blocked[entity.GUID]>GetTime() then return false end
    if not entity:IsOnValidGround() or entity:HasTag("burning") or entity:HasTag("stump") then return false end
    local danger=agent.giantRisk
    if danger and danger.untiltime>GetTime() and not (agent.job and agent.job.goal=="raid") then
        local p=entity:GetPosition()
        if (p.x-danger.x)^2+(p.z-danger.z)^2<23^2 then return false end
    end
    local inv=entity.components.inventoryitem
    if inv and not inv:IsHeld() and inv.canbepickedup and (name==entity.prefab or name=="food" and foods[entity.prefab]) then
        if name=="food" and not Vitals.edible(entity) then return false end
        return not entity:HasTag("fire") and not entity:HasTag("smolder")
    end
    local plant=entity.components.pickable
    if entity.prefab=="blue_mushroom" and (agent.inst.cf.spirit<50 or not plant or not plant.caninteractwith) then return false end
    if (entity.prefab=="cactus" or entity.prefab=="oasis_cactus") and agent.inst.components.health.currenthealth<45 then return false end
    if name=="mushroom" and (entity.prefab=="red_mushroom" or entity.prefab=="green_mushroom") then
        return plant and plant.caninteractwith and plant:CanBePicked()
    end
    if entity.prefab=="lichen" and plant and name=="cutlichen" then return plant:CanBePicked() end
    if plant and pick[entity.prefab]==name then return plant:CanBePicked() end
    local work=entity.components.workable
    if not work or not work:CanBeWorked() then return false end
    return name=="chop" and trees[entity.prefab] and not entity.cf_fuelCrop and not entity:HasTag("burnt") and work:GetWorkAction()==ACTIONS.CHOP
        or name=="birch" and entity.prefab=="deciduoustree" and not entity:HasTag("burnt")
            and (not entity.components.growable or entity.components.growable.stage>=3) and work:GetWorkAction()==ACTIONS.CHOP
        or name=="branches" and (entity.prefab=="twiggytree" or entity.prefab=="marsh_tree") and not entity.cf_fuelCrop
            and not entity:HasTag("burnt") and work:GetWorkAction()==ACTIONS.CHOP
        or name=="seedTree" and entity.prefab=="evergreen" and not entity.cf_fuelCrop and not entity:HasTag("burnt") and work:GetWorkAction()==ACTIONS.CHOP
        or name=="burntTree" and trees[entity.prefab] and entity:HasTag("burnt") and work:GetWorkAction()==ACTIONS.CHOP
        or name=="glacier" and entity.prefab=="rock_ice" and work:GetWorkAction()==ACTIONS.MINE
        or name=="vein" and entity.prefab=="rock2" and work:GetWorkAction()==ACTIONS.MINE
        or name=="saltrock" and entity.prefab=="rock1" and work:GetWorkAction()==ACTIONS.MINE
        or name=="quarry" and mine[entity.prefab] and work:GetWorkAction()==ACTIONS.MINE
end
local function closest(agent,name,fixed)
    local inst=agent.inst
    local pos=inst:GetPosition()
    local best,shortest=nil,math.huge
    local radius=agent.key=="man" and 34 or 30
    if agent.job and (agent.job.emergency or agent.job.attempts>3) then radius=radius+14 end
    if fixed then radius=fixed end
    for _,entity in ipairs(TheSim:FindEntities(pos.x,0,pos.z,radius,nil,omit,{"pickable","_inventoryitem","CHOP_workable","MINE_workable"})) do
        if matches(agent,entity,name) then
            local distance=inst:GetDistanceSqToInst(entity)
            if name=="food" and entity.prefab=="seeds" then distance=distance+160 end
            if name=="chop" and entity.components.growable and entity.components.growable.stage==1 then distance=distance+140 end
            if name=="branches" and entity.prefab=="twiggytree" and entity.components.growable and entity.components.growable.stage==3 then distance=distance*.55 end
            if name=="chop" and entity.prefab=="deciduoustree" and TheWorld.state.isautumn and agent.inst.components.hunger.current<90 then distance=distance*.55 end
            if distance<shortest then best,shortest=entity,distance end
        end
    end
    return best
end

-- Keep locations only for things the party actually passed. A resource may be gone when we get there.
local function survey(agent)
    if (agent.surveyAt or 0)>GetTime() then return end
    agent.surveyAt=GetTime()+2
    Hunt.note(agent)
    Provisions.note(agent)
    Fishing.note(agent)
    Research.survey(agent)
    local group=agent.group
    local pos=agent.inst:GetPosition()
    local home=group.home or pos
    local d=math.sqrt((pos.x-home.x)^2+(pos.z-home.z)^2)
    if d>30 then
        group.sectors=group.sectors or {}
        local key=direction(pos.x-home.x,pos.z-home.z)
        group.sectors[key]=math.max(group.sectors[key] or 0,math.floor(d))
    end
    local map=group.sightings or {}
    group.sightings=map
    -- A mined out or melted glacier leaves no entity to refresh its note.
    -- Forget only the patches now in clear sight, then record live ones.
    local ice=group.areas and group.areas.glacier
    if ice then
        for id,v in pairs(ice) do
            if (v.x-pos.x)^2+(v.z-pos.z)^2<25^2 then ice[id]=nil end
        end
    end
    for _,e in ipairs(TheSim:FindEntities(pos.x,0,pos.z,agent.key=="man" and 43 or 36,nil,omit,{"pickable","_inventoryitem","CHOP_workable","MINE_workable"})) do
        local item=e.prefab
        if mine[item] or item=="tallbirdnest" then
            local p=e:GetPosition()
            local id=math.floor(p.x/42)..","..math.floor(p.z/42)
            group.rocky=group.rocky or {}
            local site=group.rocky[id] or {x=p.x,z=p.z,seen=0}
            site.seen=GetTime()
            if TheWorld.state.iswinter or TheWorld.state.isautumn and TheWorld.state.seasonprogress>.60 then site.checked=GetTime() end
            group.rocky[id]=site
        end
        local kind=pick[item] or (foods[item] and "food") or (mine[item] and "quarry") or (trees[item] and (e:HasTag("burnt") and "burntTree" or "chop"))
            or (item=="rock_ice" and "glacier") or (item=="charcoal" and "charcoal") or (item=="ice" and "ice")
            or ((item=="twigs" or item=="cutgrass" or item=="flint" or item=="rocks" or item=="log" or item=="goldnugget") and item)
        if item=="rock_ice" or item=="cactus" or item=="oasis_cactus" or item=="deciduoustree" then
            group.areas=group.areas or {}
            local area=item=="rock_ice" and "glacier" or item=="deciduoustree" and "birch" or "cactus_meat"
            group.areas[area]=group.areas[area] or {}
            local p=e:GetPosition()
            local id=math.floor(p.x/24)..":"..math.floor(p.z/24)
            local available=matches(agent,e,area=="birch" and "chop" or area)
            local old=group.areas[area][id]
            if not old or available or old.seen<GetTime()-4 then
                group.areas[area][id]={x=p.x,z=p.z,seen=GetTime(),ready=available and GetTime() or GetTime()+(area=="glacier" and 200 or 720),available=available}
            end
        end
        if kind and matches(agent,e,kind) then
            local p=e:GetPosition()
            local id=math.floor(p.x/16)..","..math.floor(p.z/16)
            local entry={x=p.x,z=p.z,time=GetTime()}
            map[kind]=map[kind] or {}
            map[kind][id]=entry
            if item=="rock2" then map.vein=map.vein or {} map.vein[id]=entry end
            if (item=="twiggytree" or item=="marsh_tree") and kind=="chop" then
                map.branches=map.branches or {}
                map.branches[id]=entry
            end
        end
    end
end
local function rememberedPoint(agent,name)
    local map=agent.group.sightings and agent.group.sightings[name]
    if not map then return end
    local best,dist=nil,math.huge
    local pos=agent.inst:GetPosition()
    for id,p in pairs(map) do
        local point=Vector3(p.x,0,p.z)
        local d=pos:DistSq(point)
        if d<25*25 or GetTime()-p.time>(name=="branches" and 4800 or name=="cactus_meat" and 1800 or 960) then map[id]=nil
        elseif d<dist and d<480*480 then dist=d best=point end
    end
    return best
end
local function foodArea(a,area,limit)
    local best,d=nil,math.huge
    local p=a.inst:GetPosition()
    for _,site in pairs(a.group.areas and a.group.areas[area] or {}) do
        local dist=(site.x-p.x)^2+(site.z-p.z)^2
        if dist>28*28 and dist<d and dist<limit*limit and GetTime()>=site.ready and
            (not a.failedPoint or (a.failedPoint.x-site.x)^2+(a.failedPoint.z-site.z)^2>24*24 or (a.avoidUntil or 0)<GetTime()) then
            d=dist best=site
        end
    end
    return best and Vector3(best.x,0,best.z)
end
local function iceTrail(a,p)
    local q,d
    local j,now=a.job,GetTime()
    local cached=j.iceRoute
    if cached then
        local r=(cached.x-p.x)^2+(cached.z-p.z)^2
        local blocked=a.failedPoint and (a.avoidUntil or 0)>now and (cached.x-a.failedPoint.x)^2+(cached.z-a.failedPoint.z)^2<24^2
        if r>31^2 and now<cached.due and not blocked then
            return Vector3(cached.x,0,cached.z)
        end
        j.iceRoute=nil
    end
    for _,site in pairs(a.group.rocky or {}) do
        local r=(site.x-p.x)^2+(site.z-p.z)^2
        if r>32*32 and r<460*460 and (not d or r<d) and (not site.checked or now-site.checked>1500) and (site.retry or 0)<now
            and (not a.failedPoint or (a.avoidUntil or 0)<=now or (site.x-a.failedPoint.x)^2+(site.z-a.failedPoint.z)^2>24^2) then q=site d=r end
    end
    if q then
        q.retry=now+math.max(65,math.sqrt(d)/3+30)
        j.iceRoute={x=q.x,z=q.z,due=q.retry}
        print("[Campfire] ICE_TRAIL",a.key,math.floor(math.sqrt(d)))
        return Vector3(q.x,0,q.z)
    end
end
function Missions.describe(agent,state)
    survey(agent)
    Garden.describe(agent,state)
    if agent.group.shard=="surface" and agent.group.home then require("campfire_nursery").describe(agent,state) end
    state.hunt=Hunt.observe(agent)
    state.pond=Fishing.describe(agent)
    if not agent.job or not agent.job.directed then state.help=Support.offer(agent) end
    Kitchen.describe(agent,state)
    Combat.describe(agent,state)
    Provisions.describe(agent,state)
    Research.describe(agent,state)
    if state.journey then Trail.describe(agent,state.journey,direction) end
    Raid.describe(agent,state)
    local job=agent.job
    if job then
        state.progress=Missions.progress(agent).."，探路"..job.attempts.."段"
        local parent=agent.suspended and agent.suspended.job or job
        if parent.directed then
            local choices={"continue","scout"}
            local function enable(key,condition) if condition then table.insert(choices,key) end end
            local have=Survival.store(agent.group)
            local partner=peer(agent)
            enable("campStock",have and agent.need and (meals[parent.goal] or have.components.container:Has(agent.need,1)))
            enable("takeOffer",agent.offer~=nil)
            enable("askMate",partner and agent.need and (meals[parent.goal] or count(partner,agent.need)>0) and not (partner.job and partner.job.directed))
            enable("craftNow",parent.goal=="boards" and count(agent,"log")>=4)
            enable("waitSupplies",agent.need and (agent.need=="pigskin" or agent.need=="charcoal") and parent.attempts>=3)
            enable("handover",parent.exact and parent.destination~="keep" and Delivery.carried(agent,parent)>0)
            enable("eatFirst",state.life.hunger<85)
            enable("reheat",state.life.temperature<14 and Survival.inspect(agent.group).camp~=nil)
            if meals[parent.goal] then
                enable("trap",state.hunt.ready>0 or state.hunt.free)
                enable("alternate",true)
                enable("saveMeat",true)
                enable("huntFood",state.life.health>=63)
            elseif parent.goal=="raid" then
                enable("kite",true) enable("prepare",true) enable("withdraw",true) enable("clearAdds",true)
            elseif parent.goal=="herd" then
                enable("kite",true) enable("isolate",true) enable("prepare",true) enable("withdraw",true)
            end
            local made,given=teamProgress(agent,parent)
            local upcoming=parent.thenOrder
            state.commitment={upcoming=upcoming and {goal=upcoming.goal,qty=upcoming.qty,destination=upcoming.destination} or nil,joint=parent.joint,teamMade=made,teamGiven=given,goal=parent.goal,target=parent.target,made=Delivery.progress(agent,parent),delivered=parent.delivered,
                missing=agent.need and (material[agent.need] or agent.need) or "",need=agent.deficit or 0,
                method=parent.method,destination=parent.destination,problem=agent.problem or "",held=job.emergency and "正在保命，缓过来后继续原单" or "",
                cheap=parent.cheap,noTrade=parent.noTrade,noMonster=parent.noMonster,choices=choices,offer=agent.offer and agent.offer.key or "",focus=agent.stage or ""}
        end
    end
    local trail,land={},{}
    for _,name in ipairs(directions) do
        local distance=agent.group.sectors and agent.group.sectors[name] or 0
        if distance>0 then table.insert(trail,name..distance) end
    end
    local pos=agent.inst:GetPosition()
    for _,kind in ipairs({"vein","goldnugget","quarry","food","twigs","cutgrass","flint","chop","glacier","charcoal","burntTree","cactus_meat"}) do
        local best,dist=nil,math.huge
        for _,p in pairs(agent.group.sightings and agent.group.sightings[kind] or {}) do
            local d=(p.x-pos.x)^2+(p.z-pos.z)^2
            if d<dist and GetTime()-p.time<800 then best,dist=p,d end
        end
        if best then
            table.insert(land,(kind=="vein" and "金矿" or kind)..direction(best.x-pos.x,best.z-pos.z)..math.floor(math.sqrt(dist)))
        end
    end
    state.trail="从家探过 "..table.concat(trail," ").." 最近方向 "..(agent.bearing or "auto")
    for _,key in ipairs({"glacier","cactus_meat","birch"}) do
        local pt=foodArea(agent,key,600)
        if pt then
            local tag=key=="birch" and "桦树林" or key=="glacier" and "冰矿区" or "仙人掌区"
            table.insert(land,1,tag..direction(pt.x-pos.x,pt.z-pos.z)..math.floor(math.sqrt(pos:DistSq(pt))))
        end
    end
    state.land="曾见 "..table.concat(land," ")
end
local function scout(agent)
    local pos=agent.inst:GetPosition()
    local group=agent.group
    group.visited=group.visited or {}
    local visits=group.visited
    local function cell(p) return math.floor(p.x/34)..","..math.floor(p.z/34) end
    visits[cell(pos)]=GetTime()
    local desired=agent.searchHeading or (agent.key=="lin" and .45 or 3.6)
    local guided=agent.bearing and (agent.untilBearing or 0)>GetTime()
    if guided then desired=headings[agent.bearing] end
    local stale=agent.stalePatch
    if stale and stale.expires>GetTime() and stale.kind==agent.seeking then
        desired=stale.heading
        guided=true
    else stale=nil end
    local scarce=agent.seeking=="vein" or agent.seeking=="glacier" or agent.seeking=="food" or agent.seeking=="quarry" or agent.seeking=="large" or agent.seeking=="protein"
    local reach=Research.labels[agent.job.goal] and 670 or agent.seeking=="glacier" and 445 or scarce and 365 or 175
    if TheWorld.state.iswinter and not Vitals.canLight(agent.inst) and not Vitals.canFire(agent.inst) then
        reach=math.min(reach,math.max(55,agent.inst.cf.torch*1.85+agent.inst.cf.temperature*1.9))
    end
    local friend=peer(agent)
    local best,top=nil,-math.huge
    for k=0,11 do
        local angle=desired+k*PI/6
        local distance=31+((agent.job.attempts+k)%4)*6
        local dx,dz=math.cos(angle),-math.sin(angle)
        local p=pos+Vector3(dx*distance,0,dz*distance)
        if TheWorld.Map:IsPassableAtPoint(p:Get()) then
            local score=math.cos(angle-desired)*(guided and 4 or 2)+math.random()
            if stale then
                local progress=math.sqrt(p:DistSq(stale.origin))-math.sqrt(pos:DistSq(stale.origin))
                score=score+progress*.15
            end
            local seen=visits[cell(p)]
            if seen then score=score-math.max(0,10-(GetTime()-seen)/110) end
            if friend and friend.search and p:DistSq(friend.search.point)<3600 then score=score-6 end
            if group.home then
                local away=math.sqrt(p:DistSq(Vector3(group.home.x,0,group.home.z)))
                local sector=direction(p.x-group.home.x,p.z-group.home.z)
                local explored=group.sectors and group.sectors[sector] or 0
                if away>reach then score=score-(away-reach)/12
                elseif scarce and away>explored+16 then score=score+2.2 end
            end
            for i=1,4 do
                if not TheWorld.Map:IsPassableAtPoint(pos.x+i*dx*distance/5,0,pos.z+i*dz*distance/5) then score=score-9 end
            end
            if score>top then top=score best=p agent.bestAngle=angle end
        end
    end
    if best and top>-14 then
        agent.searchHeading=agent.bestAngle+.10
        if not guided then agent.bearing=direction(best.x-pos.x,best.z-pos.z) end
        visits[cell(best)]=GetTime()
        return best
    end
end
local function move(agent,point)
    local inst=agent.inst
    if inst:GetPosition():DistSq(point)<5 then return true end
    if agent.moving~=point or GetTime()>(agent.nextpath or 0) then
        inst.components.locomotor:GoToPoint(point,nil,true)
        agent.moving=point
        agent.nextpath=GetTime()+1.8
    end
    return false
end
local function seek(agent,name)
    local job=agent.job
    local inst=agent.inst
    local pos=inst:GetPosition()
    agent.seeking=name
    if name=="food" or name=="glacier" or name=="cutgrass" or name=="twigs" or name=="large" or name=="protein" then
        local check=agent.searchArea
        local now=GetTime()
        if not check or check.kind~=name or pos:DistSq(check.origin)>86^2 or now-check.last>12 then
            agent.searchArea={kind=name,origin=pos,started=now,last=now}
        elseif now-check.started>42 then
            local heading=(agent.searchHeading or 0)+(agent.key=="lin" and 1.48 or -1.48)
            agent.stalePatch={kind=name,origin=check.origin,heading=heading,expires=now+42}
            agent.search=nil agent.searchArea=nil agent.stop(agent)
            require("campfire_navigation").reset(agent)
            agent.reviewAt=math.min(agent.reviewAt or math.huge,now+1)
            agent.problem="在这里绕了两圈都没找到，换一片找"
            print("[Campfire] CHANGE_AREA",agent.key,name)
        else check.last=now end
    end
    if job.directed and job.attempts>=3 then
        agent.problem="还没找到"..(material[name] or ({vein="金矿",quarry="矿石",chop="树木",glacier="冰矿",burntTree="已烧焦的树"})[name] or "目标")
        if not agent.lastProblem or GetTime()-agent.lastProblem>60 then
            agent.lastProblem=GetTime()
            agent.event=agent.problem
            agent.reviewAt=GetTime()+.1
        end
    end
    if agent.search and (agent.search.name~=name or GetTime()>agent.search.untiltime or pos:DistSq(agent.search.point)<6) then
        if agent.search.name==name and pos:DistSq(agent.search.point)>30*30 then
            agent.failedPoint=agent.search.point
            agent.avoidUntil=GetTime()+70
        end
        agent.search=nil
        agent.stop(agent)
    end
    if not agent.search then
        job.attempts=job.attempts+1
        local limit=(job.directed or job.emergency) and 32 or Survival.project[job.goal] and 31 or 12
        if job.attempts>limit then
            if not job.directed and not job.emergency and not Research.labels[job.goal] and job.goal~="raid" then
                Survival.failed(agent,job.goal)
                return complete(agent,"缺"..(material[name] or ({vein="金矿",quarry="石矿",chop="树木"})[name] or labels[job.goal]).."，这趟没找到")
            end
            if job.attempts==limit+1 then
                agent.result="还缺"..(material[name] or (name=="quarry" and "矿石" or name=="vein" and "金矿" or name=="burntTree" and "木炭" or "树木")).."，暂时没找到"
                agent.event=agent.result
                agent.notice=agent.result
            end
            if job.attempts%4==1 then
                agent.retry=GetTime()+12
                return
            end
        end
        local destination=rememberedPoint(agent,name)
        if not destination and name=="twigs" and (count(agent,"axe")>0 or Vitals.canmake(inst,"axe")) then
            destination=rememberedPoint(agent,"branches")
        end
        if not destination and name=="glacier" then destination=foodArea(agent,"glacier",480) or iceTrail(agent,pos) end
        if not destination and name=="food" and not job.directed and (TheWorld.state.iswinter or inst.components.hunger.current<45) then
            destination=rememberedPoint(agent,"cactus_meat") or foodArea(agent,"cactus_meat",365)
        end
        if destination and agent.failedPoint and agent.failedPoint:DistSq(destination)<22*22 and (agent.avoidUntil or 0)>GetTime() then destination=nil end
        if destination and agent.stalePatch and agent.stalePatch.kind==name and agent.stalePatch.expires>GetTime() and
           agent.stalePatch.origin:DistSq(destination)<110^2 then destination=nil end
        local memoryName=({quarry="mine",vein="gold",chop="wood",food="food",flint="flint",twigs="twigs",cutgrass="grass"})[name]
        local remembered=memoryName and agent.landmarks[agent.group.shard..memoryName]
        if not destination and remembered and job.attempts==1 then
            local known=Vector3(remembered.x,0,remembered.z)
            if pos:DistSq(known)>100 and pos:DistSq(known)<10000 then destination=known end
        end
        if not destination then destination=Trail.destination(agent,name) end
        if not destination then destination=scout(agent) end
        if not destination then
            local origin=job.origin
            local heading=(agent.key=="lin" and .43 or 3.57)+job.attempts*.79+math.floor(job.attempts/8)*1.87
            local radius=math.min((job.directed or job.emergency) and 130 or 92,20+math.floor((job.attempts-1)/6)*22)
            local center=Vector3(origin.x,0,origin.z)
            local offset=FindWalkableOffset(center,heading,radius,12,true,true)
            if offset and pos:DistSq(center+offset)>36 then destination=center+offset
            else
                local step=FindWalkableOffset(pos,heading,13,12,true,true)
                if step then destination=pos+step end
            end
        end
        if not destination then agent.retry=GetTime()+2 return end
        local long=agent.group.shard=="caves" or name=="glacier"
        agent.search={name=name,point=destination,untiltime=GetTime()+math.min(long and 190 or 55,5+math.sqrt(pos:DistSq(destination))/(long and 3.9 or 5))}
    end
    if pos:DistSq(agent.search.point)>24*24 then
        local nav=require("campfire_navigation")
        local nextPoint=Trail.travel(agent,agent.search.point)
        if agent.caveRoute and agent.caveRoute.goal==agent.search.point then
            agent.search.untiltime=math.max(agent.search.untiltime,agent.caveRoute.due)
        end
        nav.steer(agent,nav.home(agent,nextPoint))
    else move(agent,agent.search.point) end
end
-- A grass gecko is not a pickable plant. Approach slowly and let its
-- own brain decide whether to flee. Only collect the actual dropped tail.
local function forageTail(a,ordinary)
    local i,now=a.inst,GetTime()
    if a.duel or a.prey or a.hazard or a.caution or a.drops or i:GetCurrentPlatform() or
        i.cf.temperature<6 or i.cf.temperature>61 or Vitals.dark(i) then return false end
    local watching=a.grazing
    if not watching then
        if ordinary and i:IsNear(ordinary,9) or (a.geckoAfter or 0)>now then return false end
        local animal=FindEntity(i,ordinary and 11 or 23,function(e)
            return e.prefab=="grassgekko" and e.hasTail and not e:HasTag("playerbuilt") and
                not (e.components.sleeper and e.components.sleeper:IsAsleep()) and
                not (e.components.health and e.components.health:IsDead()) and not e:HasTag("frozen") and
                not (e.components.follower and e.components.follower:GetLeader()) and
                (not a.blocked[e.GUID] or a.blocked[e.GUID]<now)
        end,{"grassgekko"},{"INLIMBO","burning","FX"})
        if not animal then a.geckoAfter=now+2.4 return false end
        local p=animal:GetPosition()
        if #TheSim:FindEntities(p.x,0,p.z,7,nil,{"INLIMBO","FX"},{"wall","fence","structure","playerbuilt"})>0 then
            a.geckoAfter=now+3
            return false
        end
        watching={animal=animal,untiltime=now+7,job=a.job}
        a.grazing=watching
    end
    local animal=watching.animal
    if not valid(animal) or not animal.hasTail or now>watching.untiltime or a.job~=watching.job then
        if valid(animal) then
            if not animal.hasTail then print("[Campfire] GECKO_SHED",a.key,animal.GUID) end
            a.blocked[animal.GUID]=now+45
        end
        a.stop(a)
        a.grazing=nil a.geckoAfter=now+1.2
        return false
    end
    require("campfire_activity").activate(animal)
    a.stage="靠近草蜥蜴，等它甩下草尾巴"
    if i:IsNear(animal,6.2) then
        a.stop(a)
        if not i:HasTag("scarytoprey") then
            i:AddTag("scarytoprey")
            i:DoTaskInTime(1.25,function(who) who:RemoveTag("scarytoprey") end)
        end
    else a.approach(a,animal,5.3) end
    return true
end
local function acquire(agent,name)
    if valid(agent.target) and agent.target.prefab=="tumbleweed" and
        (name=="twigs" or name=="cutgrass" or name=="seeds" or name=="flint") then
        if agent.target.components.pickable and agent.target.components.pickable:CanBePicked() then
            return Research.pick(agent,agent.target)
        end
    end
    if not matches(agent,agent.target,name) then
        if agent.target then agent.stop(agent) end
        if agent.scanAt and GetTime()<agent.scanAt and agent.scanned==name then return end
        agent.scanAt=GetTime()+.8
        agent.scanned=name
        local target=closest(agent,name)
        if name=="cutgrass" and forageTail(agent,target) then return end
        if name=="twigs" and not target and (count(agent,"axe")>0 or Vitals.canmake(agent.inst,"axe")) then
            local source=closest(agent,"branches")
            if source then
                if count(agent,"axe")==0 then
                    if Vitals.make(agent.inst,"axe") then
                        print("[Campfire] MADE",agent.key,"axe")
                        agent.inst.sg:GoToState("build")
                    end
                    return
                end
                setstage(agent,source.prefab=="twiggytree" and "砍多枝树取树枝" or "砍沼泽树取树枝")
                print("[Campfire] BRANCH_SOURCE",agent.key,source.prefab)
                return acquire(agent,"branches")
            end
        end
        if name=="food" and not target and not agent.job.directed and (TheWorld.state.iswinter or agent.inst.components.hunger.current<60) and
            not Vitals.mustCook(agent.inst) and closest(agent,"cactus_meat") then
            return acquire(agent,"cactus_meat")
        end
        if not target and (name=="twigs" or name=="cutgrass" or name=="seeds" or name=="flint") then
            local weed=Research.nearest(agent,{"weed"})
            if weed and agent.inst:IsNear(weed,20) then
                setstage(agent,"翻找路边的风滚草")
                Research.pick(agent,weed)
                return
            end
        end
        if not target then return seek(agent,name) end
        agent.search=nil
        agent.stop(agent)
        agent.target=target
        agent.claims[target]=agent
        agent.originDistance=math.huge
        agent.lastProgress=GetTime()
    end
    local target=agent.target
    local distance=agent.inst:GetDistanceSqToInst(target)
    if distance+1<agent.originDistance then
        agent.lastProgress=GetTime()
        agent.originDistance=distance
    elseif GetTime()>agent.lastProgress+6 then
        agent.blocked[target.GUID]=GetTime()+50
        agent.stop(agent)
        return
    end
    if name=="chop" or name=="birch" or name=="branches" or name=="seedTree" or name=="burntTree" or name=="quarry" or name=="saltrock" or name=="vein" or name=="glacier" then
        agent.action=(name=="chop" or name=="birch" or name=="branches" or name=="burntTree" or name=="seedTree") and "wood" or "mine"
        agent.deadline=GetTime()+16
        return
    end
    if not agent.approach(agent,target,1.7) then return end
    local before=count(agent,name)
    local inst=agent.inst
    inst:FacePoint(target.Transform:GetWorldPosition())
    local success
    if target.components.pickable then
        success=agent.harvest(agent)
    else
        success=ACTIONS.PICKUP.fn(BufferedAction(inst,target,ACTIONS.PICKUP))
    end
    if not success then agent.blocked[target.GUID]=GetTime()+35 end
    agent.stop(agent)
    if success then
        inst.sg:GoToState("harvest")
        agent.problem=nil
        agent.job.attempts=0
        agent.noProgress=GetTime()
        local got=count(agent,name)-before
        if got>0 and name=="goldnugget" and agent.job.oreOrder then
            agent.job.oreOrder.found=agent.job.oreOrder.found+got
        end
        if got>0 and inst:IsNear(agent.owner,12) and name~="food" then agent.lastPickup={item=name,amount=got,at=GetTime()} end
        print("[Campfire] GOT",agent.key,name,count(agent,name)-before)
    end
end
-- A short detour for the last piece of a torch or fire must not replace
-- the active order. Use the same claim/pickup and tool rules as normal work.
function Missions.nearFuel(a,k,radius)
    if not a.job or a.drops or a.lootSpot or a.request or a.group.passage or a.bell or a.prey or a.duel or a.fishing then return false end
    local nav=require("campfire_navigation")
    local i=a.inst
    local e=closest(a,k,radius)
    if not e then
        local weed=Research.nearest(a,{"weed"})
        if weed and i:IsNear(weed,math.min(15,radius)) and weed.components.pickable and weed.components.pickable:CanBePicked() and
            (not a.claims[weed] or a.claims[weed]==a) and not (a.blocked[weed.GUID] and a.blocked[weed.GUID]>GetTime()) then e=weed end
    end
    if not e or nav.obstructed(a,e:GetPosition()) or not Vitals.canStack(i,k) and not Vitals.makeRoom(i,1) then return false end
    if a.target~=e then
        a.stop(a)
        a.search=nil a.way=nil
        a.target=e a.claims[e]=a
        a.originDistance=math.huge a.lastProgress=GetTime()
        a.action="mission"
        print("[Campfire] FIELD_FUEL",a.key,k,e.prefab,math.floor(math.sqrt(i:GetDistanceSqToInst(e))))
    end
    a.deadline=GetTime()+15
    a.stage=k=="cutgrass" and "在附近补草生火" or "在附近找树枝做火把"
    acquire(a,k)
    return true
end
local function ingredient(agent,name,amount)
    local friend=peer(agent)
    local label=material[name] or name
    local need=amount-count(agent,name)
    if need<=0 then return true end
    setstage(agent,"找"..label)
    local supply=friend and count(friend,name) or 0
    if name=="twigs" or name=="cutgrass" then supply=math.max(0,supply-2) end
    if friend and friend.job and (friend.job.goal==agent.job.goal or friend.job.directed) then
        supply=math.max(0,supply-amount)
    end
    if friend and friend.job and friend.job.recipient==agent.key then supply=0 end
    if not closest(agent,name) and supply>0 and name~="food" and (agent.job.directed or supply>need+1)
        and not (agent.waitfor and agent.waitfor>GetTime()) then
        if friend.job and (friend.job.goal=="wood" or friend.job.goal=="mine") and name=="flint" and not friend.job.directed then supply=math.max(0,supply-1) end
        if supply>0 and not friend.paused and agent.inst:IsNear(friend.inst,16) and (friend.waitfor or 0)<GetTime() and
           not (friend.job and friend.job.directed and not agent.job.directed) then
            setstage(agent,"接"..label)
            if agent.approach(agent,friend.inst,1.9) then
                transfer(friend,agent,name,math.min(need,supply))
                agent.stop(agent)
            elseif not friend.job or not friend.job.directed or agent.job.directed and agent.key=="lin" then
                if agent.inst:IsNear(friend.inst,5) then friend.waitfor=GetTime()+1.4 end
            end
            return false
        end
    end
    acquire(agent,name)
    return false
end
local fromCamp
local function tool(agent,name)
    local making=agent.job.goal==name and agent.job.makeNew
    if count(agent,name)>(making and agent.job.initial or 0) then return true end
    if not making and fromCamp and fromCamp(agent,name,1) then return false end
    local friend=peer(agent)
    if not making and friend and friend.job and friend.job.goal==name and friend.job.recipient==agent.key and not friend.paused then
        agent.stop(agent)
        setstage(agent,"等"..material[name])
        return false
    end
    local amount=name=="axe" and 1 or 2
    if not ingredient(agent,"twigs",amount) then return false end
    if not ingredient(agent,"flint",amount) then return false end
    local crafted=Vitals.make(agent.inst,name)
    if not crafted then agent.retry=GetTime()+3 return false end
    agent.inst.sg:GoToState("build")
    setstage(agent,"制"..material[name])
    agent.event="已做好"..material[name]
    if making then agent.fresh=crafted end
    agent.result=agent.event
    agent.job.attempts=0
    agent.stop(agent)
    print("[Campfire] MADE",agent.key,name)
    return false
end
local function resource(agent,name,amount)
    if count(agent,name)>=amount then return true end
    if name=="charcoal" or name=="ice" then
        if closest(agent,name) then acquire(agent,name) return false end
        if name=="charcoal" and not closest(agent,"burntTree") and agent.job.method~="waitSupplies"
            and Coal.step(agent,amount,{tool=tool,ingredient=ingredient,closest=closest,acquire=acquire,resource=resource}) then return false end
        if not tool(agent,name=="ice" and "pickaxe" or "axe") then return false end
        setstage(agent,name=="ice" and "挖冰" or "找烧焦的树")
        acquire(agent,name=="ice" and "glacier" or "burntTree")
        return false
    end
    if name=="log" or name=="rocks" or name=="goldnugget" or name=="nitre" then
        if closest(agent,name) then acquire(agent,name) return false end
        local wood=name=="log"
        if not tool(agent,wood and "axe" or "pickaxe") then return false end
        setstage(agent,wood and "砍树" or name=="goldnugget" and "找金矿" or "挖矿")
        acquire(agent,wood and "chop" or name=="goldnugget" and "vein" or name=="nitre" and "saltrock" or "quarry")
        return false
    end
    return ingredient(agent,name,amount)
end

fromCamp=function(agent,name,amount)
    local chest=Survival.stock(agent.group,name)
    if not chest or not agent.inst:IsNear(chest,32) and not (agent.job and (agent.job.method=="campStock" or agent.job.goal=="food" and not agent.job.directed)) then return false end
    local box,inv=chest.components.container,agent.inst.components.inventory
    local stack=box:FindItem(function(v) return v.prefab==name end)
    if name=="armorwood" or name=="spear" or name=="lantern" or name=="torch" or name=="footballhat" or name=="heatrock" then
        local best=-1
        for _,item in pairs(box.slots) do
            if item.prefab==name then
                local c=item.components
                local rank=c.armor and c.armor:GetPercent() or c.finiteuses and c.finiteuses:GetUses() or c.fueled and c.fueled:GetPercent() or 0
                if rank>best then best=rank stack=item end
            end
        end
    end
    if not stack or inv:CanAcceptCount(stack,1)<1 then return false end
    setstage(agent,"取"..(material[name] or Vitals.label(name)))
    if agent.target then agent.stop(agent) end
    if not agent.approach(agent,chest,2.2) then return true end
    local n=math.min(amount-count(agent,name),inv:CanAcceptCount(stack,amount),stack.components.stackable and stack.components.stackable:StackSize() or 1)
    if n<=0 then return false end
    local piece=stack.components.stackable and n<stack.components.stackable:StackSize() and stack.components.stackable:Get(n) or box:RemoveItem(stack,true)
    if piece then
        inv:GiveItem(piece,nil,agent.inst:GetPosition())
        agent.stop(agent)
        agent.inst.sg:GoToState("harvest")
        agent.justTaken=agent.justTaken or {}
        agent.justTaken[name]=GetTime()+38
        local parent=agent.suspended and agent.suspended.job or agent.job
        if name=="goldnugget" and parent and parent.oreOrder then parent.oreOrder.stored=parent.oreOrder.stored+n end
        print("[Campfire] WITHDRAW",agent.key,name,n)
    end
    return true
end
local function getFuel(agent)
    if Vitals.find(agent.inst,"log") then return true end
    if fromCamp(agent,"log",3) then return false end
    return resource(agent,"log",2)
end
local ops
local materialOrder={"charcoal","nitre","goldnugget","rocks","log","cutgrass","twigs","flint","pigskin","cutreeds","seeds"}
local function canContinueFull(agent,action,kind)
    local inst=agent.inst
    if not kind or not AllRecipes[kind] then return false end
    local cost=Survival.cost(inst,kind)
    if cost.pickaxe and not Vitals.find(inst,"pickaxe") then return false end
    -- Match the *next* collection action. Gathering into an existing
    -- stack does not need a slot, but making a missing tool usually does.
    for _,k in ipairs(materialOrder) do
        if cost[k] and Vitals.count(inst,k)<cost[k] then
            if not Vitals.canStack(inst,k) then return false end
            local toolKey=(k=="log" or k=="charcoal") and "axe" or
                (k=="rocks" or k=="goldnugget" or k=="nitre") and "pickaxe"
            return not toolKey or Vitals.find(inst,toolKey) or closest(agent,k) or Survival.stock(agent.group,k)
        end
    end
    if Craft.onGround(action) or Craft.possible(inst,action) then return true end
    -- The walk home may be necessary to unlock a tool. Do not bypass
    -- the recipe/space checks at the station.
    for k,n in pairs(cost) do if n>0 and Vitals.count(inst,k)==n then return true end end
    return false
end
local function supplyRecipe(agent,kind)
    local cost=Survival.cost(agent.inst,kind)
    if kind=="trap" and agent.group.journey and agent.group.journey.active and agent.job and
        not agent.job.directed and (TheWorld.state.iswinter or TheWorld.state.isautumn and
            (TheWorld.state.remainingdaysinseason or 20)<=8) then
        -- Retain a real torch's ingredients while stocking the next trap.
        -- Any fuel already in the hand or pocket also counts.
        local i=agent.inst
        local reserve=i.cf.torch+Vitals.reserveSeconds(i)
        if reserve<95 and i.components.hunger.current>34 then
            cost.cutgrass=(cost.cutgrass or 0)+2
            cost.twigs=(cost.twigs or 0)+2
        end
    end
    if cost.pickaxe and not Vitals.find(agent.inst,"pickaxe") then
        if not ingredient(agent,"twigs",2) or not ingredient(agent,"flint",2) then return false end
        if Vitals.make(agent.inst,"pickaxe") then agent.inst.sg:GoToState("build") end
        return false
    end
    -- Mining for gold also yields rocks. Count those before opening ordinary boulders.
    for _,key in ipairs(materialOrder) do
        if cost[key] and count(agent,key)<cost[key] then
            if fromCamp(agent,key,cost[key]) then return false end
            if key=="pigskin" and not closest(agent,key) then
                local owner=agent.owner:GetPosition()
                local home=agent.group.home
                for _,p in ipairs({owner,home}) do
                    for _,item in ipairs(TheSim:FindEntities(p.x,0,p.z,10,{"_inventoryitem"},omit)) do
                        if matches(agent,item,key) then
                            agent.offer={key=key,x=p.x,z=p.z,untiltime=GetTime()+80}
                            agent.retry=nil
                            return false
                        end
                    end
                end
            end
            local friend=peer(agent)
            if (key=="goldnugget" or agent.job.method=="askMate") and friend and not friend.paused and agent.inst:IsNear(friend.inst,agent.job.method=="askMate" and 85 or 8)
                and not (friend.job and (friend.job.directed or Survival.project[friend.job.goal])) and count(friend,key)>0 then
                if agent.inst:IsNear(friend.inst,5) then friend.waitfor=GetTime()+1 end
                if agent.approach(agent,friend.inst,2) then
                    transfer(friend,agent,key,math.min(count(friend,key),cost[key]-count(agent,key)))
                    agent.stop(agent)
                end
                return false
            end
            agent.need=key
            agent.deficit=cost[key]-count(agent,key)
            if key=="pigskin" and not closest(agent,key) then
                agent.problem="缺"..agent.deficit.."张猪皮，玩家可以直接给我或丢在地上"
                if agent.job.method~="waitSupplies" and Research.hasEffigy(agent) then
                    agent.problem="缺"..agent.deficit.."张猪皮，去找见过的野外猪头"
                    return Research.obtain(agent,"pigskin",cost[key],ops)
                end
                if not agent.pigAlert or agent.pigAlert>agent.deficit then
                    agent.pigAlert=agent.deficit
                    agent.notice="猪皮还差"..agent.deficit.."张，丢你脚边就行。"
                    agent.event=agent.problem
                    agent.reviewAt=GetTime()+3
                end
            end
            if not resource(agent,key,cost[key]) then return false end
        end
    end
    agent.need=nil agent.deficit=nil
    return true
end

local function equipment(agent,kind)
    local inst=agent.inst
    local item=Craft.products[kind]
    if not item then return false end
    if not Survival.project[kind] and kind~="boards" then
        if kind=="armor" and inst.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY) then return true end
        if kind~="armor" and Vitals.find(inst,item) then return true end
    end
    if not supplyRecipe(agent,item) then return false end
    if not agent.job then return false end
    if Survival.project[kind] or Survival.tech[kind] and not inst.cf.learned[item] then
        if not Survival.arrive(agent,kind) then return false end
    end
    if agent.target then agent.stop(agent) end
    setstage(agent,"制作"..(Survival.label[kind] or labels[kind] or item))
    if not Craft.onGround(kind) and not Craft.possible(inst,kind) and not Vitals.makeRoom(inst,1) then agent.problem="需要腾出背包位置" return false end
    return Craft.execute(agent,kind,true)
end

local function tech(agent,tier)
    local have=Survival.inspect(agent.group)
    local kind=not have.lab and not have.science and "science" or tier==2 and not have.lab and "lab" or nil
    if not kind then return true end
    if not agent.group.home then Survival.establish(agent.group) end
    local other=peer(agent)
    local builder=agent.group["builder_"..kind]
    if other and not other.paused and (Survival.goal(other)==kind or builder and builder.key==other.key and
        builder.untiltime>GetTime() and other.job and not other.job.emergency) then
        if not agent.techWait then agent.techWait=GetTime() end
        if GetTime()-agent.techWait<35 then
            if agent.job.goal=="boards" and (count(agent,"log")<8 or count(agent,"axe")==0) then
                resource(agent,"log",8)
                return false
            end
            setstage(agent,"等队友的"..Survival.label[kind])
            return false
        end
    end
    agent.group["builder_"..kind]={key=agent.key,untiltime=GetTime()+15}
    if equipment(agent,kind) then
        agent.group["builder_"..kind]=nil
        agent.group.campScan=nil
        agent.techWait=nil
        agent.reviewAt=GetTime()+2
        agent.event="实际建好了"..Survival.label[kind].."，接着完成委托"
    end
    return false
end

local function collectOffer(agent)
    local o=agent.offer
    if not o then return false end
    if GetTime()>o.untiltime then agent.offer=nil return false end
    local inst=agent.inst
    local point=Vector3(o.x,0,o.z)
    local e
    for _,target in ipairs(TheSim:FindEntities(o.x,0,o.z,11,{"_inventoryitem"},omit)) do
        if matches(agent,target,o.key) then e=target break end
    end
    if not e then agent.offer=nil return false end
    local name=material[o.key] or o.key
    setstage(agent,"去接"..name)
    if agent.target and agent.target~=e then agent.stop(agent) end
    if not inst:IsNear(e,1.75) then
        if inst:GetPosition():DistSq(point)>900 then
            require("campfire_navigation").steer(agent,require("campfire_navigation").home(agent,point))
        else agent.approach(agent,e,1.75) end
        return true
    end
    if not Vitals.makeRoom(inst,1) and inst.components.inventory:CanAcceptCount(e,1)<1 then
        agent.problem="给我的材料装不下了"
        agent.offer=nil
        return false
    end
    local before=count(agent,o.key)
    local picked=ACTIONS.PICKUP.fn(BufferedAction(inst,e,ACTIONS.PICKUP))
    agent.stop(agent)
    local got=count(agent,o.key)-before
    if picked and got>0 then
        agent.lastPickup={item=o.key,amount=got,at=GetTime()}
        agent.result="接到了"..got.."份"..name
        agent.event=agent.result
        agent.milestone="trade"
        agent.problem=nil
        agent.need=nil
        agent.deficit=nil
        agent.job.attempts=0
        agent.reviewAt=GetTime()+1
        inst.sg:GoToState("harvest")
        print("[Campfire] OFFER",agent.key,o.key,got)
    end
    agent.offer=nil
    return true
end

local function boards(agent)
    local inst,job=agent.inst,agent.job
    if not inst.cf.learned.boards and not tech(agent,1) then return end
    local needed=AllRecipes.boards.ingredients[1].amount
    local old=count(agent,"boards")
    if count(agent,"log")<needed then
        agent.need="log" agent.deficit=needed-count(agent,"log")
        if fromCamp(agent,"log",needed) then return end
        resource(agent,"log",needed)
        return
    end
    if equipment(agent,"boards") then
        local produced=count(agent,"boards")-old
        if produced<=0 then agent.problem="木板未进包，先整理物品" return end
        job.produced=job.produced+produced
        job.done=Delivery.progress(agent,job)
        agent.need=nil agent.deficit=nil agent.problem=nil
        agent.result="已合成木板"..job.done.."/"..job.target
        agent.stage=agent.result
        agent.noProgress=GetTime()
        print("[Campfire] BATCH",agent.key,"boards",job.done,job.target)
    end
end

ops={go=require("campfire_passage").request,tool=tool,seek=seek,area=foodArea,tech=tech,equipment=equipment,transfer=transfer,closest=closest,acquire=acquire,fromCamp=fromCamp,supply=supplyRecipe,resource=resource,food=function(a)
    if closest(a,"spidergland") then acquire(a,"spidergland") else acquire(a,"food") end
end}
function ops.growPumpkin(a)
    if not tech(a,1) then return end
    local j=a.job
    if (j.cropCheck or 0)>GetTime() then a.stage="等自家菜地里的南瓜" return end
    a.need="pumpkin" a.deficit=1
    Garden.step(a,function(tool)
        if not supplyRecipe(a,Craft.products[tool]) or not a.job or not Survival.arrive(a,tool) then return end
        if Craft.possible(a.inst,tool) then Craft.execute(a,tool,true) end
    end,function(k)
        if not fromCamp(a,"pumpkin_seeds",1) then acquire(a,k) end
    end,function(_,message)
        j.sown=nil j.harvested=nil j.tended=nil
        j.cropCheck=GetTime()+38
        a.problem="要一个南瓜做稻草人，得等菜地长好"
        a.reviewAt=math.min(a.reviewAt or math.huge,GetTime()+2)
        if not j.cropNoted then j.cropNoted=true print("[Campfire] CANARY_CROP",a.key,message) end
    end)
end
local function pantry(a,m)
    local best
    for _,box in ipairs(Survival.stores(a.group,true)) do
        if box then
            for _,item in pairs(box.components.container.slots) do
                local key=item.prefab
                if Survival.available(box,key)>0 and Menu.accept(m,key) and (not best or Menu.info[key].cost<Menu.info[best].cost) then best=key end
            end
        end
    end
    return best and fromCamp(a,best,count(a,best)+math.max(1,m.amount))
end
local function mealIngredient(a,m)
    local j=a.job
    local inst=a.inst
    local name=m.need
    local explicit=meals[j.goal] or j.kitDish
    if not explicit and m.t.meat==0 then
        Survival.failed(a,"stew")
        return complete(a,"还差肉，得先看看陷阱")
    end
    a.need=name
    a.deficit=m.amount
    if not m.byRoad and j.method=="campStock" and pantry(a,m) then return true end
    local p=inst:GetPosition()
    local best,score
    for _,e in ipairs(TheSim:FindEntities(p.x,0,p.z,m.byRoad and 12 or 32,nil,omit,{"_inventoryitem","pickable"})) do
        local key=e.prefab
        if pick[e.prefab]=="food" and e.components.pickable then key=e.components.pickable.product end
        if Menu.accept(m,key) and matches(a,e,pick[e.prefab] or key) then
            local d=Menu.info[key]
            local cost=d.cost+math.sqrt(inst:GetDistanceSqToInst(e))*.32
            if (j.method=="saveMeat" or j.cheap) and d.meat==1 and d.monster==0 then cost=cost+14 end
            if not score or cost<score then best,score=e,cost end
        end
    end
    if best then
        if a.target~=best then
            a.stop(a)
            a.target=best a.claims[best]=a
            a.lastProgress=GetTime() a.originDistance=math.huge
        end
        setstage(a,"去拿"..(material[best.prefab] or m.label))
        local old=count(a,best.prefab)
        local before=best.prefab
        acquire(a,pick[best.prefab] or before)
        if m.byRoad and not a.target then
            print(j.goal=="soup" and "[Campfire] SOUP_SIDE" or "[Campfire] FISH_SIDE",a.key,before,m.t.fill)
            j.prepSide=nil
        end
        if m.near and not m.byRoad and (not valid(best) or count(a,before)>old or not a.target) then j.extraTries=(j.extraTries or 0)+1 end
        return true
    end
    if m.byRoad then return false end
    if pantry(a,m) then return true end
    if m.near then return false end
    local buddy=peer(a)
    if buddy and inst:IsNear(buddy.inst,j.method=="askMate" and 90 or 12) and not buddy.paused and
        not (buddy.job and (buddy.job.directed or buddy.job.goal=="stew")) and not buddy.inst.cf_cookingOrder then
        for _,item in pairs(buddy.inst.components.inventory.itemslots) do
            local key=item.prefab
            if Menu.accept(m,key) and (not Vitals.edible(item) or count(buddy,"food")>3) then
                setstage(a,"和队友凑"..material[key])
                if inst:IsNear(buddy.inst,5) then buddy.waitfor=GetTime()+1.2 end
                if a.approach(a,buddy.inst,1.9) then
                    transfer(buddy,a,key,math.min(m.amount,count(buddy,key)))
                    a.stop(a)
                end
                return
            end
        end
    end
    if name=="ice" or name=="filler" and TheWorld.state.iswinter and Menu.accept(m,"ice") and closest(a,"glacier") then
        return resource(a,"ice",m.amount+count(a,"ice"))
    end
    if name=="nut" then
        if not tool(a,"axe") then return end
        setstage(a,"找成熟的桦树取桦栗果")
        if not closest(a,"birch") then
            local p=foodArea(a,"birch",400)
            if p then return require("campfire_navigation").steer(a,require("campfire_navigation").home(a,p)) end
        end
        return acquire(a,"birch")
    end
    if name=="fruitfill" and closest(a,"glacier") then return resource(a,"ice",count(a,"ice")+1) end
    if name=="berry" or name=="fruitfill" or name=="vegetable" then
        setstage(a,"找"..m.label)
        return seek(a,"food")
    end
    if name=="egg" then
        return Birds.egg(a,ops,Research,mealIngredient)
    end
    if name=="fish" then return Fishing.step(a,ops,Research,false) end
    if name=="stick" then return resource(a,"twigs",1) end
    if (name=="anyMeat" or name=="small" or name=="protein") and
        Fishing.step(a,ops,Research,true) then return end
    if name=="filler" then
        if j.goal=="stew" and TheWorld.state.iswinter and Menu.accept(m,"ice") then return resource(a,"ice",count(a,"ice")+m.amount) end
        setstage(a,"找能入锅的配料")
        return seek(a,"food")
    end
    local hunting=Hunt.observe(a)
    if name=="large" and explicit and not a.prey and not a.lootSpot and
        (not Vitals.find(inst,"spear") or not inst.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY)) then
        if not Combat.prepare(a,ops,false) then return end
    end
    if j.method=="huntFood" and Combat.findFood(a,m,ops) then return end
    if name~="large" and (j.place or j.checked or Vitals.find(inst,"rabbit") or Hunt.ready(a) or
        (hunting.free and hunting.traps<10 and j.method~="huntFood")) then
        return Hunt.step(a,supplyRecipe,function(agent,result)
            agent.result=result agent.job.place=nil agent.job.checked=nil agent.huntHole=nil agent.huntDeadline=nil
            agent.stop(agent)
            agent.reviewAt=GetTime()+2
        end)
    end
    if j.method~="huntFood" and Combat.findFood(a,m,ops) then return end
    if name=="large" and Hunt.tracks(a,ops,false) then return end
    if name=="large" and not j.noMonster and m.t.monster==0 and m.t.full>=1 and explicit then
        if Research.webFood(a,ops) then return end
    end
    if name=="large" and a.group.land and a.group.land.largegame then
        local nearest=Research.nearest(a,{"largegame"})
        if not nearest and next(a.group.land.largegame) then
            Research.route(a,{"largegame"},"野外猎物",ops)
            return
        elseif nearest and not a.prey then
            -- A sighting may be a guarded nest or a herd. Do not keep
            -- returning to it from the next patch of ground.
            a.blocked[nearest.GUID]=GetTime()+120
            a.knownAfter=0
            a.way=nil
        end
    end
    if not a.lastMeat or GetTime()-a.lastMeat>75 then
        a.problem="还缺"..m.label.."，在找合适的猎物"
        a.event=a.problem
        a.lastMeat=GetTime()
        a.reviewAt=GetTime()+1
    end
    setstage(a,"找"..m.label)
    return seek(a,name)
end
-- A nearby filler can stretch a catch across two meals. Reuse the
-- same ingredient search as a commissioned dish, never start a new order.
function ops.sideDish(a,m)
    return mealIngredient(a,{t=m.t,need="filler",label="给鱼配菜",amount=1,near=true,byRoad=true,view=m.view})
end
function ops.prepareFood(a,dish)
    local j=a.job
    j.kitDish=dish
    a.inst.cf_cookingOrder=true
    if dish=="trailmix" and count(a,"ice")==0 and closest(a,"ice") then
        setstage(a,"捡冰，留桦栗果给下一锅")
        return acquire(a,"ice")
    end
    Kitchen.step(a,function(m) return mealIngredient(a,m) end,function(actor,result,gained,key)
        j.kitDish=nil
        actor.inst.cf_cookingOrder=nil
        actor.result=result
        if gained and gained>0 then
            actor.need=nil actor.deficit=nil actor.problem=nil
            actor.noProgress=GetTime()
            print(j.goal=="raid" and "[Campfire] RAID_MEAL" or "[Campfire] FIELD_FOOD",actor.key,key,gained)
        else actor.retry=GetTime()+2 end
    end,function()
        if not tech(a,1) then return end
        equipment(a,"pot")
    end)
end
function Missions.packTravel(a)
    if not a.job or a.job.directed then return false end
    return Research.pack(a,ops)
end
local function cookOrder(a)
    local j=a.job
    return Kitchen.step(a,function(m) return mealIngredient(a,m) end,function(agent,result,gained,key)
        if not meals[j.goal] then
            if not gained then Survival.failed(agent,"stew") end
            return complete(agent,result)
        end
        if gained and gained>0 and key==product[j.goal] then
            j.produced=(j.produced or 0)+gained
            j.done=Delivery.progress(agent,j)
            j.attempts=0
            agent.need=nil agent.deficit=nil agent.problem=nil agent.lastMeat=nil
            agent.result=result.."，备好"..j.done.."/"..j.target
            agent.stage=agent.result
            agent.noProgress=GetTime()
            agent.event=agent.result
            print("[Campfire] BATCH",agent.key,key,j.done,j.target)
        else
            agent.problem=result
            agent.retry=GetTime()+2
        end
    end,function()
        if not tech(a,1) then return end
        if equipment(a,"pot") then a.reviewAt=GetTime()+1 end
    end)
end
local function handoff(agent,job,what)
    if job.recipient=="lin" or job.recipient=="man" then
        local friend=peer(agent)
        if not friend or friend.key~=job.recipient then
            agent.retry=GetTime()+3
            setstage(agent,"等队友")
            return
        end
        setstage(agent,"交接"..(material[what] or "物品"))
        if agent.inst:IsNear(friend.inst,5) then friend.waitfor=GetTime()+1.3 end
        if not agent.approach(agent,friend.inst,2.1) then return end
        local amount=transfer(agent,friend,what,math.min(job.target,count(agent,what)))
        friend.waitfor=nil
        if amount>0 then return complete(agent,agent.trade) end
        agent.notice="对方背包满了，我先拿着。"
        agent.retry=GetTime()+4
        return
    end
    if job.delivery or job.recipient=="owner" then
        setstage(agent,"送回物品")
        if not agent.approach(agent,agent.owner,2.1) then return end
        if what=="axe" or what=="pickaxe" then
            local item=itemFor(agent,what)
            if not item then return complete(agent,"工具已损坏") end
            local dropped=agent.inst.components.inventory:DropItem(item,true,true)
            if dropped then dropped.cf_delivered=true end
            return complete(agent,"已放在玩家脚边："..material[what])
        end
        local manifest=Vitals.release(agent.inst,job.startbag)
        return complete(agent,manifest and "已放在玩家脚边："..manifest or "已完成，物资留作应急")
    end
    local summary=material[what] or labels[job.goal]
    if what=="axe" or what=="pickaxe" then summary="已制好"..summary
    else summary=summary.."已收好，共"..count(agent,what).."份" end
    complete(agent,summary)
end

function Missions.afterWork(agent)
    agent.forKitchenIce=nil
    if not agent.job then return false end
    if (agent.job.goal=="wood" and agent.action=="wood") or (agent.job.goal=="mine" or agent.job.goal=="gold") and agent.action=="mine" then agent.job.worked=agent.job.worked+1 end
    agent.job.attempts=0
    agent.action="mission"
    agent.next=math.huge
    agent.noProgress=GetTime()
    return true
end
function Missions.block(agent,text)
    if agent.target then agent.blocked[agent.target.GUID]=GetTime()+35 end
    agent.stop(agent)
    agent.result=text
    agent.action="mission"
    agent.next=math.huge
    agent.retry=GetTime()+1
end
resume=function(agent)
    if agent.job and agent.job.goal=="torch" then agent.nextTorch=GetTime()+8 end
    local previous=agent.suspended
    agent.suspended=nil
    agent.stop(agent)
    agent.job=nil
    agent.stage=nil
    agent.retry=nil
    agent.task=previous and previous.task or ""
    agent.action=previous and previous.action or nil
    agent.next=GetTime()+1
    if previous and previous.job then
        Missions.start(agent,{goal=previous.job.goal,text=previous.task},previous.job)
    elseif agent.action=="stay" or agent.action=="escort" or agent.action=="guard" then
        agent.next=math.huge
    else agent.action=nil end
    print("[Campfire] RESUME",agent.key,agent.job and agent.job.goal or agent.action or "auto")
end

local function lendLight(agent,b,active)
    local inst=agent.inst
    if agent.target or agent.duel or agent.bell or agent.lootSpot or agent.offer or inst.cf.torch>30 or Vitals.canLight(inst)
        or not (TheWorld.state.iswinter or TheWorld.state.isnight or TheWorld.state.isdusk) then return false end
    local mate=peer(agent)
    if not mate or mate.paused or not inst:IsNear(mate.inst,10) or mate.duel or mate.prey or mate.bell or
        mate.job and mate.job.directed or (mate.waitfor or 0)>GetTime() and not agent.lightShare then return false end
    local requested=active and active.goal
    local function wanted(item)
        if item=="twigs" then return b.twigs end
        return b.grass
    end
    for _,key in ipairs({"cutgrass","twigs"}) do
        local need=2-wanted(key)
        local spare=count(mate,key)-((mate.inst.cf.torch>38 or Vitals.find(mate.inst,"torch")) and 0 or 2)
        if need>0 and spare>=need and not (requested=="grass" and key=="cutgrass" or requested=="twigs" and key=="twigs") then
            if not agent.lightShare then agent.lightShare=GetTime()+3 end
            if GetTime()>agent.lightShare then agent.lightShare=nil return false end
            if not inst:IsNear(mate.inst,2.3) then
                mate.waitfor=GetTime()+.75
                agent.approach(agent,mate.inst,2.25)
                return true
            end
            local n=transfer(mate,agent,key,need)
            mate.waitfor=nil agent.lightShare=nil
            if n>0 then
                print("[Campfire] SHARE_LIGHT",mate.key,agent.key,key,n)
                inst.sg:GoToState("harvest")
                agent.stop(agent)
                return true
            end
        end
    end
    agent.lightShare=nil
    return false
end
-- Eating and light take priority over a long order. Save the original counters and destination.
function Missions.abortTrip(a)
    local warning=Research.risk(a)
    if not warning then return end
    local prior=a.suspended and a.suspended.job or a.job
    local task=a.suspended and a.suspended.task or a.task
    if prior and (prior.directed or prior.goal=="shadow" and warning=="材料齐了，走洞口回地面做四本") and prior.goal~="ascend" then
        prior.provisioned=nil
        a.suspended={job=prior,task=task}
    else a.suspended=nil end
    Combat.release(a)
    a.revision=a.revision+1
    a.pending=nil
    if a.group.deciding==a then a.group.deciding=nil end
    if not a.suspended and warning=="材料齐了，走洞口回地面做四本" then
        -- The last fuel may have been collected while the model was eating
        -- or scouting. Resume the original team objective after landing.
        a.suspended={job={goal="shadow",target=1,done=0,worked=0,attempts=0,initial=0,project=true,
            delivered=0,startbag=Vitals.bag(a.inst),origin={x=a.inst:GetPosition().x,z=a.inst:GetPosition().z}},task=""}
    end
    Missions.start(a,{goal="ascend",text=warning})
    a.job.emergency=true
    a.job.evacuating=true
    a.aim=warning
    a.event=warning
    a.mood="担心"
    a.notice=warning
    require("campfire_experience").note(a,"return",warning,prior and prior.goal)
    print("[Campfire] RETURN_SAFELY",a.key,warning)
end
local function secureLight(a)
    local i,j=a.inst,a.job
    if not j or j.goal=="torch" and not j.emergency or j.engaged or j.unloading or
        a.duel or a.bell or a.fishing or a.hazard or a.prey or a.target or a.lootSpot or
        i.components.hunger.current<24 or TheWorld:HasTag("cave") or TheWorld.state.isfullmoon or
        TheWorld.state.isday then return false end
    local clock=TheWorld.net and TheWorld.net.components.clock
    if not clock then return false end
    local before=TheWorld.state.isdusk and clock:GetTimeUntilPhase("night") or 0
    local wanted=math.min(150,math.max(0,(clock:GetTimeUntilPhase("day") or 0)-(before or 0))+5)
    local saved=i.cf.torch+Vitals.reserveSeconds(i)
    if saved>=wanted or (before or 0)>180 then return false end
    local inv=i.components.inventory
    -- Once a spare has been allocated to tonight, keep it through dusk.
    -- Use a real spare from a team box before spending more cut grass.
    if not inv:IsFull() and saved>9 and (before or 0)>7 and not j.directed and not a.suspended and
        not Vitals.dark(i) and Vitals.count(i,"torch")<3 then
        local chest=Survival.store(a.group,"torch")
        if chest and i:IsNear(chest,9) and fromCamp(a,"torch",Vitals.count(i,"torch")+1) then return true end
    end
    if not Vitals.canmake(i,"torch") then return false end
    if inv:IsFull() then
        local room=false
        for _,part in ipairs(AllRecipes.torch.ingredients) do
            if count(a,part.type)==part.amount then room=true break end
        end
        if not room then return false end
    end
    local made=Vitals.make(i,"torch")
    if not made or not made:IsValid() or made.components.inventoryitem.owner~=i then return false end
    i.sg:GoToState("build")
    a.stop(a)
    print("[Campfire] SECURE_LIGHT",a.key,math.floor(saved),math.floor(wanted),math.floor(Vitals.reserveSeconds(i)))
    return true
end
function Missions.exitWindow(a)
    if a.group.shard~="caves" or not a.job or a.job.goal~="ascend" or not a.job.evacuating or
        a.request or a.drops or a.inst.sg:HasStateTag("busy") or a.inst.cf.down then return false end
    local gate=Research.nearest(a,{"up"})
    if not gate or not a.inst:IsNear(gate,11) or not gate.components.worldmigrator or
        not gate.components.worldmigrator:IsActive() or not gate.components.worldmigrator:IsLinked() then return false end
    if a.duel and a.duel.boss or a.bell or require("campfire_trip").underAttack(a) then return false end
    if a.duel then Combat.release(a) end
    a.caution=nil
    if Vitals.dark(a.inst) then Vitals.light(a.inst) end
    if a.group.passage then return require("campfire_passage").step(a) end
    Research.portal(a,ops,false)
    return true
end
function Missions.protect(agent)
    local inst=agent.inst
    if agent.request or agent.drops or inst.sg:HasStateTag("busy") then return false end
    -- Keep the heart in hand when the patient is close enough to reach
    -- safely. Avoid spending its last grass on an unnecessary second torch.
    local plan=agent.suspended and agent.suspended.job or agent.job
    if plan and plan.goal=="rescuecrew" and not agent.duel and not agent.prey and not agent.hazard then
        local mate=agent.group[agent.key=="lin" and "man" or "lin"]
        if mate and valid(mate.inst) and mate.inst.cf.down then
            local travel=math.sqrt(inst:GetDistanceSqToInst(mate.inst))/5+5
            local stage=agent.job and agent.job.emergency
            local supplies=Vitals.find(inst,"reviver") or inst.components.health.currenthealth>=90 and
                Vitals.count(inst,"spidergland")>0 and Vitals.count(inst,"cutgrass")>=3
            local light=inst.cf.torch+Vitals.reserveSeconds(inst)
            local safe=inst.components.hunger.current>32+travel*.14 and inst.cf.temperature>math.min(22,5+travel*.33) and
                inst.cf.temperature<55 and (TheWorld.state.isday or light>=travel+16)
            if safe and (supplies or Vitals.find(inst,"spidergland") and closest(agent,"cutgrass",22)) then
                if stage and not agent.job.evacuating then resume(agent) return true end
                if not stage then return false end
            end
        end
    end
    -- A long rendezvous is itself a trip. Check the season again when
    -- a partner is still packing. Explicit player orders keep their priority.
    local g=agent.group
    local w=TheWorld.state
    local j=agent.job
    if g.shard=="surface" and g.journey and g.journey.active and j and
        (j.goal=="descend" or j.goal=="mail" or j.goal=="club" or j.goal=="crown" or j.goal=="ancient") and not j.directed and
        not agent.suspended and not agent.pending and not j.emergency and not agent.duel and not agent.prey then
        j.packSince=j.packSince or GetTime()
        local partner=g[agent.key=="lin" and "man" or "lin"]
        local cold=w.iswinter or w.isautumn and (w.remainingdaysinseason or 20)<=5
        local stone=not Vitals.find(inst,"heatrock") or partner and not Vitals.find(partner.inst,"heatrock")
        local timedOut=GetTime()-j.packSince>410
        if (cold and stone or timedOut) and not (partner and partner.job and partner.job.directed) then
            local reason=cold and stone and "先把暖石备好，再下洞" or "集合太久了，回营补给再约"
            require("campfire_passage").cancel(g)
            g.tripDelay=GetTime()+185
            Survival.failed(agent,j.goal)
            agent.plannedDay=nil
            agent.problem=reason
            print("[Campfire] REPACK",agent.key,reason)
            complete(agent,reason)
            return true
        end
    end
    if agent.job and agent.job.chess and not agent.hazard and inst.components.hunger.current>=40 and
        inst.cf.temperature>=12 and inst.cf.temperature<=52 and require("campfire_chess").held(agent) then return false end
    if secureLight(agent) then return true end
    if g.shard=="surface" and not agent.suspended and not agent.target and not agent.prey and not agent.hazard and
        not agent.bell and not agent.duel and not g.passage and (not j or not j.directed and (not j.emergency or j.goal=="food") and
        j.goal~="raid" and j.goal~="armor" and not j.chess) and inst.components.hunger.current>35 and
        not inst.components.inventory:IsFull() and (agent.findArmorAfter or 0)<GetTime() then
        local worn=inst.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY)
        if (not worn or worn.components.armor and worn.components.armor:GetPercent()<.4) and not Vitals.find(inst,"armorwood") then
            local locker=Survival.stock(g,"armorwood")
            if locker and inst:IsNear(locker,18) then
                local best=locker.components.container:FindItem(function(o)
                    return o.prefab=="armorwood" and o.components.armor and o.components.armor:GetPercent()>.36
                end)
                if best and fromCamp(agent,"armorwood",1) then
                    if Vitals.find(inst,"armorwood") then agent.findArmorAfter=GetTime()+95 end
                    return true
                end
            end
        end
    end
    local crisis=inst.components.hunger.current<25
    -- Reflexes can eat, process a catch or free a slot even during an idle
    -- model response. Do not replace an order in flight.
    if crisis and not agent.bell and not agent.duel and not agent.prey then
        if Vitals.ration(inst) then agent.stop(agent) return true end
        local catch=Vitals.find(inst,"rabbit")
        if catch and not agent.target and ACTIONS.MURDER.fn(BufferedAction(inst,nil,ACTIONS.MURDER,catch)) then
            inst.sg:GoToState("harvest")
            print("[Campfire] USE_CATCH",agent.key,math.floor(inst.components.hunger.current))
            return true
        end
        if inst.components.inventory:IsFull() and not Vitals.mustCook(inst) and Pack.step(agent,1,nil,true) then return true end
    end
    if agent.pending then return false end
    if agent.job and (agent.job.replacingArmor or agent.job.replacingSpear) then
        local guard=agent.job
        if GetTime()>(guard.expire or 0) or TheWorld.state.isnight and not Craft.possible(inst,guard.replacingSpear and "spear" or "armor",true) or inst.components.hunger.current<46
            or inst.cf.temperature<10 or inst.cf.temperature>55 then
            if guard.replacingSpear then agent.weaponAfter=GetTime()+68 else agent.armorAfter=GetTime()+86 end
            resume(agent)
            return true
        end
        return false
    end
    if agent.job and agent.job.evacuating then
        if inst.components.hunger.current<48 and Vitals.eat(inst) then return true end
        return false
    end
    local advancing=agent.group.journey and agent.group.journey.active
    if (agent.detour=="green_cap" or agent.detour=="cactus_meat") and agent.target then
        if matches(agent,agent.target,agent.detour) then acquire(agent,agent.detour) return true end
        agent.stop(agent) agent.detour=nil
    end
    if advancing and not agent.suspended and agent.action~="stay" and agent.action~="escort" and agent.action~="guard" and
        not agent.fishing and Research.preserve(agent) then return true end
    if agent.group.passage and agent.group.shard=="caves" and agent.group.passage.escaping then return false end
    if Support.respond(agent) then return true end
    if advancing and Research.clearHead(agent,ops) then return true end
    if advancing and inst.components.inventory:IsFull() and not agent.target and Pack.relay(agent,peer(agent),transfer) then return true end
    if not crisis and Pack.step(agent,Pack.departing(agent) and 2 or advancing and 4 or 3,nil,false) then return true end
    if inst.components.inventory:IsFull() and not agent.job and not agent.suspended then Vitals.makeRoom(inst,1) end
    survey(agent)
    local hunger=inst.components.hunger.current
    local bag=Vitals.bag(inst)
    local active=agent.job
    -- A hot meal can move hunger from 12 to 49. Resume first and avoid
    -- immediately leaving again for reserves. Real hunger re-enables aid.
    local restored=agent.fedAtPost and holdingPost(agent) and hunger>=40
    if not restored then agent.fedAtPost=nil end
    -- A live rabbit takes a full slot. When close to starvation, processing
    -- it first can free that slot and make the cookpot usable again.
    if bag.rabbit and hunger<44 and not agent.duel and not agent.bell and not agent.prey and not agent.target and
        (hunger<10 or not (active and (active.keepRabbits or active.directed or active.goal=="magic" or active.goal=="earmuffs"))) then
        local rabbit=Vitals.find(inst,"rabbit")
        if rabbit and ACTIONS.MURDER.fn(BufferedAction(inst,nil,ACTIONS.MURDER,rabbit)) then
            inst.sg:GoToState("harvest")
            print("[Campfire] USE_CATCH",agent.key,math.floor(hunger))
            return true
        end
    end
    if not agent.suspended and not agent.target and not agent.duel and not agent.bell and not agent.hazard
       and not agent.lootSpot and agent.action~="stay" and agent.action~="escort" and agent.action~="guard"
       and not (active and (active.directed and not Research.labels[active.goal] or active.emergency or active.goal=="trapstock" or active.goal=="torch"))
       and (TheWorld.state.isday or TheWorld.state.isdusk) and not TheWorld:HasTag("cave")
       and (agent.group.built.camp or TheWorld.state.isdusk) and hunger>=38
       and bag.grass>=(TheWorld.state.isdusk and 2 or 5) and bag.twigs>=(TheWorld.state.isdusk and 2 or 4)
       and inst.cf.torch<10 and Vitals.reserveSeconds(inst)<25 and inst.components.inventory:NumItems()+2<inst.components.inventory:GetNumSlots()
       and Vitals.make(inst,"torch") then
        agent.stop(agent)
        inst.sg:GoToState("build")
        print("[Campfire] PACK_LIGHT",agent.key,math.floor(Vitals.reserveSeconds(inst)))
        return true
    end
    if active and not active.emergency and not active.directed and active.goal~="ice" and active.goal~="stew" and active.goal~="food"
        and (bag.ice or 0)>=6 and not agent.group.passage and not agent.target and not agent.drops and hunger>=49 and
        inst.cf.temperature>10 and Provisions.leaveIce(agent,3) then return true end
    if Provisions.roadFood(agent,bag,ops) or Climate.pack(agent,bag,fromCamp) then return true end
    if Survival.chill(agent) or Hearth.replant(agent,bag) or Hearth.cache(agent,bag) then return true end
    if lendLight(agent,bag,active) then return true end
    if agent.requestBreak and active then
        local pause=agent.requestBreak
        agent.requestBreak=nil
        if pause=="eatFirst" and bag.food>0 and hunger<105 then Vitals.eat(inst) return true end
        if pause=="reheat" and inst.cf.temperature<14 and Survival.inspect(agent.group).camp then
            agent.comeWarm=GetTime()+35
        end
    end
    if agent.comeWarm then
        if inst.cf.temperature>=20 or GetTime()>agent.comeWarm or hunger<24 then agent.comeWarm=nil
        elseif not Survival.arrive(agent,"camp") then return true else agent.comeWarm=nil end
    end
    local hotSeason=Climate.season()
    if (hotSeason or TheWorld.state.iswinter or TheWorld.state.isspring or TheWorld.state.isautumn and (TheWorld.state.remainingdaysinseason or 15)<6)
        and agent.group.home and (not active or not active.directed and active.goal~="winterstock") and not agent.target
        and not agent.reheating and not agent.nightSafe and not agent.retreating
        and inst:GetPosition():DistSq(Vector3(agent.group.home.x,0,agent.group.home.z))<18*18 and not TheWorld.state.isnight and not agent.request then
        -- Leave with a spare light, if the crew actually cached the ingredients.
        if bag.grass<(hotSeason and 6 or 4) and fromCamp(agent,"cutgrass",hotSeason and 8 or 5) then return true end
        if bag.twigs<4 and fromCamp(agent,"twigs",5) then return true end
        if (bag.log or 0)<(hotSeason and 4 or 2) and fromCamp(agent,"log",hotSeason and 6 or 3) then return true end
        if not g.passage and not bag.trap and not (active and (Research.labels[active.goal] or active.goal=="raid")) and inst.components.inventory:GetNumSlots()-inst.components.inventory:NumItems()>=3 and fromCamp(agent,"trap",1) then return true end
    end
    local cold=TheWorld.state.iswinter or (TheWorld.state.temperature or 24)<10
    local fireReady=Vitals.canFire(inst)
    local pit=hotSeason and Survival.inspect(agent.group).coolpit or cold and Survival.inspect(agent.group).camp
    local fireClose=valid(agent.warm) and inst:IsNear(agent.warm,6)
    -- Keep the same test before AND after suspending a job. Excluding a
    -- woodcutter here used to create a torch -> wood -> torch loop in winter.
    local canChop=(bag.axe or 0)>0 or bag.twigs>=1 and (bag.flint or 0)>0
    local nearbyBase=valid(pit) and inst:IsNear(pit,98)
    local woodJob=active and (active.goal=="wood" or active.goal=="fuel") or agent.action=="wood"
    local localWood=(cold or hotSeason and inst.cf.temperature<57) and ((bag.log or 0)<2) and (bag.grass>=3 or nearbyBase)
        and (closest(agent,"log",32) or canChop and closest(agent,"chop",32))
    local stockUp=(cold or hotSeason and inst.cf.temperature<56) and not Pack.departing(agent) and nearbyBase and not TheWorld.state.isnight and (bag.log or 0)<6 and hunger>=53
        and not woodJob and not (active and (active.directed or active.goal=="food" and hunger<68))
        and not agent.target and not agent.suspended and (agent.nextFuel or 0)<GetTime()
        and ((bag.axe or 0)>0 or bag.twigs>=3 and (bag.flint or 0)>0)
        and (localWood or closest(agent,"log") or closest(agent,"chop"))
    -- Work with the number of usable seconds, including a partially spent
    -- torch. A lit torch with six seconds left is not enough for a whole night.
    local timer=TheWorld.net and TheWorld.net.components.clock
    local partial=inst.cf.torch+Vitals.reserveSeconds(inst)
    local needForNight=0
    if timer and not TheWorld:HasTag("cave") and (TheWorld.state.isdusk or TheWorld.state.isnight) and not TheWorld.state.isfullmoon then
        local dusk=TheWorld.state.isdusk and timer:GetTimeUntilPhase("night") or 0
        needForNight=math.min(150,math.max(0,math.ceil((timer:GetTimeUntilPhase("day") or 0)-(dusk or 0)))+6)
    end
    local torchStock=math.min(count(agent,"cutgrass"),count(agent,"twigs"))
    local wantMaterial=2*math.max(0,math.ceil((needForNight-partial)/(TUNING.TORCH_FUEL or 75)))
    if active and active.emergency then
        if active.goal=="heal" and (hunger<39 or inst.cf.temperature<8 or inst.cf.temperature>58 or
            GetTime()>(active.expire or 0) or inst.components.health:GetPercent()>=.82) then
            agent.nextFieldHeal=GetTime()+60
            agent.inst.cf_cookingOrder=nil
            resume(agent)
            return true
        end
        if active.goal=="torch" and active.reserveNight then
            active.lightMaterials=wantMaterial
            if hunger<25 or wantMaterial<=torchStock or TheWorld.state.isday or GetTime()>(active.deadline or 0) or
                fireClose and not TheWorld:HasTag("cave") and not agent.suspended then
                print("[Campfire] NIGHT_READY",agent.key,math.floor(partial),torchStock,needForNight)
                resume(agent)
                return true
            end
            return false
        end
        if active.goal=="food" and not active.forPot and not active.collectGame and localWood and hunger>26 and
           count(agent,"log")==0 and inst.cf.temperature>12 and not TheWorld.state.isnight and
           not agent.target and not agent.watching and not agent.prey and not agent.rawKey and
           (agent.woodAgain or 0)<GetTime() and (not agent.group.home or not Survival.hasFuel(agent.group)) then
            agent.woodAgain=GetTime()+40
            if closest(agent,"log",32) then acquire(agent,"log")
            elseif tool(agent,"axe") then acquire(agent,"chop") end
            return true
        end
        if active.goal=="food" and active.forPot and not agent.target then
            if not active.potUntil then active.potUntil=GetTime()+36 end
            if GetTime()<active.potUntil and hunger>=17 then return false end
            active.forPot=nil
        end
        if active.goal=="fuel" then
            if (bag.log or 0)>=(active.target or 3) or (bag.log or 0)>=1 and (inst.cf.temperature<14 or inst.cf.temperature>57 or Vitals.dark(inst)) or
                hunger<29 or GetTime()>(active.expire or 0) then
                agent.nextFuel=GetTime()+12
                resume(agent)
                return true
            end
        elseif active.goal=="food" then
            local ready=restored or hunger>=60 and (not TheWorld.state.iswinter or bag.food>0 or hunger>=72)
            local returnToPlayer=agent.suspended and (agent.suspended.job or agent.suspended.action=="stay" or
                agent.suspended.action=="guard" or agent.suspended.action=="escort")
            if ready and (returnToPlayer or not (hunger<95 and bag.food==0 and closest(agent,"food",19))) then
                resume(agent)
                return true
            end
            if bag.food>0 and not Provisions.preferPot(agent) and Vitals.eat(inst) then return true end
        elseif active.goal=="torch" and (inst.cf.torch>32 or Vitals.canLight(inst) or fireReady or localWood
             or fireClose and not TheWorld:HasTag("cave") or not (TheWorld.state.isnight or TheWorld.state.isdusk or TheWorld:HasTag("cave") or cold)) then
            resume(agent)
            return true
        end
        return false
    end
    local need
    if hunger<70 and bag.food==0 and not agent.target then
        local buddy=peer(agent)
        if buddy and not buddy.paused and inst:IsNear(buddy.inst,3) and count(buddy,"food")>=3
            and not (buddy.job and buddy.job.directed) and transfer(buddy,agent,"food",1)>0 then
            Vitals.eat(inst)
            return true
        end
    end
    local time=TheWorld.net and TheWorld.net.components.clock
    local beforeNight=time and not TheWorld.state.isnight and time:GetTimeUntilPhase("night") or 0
    local totalLight=inst.cf.torch+Vitals.reserveSeconds(inst)
    local shortNight=needForNight>0 and wantMaterial>torchStock and (TheWorld.state.isnight or beforeNight<=175) and
        not agent.group.passage and not agent.target and not agent.duel and not agent.prey and not agent.bell and not agent.fishing and
        not agent.suspended and (agent.nextTorch or 0)<=GetTime() and not fireClose and not agent.retreating and
        not (active and (active.goal=="torch" or active.goal=="fire" or active.goal=="grass" or active.goal=="twigs" or
            active.goal=="refuel" or active.goal=="fuel" or active.goal=="food" and hunger<48))
    local needLightSoon=TheWorld.state.isdusk and beforeNight>0 and beforeNight<165 and not TheWorld.state.isfullmoon and
        totalLight<26 and not Vitals.canLight(inst) and (bag.grass<2 or bag.twigs<2) and not fireReady and not fireClose and not agent.group.passage and not agent.target and
        not agent.duel and not agent.prey and not agent.bell and not agent.fishing and (agent.nextTorch or 0)<GetTime() and
        not localWood and (not active or active.goal~="torch" and active.goal~="grass" and active.goal~="twigs" and active.goal~="fuel") and
        (bag.grass<2 and closest(agent,"cutgrass",35) or bag.twigs<2 and closest(agent,"twigs",35))
    local cookingTogether=hunger<88 and (not active or active.goal~="food" and not active.emergency)
        and (agent.lastKitchen or 0)+12<GetTime() and not agent.suspended and Provisions.preferPot(agent)
    if (needLightSoon or shortNight) and hunger>35 and agent.action~="stay" and agent.action~="escort" and agent.action~="guard" then
        need="torch"
    elseif cookingTogether then
        need="food"
    elseif (stockUp or localWood and not woodJob and hunger>29 and inst.cf.torch<55 and (agent.nextFuel or 0)<GetTime()
        and (inst.cf.temperature<21 or hotSeason and hunger>=44 and not (active and active.directed) or not Vitals.canLight(inst)))
        and not agent.target and not agent.bell and not agent.lootSpot and not agent.prey and not agent.buildSpot and
        agent.action~="stay" and agent.action~="guard" and agent.action~="escort" then
        need="fuel"
    elseif not restored and hunger<(TheWorld.state.iswinter and 63 or 53) and bag.food==0 and not (active and (active.goal=="food" or active.goal=="hunt" or active.goal=="stew" and hunger>22)) then
        local friend=peer(agent)
        if friend and inst:IsNear(friend.inst,2.5) and count(friend,"food")>=2 and not (friend.job and friend.job.directed) then
            if transfer(friend,agent,"food",1)>0 then Vitals.eat(inst) return true end
        end
        need="food"
    elseif (TheWorld.state.isdusk or TheWorld.state.isnight or TheWorld:HasTag("cave") or TheWorld.state.iswinter)
        and inst.cf.torch<=32 and not fireClose and not fireReady and not localWood and not Vitals.canLight(inst)
        and (agent.nextTorch or 0)<GetTime() and (bag.grass<2 or bag.twigs<2) and not (active and
            (active.goal=="torch" or active.goal=="fire" or active.goal=="food" and hunger<53 or active.goal=="refuel"
            or active.goal=="wood" and (agent.action=="wood" or nearbyBase and bag.log)
            or active.goal=="grass" and bag.grass<2 or active.goal=="twigs" and bag.twigs<2)) then
        need="torch"
    end
    if not need and active and active.directed and not agent.suspended and not agent.target and not agent.duel and not agent.lootSpot and
        not agent.prey and not agent.bell and not agent.hazard and not agent.fishing and not agent.drops and not agent.group.passage and
        (active.goal=="soup" or active.goal=="herd" or active.goal=="raid") and
        inst.components.health:GetPercent()<(active.goal=="soup" and .8 or .61) and hunger>=54 and
        inst.cf.temperature>10 and inst.cf.temperature<55 and (agent.nextFieldHeal or 0)<GetTime() and
        not TheWorld:HasTag("cave") and not TheWorld.state.isnight then
        need="heal"
    end
    if not need and advancing and not agent.suspended and not agent.target and not agent.bell and not agent.fishing and
        not agent.prey and not agent.duel and not agent.hazard and not agent.lootSpot and not agent.group.passage and
        agent.action~="stay" and agent.action~="escort" and agent.action~="guard" and (agent.armorAfter or 0)<GetTime() and
        not (active and (active.directed or active.engaged or active.goal=="raid" or active.goal=="armor" or active.goal=="torch" or
            active.goal=="rescuecrew" or active.goal=="food" or active.goal=="heal" or active.goal=="heatrock")) and
        inst.cf.learned.armorwood and (bag.armor_pct or 0)<48 and (bag.spear or bag.hambat or bag.ruins_bat) and
        (TheWorld.state.isday or Craft.possible(inst,"armor",true)) and agent.group.shard=="surface" and
        inst.cf.temperature>9 and inst.cf.temperature<53 and hunger>=52 and
        (bag.food>0 or hunger>78 or (bag.armor_pct or 0)<23 and hunger>=60 or Craft.possible(inst,"armor",true)) then
        if Combat.changeArmor(agent) then return true end
        local spare=inst.components.inventory:FindItem(function(o)
            return o.prefab=="armorwood" and o.components.armor and o.components.armor:GetPercent()>.35
        end)
        if not spare and ((bag.armor_pct or 0)<31 or inst.cf.spirit<inst.cf.maxspirit*.6 or
            active and (active.goal=="silk" or active.goal=="shadow" or active.goal=="magic" or active.goal=="fuelgem")) then
            need="armor"
        end
    end
    if not need and advancing and not agent.suspended and not agent.target and not agent.bell and not agent.fishing and
        not agent.prey and not agent.duel and not agent.hazard and not agent.lootSpot and not agent.group.passage and
        agent.action~="stay" and agent.action~="escort" and agent.action~="guard" and (agent.weaponAfter or 0)<GetTime() and
        not (active and (active.directed or active.engaged or active.emergency or active.goal=="spear" or active.goal=="armor" or
            active.goal=="rescuecrew" or active.goal=="heal" or active.goal=="heatrock")) and
        inst.cf.learned.spear and (bag.spear_uses or 0)<48 and not (bag.hambat or bag.ruins_bat or bag.nightsword) and
        inst.cf.temperature>9 and inst.cf.temperature<57 and hunger>49 and
        (TheWorld.state.isday and agent.group.shard=="surface" or Craft.possible(inst,"spear",true)) then
        need="spear"
    end
    if not need then return false end
    if need~="armor" and need~="heal" and need~="spear" and not Vitals.makeRoom(inst,1) and need~="food" and need~="torch" then return false end
    Combat.release(agent)
    agent.suspended={job=active,action=agent.action,task=agent.task}
    agent.intent=nil
    agent.retry=nil
    if need=="food" then agent.event="口粮用完，得找吃的" end
    agent.mood=need=="food" and "疲惫" or "担心"
    Missions.start(agent,{goal=need,qty=4,text=""})
    agent.job.emergency=true
    if need=="heal" then
        agent.job.expire=GetTime()+235
        agent.event="受伤了，先养好伤再接着干"
    end
    if need=="torch" and shortNight then
        agent.job.reserveNight=true agent.job.lightMaterials=wantMaterial agent.job.deadline=GetTime()+115
        print("[Campfire] NIGHT_PLAN",agent.key,math.floor(partial),torchStock,needForNight)
    end
    if need=="spear" then
        agent.job.replacingSpear=true
        agent.job.expire=GetTime()+105
        agent.event="矛快断了，先备一把"
    end
    if need=="armor" then
        agent.job.replacingArmor=true
        agent.job.expire=GetTime()+130
        agent.event="身上的甲快坏了，先备一件替换"
    end
    if cookingTogether and need=="food" then agent.job.forPot=true agent.job.method="cook" end
    if need=="fuel" then
        agent.job.target=stockUp and 7 or 3
        agent.job.expire=GetTime()+(stockUp and 65 or 35)
    end
    require("campfire_experience").pause(agent,need,active)
    print("[Campfire] INTERRUPT",agent.key,need,math.floor(hunger))
    return true
end

-- Pick up small emergency reserves en route, before starting another long trek.
local function pocket(agent,job)
    if job.goal=="rescuecrew" or job.goal=="winterstock" or job.goal=="nursery" or job.chess or job.voyage then return false end
    local extended=Research.labels[job.goal] or job.goal=="raid"
    if job.directed and not extended or agent.target and not agent.detour or job.emergency and job.goal=="torch" then return false end
    if agent.detour then
        if agent.target and matches(agent,agent.target,agent.detour) then
            acquire(agent,agent.detour)
            return true
        end
        agent.detour=nil
    end
    if (agent.pocketAt or 0)>GetTime() or agent.inst.components.inventory:IsFull() then return false end
    agent.pocketAt=GetTime()+1.5
    local bag=Vitals.bag(agent.inst)
    -- Stop an incidental gold, seed or grass pickup using the very last
    -- slot needed for dinner. Already-held materials can still stack.
    local rationSpace=job.goal=="food" and not job.directed and
        agent.inst.components.inventory:GetNumSlots()-agent.inst.components.inventory:NumItems()<=1
    local choices={}
    if not extended and agent.group.home and agent.group.built.science and (bag.seeds or 0)<4 then choices.seeds=true end
    if not extended and job.goal~="gold" and (bag.goldnugget or 0)<6 then choices.goldnugget=true end
    local cold=TheWorld.state.iswinter or TheWorld.state.temperature<13
    if cold and (bag.log or 0)<3 and job.goal~="wood" then choices.log=true end
    if bag.twigs<(cold and 6 or 4) and job.goal~="twigs" then choices.twigs=true end
    if bag.grass<(cold and 7 or 3) and job.goal~="grass" then choices.cutgrass=true end
    local rationGoal=job.goal=="raid" and 2 or cold and 8 or 4
    if bag.food<rationGoal and job.goal~="food" then choices.food=true end
    if (bag.flint or 0)<4 and job.goal~="flint" and not (job.goal=="raid" and job.battleReady) then choices.flint=true end
    if not next(choices) then return false end
    local pos=agent.inst:GetPosition()
    local best,distance=nil,math.huge
    for _,e in ipairs(TheSim:FindEntities(pos.x,0,pos.z,13,nil,omit,{"pickable","_inventoryitem"})) do
        local key=choices[e.prefab] and e.prefab or pick[e.prefab] or (foods[e.prefab] and "food") or e.prefab
        if choices[key] and (not rationSpace or Vitals.canStack(agent.inst,key)) and matches(agent,e,key) then
            local d=agent.inst:GetDistanceSqToInst(e)
            if d<distance then distance=d best=key end
        end
    end
    if best then
        agent.detour=best
        acquire(agent,best)
        return true
    end
end
function Missions.step(agent)
    local job=agent.job
    if not job then return agent.finish(agent,"任务已结束") end
    if job.evacuating and agent.group.shard=="surface" then
        agent.group.tripDelay=GetTime()+270
        agent.result="回到地面，先补给"
        print("[Campfire] BACK_SAFE",agent.key)
        return resume(agent)
    end
    if agent.lootSpot and Combat.loot(agent) then return end
    if agent.offer and not job.emergency and collectOffer(agent) then return end
    if job.goal=="pickup" then return resume(agent) end
    if job.goal=="torch" and job.reserveNight then
        local i=agent.inst
        if Vitals.dark(i) then Vitals.light(i) end
        local required=job.lightMaterials or 2
        if required<=0 then return resume(agent) end
        for _,k in ipairs({"cutgrass","twigs"}) do
            if count(agent,k)<required then
                if not Vitals.canStack(i,k) and i.components.inventory:IsFull() then
                    if Pack.step(agent,1,{cutgrass=true,twigs=true,torch=true},true) then return end
                end
                if not fromCamp(agent,k,required) then resource(agent,k,required) end
                return
            end
        end
        print("[Campfire] NIGHT_STOCK",agent.key,required,count(agent,"cutgrass"),count(agent,"twigs"))
        return resume(agent)
    end
    if job.replacingSpear then
        local i=agent.inst
        if not supplyRecipe(agent,"spear") then return end
        if not Craft.possible(i,"spear",true) and i.components.inventory:IsFull() then
            if Pack.step(agent,1,{cutgrass=true,twigs=true,flint=true,rope=true},true) then return end
        end
        if Craft.execute(agent,"spear",true,true) then
            print("[Campfire] SPARE_SPEAR",agent.key,Vitals.bag(i).spear_uses)
            agent.weaponAfter=GetTime()+80
            return resume(agent)
        end
        return
    end
    if job.replacingArmor then
        local i=agent.inst
        if not supplyRecipe(agent,"armorwood") then return end
        if not Craft.possible(i,"armor",true) and i.components.inventory:IsFull() then
            Pack.step(agent,1,{cutgrass=true,log=true,rope=true},true)
            return
        end
        if Craft.execute(agent,"armor",true,true) then
            local newArmor=i.components.inventory:FindItem(function(o)
                return o.prefab=="armorwood" and o.components.armor and o.components.armor:GetPercent()>.95
            end)
            local old=i.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY)
            if newArmor and (not old or old.components.armor and old.components.armor:GetPercent()<.36) then
                i.components.inventory:Equip(newArmor)
            end
            agent.armorAfter=GetTime()+100
            print("[Campfire] ARMOR_RESERVE",agent.key,i.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY)==newArmor and "wear" or "pack")
            return resume(agent)
        end
        return
    end
    if job.goal=="fuel" then
        if count(agent,"log")<2 and fromCamp(agent,"log",3) then return end
        if closest(agent,"log") then return acquire(agent,"log") end
        if closest(agent,"chop") and (count(agent,"axe")>0 or count(agent,"twigs")>0 and count(agent,"flint")>0) then
            if tool(agent,"axe") then return acquire(agent,"chop") end
            return
        end
        agent.nextFuel=GetTime()+15
        return resume(agent)
    end
    if job.waitingUntil and GetTime()<job.waitingUntil and not agent.offer then return end
    if job.methodUntil and job.methodUntil<GetTime() then job.method="continue" job.methodUntil=nil end
    if agent.retry and GetTime()<agent.retry then return end
    if job.dawn then
        if not TheWorld.state.isday then setstage(agent,"等天亮") return end
        job.dawn=false
    end
    if job.voyage and job.goal=="raid" then return Raid.step(agent,ops,complete,Research) end
    if job.fieldTool and Research.finishTool(agent,ops) then return end
    if (job.goal=="raid" or Research.labels[job.goal]) and not agent.prey and not agent.watching and not agent.buildSpot
       and not job.engaged and not job.kitDish and not agent.huntHole and not agent.duel and not agent.group.passage
       and not TheWorld:HasTag("cave") and not TheWorld.state.isnight and pocket(agent,job) then return end
    if job.goal~="food" and Provisions.iceStop(agent,ops) then return end
    if job.goal=="raid" then return Raid.step(agent,ops,complete,Research) end
    if Research.labels[job.goal] then return Research.step(agent,ops,complete) end
    if job.exact then
        local cargo=Delivery.carried(agent,job)
        job.done=job.delivered+cargo
        if job.fromBag and cargo<=0 and job.done<job.target then
            local item=material[product[job.goal]]
            if job.delivered>0 then return complete(agent,item.."只带了"..job.delivered.."份，已经全部交出") end
            return complete(agent,"我身上没带"..item)
        end
        if job.done>=job.target or job.destination~="keep" and
            (job.unloading or cargo>0 and agent.inst.components.inventory:IsFull()
            or cargo>0 and meals[job.goal] and (cargo>=3 or job.method=="handover")) then
            job.unloading=true
            if job.destination=="mate" then
                local buddy=agent.group[job.recipient]
                if not buddy or not valid(buddy.inst) or buddy.inst.cf.down then
                    agent.stage="等队友回来接货" agent.retry=GetTime()+3
                    return
                end
                agent.stage="给"..(buddy.key=="lin" and "林野" or "小满").."送"..material[product[job.goal]]
                if agent.inst:IsNear(buddy.inst,6) then buddy.waitfor=GetTime()+1 end
                if agent.target then agent.stop(agent) end
                if not agent.approach(agent,buddy.inst,2) then return end
                local n=transfer(agent,buddy,product[job.goal],cargo)
                buddy.waitfor=nil
                job.delivered=job.delivered+n
                job.done=Delivery.progress(agent,job)
                job.unloading=Delivery.carried(agent,job)>0
                agent.stop(agent)
                if job.delivered>=job.target then
                    agent.milestone="trade"
                    return complete(agent,"交给"..(buddy.key=="lin" and "林野" or "小满")..material[product[job.goal]]..job.delivered.."份")
                end
                if n==0 then
                    agent.problem="队友背包满了，剩余的我先带着"
                    agent.retry=GetTime()+4
                else agent.inst.sg:GoToState("harvest") end
                return
            end
            if agent.group.guestTrip and job.destination=="owner" and job.recipient~="lin" and job.recipient~="man" then
                agent.stage="带着这批物资经洞口回去交货"
                return Research.portal(agent,ops,agent.group.shard=="surface")
            end
            return Delivery.step(agent,complete)
        end
    end
    if job.goal=="assist" then return Support.step(agent,ops,Research,complete) end
    if job.goal=="fish" then
        if not job.directed and (job.catches or 0)>0 and (agent.inst.components.hunger.current<36 or
            (job.catches or 0)>=job.target or (Vitals.bag(agent.inst).fishingrod_uses or 0)<=0 or
            agent.inst.components.inventory:IsFull() or not Fishing.describe(agent)) then return complete(agent,"钓了"..job.catches.."条鱼") end
        if job.directed and not job.exact and count(agent,"pondfish")>=job.target then return handoff(agent,job,"pondfish") end
        return Fishing.step(agent,ops,Research,false)
    end
    if job.goal=="trapstock" then
        local wanted=math.min(4,job.target>1 and job.target or 2)
        if count(agent,"trap")<wanted and fromCamp(agent,"trap",wanted) then return end
        if count(agent,"trap")>=wanted then return complete(agent,"备了"..count(agent,"trap").."个替换陷阱") end
        if not supplyRecipe(agent,"trap") or not agent.job then return end
        if Vitals.make(agent.inst,"trap") then
            agent.stop(agent)
            agent.inst.sg:GoToState("build")
            print("[Campfire] TRAP_STOCK",agent.key,count(agent,"trap"))
        else agent.retry=GetTime()+3 end
        return
    end
    if job.goal=="food" and not job.directed and not agent.target and not agent.prey and
        agent.inst.components.hunger.current<60 and agent.inst.components.inventory:IsFull() and
        not Vitals.mustCook(agent.inst) and not agent.job.forPot and Pack.step(agent,1,nil,true) then return end
    if job.goal=="food" and agent.target and agent.target.components.pickable and pick[agent.target.prefab]=="cactus_meat" then
        acquire(agent,"cactus_meat")
        return
    end
    if job.goal=="food" and not job.directed and (Provisions.step(agent,ops) or Provisions.iceStop(agent,ops)) then return end
    if job.goal=="food" and not job.directed and agent.group.shard=="caves" and agent.group.journey and
        agent.group.journey.active and count(agent,"food")==0 and agent.inst.components.hunger.current<40 and
        not closest(agent,"food") and not Vitals.mustCook(agent.inst) and job.attempts>=2 then
        agent.stage="洞里断粮，回地面补给"
        return Research.portal(agent,ops,false)
    end
    if job.goal=="food" and not job.directed and count(agent,"food")==0 then
        local buddy=peer(agent)
        local hunger=agent.inst.components.hunger.current
        if buddy and not buddy.paused and not (buddy.job and buddy.job.directed) and hunger<52 and
            (count(buddy,"food")>=2 or hunger<26 and count(buddy,"food")>=1 and buddy.inst.components.hunger.current>52) and
            (agent.inst:IsNear(buddy.inst,10) or hunger<30 and agent.inst:IsNear(buddy.inst,85)) then
            setstage(agent,"去拿队友的口粮")
            if agent.target then agent.stop(agent) end
            if agent.inst:IsNear(buddy.inst,5) then buddy.waitfor=GetTime()+1.1 end
            if agent.approach(agent,buddy.inst,2.1) then
                transfer(buddy,agent,"food",1)
                agent.stop(agent)
                buddy.waitfor=nil
            end
            return
        end
        local raw=Vitals.mustCook(agent.inst)
        if raw and not agent.warm then
            local pit=Survival.inspect(agent.group).camp
            if valid(pit) and agent.inst:IsNear(pit,240) and (Survival.hasFuel(agent.group)
                or Vitals.find(agent.inst,"log") or Vitals.find(agent.inst,"pinecone")
                or pit.components.fueled and not pit.components.fueled:IsEmpty()) then
                setstage(agent,"回营烤食物")
                if agent.target then agent.stop(agent) end
                if agent.approach(agent,pit,2.2) then agent.lastsafe=nil end
                return
            end
        end
        if not raw and not agent.target and (agent.lastHuntCheck or 0)<GetTime() then
            agent.lastHuntCheck=GetTime()+4
            local trap=Hunt.ready(agent)
            if trap and (agent.inst:IsNear(trap,145) or job.attempts>=4) and not closest(agent,"food") then job.collectGame=true end
        end
        if job.collectGame or Vitals.find(agent.inst,"rabbit") then
            return Hunt.step(agent,supplyRecipe,function(a,result)
                a.stop(a)
                a.result=result
                a.job.collectGame=nil
                a.job.checked=nil
                a.huntDeadline=nil
                a.lastHuntCheck=GetTime()+6
                a.job.attempts=0
            end,true)
        end
    end
    if pocket(agent,job) then return end
    local name=job.goal
    local what=product[name]
    if job.directed and not job.emergency then
        if name=="herd" then return Combat.step(agent,ops,complete) end
        if name=="boards" then return boards(agent) end
        if name=="charcoal" or name=="pigskin" then
            if name=="pigskin" and job.method~="waitSupplies" and Research.hasEffigy(agent) then
                Research.obtain(agent,what,job.initial+job.target-job.delivered,ops)
            else resource(agent,what,job.initial+job.target-job.delivered) end
            return
        end
        if name=="gold" then
            if job.coinWait and GetTime()<job.coinWait then agent.stop(agent) return end
            if closest(agent,"goldnugget") then acquire(agent,"goldnugget") return end
            if require("campfire_trade").step(agent,ops,Research) then return end
        end
        if name=="pighouse" or name=="heatrock" or name=="coolpit" then
            if not tech(agent,2) then return end
        elseif name=="lab" or name=="spear" or name=="armor" or name=="chest" or name=="pot" or name=="rod" or name=="garden" then
            if not tech(agent,1) then return end
        end
    end
    if agent.inst.components.inventory:IsFull() and not (what and Vitals.canStack(agent.inst,what)) and
        not canContinueFull(agent,name,recipe[name]) then
        local keep=recipe[name] and Survival.cost(agent.inst,recipe[name])
        if Pack.step(agent,1,keep,true) then return end
        if job.emergency and name=="food" and agent.inst.components.hunger.current<53 then
            -- Remain in the same emergency. Cycling the suspended job makes
            -- the actor abandon its route, stack new tasks and starve in place.
            return Pack.foodSpace(agent)
        end
        if job.emergency then resume(agent) return end
        if job.directed then
            if not job.full then agent.notice="背包满了，我得先腾个位置。" end
            job.full=true
            agent.problem="背包已满"
            agent.reviewAt=math.min(agent.reviewAt or math.huge,GetTime()+1)
            if not Vitals.canStack(agent.inst,what) then agent.retry=GetTime()+2 return end
        else
            if job.delivery then return handoff(agent,job,what) end
            Survival.failed(agent,name)
            agent.problem="背包没有空位，先找地方放备用物资"
            print("[Campfire] NO_SPACE",agent.key,name)
            return complete(agent,"背包已满，暂缓"..(labels[name] or "这件事"))
        end
    end
    if name=="stew" or meals[name] then return cookOrder(agent) end
    if name=="earmuffs" then
        local inst=agent.inst
        if (Vitals.bag(inst).earmuffshat or 0)>0 then job.done=1 return complete(agent,"兔耳罩戴好了") end
        job.keepRabbits=true
        if count(agent,"rabbit")<2 then
            local h=Hunt.observe(agent)
            if not job.place and not job.checked and not agent.target and h.ready==0 and not h.free then
                if not job.directed then Survival.failed(agent,name) return complete(agent,"还差活兔子，等陷阱有收获再做") end
                agent.retry=GetTime()+6
                agent.stage="等兔子进陷阱"
                return
            end
            return Hunt.step(agent,supplyRecipe,function(a,result)
                a.stop(a)
                a.result=result
                a.job.place=nil a.job.checked=nil a.huntHole=nil a.huntDeadline=nil
                a.retry=GetTime()+1
            end)
        end
        if not ingredient(agent,"twigs",1) then return end
        if not Vitals.makeRoom(inst,1) then return end
        local item=Vitals.make(inst,"earmuffshat")
        if item then
            inst.components.inventory:Equip(item)
            inst.sg:GoToState("build")
            job.done=1
            print("[Campfire] MADE",agent.key,"earmuffshat")
            return complete(agent,"戴上兔耳罩了")
        end
        agent.retry=GetTime()+1
        return
    end
    if name=="hunt" then
        if not Vitals.find(agent.inst,"trap") then
            local trap=Hunt.ready(agent)
            local worn=trap and trap.components.finiteuses and trap.components.finiteuses:GetUses()<=1
            local carry=worn and not TheWorld.state.isspring and agent.inst.components.hunger.current>28 and
                agent.inst.components.inventory:GetNumSlots()-agent.inst.components.inventory:NumItems()>=2
            if (not trap or carry) and fromCamp(agent,"trap",1) then return end
        end
        return Hunt.step(agent,supplyRecipe,function(a,result)
            Survival.failed(a,"hunt")
            return complete(a,result)
        end)
    end
    if name=="garden" then
        return Garden.step(agent,function(tool)
            if not supplyRecipe(agent,Craft.products[tool]) then return end
            if not agent.job or not Survival.arrive(agent,tool) then return end
            if not Craft.possible(agent.inst,tool) then
                Survival.failed(agent,"garden")
                return complete(agent,"还需要在科学机器旁制作"..Survival.label[tool])
            end
            Craft.execute(agent,tool,true)
        end,function(item)
            if item=="seeds" then
                local store=Survival.store(agent.group,"seeds")
                if store and not agent.inst:IsNear(store,32) then
                    setstage(agent,"回去取存下的种子")
                    agent.approach(agent,store,2.2)
                    return
                end
                if store and fromCamp(agent,item,4) then return end
            end
            acquire(agent,item)
        end,function(a,result)
            Survival.failed(a,"garden")
            return complete(a,result)
        end)
    end
    if recipe[name] then
        if Survival.project[name] and not job.directed and Survival.inspect(agent.group)[name] then
            local added=name=="chest" and job.extendFrom and #(agent.group.lockers or {})>job.extendFrom
            if name~="chest" or added or not (job.extendFrom or Survival.canExpand(agent.group)) then
                return complete(agent,"营地已有"..(Survival.label[name] or labels[name]))
            end
        end
        if not (name=="torch" and Vitals.canLight(agent.inst)) and not supplyRecipe(agent,recipe[name]) then return end
        if job.emergency and name=="torch" then
            if Vitals.dark(agent.inst) then Vitals.light(agent.inst) end
            resume(agent)
            return
        end
        if not agent.job then return end
        if agent.group.home and (Survival.project[name] or Survival.tech[name]) and not Survival.arrive(agent,name) then return end
        if Survival.tech[name] then
            if not Craft.possible(agent.inst,name) then
                if not job.directed then Survival.failed(agent,name) return complete(agent,"暂时无法制作"..Survival.label[name]) end
                setstage(agent,"找科学机器")
                if not agent.noticeSent then agent.notice="先到科学机器旁解锁。";agent.noticeSent=true end
                agent.retry=GetTime()+5
                return
            end
        end
        setstage(agent,labels[name])
        if Craft.products[name] or name=="camp" then
            local kind=name=="camp" and "pit" or name
            if Craft.execute(agent,kind,true) then
                job.done=(job.done or 0)+1
                local label=Survival.label[name] or labels[name]
                if job.directed and job.done<job.target and (Survival.project[name] or name=="pighouse") then
                    agent.result="已建好"..label..job.done.."/"..job.target
                    return
                end
                return complete(agent,"已做好"..label)
            end
            if not job.directed and agent.problem and not agent.buildSpot then
                job.failures=(job.failures or 0)+1
                if job.failures>=3 then Survival.failed(agent,name) return complete(agent,agent.problem) end
            end
            return
        end
        agent.job=nil
        agent.stage=nil
        agent.action=name
        agent.next=GetTime()+18
        return
    end
    if name=="refuel" then
        if not getFuel(agent) then return end
        if not job.directed and agent.group.home then
            local pit=Survival.inspect(agent.group).camp
            if valid(pit) and not agent.inst:IsNear(pit,10) and not Survival.arrive(agent,"camp") then return end
        end
        agent.job=nil
        agent.stage=nil
        agent.action="refuel"
        agent.next=GetTime()+15
        return
    end
    if name=="axe" or name=="pickaxe" then
        if not tool(agent,name) then return end
        return handoff(agent,job,name)
    end
    local amount=count(agent,what)
    local made=math.max(0,amount-job.initial)
    job.done=job.exact and Delivery.progress(agent,job) or job.unit=="trees" and job.worked or made
    if not job.exact and job.recipient~="" and job.recipient~="owner" and amount>=job.target then return handoff(agent,job,what) end
    if not job.directed and name=="ice" and (job.iceHome or made>=job.target or made>=6 and
       (agent.inst.cf.temperature<16 or agent.inst.components.hunger.current<55 or TheWorld.state.isnight or count(agent,"pickaxe")==0)) then
        job.iceHome=job.iceHome or made
        if not job.atHearth and agent.group.home and not Survival.arrive(agent,"camp") then return end
        job.atHearth=true
        if Provisions.leaveIce(agent,3) then return end
        local partner=peer(agent)
        if partner and not partner.paused and not partner.inst.cf.down and not (partner.job and partner.job.directed) and amount>=6 and agent.inst:IsNear(partner.inst,2.45) and count(partner,"ice")<3 then
            transfer(agent,partner,"ice",math.min(6,math.floor(amount/2)))
        end
        print("[Campfire] ICE_HOME",agent.key,job.iceHome)
        return complete(agent,"带回了"..job.iceHome.."块冰配锅")
    end
    if not job.exact and job.done>=job.target and not job.keep then return handoff(agent,job,what) end
    if not job.exact and job.keep and made>=20 then return handoff(agent,job,what) end
    if name=="ice" then
        resource(agent,"ice",job.initial+job.target-job.delivered)
    elseif name=="wood" or name=="mine" or name=="gold" then
        if not tool(agent,name=="wood" and "axe" or "pickaxe") then return end
        setstage(agent,labels[name].." "..job.done.."/"..job.target)
        acquire(agent,name=="wood" and "chop" or name=="gold" and "vein" or "quarry")
    else
        setstage(agent,labels[name].." "..job.done.."/"..job.target)
        acquire(agent,what)
    end
end

return Missions
