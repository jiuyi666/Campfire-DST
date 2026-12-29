local Vitals = {}
local supplies = {
    cutgrass=true, twigs=true, flint=true, rocks=true, log=true, goldnugget=true, rope=true, boards=true,
    axe=true, pickaxe=true, spear=true, goldenaxe=true, goldenpickaxe=true, spidergland=true, reviver=true,
    berries=true, berries_cooked=true, berries_juicy=true, berries_juicy_cooked=true, carrot=true, carrot_cooked=true,
    seeds=true, seeds_cooked=true, meatballs=true, perogies=true, honeynuggets=true, taffy=true, trailmix=true,
    honey=true, smallmeat=true, cookedsmallmeat=true, meat=true, cookedmeat=true, butterflywings=true,
    winterhat=true, earmuffshat=true, strawhat=true, rainhat=true, umbrella=true, armorwood=true,
}
local tools = {axe=true,pickaxe=true,goldenaxe=true,goldenpickaxe=true,spear=true,armorwood=true,
    winterhat=true,earmuffshat=true,strawhat=true,rainhat=true,umbrella=true}
local foods = {
    berries=true,berries_cooked=true,berries_juicy=true,berries_juicy_cooked=true,carrot=true,carrot_cooked=true,
    seeds=true,seeds_cooked=true,meatballs=true,perogies=true,honeynuggets=true,taffy=true,trailmix=true,
    honey=true,cookedsmallmeat=true,cookedmeat=true,butterflywings=true,
}
Vitals.foods=foods
supplies.charcoal=true supplies.ice=true
for _,name in ipairs({"bird_egg","bird_egg_cooked","birdtrap","papyrus","cutreeds","acorn","acorn_cooked","perogies","trailmix","panflute","armormarble"}) do supplies[name]=true end
supplies.beef_bell=true supplies.canary=true supplies.canary_poisoned=true supplies.pumpkin=true supplies.pumpkin_seeds=true
for _,name in ipairs({"thulecite","thulecite_pieces","nightmarefuel","livinglog","purplegem","redgem","bluegem","greengem","orangegem","yellowgem","petals_evil",
    "kelp","oar","boat_item","boat_grass_item","fossil_piece","shadowheart","atrium_key","cutlichen","cave_banana","tophat","rabbit","shovel","hammer","lantern","lightbulb","footballhat","hambat","nightsword","ruinshat","armorruins","ruins_bat","marble","gears","boneshard","tentaclespike"}) do supplies[name]=true end
for _,name in ipairs({"purpleamulet","skeletonhat","armorskeleton","thurible","footballhat","hambat","nightsword","ruinshat","armorruins","ruins_bat","tentaclespike","shovel","hammer","lantern","razor","torch","beef_bell"}) do tools[name]=true end
for _,key in ipairs({"pigskin","cutstone","monstermeat","cookedmonstermeat","bonestew","meat_dried","smallmeat_dried","monstermeat_dried","transistor","rope","beefalowool","silk","froglegs","drumstick","red_cap","green_cap","blue_cap"}) do supplies[key]=true end
foods.froglegs_cooked=true foods.drumstick_cooked=true foods.batwing_cooked=true foods.bird_egg_cooked=true
foods.kelp=true foods.kelp_cooked=true foods.kelp_dried=true foods.cave_banana=true foods.cave_banana_cooked=true foods.cutlichen=true
foods.bonestew=true foods.smallmeat_dried=true foods.meat_dried=true
foods.acorn_cooked=true
foods.bunnystew=true
foods.jammypreserves=true foods.ratatouille=true foods.dragonpie=true foods.honeyham=true
foods.fishmeat_small_cooked=true foods.eel_cooked=true
foods.fishsticks=true supplies.fishsticks=true
foods.surfnturf=true supplies.surfnturf=true
for _,k in ipairs({"fishingrod","pondfish","pondeel","fishmeat_small","eel","fishmeat_small_cooked","eel_cooked","trap"}) do supplies[k]=true end
supplies.bunnystew=true
foods.cactus_meat_cooked=true
foods.cactus_flower=true
foods.blue_cap=true
supplies.acorn=true
supplies.acorn_cooked=true
for _,name in ipairs({"corn","pumpkin","eggplant","durian","pomegranate","dragonfruit","watermelon","tomato","potato","onion","asparagus","pepper","garlic"}) do
    foods[name]=true
    foods[name.."_cooked"]=true
    supplies[name]=true
    supplies[name.."_cooked"]=true
end
for _,name in ipairs({"farm_plow_item","farm_hoe","heatrock"}) do supplies[name]=true tools[name]=true end
local materialNames={cutgrass="草",twigs="树枝",log="木头",rocks="石头",flint="燧石",goldnugget="金块",
    berries="浆果",berries_juicy="多汁浆果",pinecone="松果",nitre="硝石",carrot="胡萝卜",seeds="种子"}
local function clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

-- A tool or weapon in the hand remains a physical part of this inventory.
-- Count it once, including the last remaining use. This also lets real
-- equipment set bonuses take effect while fighting.
local handTools={voidcloth_boomerang=true,icestaff=true,spear=true,fishingrod=true,whip=true,bullkelp_root=true,hambat=true,nightsword=true,tentaclespike=true,sword_lunarplant=true,voidcloth_scythe=true,ruins_bat=true}
local function inHand(i,k)
    if not handTools[k] then return end
    local item=i.components.inventory:GetEquippedItem(EQUIPSLOTS.HANDS)
    if item and item.prefab==k then return item end
end
function Vitals.count(inst, name)
    local _,count=inst.components.inventory:Has(name,1)
    return (count or 0)+(inHand(inst,name) and 1 or 0)
end
function Vitals.find(inst, name)
    return inHand(inst,name) or inst.components.inventory:FindItem(function(item) return item.prefab==name end)
end
-- Forged equipment at zero durability remains in the inventory for later
-- repair. Search past it without selling, dropping or consuming the item.
function Vitals.usableGear(inst,k)
    local function usable(o)
        return o and o.prefab==k and not o:HasTag("broken") and
            (not o.components.finiteuses or o.components.finiteuses:GetUses()>0) and
            (not o.components.armor or o.components.armor:GetPercent()>0)
    end
    local held=inHand(inst,k)
    if usable(held) then return held end
    return inst.components.inventory:FindItem(usable)
end
function Vitals.canStack(inst,name)
    local held=name and Vitals.find(inst,name)
    return held and held.components.stackable and not held.components.stackable:IsFull()
end

function Vitals.bag(inst)
    local counts = {grass=0,twigs=0,food=0}
    for _, item in pairs(inst.components.inventory.itemslots) do
        local amount = item.components.stackable and item.components.stackable:StackSize() or 1
        local name = item.prefab == "cutgrass" and "grass" or item.prefab
        counts[name] = (counts[name] or 0) + amount
        if Vitals.edible(item) and inst.cf_orderFood~=name then counts.food = counts.food + amount end
        if item.components.finiteuses then counts[name .. "_uses"]=(counts[name.."_uses"] or 0)+item.components.finiteuses:GetUses() end
        if name=="heatrock" and item.components.fueled then
            local cycles=math.ceil(item.components.fueled:GetPercent()*(TUNING.HEATROCK_NUMUSES or 8)-.001)
            counts.heatrock_uses=math.max(counts.heatrock_uses or 0,cycles)
        end
        if (name=="torch" or name=="lantern") and item.components.fueled then
            counts[name.."_pct"]=math.ceil(item.components.fueled:GetPercent()*100)
        end
    end
    local body=inst.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY)
    if body and body.components.armor then counts.armor_pct=math.ceil(body.components.armor:GetPercent()*100) end
    local hat=inst.components.inventory:GetEquippedItem(EQUIPSLOTS.HEAD)
    local hand=inst.components.inventory:GetEquippedItem(EQUIPSLOTS.HANDS)
    if hand and hand.prefab=="spear" then
        counts.wearing_spear=1
        counts.spear=(counts.spear or 0)+1
        counts.spear_uses=(counts.spear_uses or 0)+(hand.components.finiteuses and hand.components.finiteuses:GetUses() or 0)
    end
    if hand and hand.prefab=="lantern" and hand.components.fueled then
        counts.lantern=(counts.lantern or 0)+1
        counts.wearing_lantern=1
        counts.lantern_pct=math.ceil(hand.components.fueled:GetPercent()*100)
    end
    if hand and (handTools[hand.prefab] and hand.prefab~="spear" or hand.prefab=="oceanfishingrod" or hand.prefab=="umbrella" or hand.prefab=="grass_umbrella" or hand.prefab=="oar" or hand.prefab=="oar_driftwood") then
        counts[hand.prefab]=(counts[hand.prefab] or 0)+1
        if hand.components.fueled then counts[hand.prefab.."_pct"]=math.ceil(hand.components.fueled:GetPercent()*100) end
        if hand.components.finiteuses then counts[hand.prefab.."_uses"]=(counts[hand.prefab.."_uses"] or 0)+hand.components.finiteuses:GetUses() end
    end
    if body and body.prefab=="armorruins" then counts.wearing_ruins=1 end
    if body and body.prefab=="armor_lunarplant" then counts.wearing_lunar=1 end
    if body and body.prefab=="armor_voidcloth" then counts.wearing_void=1 end
    if body and body.prefab=="armordreadstone" then counts.wearing_dread=1 end
    if body and body.prefab=="armormarble" then counts.wearing_marble=1 end
    if hat then
        counts[hat.prefab]=(counts[hat.prefab] or 0)+1
        if hat.components.armor then counts[hat.prefab.."_pct"]=math.ceil(hat.components.armor:GetPercent()*100) end
        if hat.components.fueled then counts[hat.prefab.."_pct"]=math.ceil(hat.components.fueled:GetPercent()*100) end
    end
    if inst.cf.warmKit then counts.campfire_kit=1 end
    if inst.cf.coolKit then counts.coldfire_kit=1 end
    if inst.cf.cageKit then counts.birdcage_kit=1 end
    if inst.cf.scareKit then counts.scarecrow_kit=1 end
    return counts
end

local basicNames={grass="草",meat="大肉",monstermeat="怪物肉",smallmeat="小肉",cutstone="石砖",pigskin="猪皮",boards="木板",rope="绳子",
    axe="斧头",pickaxe="镐子",spear="长矛",heatrock="暖石",beef_bell="牛铃",charcoal="木炭",ice="冰",bonestew="肉汤",meatballs="肉丸",bunnystew="兔肉炖菜"}
for k,v in pairs({armor_lunarplant="亮茄盔甲",lunarplanthat="亮茄头盔",sword_lunarplant="亮茄剑",
    armor_voidcloth="虚空长袍",voidclothhat="虚空风帽",voidcloth_scythe="暗影收割者",dreadstonehat="绝望石头盔",armordreadstone="绝望石盔甲"}) do
    basicNames[k]=v supplies[k]=true tools[k]=true
end
basicNames.gestalt_cage="幻灵捕获机" basicNames.gestalt_cage_filled3="捕获的天体仇灵"
basicNames.campfire_kit="预制营火"
basicNames.coldfire_kit="预制冷火"
basicNames.horrorfuel="纯粹恐惧" basicNames.voidcloth="暗影碎布"
basicNames.voidcloth_boomerang="虚空回旋镖" basicNames.icestaff="冰魔杖" basicNames.boatpatch="船补丁" basicNames.whip="三尾猫鞭" basicNames.bullkelp_root="海带根"
basicNames.boat_item="木船套装" basicNames.boat_grass_item="草筏套装" basicNames.oar="船桨"
basicNames.oceanfishingrod="海钓竿" tools.oceanfishingrod=true supplies.oceanfishingrod=true
basicNames.trap="陷阱" basicNames.fishingrod="钓鱼竿" basicNames.armorwood="木甲" basicNames.farm_plow_item="耕地机"
basicNames.purpleamulet="梦魇护符" basicNames.shadowheart="暗影心脏" basicNames.fossil_piece="化石碎片" basicNames.atrium_key="远古钥匙"
basicNames.earmuffshat="兔耳罩" basicNames.winterhat="冬帽" basicNames.torch="火把"
basicNames.surfnturf="海鲜牛排" basicNames.fishsticks="炸鱼排" basicNames.multitool_axe_pickaxe="多用斧镐" basicNames.pickaxe_lunarplant="亮茄粉碎者" basicNames.vault_pillar_guard_piece="戍卫塔零件"
supplies.multitool_axe_pickaxe=true tools.multitool_axe_pickaxe=true
for k,v in pairs({silk="蛛丝",livinglog="活木",nightmarefuel="噩梦燃料",petals_evil="恶魔花瓣",redgem="红宝石",bluegem="蓝宝石",purplegem="紫宝石",
    greengem="绿宝石",orangegem="橙宝石",yellowgem="黄宝石",thulecite="铥矿",thulecite_pieces="铥矿碎片",tophat="高礼帽",marble="大理石",
    spidergland="蜘蛛腺体",gears="齿轮",moonrocknugget="月岩",houndstooth="犬牙",beefalowool="牛毛",boneshard="骨头碎片",shovel="铲子",hammer="锤子",
    footballhat="橄榄球头盔",hambat="火腿棒",nightsword="暗夜剑",ruinshat="铥矿皇冠",armorruins="铥矿甲",ruins_bat="铥矿棒",tentaclespike="触手尖刺",
    beardhair="胡须",rabbit="活兔子",nitre="硝石",pinecone="松果",twiggy_nut="多枝树果",cutgrass="草"}) do basicNames[k]=v end
for k,v in pairs({perogies="饺子",trailmix="什锦干果",jammypreserves="果酱",ratatouille="蔬菜杂烩",dragonpie="火龙果派",honeyham="蜜汁火腿",honeynuggets="蜜汁卤肉",
    fishingrod="淡水钓竿",fishmeat_small="小鱼块",pondfish="池塘鱼",pondeel="活鳗鱼",eel="鳗鱼",fishmeat_small_cooked="熟小鱼块",eel_cooked="烤鳗鱼",
    green_cap="绿蘑菇",red_cap="红蘑菇",blue_cap="蓝蘑菇",cutreeds="芦苇",birdtrap="捕鸟器",bird_egg="鸟蛋",
    lantern="提灯",lightbulb="荧光果",cactus_meat="仙人掌肉",trap="陷阱",healing_salve="治疗药膏"}) do basicNames[k]=v end
basicNames.cookedsmallmeat="熟小肉" basicNames.cookedmeat="熟大肉" basicNames.acorn="桦栗果"
basicNames.berries_cooked="烤浆果" basicNames.berries_juicy_cooked="烤多汁浆果"
basicNames.cutlichen="苔藓" basicNames.cave_banana="洞穴香蕉" basicNames.cave_banana_cooked="烤香蕉"
basicNames.carrot_cooked="烤胡萝卜" basicNames.cactus_meat_cooked="烤仙人掌" basicNames.acorn_cooked="烤桦栗果"
function Vitals.label(key)
    return basicNames[key] or materialNames[key] or STRINGS.NAMES[string.upper(key)] or key
end
function Vitals.pack(b)
    local parts={}
    for key,n in pairs(b) do
        if key~="food" and not key:match("^wearing_") and not string.find(key,"_pct$") and not string.find(key,"_uses$") and n>0 then
            local name=Vitals.label(key)
            local uses=b[key.."_uses"]
            local pct=b[key.."_pct"]
            table.insert(parts,name.."×"..n..(uses and " 余"..uses.."次" or pct and " "..pct.."%" or ""))
        end
    end
    if b.armor_pct then table.insert(parts,(b.wearing_lunar and "亮茄盔甲" or b.wearing_void and "虚空长袍" or b.wearing_dread and "绝望石盔甲" or b.wearing_ruins and "铥矿甲" or b.wearing_marble and "大理石甲" or "身穿木甲").." "..b.armor_pct.."%") end
    table.sort(parts)
    return parts
end
function Vitals.summary(inst)
    local parts,rows=Vitals.pack(Vitals.bag(inst)),{}
    for i=1,#parts,5 do table.insert(rows,table.concat(parts,"、",i,math.min(#parts,i+4))) end
    if #rows==0 then rows[1]="背包是空的" end
    return rows
end
function Vitals.canmake(inst, name)
    local recipe = AllRecipes[name]
    if not recipe or inst.components.inventory:IsFull() and name~="torch" and name~="campfire" then return false end
    for _, part in ipairs(recipe.ingredients) do
        if not inst.components.inventory:Has(part.type,part.amount) then return false end
    end
    return true
end

function Vitals.canFire(inst)
    return inst.cf.warmKit or Vitals.canmake(inst,"campfire")
end

function Vitals.pay(inst, name)
    if not Vitals.canmake(inst,name) then return false end
    for _, part in ipairs(AllRecipes[name].ingredients) do
        inst.components.inventory:ConsumeByName(part.type,part.amount)
    end
    return true
end

function Vitals.make(inst, name)
    if not Vitals.canmake(inst,name) then return nil end
    local product = SpawnPrefab(name)
    if product then
        Vitals.pay(inst,name)
        inst.components.inventory:GiveItem(product,nil,inst:GetPosition())
    end
    return product
end

local function edible(item)
    local food = item.components.edible
    return food and foods[item.prefab] and food:GetHealth() >= 0 and food:GetHunger() > 0 and (food:GetSanity()>=0 or item.prefab=="blue_cap" or item.prefab=="cutlichen")
        and not (item.components.perishable and item.components.perishable:IsSpoiled())
end

Vitals.edible=edible
-- Edible.temperaturedelta is a temporary change to the thermal environment.
-- It is not an instantaneous change to body temperature. Meals replace one
-- another's effect. The remaining duration survives saving and travel.
local function mealTemperature(inst,food)
    if (food.temperatureduration or 0)<=0 or (food.temperaturedelta or 0)==0 then return end
    inst.cf.belly=food.temperaturedelta*(1-(food.chill or 0))
    inst.cf.bellyTime=food.temperatureduration
end
function Vitals.morale(inst,amount)
    local mind=inst.components.sanity
    if mind then
        mind:DoDelta(amount,true)
        inst.cf.spirit=clamp(mind.current,0,mind.max)
    else inst.cf.spirit=clamp(inst.cf.spirit+amount,0,inst.cf.maxspirit) end
end
function Vitals.soothe(inst,keepMedicine)
    local mind=inst.components.sanity
    if not mind or mind:GetPercent()>.43 or not mind:IsInsanityMode() or inst.cf_cookingOrder then return false end
    local best,value
    for _,item in pairs(inst.components.inventory.itemslots) do
        local k,f=item.prefab,item.components.edible
        if f and (k=="green_cap_cooked" or k=="cactus_meat_cooked" or k=="taffy" or k=="trailmix" or k=="perogies")
            and not (keepMedicine and (k=="perogies" or k=="trailmix"))
            and not (item.components.perishable and item.components.perishable:IsSpoiled()) and k~=inst.cf_orderFood and
            inst.components.health.currenthealth+f:GetHealth(inst)>15 and f:GetSanity(inst)>=5 and
            (not value or f:GetSanity(inst)>value) then
            best,value=item,f:GetSanity(inst)
        end
    end
    if not best then return false end
    local f,k=best.components.edible,best.prefab
    inst.components.health:DoDelta(f:GetHealth(inst),false,"food")
    inst.components.hunger:DoDelta(f:GetHunger(inst))
    mealTemperature(inst,f)
    Vitals.morale(inst,value)
    inst.components.inventory:ConsumeByName(k,1)
    inst.sg:GoToState("eat")
    print("[Campfire] CALM_FOOD",inst.prefab,k,math.floor(mind.current))
    return true
end
function Vitals.coolSnack(inst)
    local item=Vitals.find(inst,"ice")
    local meal=item and item.components.edible
    if not meal or not meal.temperaturedelta or meal.temperaturedelta>=0 or not meal.temperatureduration or meal.temperatureduration<=0 then return false end
    local i=inst.components.inventory
    local used=i:RemoveItem(item,false)
    if not used then return false end
    local edible=used.components.edible
    mealTemperature(inst,edible)
    inst.components.hunger:DoDelta(edible:GetHunger(inst))
    inst.components.health:DoDelta(edible:GetHealth(inst),false,"food")
    Vitals.morale(inst,edible:GetSanity(inst))
    used:Remove()
    inst.sg:GoToState("eat")
    print("[Campfire] COOL_SNACK",inst.prefab,math.floor(inst.cf.temperature))
    return true
end
-- An urgent bite can pass directly from one companion's hand to the
-- other's mouth. Transfer the actual food unit before applying its effects.
local function bite(inst,unit)
    local meal=unit.components.edible
    local result=unit.prefab
    inst.components.hunger:DoDelta(meal:GetHunger(inst))
    mealTemperature(inst,meal)
    inst.components.health:DoDelta(meal:GetHealth(inst),false,"food")
    Vitals.morale(inst,meal:GetSanity(inst))
    unit:Remove()
    print("[Campfire] ATE",inst.prefab,result,math.floor(inst.components.hunger.current))
    inst.sg:GoToState("eat")
    return result
end
function Vitals.feed(giver,inst)
    if not giver or not inst or inst==giver or not inst:IsValid() or not giver:IsValid() or
        inst.cf.down or giver.cf.down or not giver:IsNear(inst,2.45) or
        inst.components.hunger.current>=30 or inst.sg:HasStateTag("busy") then return false end
    local inv=giver.components.inventory
    local chosen,gain=nil,0
    for _,o in pairs(inv.itemslots) do
        local f=o.components.edible
        if f and edible(o) and o.prefab~=giver.cf_orderFood and f:GetHealth(inst)>=0 and
            f:GetSanity(inst)>=0 and f:GetHunger(inst)>gain and
            not (o.components.perishable and o.components.perishable:IsSpoiled()) then
            chosen,gain=o,f:GetHunger(inst)
        end
    end
    if not chosen then return false end
    local unit=inv:RemoveItem(chosen,false)
    if not unit then return false end
    local name=bite(inst,unit)
    print("[Campfire] FED",giver.prefab,inst.prefab,name,math.floor(gain))
    return true
end
function Vitals.eat(inst,preferred)
    local food,best=nil,-math.huge
    for _,item in pairs(inst.components.inventory.itemslots) do
        if edible(item) and inst.cf_orderFood~=item.prefab and (not preferred or item==preferred) then
            local score=item.components.edible:GetHunger(inst)
            if item.components.perishable then score=score+(1-item.components.perishable:GetPercent())*25 end
            if item.prefab=="seeds" then score=score-35 end
            -- Cut lichen lasts only two days. Take the real sanity penalty
            -- when it is the only food, especially on a long walk back.
            if item.prefab=="cutlichen" and inst.cf.spirit<34 then
                score=score-38
                if inst.components.hunger.current>65 then score=-math.huge end
            end
            if item.prefab=="blue_cap" and inst.cf.spirit<45 and inst.components.hunger.current>22 then score=-math.huge end
            if score>best then food,best=item,score end
        end
    end
    if not food then return nil end
    local unit=inst.components.inventory:RemoveItem(food,false)
    if unit then return bite(inst,unit) end
end

-- Make room for the next pickup without dropping tools, food or materials for the current building.
function Vitals.makeRoom(inst,needed)
    local inv=inst.components.inventory
    if inv:GetNumSlots()-inv:NumItems()>=needed then return true end
    for _,item in ipairs({"spoiled_food","nitre","twiggy_nut","pinecone"}) do
        local w=TheWorld.state
        local saveCoolant=item=="nitre" and not inst.cf.coolKit and
            (w.issummer or w.isspring and (w.remainingdaysinseason or 21)<=6)
        local spare=not saveCoolant and Vitals.find(inst,item)
        if spare then
            local dropped=inv:DropItem(spare,true,true)
            if dropped then dropped.cf_skip=GetTime()+160 end
            if inv:GetNumSlots()-inv:NumItems()>=needed then return true end
        end
    end
    return false
end

-- Grilled green caps can help sanity, but do not restore hunger. Only
-- invite roasting them when the actor has a way to cook for morale.
function Vitals.mustCook(inst,reliefAtFire)
    local hungry=inst.components.hunger.current
    if inst.cf.spirit<inst.cf.maxspirit*.46 and not inst.cf_cookingOrder then
        local relief=reliefAtFire and hungry>=28 and Vitals.find(inst,"green_cap") or Vitals.find(inst,"cactus_meat")
        if relief and relief.components.cookable and not (relief.components.perishable and relief.components.perishable:IsSpoiled()) then return relief end
    end
    local choice=inst.components.inventory:FindItem(function(item)
        if not item.components.cookable or not item.components.edible or inst.cf_cookingOrder and inst.components.hunger.current>22 then return false end
        if item.components.perishable and item.components.perishable:IsSpoiled() then return false end
        return reliefAtFire and hungry>=28 and item.prefab=="green_cap" and inst.cf.spirit<inst.cf.maxspirit*.46 or item.prefab=="acorn" or item.prefab=="meat" or item.prefab=="froglegs" or item.prefab=="drumstick" or item.prefab=="batwing" or item.prefab=="smallmeat" or item.prefab=="cactus_meat"
            or item.prefab=="potato" or item.prefab=="eggplant" or item.prefab=="fishmeat_small" or item.prefab=="eel"
    end)
    if choice then return choice end
    if reliefAtFire and hungry<30 and not inst.cf_cookingOrder and inst.cf_orderFood~="monstermeat" and
        not Vitals.find(inst,"cookedmonstermeat") and Vitals.bag(inst).food==0 then
        local raw=Vitals.find(inst,"monstermeat")
        if raw and raw.components.cookable and not (raw.components.perishable and raw.components.perishable:IsSpoiled()) then return raw end
    end
end

-- A starving survivor can accept the real downside of raw meat instead of walking
-- past it forever. Do not spend promised dishes or eat spoiled/poisonous items.
function Vitals.recover(inst,deliberate)
    local health=inst.components.health
    local missing=health.maxhealth-health.currenthealth
    if missing<22 then return false end
    local gland=Vitals.find(inst,"spidergland")
    if gland and health:GetPercent()<(deliberate and .77 or .58) and gland.components.healer and gland.components.healer:Heal(inst,inst) then
        inst.sg:GoToState("eat")
        print("[Campfire] HEALED",inst.prefab,"spidergland",math.floor(health.currenthealth))
        return true
    end
    local best,gain
    for _,item in pairs(inst.components.inventory.itemslots) do
        if item.prefab~=inst.cf_orderFood and edible(item) then
            local food=item.components.edible
            local delta=food:GetHealth(inst)
            local calm=food:GetSanity(inst)
            if delta>=6 and (calm>=0 or inst.cf.spirit+calm>32) and (not gain or delta>gain) then
                if inst.components.hunger.current<120 or delta>=15 or health:GetPercent()<.4 then best,gain=item,delta end
            end
        end
    end
    if best then return Vitals.eat(inst,best)~=nil end
    return false
end
function Vitals.ration(inst)
    local hunger=inst.components.hunger.current
    if hunger>20 then return false end
    local best,value=nil,-math.huge
    for _,i in pairs(inst.components.inventory.itemslots) do
        local k=i.prefab
        if (k=="meat" or k=="smallmeat" or k=="froglegs" or k=="drumstick" or k=="cactus_meat"
               or k=="cookedmonstermeat" or k=="monstermeat" and hunger<7 or k=="ice" and
                    (inst.cf.temperature>42 or hunger<5 and (inst.cf.temperature<=TUNING.COLD_FOOD_CHILLING_THRESHOLD
                        or (inst.cf.bellyTime or 0)<=0))
               or k=="bird_egg" or k=="batwing" or k=="cutlichen" or k=="kelp" or k=="kelp_cooked" or k=="potato" or k=="eggplant"
               or k=="green_cap" and hunger<6 and inst.cf.spirit>75 or k=="red_cap" and hunger<3 and inst.components.health.currenthealth>55
               or k=="fishmeat_small" or k=="eel") and
               k~=inst.cf_orderFood and i.components.edible and not (i.components.perishable and i.components.perishable:IsSpoiled()) then
            local f=i.components.edible
            local hp,spirit=f:GetHealth(inst),f:GetSanity(inst)
            local score=f:GetHunger(inst)+hp*.6+spirit*.4
            if f:GetHunger(inst)>0 and (hp>=0 or hp+inst.components.health.currenthealth>(hunger<4 and 10 or 28))
                and (spirit>=0 or inst.cf.spirit+spirit>12 or hunger<6 and hp>=0 or hunger<3 and inst.components.health.currenthealth+hp>38)
                and score>value then
                best=i value=score
            end
        end
    end
    if not best then return false end
    local f=best.components.edible
    local k=best.prefab
    inst.components.health:DoDelta(f:GetHealth(inst),false,"food")
    inst.components.hunger:DoDelta(f:GetHunger(inst))
    Vitals.morale(inst,f:GetSanity(inst))
    mealTemperature(inst,f)
    inst.components.inventory:ConsumeByName(k,1)
    inst.sg:GoToState("eat")
    print("[Campfire] RATION",inst.prefab,k,math.floor(inst.components.hunger.current))
    return true
end
function Vitals.release(inst, before)
    local inv = inst.components.inventory
    local delivered = {}
    local foodkept = false
    for slot = 1, inv:GetNumSlots() do
        local item = inv:GetItemInSlot(slot)
        if item and not tools[item.prefab] then
            local stack = item.components.stackable
            local amount = stack and stack:StackSize() or 1
            local name = item.prefab == "cutgrass" and "grass" or item.prefab
            local keep = before and math.min(before[name] or 0,amount) or 0
            if before then before[name]=math.max(0,(before[name] or 0)-keep) end
            if not foodkept and edible(item) and inst.components.hunger:GetPercent() < .42 then
                keep=math.max(1,keep)
                foodkept=true
            end
            if keep>=amount then item=nil elseif keep>0 then item=stack:Get(amount-keep) end
            if item then
                local amount = item.components.stackable and item.components.stackable:StackSize() or 1
                local key = item.prefab
                local dropped = inv:DropItem(item,true,true)
                if dropped then
                    dropped.cf_delivered = true
                    table.insert(delivered,(materialNames[key] or key) .. "×" .. amount)
                end
            end
        end
    end
    return #delivered>0 and table.concat(delivered,"，") or nil
end

local function heldLantern(inst)
    local lamp=inst.components.inventory:GetEquippedItem(EQUIPSLOTS.HANDS)
    if lamp and lamp.prefab=="lantern" and lamp.components.fueled then return lamp end
end
local function charge(inst,lamp,giver)
    local f=lamp and lamp.components.fueled
    if not f or f:GetPercent()>(giver and .73 or .16) then return false end
    local bulb=Vitals.find(giver or inst,"lightbulb")
    if not bulb or not bulb.components.fuel or not f:CanAcceptFuelItem(bulb) then return false end
    if giver and f.maxfuel-f.currentfuel<bulb.components.fuel.fuelvalue*.92 then return false end
    local inv=(giver or inst).components.inventory
    local one=inv:RemoveItem(bulb,false)
    if not one then return end
    if f:TakeFuelItem(one,inst) then
        print("[Campfire] LANTERN_FUEL",inst.prefab,math.ceil(f:GetPercent()*100))
        if inst.cf.lampActive and heldLantern(inst)==lamp then inst.cf.torch=math.ceil(f.currentfuel) end
        return true
    elseif one:IsValid() then inv:GiveItem(one) end
    return false
end
function Vitals.topUp(inst,giver)
    if not giver or not inst:IsNear(giver,2.45) or giver.cf.down or inst.cf.down then return false end
    return charge(inst,heldLantern(inst) or Vitals.find(inst,"lantern"),giver)
end
local function useLantern(inst)
    local inv=inst.components.inventory
    local lamp=heldLantern(inst) or Vitals.find(inst,"lantern")
    if not lamp or not lamp.components.fueled then return false end
    charge(inst,lamp)
    if lamp.components.fueled:IsEmpty() then return false end
    if heldLantern(inst)~=lamp and not inv:Equip(lamp) then return false end
    if heldLantern(inst)~=lamp or not lamp.components.fueled.consuming then return false end
    if lamp._light and lamp._light:IsValid() then lamp._light.entity:SetCanSleep(false) end
    inst.cf.lampActive=true
    inst.cf.torch=math.ceil(lamp.components.fueled.currentfuel)
    inst.Light:Enable(false)
    print("[Campfire] LANTERN_ON",inst.prefab,inst.cf.torch)
    return true
end
function Vitals.reserveSeconds(inst)
    local sum=0
    for _,item in pairs(inst.components.inventory.itemslots) do
        if item.prefab=="torch" or item.prefab=="lantern" then
            if item.components.fueled then sum=sum+math.floor(item.components.fueled.currentfuel) end
        end
    end
    return sum
end
function Vitals.canLight(inst)
    local lamp=Vitals.find(inst,"lantern")
    if lamp and lamp.components.fueled and (not lamp.components.fueled:IsEmpty() or Vitals.find(inst,"lightbulb")) then return true end
    return Vitals.reserveSeconds(inst)>0 or Vitals.canmake(inst,"torch")
end
function Vitals.light(inst,heatOnly)
    local replace=heatOnly and heldLantern(inst)
    if inst.cf.torch>0 and not replace then return true end
    if not heatOnly and useLantern(inst) then return true end
    local spare
    for _,i in pairs(inst.components.inventory.itemslots) do
        local f=i.components.fueled
        if i.prefab=="torch" and f and f.currentfuel>=1 and (not spare or f.currentfuel<spare.components.fueled.currentfuel) then
            spare=i
        end
    end
    if spare and spare.components.fueled and not spare.components.fueled:IsEmpty() then
        local seconds=math.floor(spare.components.fueled:GetPercent()*(TUNING.TORCH_FUEL or 75))
        if seconds<1 then return false end
        local item=inst.components.inventory:RemoveItem(spare,true)
        if not item then return false end
        item:Remove()
        inst.cf.torch=seconds
        print("[Campfire] RELIGHT",inst.prefab,seconds)
    else
        if replace and inst.components.inventory:IsFull() then return false end
        if not Vitals.pay(inst,"torch") then return false end
        inst.cf.torch=TUNING.TORCH_FUEL or 75
    end
    if replace then
        -- A torch was consumed above. Its slot can hold the lantern even
        -- when the pack was full. Keep its actual remaining fuel intact.
        local inv=inst.components.inventory
        local lamp=inv:Unequip(EQUIPSLOTS.HANDS)
        if lamp then inv:GiveItem(lamp,nil,inst:GetPosition()) end
        inst.cf.lampActive=false
        print("[Campfire] HEAT_SWAP",inst.prefab,math.floor(inst.cf.temperature),math.floor(inst.cf.torch))
    end
    inst.Light:Enable(true)
    print("[Campfire] LIGHT",inst.prefab,TheWorld.state.phase,math.floor(inst.cf.torch))
    return true
end

-- A partly used torch keeps only the actual seconds left. A lantern always
-- uses its own fuel component, including when the owner saves or changes shards.
local function conserveLight(inst,life,canStore)
    local inv=inst.components.inventory
    local lamp=heldLantern(inst)
    if lamp then
        local f=lamp.components.fueled
        if canStore and not inv:IsFull() then
            local item=inv:Unequip(EQUIPSLOTS.HANDS)
            if item then inv:GiveItem(item) end
            life.lampActive=false life.torch=0
            inst.Light:Enable(false)
            print("[Campfire] LANTERN_OFF",inst.prefab,math.ceil(f.currentfuel))
            return
        end
        if not canStore then charge(inst,lamp) end
        if f.consuming and not f:IsEmpty() then
            life.lampActive=true life.torch=math.ceil(f.currentfuel)
            inst.Light:Enable(false)
            return
        end
    end
    if life.lampActive then
        life.lampActive=false life.torch=0 inst.Light:Enable(false)
    end
    if life.torch<=0 then return end
    life.torch=math.max(0,life.torch-1)
    if canStore and life.torch>5 and not inv:IsFull() and (not Vitals.find(inst,"torch") or
        inv:GetNumSlots()-inv:NumItems()>=3 and Vitals.count(inst,"torch")<2) then
        local torch=SpawnPrefab("torch")
        if torch then
            torch.components.fueled:SetPercent(math.min(1,life.torch/(TUNING.TORCH_FUEL or 75)))
            inv:GiveItem(torch,nil,inst:GetPosition())
            print("[Campfire] TORCH_SAVED",inst.prefab,math.floor(life.torch))
            life.torch=0
        end
    end
    if life.torch<=0 then inst.Light:Enable(false) end
end

-- Down companions cannot act or take damage. Make that state visible to
-- normal combat targeting until the heart is used, including after a load.
local function fallen(inst)
    if not inst:HasTag("notarget") then
        inst:AddTag("notarget")
        inst.cf_fallenTag=true
    end
    local p=inst:GetPosition()
    for _,e in ipairs(TheSim:FindEntities(p.x,0,p.z,30,{"_combat"},{"INLIMBO","player","campfire_friend"})) do
        local co=e.components.combat
        if co and co.target==inst then
            co:DropTarget()
            print("[Campfire] LOST_AGGRO",inst.prefab,e.prefab)
        end
    end
end
function Vitals.restore(inst, data)
    if data and data.life then
        for key, value in pairs(data.life) do
            if inst.cf[key] ~= nil then inst.cf[key] = value end
        end
    end
    if inst.components.sanity then inst.components.sanity:SetCurrent(inst.cf.spirit) end
    inst.Light:Enable(inst.cf.torch > 0 and not inst.cf.lampActive)
    if inst.cf.down then
        fallen(inst)
        inst.components.hunger:Pause()
        inst.components.health:SetInvincible(true)
        inst.sg:GoToState("down")
    end
end

function Vitals.revive(inst, helper)
    if not inst.cf.down then return false end
    inst.cf.down = false
    if inst.cf_fallenTag then inst:RemoveTag("notarget") inst.cf_fallenTag=nil end
    inst.components.health:SetInvincible(false)
    inst.components.health:SetPercent(.4)
    inst.components.hunger:SetPercent(math.max(.2,inst.components.hunger:GetPercent()))
    inst.components.hunger:Resume()
    if inst.cf.spirit<55 then Vitals.morale(inst,55-inst.cf.spirit) end
    inst.sg:GoToState("cheer")
    inst:PushEvent("cf_rescued",{helper=helper})
    return true
end

local function fireNear(i)
    return FindEntity(i,2.65,function(e)
        return (e.prefab=="firepit" or e.prefab=="campfire" or e.prefab=="coldfire" or e.prefab=="coldfirepit")
            and e.components.fueled and not e.components.fueled:IsEmpty()
            and e.components.burnable and e.components.burnable:IsBurning()
    end,nil,{"INLIMBO","burnt"})
end
-- LightWatcher can read zero outside a human's simulation cell. At that
-- instant, a real burning light should pay the normal lit night cost. The
-- native sanity component still owns the time step, weather, auras, ghosts,
-- equipment, negative modifiers and the actual change of sanity.
local function lightCorrection(i)
    local mind=i.components.sanity
    if not i.cf or i.cf.down or not mind or not mind:IsInsanityMode() or
        TheWorld.state.isday and not TheWorld:HasTag("cave") or mind.light_drain_immune_sources:Get() or
        CanEntitySeeInDark(i) or i.LightWatcher:GetLightValue()>=TUNING.SANITY_LOW_LIGHT then return 0 end
    local lamp=heldLantern(i)
    local carried=lamp and lamp.components.fueled.consuming and not lamp.components.fueled:IsEmpty() and
        lamp._light and lamp._light:IsValid() and lamp._light.Light and lamp._light.Light:IsEnabled()
    local torch=i.cf.torch>0 and not i.cf.lampActive and i.Light:IsEnabled()
    if not (carried or torch or fireNear(i)) then return 0 end
    local lit=carried or torch
    local ordinary=lit and TUNING.SANITY_NIGHT_LIGHT or TUNING.SANITY_NIGHT_MID
    return (ordinary-TUNING.SANITY_NIGHT_DARK)*mind.night_drain_mult
end
function Vitals.init(inst, key)
    local maximum = key == "lin" and 150 or 175
    inst.cf = {spirit=maximum,maxspirit=maximum,temperature=26,wet=0,torch=0,lampActive=false,belly=0,bellyTime=0,down=false,warmKit=false,coolKit=false,scareKit=false,cageKit=false,learned={}}
    inst:AddComponent("sanity")
    inst.components.sanity:SetMax(maximum)
    local otherRate=inst.components.sanity.custom_rate_fn
    inst.components.sanity.custom_rate_fn=function(i,dt)
        return (otherRate and otherRate(i,dt) or 0)+lightCorrection(i)
    end
    inst:ListenForEvent("sanitydelta",function(i)
        if i.cf then i.cf.spirit=clamp(i.components.sanity.current,0,i.components.sanity.max) end
    end)
    inst:AddComponent("hunger")
    inst.components.hunger:SetMax(150)
    inst.components.hunger:SetRate((key=="lin" and 57 or 62)/TUNING.TOTAL_DAY_TIME)
    inst.components.health:SetMinHealth(1)
    inst.components.combat:SetDefaultDamage(key=="lin" and 21 or 16)
    inst.components.combat:SetAttackPeriod(key=="lin" and 1.1 or 1.25)
    inst.components.combat:SetRange(2.3,2.8)
    inst:AddComponent("trader")
    inst.components.trader.deleteitemonaccept = false
    inst.components.trader.acceptnontradable = true
    inst.components.trader:SetAbleToAcceptTest(function(friend,item)
        return item ~= nil and (not friend.cf.down or item.prefab=="reviver")
    end)
    inst.components.trader:SetAcceptTest(function(friend, item, giver)
        if not giver or not giver:HasTag("player") or not item then return false end
        if friend.cf.down then return item.prefab == "reviver" end
        return supplies[item.prefab] == true and (item.prefab~="beef_bell" or not item:GetBeefalo())
            and friend.components.inventory:CanAcceptCount(item,1)>0
    end)
    inst.components.trader:SetOnAccept(function(friend, giver, item)
        if friend.cf.down then
            friend.components.inventory:ConsumeByName("reviver",1)
            Vitals.revive(friend,giver)
        else
            friend:PushEvent("cf_received",{giver=giver,prefab=item.prefab})
        end
    end)
    inst:ListenForEvent("minhealth",function(friend)
        if friend.cf.down then return end
        friend.cf.down = true
        friend.components.hunger:Pause()
        friend.components.health:SetInvincible(true)
        fallen(friend)
        friend.components.locomotor:Stop()
        friend.components.combat:DropTarget()
        if not friend.sg:HasStateTag("devoured") then friend.sg:GoToState("down") end
        friend:PushEvent("cf_down")
    end)
end

function Vitals.check(agent)
    local inst = agent.inst
    local life = inst.cf
    if life.down then return end
    local state = TheWorld.state
    local inv=inst.components.inventory
    local hand=inv:GetEquippedItem(EQUIPSLOTS.HANDS)
    local umbrella=hand and (hand.prefab=="umbrella" or hand.prefab=="grass_umbrella")
    local working=agent.duel or agent.prey or agent.bell or agent.fishing or agent.action=="wood" or agent.action=="mine" or
        agent.job and (agent.job.chess or agent.job.voyage or agent.job.engaged) or agent.group.boarding
    if not agent.group.boarding and not inst.sg:HasStateTag("busy") then
        if umbrella and (not state.israining or working or Vitals.dark(inst)) and not inv:IsFull() then
            local item=inv:Unequip(EQUIPSLOTS.HANDS)
            if item then inv:GiveItem(item) end
        elseif state.israining and not working and not hand and not Vitals.dark(inst) and life.torch<=0 then
            local rain=Vitals.find(inst,"umbrella") or Vitals.find(inst,"grass_umbrella")
            if rain and inv:Equip(rain) then print("[Campfire] RAIN_GEAR",agent.key,rain.prefab) end
        end
    end
    local cover=0
    if state.israining then
        for _,slot in ipairs({EQUIPSLOTS.HEAD,EQUIPSLOTS.BODY,EQUIPSLOTS.HANDS}) do
            local item=inv:GetEquippedItem(slot)
            if item and item.components.waterproofer then cover=cover+item.components.waterproofer:GetEffectiveness() end
        end
    end
    life.wet=clamp(life.wet+(state.israining and cover<1 and .65*(1-cover) or -1.2),0,100)
    local nearlight = agent.warm and agent.warm:IsValid() and inst:IsNear(agent.warm,6) and (not agent.warm.components.fueled or not agent.warm.components.fueled:IsEmpty())
    local portable=agent.cooler
    if portable and portable:IsValid() and inst:IsNear(portable,5) and portable.components.fueled and not portable.components.fueled:IsEmpty() then
        agent.warm=portable nearlight=true
    end
    local nearfire = nearlight and (agent.warm.prefab=="firepit" or agent.warm.prefab=="campfire")
    local natural=not TheWorld:HasTag("cave") and (state.isday or state.isfullmoon or life.lampActive and state.isdusk)
    local settled=nearfire and inst:IsNear(agent.warm,2.4) and agent.warm.components.fueled:GetPercent()>.14 and
        (agent.nightSafe or agent.action=="stay" or agent.reheating)
    conserveLight(inst,life,(natural and (life.lampActive or (state.temperature or 20)>8 and life.temperature>14)) or settled)
    if nearfire then life.wet=math.max(0,life.wet-2.5) end
    local cold = nearlight and (agent.warm.prefab=="coldfire" or agent.warm.prefab=="coldfirepit")
    local ambient = (state.temperature or 24) - life.wet*.08
    local hat=inst.components.inventory:GetEquippedItem(EQUIPSLOTS.HEAD)
    if not hat and ambient<12 then
        local warm=Vitals.find(inst,"winterhat") or Vitals.find(inst,"earmuffshat")
        if warm and warm.components.equippable then inst.components.inventory:Equip(warm) hat=warm end
    end
    local insulated=hat and (hat.prefab=="winterhat" or hat.prefab=="earmuffshat")
    if ambient>45 and hat and (hat.prefab=="strawhat" or hat.prefab=="eyebrellahat" or hat.prefab=="icehat") then ambient=ambient-18 end
    if nearfire then ambient=math.max(ambient,32) end
    if cold then ambient=math.min(ambient,22) end
    local stone=Vitals.find(inst,"heatrock")
    if stone and stone.components.heater then
        local heater=stone.components.heater
        local emitted,factor=heater:GetCarriedHeat(inst)
        if emitted and ((ambient<12 and heater:IsExothermic() and emitted>ambient)
                or (ambient>50 and heater:IsEndothermic() and emitted<ambient)) then
            ambient=(ambient+emitted*(factor or 1))/(1+(factor or 1))
        end
    end
    if ambient>43 and agent.shade and agent.shade:IsValid() and inst:IsNear(agent.shade,3) and not agent.shade:HasTag("stump") and not agent.shade:HasTag("burning") then ambient=ambient-15 end
    if not nearfire and life.temperature<10 and ambient<3 and (life.lampActive or life.torch<=0) and
        (Vitals.find(inst,"torch") or Vitals.canmake(inst,"torch")) and not agent.group.boarding then
        Vitals.light(inst,true)
    end
    if life.torch>0 and not life.lampActive then ambient=math.max(ambient,8) end
    if life.bellyTime>0 then
        if life.belly>0 and life.temperature<TUNING.HOT_FOOD_WARMING_THRESHOLD or
            life.belly<0 and life.temperature>TUNING.COLD_FOOD_CHILLING_THRESHOLD then ambient=ambient+life.belly end
        life.bellyTime=math.max(0,life.bellyTime-1)
    end
    local loss=insulated and (hat.prefab=="earmuffshat" and .22 or .15) or .38
    life.temperature = life.temperature + clamp((ambient-life.temperature)*(nearfire and .095 or .035),-loss,nearfire and 1.5 or .4)
    local dark = Vitals.dark(inst)
    -- Native sanity already accounts for light, nearby creatures, auras,
    -- equipped items and bedrolls. Preserve each companion's daytime morale
    -- recovery, wetness cost and familiar company without charging twice.
    local mood=(state.isday and not TheWorld:HasTag("cave") and .18 or 0)-life.wet*.001
    if inst:IsNear(agent.owner,8) and not agent.owner:HasTag("playerghost") then mood=mood+.05 end
    if not inst.sleepingbag and mood~=0 then Vitals.morale(inst,mood) end
    life.spirit=clamp(inst.components.sanity.current,0,life.maxspirit)
    if dark then
        agent.darktime=(agent.darktime or 0)+1
        if agent.darktime>=4 and Vitals.light(inst) then
            agent.darktime=0
        elseif agent.darktime>8 and agent.darktime%6==0 then
            print("[Campfire] DARK_DAMAGE",agent.key,agent.darktime,inst.LightWatcher:GetLightValue())
            inst.components.health:DoDelta(-15,false,"darkness")
        end
    else
        agent.darktime=0
    end
    if life.temperature<0 or life.temperature>68 then
        if (agent.reportCold or 0)<GetTime() then
            print("[Campfire] WEATHER_DAMAGE",agent.key,math.floor(life.temperature),math.floor(ambient))
            agent.reportCold=GetTime()+15
        end
        inst.components.health:DoDelta(-1,false,"weather")
    end
    -- Native insanity exposes the actor to shadow creatures. Do not also
    -- charge the old stand-in damage on every zero-sanity tick.
    if life.spirit<life.maxspirit*.13 and not life.frayed then
        life.frayed=true
        print("[Campfire] SANITY_LOW",agent.key,math.floor(life.spirit))
    elseif life.spirit>life.maxspirit*.32 then life.frayed=nil end
end

function Vitals.dark(inst)
    if inst.cf.torch>0 then return false end
    if not (TheWorld:HasTag("cave") or TheWorld.state.isnight) then return false end
    if TheWorld.state.isfullmoon and not TheWorld:HasTag("cave") then return false end
    if inst.LightWatcher:GetLightValue()>=.08 then return false end
    -- Away from human clients the animated flame FX may be sleeping. Only the immediate
    -- glow of an actually burning, non-empty fire counts. Extinguished pits never count.
    return fireNear(inst)==nil
end

return Vitals
