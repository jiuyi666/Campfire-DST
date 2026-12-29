-- Plan a shared night around an actual fire. Keep lighting and customer cargo separate.
local Vitals=require("campfire_vitals")
local Survival=require("campfire_survival")
local Hearth={}
local Nav=require("campfire_navigation")
-- Leave the next generation of firewood near home, away from structures.
-- Do not take seeds out of a delivery or a dedicated charcoal plot.
function Hearth.replant(a,b)
    local h=a.group.home
    local now=GetTime()
    if not h or not TheWorld.state.isday or TheWorld.state.issummer or TheWorld:HasTag("cave") or
        a.target or a.request or a.pending or a.duel or a.caution or a.buildSpot or a.lootSpot or
        (a.nextPlant or 0)>now or (a.group.nextPlant or 0)>now or not a.automatic or not a.job or
        a.job.directed or a.job.emergency or a.job.goal=="pot" or a.job.goal=="charcoal" or
        (b.twiggy_nut or 0)<2 and (b.pinecone or 0)<4 then return false end
    local i=a.inst
    if i.components.hunger.current<53 or i.cf.temperature<15 then return false end
    local p=i:GetPosition()
    local d=(p.x-h.x)^2+(p.z-h.z)^2
    if d<16*16 or d>44*44 then return false end
    a.nextPlant=now+8
    local k=(b.twiggy_nut or 0)>=2 and "twiggy_nut" or "pinecone"
    local seed=Vitals.find(i,k)
    if not seed or not seed.components.deployable then return false end
    local start=math.random()*2*PI
    for n=1,8 do
        local angle=start+n*PI*.25
        local q=p+Vector3(1.9*math.cos(angle),0,1.9*math.sin(angle))
        if (q.x-h.x)^2+(q.z-h.z)^2>16*16 and seed.components.deployable:CanDeploy(q,nil,i) and
            #TheSim:FindEntities(q.x,0,q.z,5,nil,{"INLIMBO","FX"},{"structure","wall","fire","farm_plant","rabbithole","trap"})==0 and
            #TheSim:FindEntities(q.x,0,q.z,9,{"tree"},{"INLIMBO","stump"})<5 then
            local unit=i.components.inventory:RemoveItem(seed,false)
            if unit and unit.components.deployable:Deploy(q,i) then
                a.stop(a)
                i.sg:GoToState("harvest")
                a.group.nextPlant=now+21
                print("[Campfire] REPLANT",a.key,k,math.floor(q.x),math.floor(q.z))
                return true
            end
            if unit and unit:IsValid() then i.components.inventory:GiveItem(unit) end
        end
    end
    return false
end
local first={"log","pinecone","twiggy_nut"}
local projects={chest="treasurechest",lab="researchlab2",science="researchlab",magic="researchlab4",
    pighouse="pighouse",armor="armorwood",camp="firepit",pot="cookpot",shadow="researchlab3",
    spear="spear",fridge="icebox",heatrock="heatrock",lantern="lantern",rod="lightning_rod",coolpit="coldfirepit"}
function Hearth.cache(a,bag)
    if a.target or a.duel or a.drops or a.lootSpot or not a.automatic or a.suspended or
        a.job and (a.job.directed or a.job.emergency or a.job.goal=="wood" or a.job.goal=="fuel" or a.job.goal=="winterstock" or a.job.goal=="pot") or
        a.inst.components.hunger.current<50 or a.inst.cf.temperature<13 or TheWorld.state.isnight or
        (a.depositAfter or 0)>GetTime() then return false end
    local i=a.inst
    local chest=Survival.store(a.group)
    if not chest or not i:IsNear(chest,9) then return false end
    local craft=a.job and projects[a.job.goal]
    local reserved=craft and AllRecipes[craft] and Survival.cost(i,craft) or {}
    for _,entry in ipairs({{"log",6,38},{"pinecone",4,18},{"cutgrass",9,22},{"twigs",8,16}}) do
        local key,keep,goal=entry[1],entry[2],entry[3]
        local amount=Vitals.count(i,key)-math.max(keep,reserved[key] or 0)
        local held=Vitals.find(i,key)
        local dest=amount>=3 and held and not (a.justTaken and (a.justTaken[key] or 0)>GetTime()) and
            Survival.store(a.group,nil,held,1)
        if dest and i:IsNear(dest,9) then
            chest=dest
            local box=dest.components.container
            local _,stock=box:Has(key,1)
            local n=held and math.min(amount,goal-(stock or 0),held.components.stackable:StackSize(),box:CanAcceptCount(held,amount)) or 0
            if n>0 then
                if not a.approach(a,chest,2.12) then return true end
                local piece=n<held.components.stackable:StackSize() and held.components.stackable:Get(n) or i.components.inventory:RemoveItem(held,true)
                if not piece then return false end
                local added=box:GiveItem(piece,nil,i:GetPosition(),false)
                if not added and piece:IsValid() and not piece.components.inventoryitem:IsHeld() then i.components.inventory:GiveItem(piece) end
                a.depositAfter=GetTime()+8
                if added then
                    print("[Campfire] WINTER_STORE",a.key,key,n)
                    i.sg:GoToState("harvest")
                    a.stop(a)
                    return true
                end
            end
        end
    end
    return false
end
-- Count only team-owned supplies, excluding all delivery stacks. Gather
-- in trips that can be finished before dusk and keep two torches' worth
-- of material on the actor. A partner can withdraw during the same run.
local stores={{"cutgrass",18,6,"草"},{"twigs",12,5,"树枝"},{"log",8,4,"木头"}}
local function available(g,k)
    local n=0
    for _,box in ipairs(Survival.stores(g)) do n=n+Survival.available(box,k) end
    return n
end
local function put(a,k,amount)
    local i=a.inst
    local item=Vitals.find(i,k)
    local chest=item and Survival.store(a.group,nil,item,1)
    if not chest then return false end
    if a.target then a.stop(a) end
    a.stage="把越冬材料存进公用箱"
    if not a.approach(a,chest,2.1) then return true end
    local box=chest.components.container
    local stack=item.components.stackable
    local n=math.min(amount,stack:StackSize(),box:CanAcceptCount(item,amount))
    if n<=0 or box:IsOpen() or chest.cf_reserved and chest.cf_reserved[k] then return false end
    local before=Survival.available(chest,k)
    local portion=n<stack:StackSize() and stack:Get(n) or i.components.inventory:RemoveItem(item,true)
    if not portion then return false end
    box:GiveItem(portion,nil,i:GetPosition(),false)
    if portion:IsValid() and not portion.components.inventoryitem:IsHeld() then i.components.inventory:GiveItem(portion,nil,i:GetPosition()) end
    local delta=Survival.available(chest,k)-before
    if delta<=0 then return false end
    local j=a.job
    j.stored[k]=(j.stored[k] or 0)+delta
    j.attempts=0 a.noProgress=GetTime()
    i.sg:GoToState("harvest")
    a.stop(a)
    print("[Campfire] STOCKED",a.key,k,delta,available(a.group,k))
    return true
end
function Hearth.supplies(a,ops,finish,R)
    local j,g,i=a.job,a.group,a.inst
    if g.shard~="surface" then return finish(a,"得先回地面营地再备柴草") end
    if not Survival.store(g) then
        if not ops.tech(a,1) then return end
        ops.equipment(a,"chest")
        return
    end
    j.stored=j.stored or {}
    j.stockSince=j.stockSince or GetTime()
    local time=GetTime()-j.stockSince
    local urgent=TheWorld.state.isnight or i.components.hunger.current<49 or i.cf.temperature<12 or
        not j.directed and (time>360 or j.attempts>=7)
    local carry,deposited,missing,collectKey,amount,word=0,0,0
    for _,rule in ipairs(stores) do
        local key,goal,keep,name=unpack(rule)
        local stock=available(g,key)
        local deficit=math.max(0,goal-math.max(stock,j.stored[key] or 0))
        local held=Vitals.count(i,key)
        local n=math.min(deficit,math.max(0,held-keep))
        if n>0 and (j.unloadStock or urgent or n>=math.min(deficit,6) and g.home and
            (i:GetPosition().x-g.home.x)^2+(i:GetPosition().z-g.home.z)^2<11^2) then
            if put(a,key,n) then return end
            if Survival.canExpand(g) then
                if not ops.tech(a,1) then return end
                ops.equipment(a,"chest")
                return
            end
        end
        deposited=deposited+(j.stored[key] or 0)
        carry=carry+n
        missing=missing+deficit
        if deficit>n and not collectKey then
            collectKey=key amount=keep+math.min(deficit,12) word=name
        end
    end
    if missing==0 then
        j.done=1
        a.milestone="winterstock"
        print("[Campfire] STOCK_READY",a.key,available(g,"cutgrass"),available(g,"twigs"),available(g,"log"))
        return finish(a,"过冬的草、树枝和柴火都入过箱了")
    end
    if j.unloadStock then
        j.unloadStock=nil
        if carry>0 then
            a.problem="公用箱放不下这批柴草了"
            if j.directed then a.retry=GetTime()+10 return end
            Survival.failed(a,"winterstock")
            return finish(a,a.problem)
        end
    end
    if carry>=12 or carry>0 and (urgent or not collectKey or i.components.inventory:IsFull()) then
        j.unloadStock=true
        return
    end
    if urgent and not j.directed then
        Survival.failed(a,"winterstock")
        a.cooldown.winterstock=GetTime()+170
        return finish(a,deposited>0 and "先存了"..deposited.."份柴草，明天接着补" or "先把眼前的吃饭和照明顾好")
    end
    if not collectKey then return end
    if not Vitals.canStack(i,collectKey) and i.components.inventory:IsFull() and
        not R.room(a,1,{cutgrass=true,twigs=true,log=true}) then return end
    if amount<=Vitals.count(i,collectKey) and carry>0 then j.unloadStock=true return end
    a.stage="为冬天多带一批"..word
    ops.resource(a,collectKey,amount)
end
local surplus={"charcoal","poop","spoiled_food","beardhair","cutreeds","cutgrass","twigs"}
local last={"boards","rope","cutgrass","twigs"}
local save={cutgrass=4,twigs=4,charcoal=6}
local function reserved(a,k)
    local j=a.suspended and a.suspended.job or a.job
    if not j then return false end
    if k=="cutgrass" and j.goal=="rescuecrew" and not Vitals.find(a.inst,"reviver") then return true end
    if k=="boards" then return j.goal=="boards" or j.goal=="pighouse" or j.goal=="magic" end
    if k=="charcoal" then return j.goal=="pot" or j.goal=="charcoal" end
    return j.exact and (j.goal==k or j.goal=="wood" and k=="log" or j.goal=="grass" and k=="cutgrass")
end
local function candidate(a,pit,keys,keep)
    for _,k in ipairs(keys) do
        if not reserved(a,k) and Vitals.count(a.inst,k)>(keep and save[k] or 0) then
            local f=Vitals.find(a.inst,k)
            if f and f.components.fuel and pit.components.fueled:CanAcceptFuelItem(f) then return f end
        end
    end
end
function Hearth.fuel(a,pit,urgent)
    if not pit or not pit:IsValid() or not pit.components.fueled then return end
    local best=candidate(a,pit,first) or candidate(a,pit,surplus,true)
    if best or not urgent then return best end
    -- Only spend the last torch materials for a real emergency, after using
    -- spare charcoal or a single board. Never take the human player's chest.
    return candidate(a,pit,{"charcoal"}) or candidate(a,pit,last)
end
-- The travelling pack can legitimately be empty while two old torches
-- remain in the team's boxes. Retrieve a real charged item before fleeing
-- through the dark. Never consume the last fire or a reserved stack.
local function emergencySource(a,range)
    local i=a.inst
    local choice,score
    for _,box in ipairs(Survival.stores(a.group)) do
        if i:IsNear(box,range) and not Nav.unsafe(a,box:GetPosition()) then
            for _,obj in pairs(box.components.container.slots) do
                local k=obj.prefab
                if (k=="torch" or k=="lantern") and obj.components.fueled and obj.components.fueled.currentfuel>5 and
                    Survival.available(box,k)>0 and not reserved(a,k) then
                    local gain=math.min(100,obj.components.fueled.currentfuel)-math.sqrt(i:GetDistanceSqToInst(box))*1.3
                    if not score or gain>score then choice={box=box,item=obj} score=gain end
                end
            end
        end
    end
    return choice
end
function Hearth.backupLight(a)
    local i,w,now=a.inst,TheWorld.state,GetTime()
    if not (w.isnight or w.isdusk) or w.isfullmoon or a.group.shard~="surface" or
        not a.group.home or a.group.passage or a.paused or a.duel or a.request or a.drops or a.fishing or a.iceFishing or
        i.cf.down or i:GetCurrentPlatform() or i.sg:HasStateTag("busy") or i.cf.torch>14 or
        (a.lampCheck or 0)>now or Vitals.canLight(i) then
        if i.cf.torch>14 or not (w.isnight or w.isdusk) then a.findLamp=nil a.reachTorch=nil end
        return false
    end
    local danger=Vitals.dark(i)
    if not danger and (a.action=="stay" or a.action=="escort" or a.action=="guard") then return false end
    local reach=danger and 95 or w.isnight and 24 or 15
    local s=a.findLamp
    if s and (now>s.untiltime or not s.box:IsValid() or not s.item:IsValid() or s.box.components.container:IsOpen() or
        s.item.components.inventoryitem.owner~=s.box or Survival.available(s.box,s.item.prefab)==0 or
        Nav.unsafe(a,s.box:GetPosition())) then
        a.findLamp=nil a.reachTorch=nil
        s=nil
    end
    if not s then
        a.lampCheck=now+.6
        s=emergencySource(a,reach)
        if not s then return false end
        s.untiltime=now+6+math.sqrt(i:GetDistanceSqToInst(s.box))/3.6
        if a.target then a.stop(a) if a.job then a.action="mission" end end
        a.findLamp=s a.lampCheck=nil
        print("[Campfire] LAMP_CACHE",a.key,s.item.prefab,math.floor(s.item.components.fueled.currentfuel))
    end
    local inv=i.components.inventory
    if inv:IsFull() and not Vitals.makeRoom(i,1) then
        a.findLamp=nil a.reachTorch=nil a.lampCheck=now+4
        return false
    end
    a.stage="拿箱子里备用的灯火"
    a.reachTorch=now+.58
    if not a.approach(a,s.box,2.12) then return true end
    a.findLamp=nil a.reachTorch=nil
    if inv:CanAcceptCount(s.item,1)<1 or s.box.components.container:IsOpen() then return false end
    local k=s.item.prefab
    local item=s.box.components.container:RemoveItem(s.item,true)
    if not item then return false end
    inv:GiveItem(item,nil,i:GetPosition())
    if not item:IsValid() or item.components.inventoryitem.owner~=i then
        if item:IsValid() and not item.components.inventoryitem:IsHeld() then s.box.components.container:GiveItem(item) end
        return false
    end
    a.justTaken=a.justTaken or {}
    a.justTaken[k]=now+95
    if danger then Vitals.light(i) end
    a.stop(a)
    a.event="从公用箱拿了备用"..Vitals.label(k)
    print("[Campfire] LAMP_SAFE",a.key,k,math.floor(i.cf.torch+Vitals.reserveSeconds(i)))
    i.sg:GoToState("harvest")
    a.lampCheck=now+3
    return true
end
function Hearth.ready(a,pit)
    if not pit or not pit:IsValid() or not pit.components.fueled then return false end
    if not pit.components.fueled:IsEmpty() or Survival.hasFuel(a.group) or Hearth.fuel(a,pit,true) then return true end
    local peer=a.group[a.key=="lin" and "man" or "lin"]
    return peer and not peer.paused and peer.inst:IsValid() and not peer.inst.cf.down and peer.inst:IsNear(pit,20) and Hearth.fuel(peer,pit,true)
end
function Hearth.stoke(a,pit,threshold)
    local inst=a.inst
    local inv=inst.components.inventory
    local f=pit.components.fueled
    local dark=TheWorld.state.isnight and not TheWorld.state.isfullmoon
    if not f or f:GetPercent()>(threshold or .3) then return false end
    local coldFire=pit.prefab=="coldfirepit" or pit.prefab=="coldfire"
    local cooking=not coldFire and Vitals.mustCook(inst) and inst.components.hunger.current<35
    local urgent=coldFire and inst.cf.temperature>62 or not coldFire and inst.cf.temperature<8 or
        not Vitals.canLight(inst) and (dark or Vitals.dark(inst) or cooking)
    -- A small piece of fuel can be worth more as a cooked meal than
    -- as a brief second top-up of an already burning cold pit.
    if cooking and inst.components.hunger.current<19 and f:IsEmpty() then urgent=true end
    local fuel=candidate(a,pit,first)
    -- Light an empty hearth before crossing the camp for a better fuel.
    -- A lantern is light but cannot rewarm a freezing traveller.
    if not fuel and (urgent or dark) and f:GetPercent()<.09 then
        fuel=candidate(a,pit,surplus,true) or urgent and f:IsEmpty() and Hearth.fuel(a,pit,true)
    end
    if not fuel then
        local chest,stack,score
        for _,locker in ipairs(Survival.stores(a.group)) do
            if inst:IsNear(locker,24) and pit:IsNear(locker,22) and
                (not a.blocked or (a.blocked[locker.GUID] or 0)<=GetTime()) then
                local d=math.sqrt(inst:GetDistanceSqToInst(locker))+math.sqrt(pit:GetDistanceSqToInst(locker))
                for _,k in ipairs(first) do
                    local rank=d+(k=="log" and 0 or 4)
                    if (not score or rank<score) and not reserved(a,k) and Survival.available(locker,k)>0 then
                        local v=locker.components.container:FindItem(function(o)return o.prefab==k end)
                        if v and f:CanAcceptFuelItem(v) and inv:CanAcceptCount(v,1)>0 then
                            chest,stack,score=locker,v,rank
                        end
                    end
                end
            end
        end
        local box=chest and chest.components.container
        if stack then
            if not a.approach(a,chest,2.2) then return true end
            local take=(urgent or dark) and stack.prefab~="log" and 6 or 3
            local n=math.min(take,Survival.available(chest,stack.prefab),inv:CanAcceptCount(stack,take),stack.components.stackable and stack.components.stackable:StackSize() or 1)
            if n<1 then return false end
            local name=stack.prefab
            local unit=stack.components.stackable and n<stack.components.stackable:StackSize() and stack.components.stackable:Get(n) or box:RemoveItem(stack,true)
            if not unit then return false end
            inv:GiveItem(unit,nil,inst:GetPosition())
            print("[Campfire] FUEL_STOCK",a.key,name,n)
            inst.sg:GoToState("harvest")
            return true
        end
        fuel=Hearth.fuel(a,pit,urgent and f:GetPercent()<.05)
        if not fuel then return false end
    end
    if not a.approach(a,pit,2.05) then return true end
    if f:GetPercent()>(threshold or .3) or (pit.cf_stokeAfter or 0)>GetTime() and not f:IsEmpty() then return false end
    local name=fuel.prefab
    local unit=inv:RemoveItem(fuel,false)
    if not unit then return false end
    if f:TakeFuelItem(unit,inst) then
        a.warm=pit
        a.lastStoke=GetTime()
        pit.cf_stokeAfter=GetTime()+1
        inst.sg:GoToState("harvest")
        print("[Campfire] STOKE",a.key,name,math.floor(f:GetPercent()*100))
        return true
    end
    if unit:IsValid() then inv:GiveItem(unit) end
    return false
end
-- Finish warming before leaving the fire, even when dawn ends night watch
-- or a meal order gets resumed. Keep the route to a fuel box uninterrupted.
function Hearth.thaw(a)
    local i,now=a.inst,GetTime()
    local temp=i.cf.temperature
    local incident=a.thaw
    if not incident and temp>=7 then return false end
    if a.duel or a.caution or a.hazard or a.prey or a.bell or a.request or a.drops or a.fieldCamp or
       i:GetCurrentPlatform() or TheWorld:HasTag("cave") then return false end
    local pit=Survival.inspect(a.group).camp
    if not pit or not pit:IsValid() or not pit.components.fueled or not i:IsNear(pit,22) or Nav.unsafe(a,pit:GetPosition()) then
        a.thaw=nil return false
    end
    if incident and (temp>=17 or temp>=10 and i.components.hunger.current<10) then
        print("[Campfire] THAWED",a.key,math.floor(temp),math.floor(now-incident.begin))
        a.thaw=nil a.stage=nil a.returnLit=nil a.reheating=nil
        return false
    end
    if not incident then
        if not Hearth.ready(a,pit) then return false end
        if a.target then a.stop(a) if a.job then a.action="mission" end end
        a.thaw={begin=now,startTemp=temp}
        print("[Campfire] THAW_BEGIN",a.key,math.floor(temp),math.floor(pit.components.fueled:GetPercent()*100))
    elseif now-incident.begin>65 and temp<=incident.startTemp and not pit.components.fueled:IsEmpty() then
        -- A blocked fire must not trap the actor until the next day.
        a.thaw=nil a.returnLit=nil
        return false
    end
    a.stage="先把火烧旺，暖过来再走"
    a.deadline=now+14 a.lastProgress=now
    if i.components.hunger.current<30 and (Vitals.eat(i) or Vitals.ration(i)) then return true end
    if pit.components.fueled:GetPercent()<.26 and Hearth.stoke(a,pit,.29) then return true end
    if pit.components.fueled:IsEmpty() then a.thaw=nil return false end
    a.warm=pit
    if a.approach(a,pit,1.8) then a.stop(a) a.nightSafe=true end
    return true
end
return Hearth
