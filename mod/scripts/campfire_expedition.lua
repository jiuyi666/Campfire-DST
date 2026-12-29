-- A lamp pays for light, a torch also pays for heat. A loose twig
-- cannot be reserved for both an emergency torch and a new pick.
local Vitals=require("campfire_vitals")
local Craft=require("campfire_craft")
local Expedition={}
local function portableHeat(i)
    local n=not i.cf.lampActive and i.cf.torch or 0
    for _,o in pairs(i.components.inventory.itemslots) do
        if o.prefab=="torch" and o.components.fueled then n=n+o.components.fueled.currentfuel end
    end
    return n
end
local function cost(recipe,k,fallback)
    for _,part in ipairs(AllRecipes[recipe].ingredients) do if part.type==k then return part.amount end end
    return fallback
end
-- The lead who has actually reached the ruins needs more than the
-- last few uses of a pick. Pay for replacement tools when they break.
local function refills(a,b,deep)
    if not deep or not a.job or a.job.directed or a.job.emergency or a.group.passage or
        not (a.group.journey.done or {}).researchlab3 then return 0 end
    local hits=(b.pickaxe_uses or 0)+(b.goldenpickaxe_uses or 0)
    local route=a.group.journey
    local target=route.done.ancient_altar and 68 or 82
    -- A first survey with a fresh tool can leave as soon as people and
    -- food are ready. Once we have actually found the ruins, pack for
    -- multiple statues. A nearly broken tool never counts as a fresh one.
    if hits>=math.floor((TUNING.PICKAXE_USES or 33)*.8) and not route.done.ancient_altar and
        a.job.goal~="ancient" and a.job.goal~="thule" then
        local found=false
        for _,way in pairs(route.gates or {}) do if (way.peak or 0)>=5 then found=true break end end
        if not found then return 0 end
    end
    if a.job.pickUntil and GetTime()>a.job.pickUntil then target=math.min(target,20) end
    if hits>=target then return 0 end
    return math.ceil((target-hits)/(TUNING.PICKAXE_USES or 33))
end
function Expedition.plan(a,b,deep,short)
    if a.group.shard~="surface" or not (deep or short) then return end
    local frost=TheWorld.state.iswinter
    local n=refills(a,b,deep)
    if n==0 and not frost then return end
    local i=a.inst
    local torches=frost and math.max(0,math.ceil((156-portableHeat(i))/(TUNING.TORCH_FUEL or 75))) or 0
    local heatGrass=torches*cost("torch","cutgrass",2)
    local heatTwigs=torches*cost("torch","twigs",2)
    local chips=n*cost("pickaxe","flint",2)
    local sticks=n*cost("pickaxe","twigs",2)
    local fire=frost and not i.cf.warmKit
    local logs=fire and cost("campfire","log",2) or 0
    local grass=heatGrass+(fire and cost("campfire","cutgrass",3) or 0)
    if fire and (b.log or 0)>=logs and b.grass>=grass and b.twigs>=heatTwigs and
        (deep and (b.heatrock_uses or 0)<=2 or (b.log or 0)>=5 and b.grass>=8 and b.twigs>=5) then
        return "campfire",1
    end
    if frost then
        if (b.log or 0)<logs then return "log",logs end
        if b.grass<grass then return "cutgrass",grass end
        if b.twigs<heatTwigs then return "twigs",heatTwigs end
    end
    if (b.flint or 0)<chips then return "flint",chips,true end
    if b.twigs<sticks+heatTwigs then return "twigs",sticks+heatTwigs,true end
end
function Expedition.stock(a,b,deep,short,ops,room,label)
    local k,n,pick=Expedition.plan(a,b,deep,short)
    if not k then return false end
    local i=a.inst
    if k=="campfire" then
        label(a,"暖石可能撑不住，预做一堆营火")
        return Craft.packWarm(a)
    end
    if pick then
        a.job.pickUntil=a.job.pickUntil or GetTime()+85
        label(a,"镐子不够用，备"..Vitals.label(k).."下洞换镐")
    else
        label(a,"冬天下洞，生火和火把的料分开留")
    end
    if not Vitals.canStack(i,k) and i.components.inventory:IsFull() and
        not room(a,1,{cutgrass=true,twigs=true,log=true,flint=true,thulecite=true,nightmarefuel=true,livinglog=true}) then return true end
    if ops.fromCamp(a,k,n) then return true end
    if k=="flint" and not ops.closest(a,k) and (b.pickaxe_uses or b.goldenpickaxe_uses or 0)>6 and
        ops.closest(a,"quarry") then
        ops.acquire(a,"quarry")
    else ops.resource(a,k,n) end
    return true
end
return Expedition
