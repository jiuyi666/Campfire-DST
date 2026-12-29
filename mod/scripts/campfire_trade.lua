-- A known Pig King can pay for unwanted trinkets or spare food. Gold that
-- has not physically landed and been picked up never appears in the receipt.
local V=require("campfire_vitals")
local Plans=require("campfire_plans")
local Trade={}
local meat={smallmeat=true,cookedsmallmeat=true,meat=true,cookedmeat=true,drumstick=true,drumstick_cooked=true,
    bird_egg=true,bird_egg_cooked=true,froglegs=true,froglegs_cooked=true,batwing=true,batwing_cooked=true,
    eel=true,eel_cooked=true,fishmeat_small=true,fishmeat_small_cooked=true}
local function valid(o)return o and o:IsValid() and not o:IsInLimbo() end
local function payload(i)
    local offer,score
    local b=V.bag(i)
    local ready=i.components.hunger.current>=92 or (b.food or 0)>=3 and i.components.hunger.current>=66
    for _,o in pairs(i.components.inventory.itemslots) do
        local key=o.prefab
        local trade=o.components.tradable
        local amount=trade and trade.goldvalue
        local trinket=key:match("^trinket_%d+$")
        if amount and amount>0 and (trinket or meat[key] and ready and not i.cf_cookingOrder and
            not i.cf_orderFood and (key~="meat" or (b.meat or 0)>1)) then
            local rank=(trinket and 200 or key=="meat" and 0 or 8)+amount
            if not score or rank>score then offer,score=o,rank end
        end
    end
    return offer
end
function Trade.canOffer(i)
    return payload(i)~=nil
end
local function keepAwake(king)
    if king.cf_tradeActive or king.entity:IsAwake() then return end
    king.cf_tradeActive=true
    king.entity:SetCanSleep(false)
    king:DoTaskInTime(8,function(e)
        e.cf_tradeActive=nil
        e.entity:SetCanSleep(true)
    end)
end
function Trade.step(a,ops,R)
    local j,i,now=a.job,a.inst,GetTime()
    if j.goal~="gold" or j.noTrade or j.fromBag or j.unloading or j.emergency or i.cf_orderFood or
        a.suspended or a.group.shard~="surface" or a.hazard or a.prey or a.lootSpot or a.duel then return false end
    if j.coinWait then
        if now<j.coinWait then a.stage="等猪王抛来的金块落地" a.stop(a) return true end
        j.coinWait=nil
    end
    if (j.nextTrade or 0)>now or not TheWorld.state.isday or i.components.hunger.current<49 or
        i.cf.temperature<8 or i.cf.temperature>56 or V.dark(i) then return false end
    local _,choice=Plans.preferred(a,"goldnugget")
    local king=R.nearest(a,{"pigking"})
    local asked=choice=="tradeGold" or j.method=="tradeGold"
    if not asked and (not king or not i:IsNear(king,18) or ops.closest(a,"vein",20)) then return false end
    local item=payload(i)
    if not item then j.nextTrade=now+5 return false end
    if not king and asked and a.group.land and next(a.group.land.pigking or {}) then
        king=R.route(a,{"pigking"},"猪王",ops)
        if not king then return a.way~=nil end
    end
    if not valid(king) or not king.components.trader then return false end
    if king.components.sleeper and king.components.sleeper:IsAsleep() or not king.components.trader.enabled then
        j.nextTrade=now+24 return false
    end
    if i.components.inventory:IsFull() and not V.canStack(i,"goldnugget") and
        item.components.stackable and item.components.stackable:StackSize()>1 then return false end
    a.stage="拿多余的东西去跟猪王换金子"
    keepAwake(king)
    if not R.near(a,king,king:GetPhysicsRadius(1)+1.65) then return true end
    a.stop(a)
    if king.sg and king.sg:HasStateTag("busy") then
        j.tradeWait=j.tradeWait or now
        if now-j.tradeWait<4 then return true end
        j.tradeWait=nil j.nextTrade=now+8 return false
    end
    j.tradeWait=nil
    local k=item.prefab
    local before=V.count(i,k)
    if king.components.trader:AcceptGift(i,item,1) and V.count(i,k)<before then
        i.sg:GoToState("harvest")
        j.coinWait=now+2.3 j.nextTrade=now+3.4
        a.knownAfter=0
        print("[Campfire] GOLD_TRADE",a.key,k,before-V.count(i,k),king.GUID)
        return true
    end
    j.nextTrade=now+12
    return false
end
return Trade
