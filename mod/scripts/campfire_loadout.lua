-- Packing is an executable part of accepting a dangerous hunt. The ordinary
-- gathering, research and cooking actions pay the full price for every item.
local Vitals=require("campfire_vitals")
local Survival=require("campfire_survival")
local Loadout={}
local profiles={
    dragonfly={suits=4,hats=4,meals=7},
    beequeen={suits=3,hats=3,meals=5},
    toadstool={axes=3,meals=2},toadstool_dark={axes=12,meals=4},
}
local function shortage(a,name)
    if a.job.prep~=name then
        a.job.prep=name a.problem=name a.event=name a.reviewAt=GetTime()+3
        print("[Campfire] PACK",a.key,a.job.boss,name)
    end
    a.stage=name
end
local function number(i,name)
    return Vitals.count(i,name)
end
local function armor(i,slot,list)
    local total=0
    local function add(v)
        if v and list[v.prefab] and v.components.armor then total=total+v.components.armor:GetPercent() end
    end
    add(i.components.inventory:GetEquippedItem(slot))
    for _,v in pairs(i.components.inventory.itemslots) do add(v) end
    return total
end
local function healing(i)
    return number(i,"perogies")+number(i,"surfnturf")*1.5+number(i,"fishsticks")+number(i,"trailmix")*.75+number(i,"blue_cap")*.42+
           number(i,"honeyham")*.75+number(i,"dragonpie")
end
local heavy={armormarble=true,armorruins=true}
local hats={footballhat=true,ruinshat=true,wathgrithrhat=true}
local function spare(a,ops,research,kind)
    local item=kind=="marble" and "armormarble" or kind=="football" and "footballhat" or "hambat"
    if ops.closest(a,item) then return ops.acquire(a,item) end
    if not research.room(a,1,Survival.cost(a.inst,item)) then return end
    research.construct(a,kind,ops,true)
end
function Loadout.prepare(a,ops,research)
    local i,j=a.inst,a.job
    local goal=profiles[j.boss]
    if not goal then return true end
    local b=Vitals.bag(i)
    local buddy=a.group[a.key=="lin" and "man" or "lin"]
    local similar=buddy and not buddy.paused and not buddy.inst.cf.down and buddy.job and buddy.job.boss==j.boss
    local extra=similar and 0 or 1
    local healingLeft=math.ceil(goal.meals+extra-healing(i)-.001)
    local suits,hatsLeft=0,0
    if goal.suits then
        suits=math.ceil(goal.suits+extra-armor(i,EQUIPSLOTS.BODY,heavy)-.01)
        hatsLeft=math.ceil(goal.hats-armor(i,EQUIPSLOTS.HEAD,hats)-.01)
    end
    if j.kitDish then ops.prepareFood(a,j.kitDish) return false end
    if goal.axes then
        local uses=0
        for _,v in pairs(i.components.inventory.itemslots) do
            if (v.prefab=="axe" or v.prefab=="goldenaxe") and v.components.finiteuses then uses=uses+v.components.finiteuses:GetUses() end
        end
        local goalUses=(goal.axes+(j.boss=="toadstool_dark" and extra*9 or extra))*100
        if uses==0 or uses+math.min(b.twigs,b.flint or 0)*100<goalUses then
            shortage(a,"得带斧头和替换材料砍蘑菇树")
            if uses==0 then ops.tool(a,"axe")
            elseif b.twigs<math.ceil((goalUses-uses)/100) then ops.resource(a,"twigs",math.ceil((goalUses-uses)/100))
            else ops.resource(a,"flint",math.ceil((goalUses-uses)/100)) end
            return false
        end
    end
    if not b.hambat then
        shortage(a,"打一场持久战，先备火腿棒")
        spare(a,ops,research,"hambat")
        return false
    end
    if suits>0 then
        shortage(a,"大理石甲还差"..suits.."件")
        spare(a,ops,research,"marble")
        return false
    end
    if hatsLeft>0 then
        shortage(a,"头盔还差"..hatsLeft.."顶")
        spare(a,ops,research,"football")
        return false
    end
    if healingLeft>0 then
        shortage(a,"还要准备约"..healingLeft.."份回血菜")
        if ops.closest(a,"surfnturf") then ops.acquire(a,"surfnturf")
        elseif ops.fromCamp(a,"surfnturf",number(i,"surfnturf")+math.ceil(healingLeft/1.5)) then return false
        elseif ops.closest(a,"fishsticks") then ops.acquire(a,"fishsticks")
        elseif ops.closest(a,"perogies") then ops.acquire(a,"perogies")
        elseif ops.closest(a,"trailmix") then ops.acquire(a,"trailmix")
        elseif ops.fromCamp(a,"fishsticks",number(i,"fishsticks")+healingLeft) then return false
        elseif ops.fromCamp(a,"perogies",number(i,"perogies")+healingLeft) then return false
        elseif ops.fromCamp(a,"trailmix",number(i,"trailmix")+healingLeft) then return false
        else
            local nuts=b.acorn or b.acorn_cooked or ops.closest(a,"acorn") or
                TheWorld.state.isautumn and ops.closest(a,"birch") and (b.berries or b.berries_juicy)
            local pond=require("campfire_fishing").describe(a)
            local fish=b.fishmeat_small or b.eel or (b.fishingrod or (b.silk or 0)>=2) and pond and pond.distance<240
            ops.prepareFood(a,fish and "fishsticks" or nuts and "trailmix" or "dumplings")
        end
        return false
    end
    j.battleReady=true
    j.prep=nil a.problem=nil
    print("[Campfire] PACKED",a.key,j.boss,math.floor(armor(i,EQUIPSLOTS.BODY,heavy)),math.floor(armor(i,EQUIPSLOTS.HEAD,hats)),healing(i))
    return true
end
return Loadout
