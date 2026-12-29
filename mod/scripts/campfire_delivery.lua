-- Exact quantities are credited only after a verified transfer of the requested prefab.
local Vitals=require("campfire_vitals")
local Survival=require("campfire_survival")
local Delivery={}
Delivery.goods={boards="boards",gold="goldnugget",soup="bonestew",meatballs="meatballs",bunnystew="bunnystew",pigskin="pigskin",charcoal="charcoal",ice="ice",
    wood="log",mine="rocks",twigs="twigs",grass="cutgrass",flint="flint"}
Delivery.names={boards="木板",goldnugget="金块",bonestew="肉汤",meatballs="肉丸",bunnystew="兔肉炖菜",pigskin="猪皮",charcoal="木炭",ice="冰块",log="木头",rocks="石头",twigs="树枝",cutgrass="草",flint="燧石"}
Delivery.goods.dumplings="perogies" Delivery.names.perogies="饺子"
Delivery.goods.trailmix="trailmix" Delivery.names.trailmix="什锦干果"
Delivery.goods.fish="pondfish" Delivery.names.pondfish="池塘鱼"
Delivery.goods.surfnturf="surfnturf" Delivery.names.surfnturf="海鲜牛排"
Delivery.goods.fishsticks="fishsticks" Delivery.names.fishsticks="炸鱼排"
local function stack(item)
    return item.components.stackable and item.components.stackable:StackSize() or 1
end
local function candidate(a,item)
    local home=a.group.home
    if not home then return end
    local anchor=Survival.inspect(a.group).camp
    local best,score=nil,math.huge
    for _,e in ipairs(TheSim:FindEntities(home.x,0,home.z,20,nil,{"INLIMBO","burnt","burning","smolder"})) do
        local box=e.prefab=="treasurechest" and e.components.container
        if box and not box:IsOpen() and not box.readonlycontainer and box:CanTakeItemInSlot(item) and box:CanAcceptCount(item,1)>0
            and (not e.cf_store or e.cf_store==a.group.session) then
            local p=e:GetPosition()
            local d=anchor and anchor:IsValid() and e:GetDistanceSqToInst(anchor) or (p.x-home.x)^2+(p.z-home.z)^2
            if d<score then best,score=e,d end
        end
    end
    return best
end
local function take(inv,item,n)
    if stack(item)>n then return item.components.stackable:Get(n) end
    return inv:RemoveItem(item,true)
end
function Delivery.carried(a,job)
    local item=Delivery.goods[job.goal]
    if not item then return 0 end
    local count=math.max(0,Vitals.count(a.inst,item)-(job.initial or 0))
    if job.produced then count=math.min(count,math.max(0,job.produced-(job.delivered or 0))) end
    return math.min(count,math.max(0,job.target-(job.delivered or 0)))
end
function Delivery.progress(a,job)
    if job.goal=="herd" then return job.kills or 0 end
    if job.unit=="trees" then return job.worked or 0 end
    if not Delivery.goods[job.goal] then return job.done or 0 end
    return (job.delivered or 0)+Delivery.carried(a,job)
end
function Delivery.step(a,finish)
    local job,inst=a.job,a.inst
    local key=Delivery.goods[job.goal]
    local inv=inst.components.inventory
    local cargo=Delivery.carried(a,job)
    local label=Delivery.names[key] or key
    job.delivered=job.delivered or 0
    job.done=job.delivered+cargo
    if cargo<=0 then
        job.unloading=nil
        if job.delivered>=job.target then
            local summary=label.."已交付"..job.delivered.."/"..job.target
            if (job.stored or 0)>0 then summary=summary.."，箱内"..job.stored end
            if (job.dropped or 0)>0 then summary=summary.."，脚边"..job.dropped end
            a.milestone="delivery"
            a.completed={goal=job.goal,amount=job.delivered,target=job.target,summary=summary}
            print("[Campfire] RECEIPT",a.key,key,job.delivered,job.stored or 0,job.dropped or 0)
            return finish(a,summary)
        end
        return
    end
    if job.destination=="keep" then
        job.unloading=nil
        if job.done>=job.target then return finish(a,label.."已备好"..job.done.."份，留在背包") end
        return
    end
    local item=Vitals.find(inst,key)
    if not item then return end
    -- Survival interruptions can take much longer than the approach timer.
    -- A detour for food is not evidence that an open chest is inaccessible.
    if (a.lastDispatchStep or 0)+2<GetTime() then
        a.unloadDest=nil a.unloadBest=nil a.unloadUntil=nil
    end
    a.lastDispatchStep=GetTime()
    local chest=job.destination=="chest" and not job.boxFailed and candidate(a,item)
    local fallback=not chest
    local dest=chest or a.owner
    if fallback and dest:HasTag("playerghost") then
        if not Survival.arrive(a,"camp") then return end
        dest=nil
    end
    a.stage=(chest and "送入营地箱" or dest and "送到队长脚边" or "送回营地").." "..job.delivered.."/"..job.target
    if a.target then a.stop(a) end
    if dest and not a.approach(a,dest,2.3) then
        local distance=inst:GetDistanceSqToInst(dest)
        if a.unloadDest~=dest or distance+2<(a.unloadBest or math.huge) then
            a.unloadDest=dest a.unloadBest=distance a.unloadUntil=GetTime()+(distance>40*40 and 40 or 12)
        elseif chest and GetTime()>(a.unloadUntil or 0) then
            if (a.deliveryRetry or 0)<1 then
                a.deliveryRetry=1
                a.unloadBest=nil a.unloadDest=nil a.unloadUntil=nil
                a.stop(a)
                require("campfire_navigation").reset(a)
                print("[Campfire] RETRY_CHEST",a.key,key,math.floor(math.sqrt(distance)))
            else
                job.boxFailed=true a.stop(a)
                print("[Campfire] CHEST_BLOCKED",a.key,key,math.floor(math.sqrt(distance)))
            end
        end
        return
    end
    a.unloadDest=nil a.unloadBest=nil a.unloadUntil=nil
    local n=math.min(cargo,stack(item))
    local credited=0
    if chest then
        local box=chest.components.container
        n=math.min(n,box:CanAcceptCount(item,n))
        if n<=0 or box:IsOpen() then return end
        local _,before=box:Has(key,1)
        local unit=take(inv,item,n)
        if not unit then return end
        box:GiveItem(unit,nil,inst:GetPosition(),false)
        local _,after=box:Has(key,1)
        credited=math.max(0,math.min(n,after-before))
        if credited<n then
            if unit:IsValid() and not unit.components.inventoryitem:IsHeld() then inv:GiveItem(unit,nil,inst:GetPosition()) end
            job.boxFailed=true
        end
        if credited>0 and chest.cf_store==a.group.session then
            chest.cf_reserved=chest.cf_reserved or {}
            chest.cf_reserved[key]=true
        end
        job.stored=(job.stored or 0)+credited
    else
        local pos=dest and dest:GetPosition() or inst:GetPosition()
        local unit=take(inv,item,n)
        if not unit then return end
        local dropped=inv:DropItem(unit,true,false,pos)
        if dropped and dropped:IsValid() and dropped.prefab==key and dropped:GetPosition():DistSq(pos)<4 then
            dropped.cf_delivered=true
            credited=math.min(n,stack(dropped))
        elseif unit:IsValid() and not unit.components.inventoryitem:IsHeld() then inv:GiveItem(unit,nil,inst:GetPosition()) end
        job.dropped=(job.dropped or 0)+credited
    end
    job.delivered=job.delivered+credited
    job.done=job.delivered+Delivery.carried(a,job)
    a.stop(a)
    if credited>0 then
        local destkey=chest and "chest" or dest and "owner" or "camp"
        require("campfire_experience").note(a,"dispatch",label,destkey,credited)
        inst.sg:GoToState("harvest")
    end
    print("[Campfire] DISPATCH",a.key,key,chest and "chest" or dest and "owner" or "camp",credited,job.delivered)
    if job.delivered>=job.target then return Delivery.step(a,finish) end
    if Delivery.carried(a,job)==0 then job.unloading=nil job.boxFailed=nil end
end
return Delivery
