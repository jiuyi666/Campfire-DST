-- Use actual wearable gear, an active endothermic fire or physical tree shade.
-- Stop risky work before crossing the damage threshold, then resume the same job.
local Vitals=require("campfire_vitals")
local Hearth=require("campfire_hearth")
local Survival=require("campfire_survival")
local Craft=require("campfire_craft")
local Nav=require("campfire_navigation")
local Climate={}
local function valid(o) return o and o:IsValid() and not o:IsInLimbo() and not o:HasTag("burnt") end
local function cooled(f)
    return valid(f) and (f.prefab=="coldfirepit" or f.prefab=="coldfire") and f.components.fueled and not f.components.fueled:IsEmpty()
end
local function notice(a,stage)
    if a.coolStage~=stage then
        a.coolStage=stage
        print("[Campfire] COOL",a.key,stage,math.floor(a.inst.cf.temperature))
    end
    a.stage=stage
end
local function release(a)
    if a.coolStage then
        a.coolStage=nil a.stage=nil
        print("[Campfire] COOLED",a.key,math.floor(a.inst.cf.temperature))
    end
    a.cooling=nil
end
local function cover(a)
    local i=a.inst
    local inv=i.components.inventory
    local hat=inv:GetEquippedItem(EQUIPSLOTS.HEAD)
    if (a.helmetUntil or 0)>GetTime() and hat and hat.components.armor then return false end
    if hat and (hat.prefab=="strawhat" or hat.prefab=="icehat" or hat.prefab=="eyebrellahat") then return false end
    local summer=Vitals.find(i,"eyebrellahat") or Vitals.find(i,"strawhat") or Vitals.find(i,"icehat")
    if summer and inv:Equip(summer) and inv:GetEquippedItem(EQUIPSLOTS.HEAD)==summer then
        print("[Campfire] SUN_HAT",a.key,summer.prefab)
        return true
    end
    if not summer and (a.job and (a.job.goal=="strawhat" or a.job.goal=="grass" and a.job.directed)) then return false end
    if not summer and Vitals.count(i,"cutgrass")>=14 and Craft.possible(i,"strawhat") then
        if Craft.execute(a,"strawhat",true) then return true end
    end
    return false
end
local function shade(o)
    return o:HasTag("tree") and not o:HasTag("stump") and not o:HasTag("burning") and not o:HasTag("smolder") and
        not o:HasTag("monster") and not o:HasTag("epic") and not o.components.combat and not o.cf_fuelCrop
end
function Climate.season()
    local w=TheWorld.state
    return not TheWorld:HasTag("cave") and (w.issummer or w.isspring and (w.remainingdaysinseason or 20)<=6)
end
local function sunhat(hat)
    return hat and (hat.prefab=="strawhat" or hat.prefab=="eyebrellahat" or hat.prefab=="icehat")
end
-- Use the same paid, buffered building recipe as other portable projects.
-- Keep the materials for a permanent pit and a night light before packing.
function Climate.pack(a,b,withdraw)
    local i,j=a.inst,a.job
    if not Climate.season() or a.group.shard=="caves" or a.group.passage or a.request or a.pending or
        a.suspended or a.target or a.lootSpot or a.bell or a.prey or a.fishing or a.duel or a.hazard or
        a.action=="stay" or a.action=="guard" or a.action=="escort" or not a.automatic or
        j and (j.directed or j.emergency or j.engaged or j.chess or j.voyage or j.goal=="coolpit" or
            j.goal=="strawhat" or j.goal=="coolpack" or j.goal=="rescuecrew" or j.goal=="grass" or j.goal=="raid") or
        TheWorld.state.isnight or i.components.hunger.current<45 or (a.sunPackAfter or 0)>GetTime() then return false end
    local camp=Survival.inspect(a.group)
    local hat=i.components.inventory:GetEquippedItem(EQUIPSLOTS.HEAD)
    local spare=sunhat(hat) and hat.components.fueled and hat.components.fueled:GetPercent()<.24 and
        not (Vitals.find(i,"strawhat") or Vitals.find(i,"eyebrellahat") or Vitals.find(i,"icehat"))
    local near=valid(camp.coolpit) and i:IsNear(camp.coolpit,18)
    local lab=valid(camp.lab) and camp.lab or camp.science
    local atBase=near or valid(lab) and i:IsNear(lab,19)
    if spare then
        if atBase and withdraw(a,"strawhat",1) then return true end
        if atBase and b.grass<16 and withdraw(a,"cutgrass",16) then return true end
        if b.grass>=15 and Craft.possible(i,"strawhat",true) and Craft.execute(a,"strawhat",true,true) then
            print("[Campfire] HAT_RESERVE",a.key,math.floor(hat.components.fueled:GetPercent()*100))
            return true
        end
    end
    if not atBase then a.sunPackAfter=GetTime()+3 return false end
    if near and TheWorld.state.issummer and i.cf.temperature>=43 and camp.coolpit.components.fueled and
        camp.coolpit.components.fueled:GetPercent()<.20 and ((b.log or 0)>1 or Survival.hasFuel(a.group)) and
        Hearth.stoke(a,camp.coolpit,.24) then a.cooler=camp.coolpit return true end
    if not i.cf.coolKit and valid(camp.coolpit) and (b.strawhat or b.eyebrellahat or b.icehat) then
        if (b.nitre or 0)<2 and withdraw(a,"nitre",2) then return true end
        if (b.nitre or 0)>=2 then
            if b.grass<7 and withdraw(a,"cutgrass",7) then return true end
            if b.grass>=6 then
                if Craft.possible(i,"fieldcool") and Craft.packCool(a) then return true end
                if not i.cf.learned.coldfire and valid(lab) and not i:IsNear(lab,7) and
                    i:IsNear(lab,21) and not Nav.obstructed(a,lab:GetPosition()) then
                    a.stage="去科技旁预做一堆冷火，出门带着"
                    if not a.approach(a,lab,4) then return true end
                end
            end
        end
    end
    a.sunPackAfter=GetTime()+4
    return false
end
function Climate.hot(a)
    local i=a.inst
    local life=i.cf
    local outdoors=TheWorld.state.temperature or 22
    if a.duel or a.bell or a.caution or i.cf.down or a.group.shard=="caves" then release(a) return false end
    if life.temperature<43 and not a.cooling or outdoors<45 and life.temperature<50 then release(a) return false end
    -- The antlion only accepts a rock far enough from ambient temperature.
    -- Give the carrier a short, safe heating window without sending them
    -- to a different tree every few steps. Real overheating still wins.
    if a.job and a.job.boss=="antlion" and a.job.chargingRock and (a.job.chargingRock>GetTime()) and
        life.temperature<64 and i.components.hunger.current>=34 then
        release(a)
        return false
    end
    if cover(a) then return true end
    local hat=i.components.inventory:GetEquippedItem(EQUIPSLOTS.HEAD)
    local protected=sunhat(hat)
    local familiar=Survival.inspect(a.group).coolpit
    local close=valid(familiar) and i:IsNear(familiar,32)
    local hungry=i.components.hunger.current
    local gettingFood=hungry<32 and a.job and (a.job.goal=="food" or a.job.goal=="hunt" or a.job.goal=="fish") and not a.duel
    local hot=life.temperature>=(gettingFood and 59 or close and outdoors>69 and 49 or protected and 60 or 54)
    if not hot and not a.cooling then return false end
    local now=GetTime()
    -- A nearby catch is often the only meal. Don't discard its target
    -- when it is safe to reach it, and don't run far on a hot afternoon.
    if gettingFood and life.temperature<63 and valid(a.target) and i:IsNear(a.target,13) and
        (a.target.components.pickable or a.target.components.inventoryitem or a.target.prefab=="trap") then
        release(a)
        return false
    end
    local stone=Vitals.find(i,"heatrock")
    local t=stone and stone.components.temperature and stone.components.temperature:GetCurrent()
    local atCold=cooled(a.cooler) and i:IsNear(a.cooler,5)
    if a.cooling and (life.temperature<=38 and (not t or t<15 or now-a.cooling>86) or life.temperature<54 and outdoors<56 or
        not atCold and not close and life.temperature<57 and protected and outdoors<=77 and not t or
        hungry<18 and life.temperature<58 or gettingFood and life.temperature<53 and now-a.cooling>7) then
        release(a)
        a.heatBreak=now+9
        return false
    end
    if (a.heatBreak or 0)>now and life.temperature<62 then return false end
    if i.components.hunger.current<24 and (Vitals.eat(i) or Vitals.ration(i)) then return true end
    if life.temperature>59 and Vitals.find(i,"ice") and (life.bellyTime or 0)<=0 and
        not (a.job and a.job.directed and a.job.goal=="ice") and Vitals.coolSnack(i) then return true end
    if not a.cooling then
        a.cooling=now
        if a.target and a.job then a.stop(a) a.action="mission" end
        a.knownAfter=0
    end
    local pit=cooled(a.cooler) and a.cooler or FindEntity(i,28,cooled,nil,{"INLIMBO","FX"})
    if not pit then
        local camp=familiar
        local budget=math.max(31,(68-life.temperature)*10+30)
        if valid(camp) and i:IsNear(camp,budget) and Hearth.ready(a,camp) and not Nav.obstructed(a,camp:GetPosition()) then pit=camp end
    end
    if pit then
        a.cooler=pit
        local dist=math.sqrt(i:GetDistanceSqToInst(pit))
        if dist>18 and (i.cf.coolKit or Craft.possible(i,"fieldcool")) and life.temperature+dist/11>=66 then pit=nil end
    end
    if pit then
        if pit.components.fueled:GetPercent()<(gettingFood and .08 or .21) and Hearth.stoke(a,pit,.34) then
            notice(a,"给冷火添柴")
            return true
        end
        if cooled(pit) then
            notice(a,"靠近冷火降温")
            if a.approach(a,pit,1.85) then
                a.warm=pit
                a.stop(a)
                if not t and life.temperature<42 then release(a) end
            elseif not i:IsNear(pit,8) and life.temperature>=66 then a.cooler=nil
            end
            return true
        end
    end
    if (not protected or life.temperature>60 or outdoors>78) and (i.cf.coolKit or Craft.possible(i,"fieldcool")) and
        (i.cf.coolKit or not (a.job and a.job.exact and a.job.goal=="grass")) and
        (a.makeCoolAfter or 0)<now and not (a.buildSpot and a.buildSpot.kind~="fieldcool") then
        notice(a,"在身边生一堆冷火")
        if Craft.execute(a,"fieldcool",true) then
            a.makeCoolAfter=now+15
            print("[Campfire] COOL_FIRE",a.key)
            return true
        elseif a.buildSpot then return true else a.makeCoolAfter=now+3 end
    end
    if (a.shadeBreak or 0)>now and life.temperature<66 then return false end
    if (a.shadeScan or 0)<now or not valid(a.shade) then
        a.shadeScan=now+2
        a.shade=FindEntity(i,42,shade,nil,{"INLIMBO","burnt","fire","withered"})
    end
    local tree=a.shade
    if valid(tree) and shade(tree) then
        notice(a,"去树荫下避暑")
        if not i:IsNear(tree,2.65) then
            if not a.approach(a,tree,2.4) then return true end
        end
        if not a.inShade or a.inShade.tree~=tree then a.inShade={tree=tree,at=now,t=life.temperature} end
        local watch=a.inShade
        if now-watch.at>=8 and (life.temperature>=watch.t-.3 or i.components.hunger.current<34) then
            a.inShade=nil
            a.shadeBreak=now+15
            a.event="树下也不凉快，得换地方找冷火或吃的"
            release(a)
            return false
        end
        a.stop(a)
        -- If direct sunlight is no longer dangerous, allow useful work again.
        if life.temperature<55 and (outdoors-(protected and 18 or 0))<65 then release(a) a.heatBreak=now+12 return false end
        if i.components.hunger.current>34 and now-a.cooling<22 and life.temperature>51 then return true end
        if life.temperature>61 and i.components.hunger.current>24 and now-a.cooling<38 then return true end
        if life.temperature<58 then release(a) a.heatBreak=now+9 return false end
        a.shadeBreak=now+12 a.inShade=nil release(a)
    end
    if life.temperature>62 and (a.action=="stay" or a.action=="guard") then
        a.event="太热了，得找能降温的地方"
    end
    return false
end
return Climate
