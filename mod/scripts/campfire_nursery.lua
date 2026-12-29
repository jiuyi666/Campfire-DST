-- Relocate only wild, diggable plants from away from any settlement.
-- All shoots come from DIG loot. Fertilizer is consumed by the native plant.
local V=require("campfire_vitals")
local S=require("campfire_survival")
local Nav=require("campfire_navigation")
local N={}
local function dist(a,b)return (a.x-b.x)^2+(a.z-b.z)^2 end
local function pt(p)return Vector3(p.x,0,p.z) end
local function valid(o)return o and o:IsValid() and not o:IsInLimbo() end
local fertilizer={"spoiled_food","poop","guano","spoiled_fish"}
local plants={grass="dug_grass",sapling="dug_sapling"}
local function held(i)
    for _,k in ipairs(fertilizer) do
        local item=V.find(i,k)
        if item and item.components.fertilizer then return item end
    end
end
local function store(g)
    for _,k in ipairs(fertilizer) do
        if S.stock(g,k) then return k end
    end
end
local function here(a,entry)
    if not a.group.home or dist(a.inst:GetPosition(),entry)>30^2 then return end
    for _,o in ipairs(TheSim:FindEntities(entry.x,0,entry.z,.8,nil,{"INLIMBO","burning","FX"})) do
        if o.prefab==entry.key and o.components.pickable then return o end
    end
end
function N.describe(a,s)
    local garden=a.group.transplants or {}
    local data={grass=0,sapling=0,feed=0,fertilizer=held(a.inst)~=nil or store(a.group)~=nil}
    for _,e in ipairs(garden) do
        data[e.key]=data[e.key]+1
        if not e.fed then data.feed=data.feed+1 end
    end
    s.nursery=data
end
local function natural(a,e,k)
    local c=e.components
    if e.prefab~=k or not c.pickable or c.pickable.transplanted or not c.workable or
        c.workable:GetWorkAction()~=ACTIONS.DIG or not c.workable:CanBeWorked() or
        c.witherable and c.witherable:IsWithered() or e:HasTag("playerbuilt") or e:HasTag("burnt") or
        e:HasTag("withered") or e:HasTag("stump") or e.cf_fuelCrop or not e:IsOnValidGround() or
        a.claims[e] and a.claims[e]~=a or (a.blocked[e.GUID] or 0)>GetTime() then return false end
    local p=e:GetPosition()
    if dist(p,a.group.home)<35^2 then return false end
    local others=TheSim:FindEntities(p.x,0,p.z,14,nil,{"INLIMBO","FX"},{"structure","wall","playerbuilt","farm_plant","fire","multiplayer_portal","campfire","beebox"})
    return #others==0
end
local function site(a,item,kind)
    local mid=a.group.home
    if not mid or dist(a.inst:GetPosition(),mid)>24^2 then return end
    local base=kind=="grass" and .41 or 3.55
    for _,r in ipairs({12,15,18}) do
        for k=0,21 do
            local ang=base+k*.29
            local p=Vector3(mid.x+r*math.cos(ang),0,mid.z-r*math.sin(ang))
            if item.components.deployable:CanDeploy(p,nil,a.inst) and
                #TheSim:FindEntities(p.x,0,p.z,3.25,nil,{"INLIMBO","FX"},{"wall","structure","tree","trap","rabbithole","farm_plant","fire","portal","blocker"})==0 and
                TheWorld.Map:GetTileAtPoint(p:Get())~=WORLD_TILES.FARMING_SOIL then
                local clear=true
                for _,e in ipairs(a.group.transplants or {}) do if dist(e,p)<2.45^2 then clear=false break end end
                if clear then return {x=p.x,z=p.z,key=kind} end
            end
        end
    end
end
local function walk(a,p,range)
    if dist(a.inst:GetPosition(),p)<=range^2 then return true end
    Nav.steer(a,Nav.home(a,pt(p)))
end
local function nourish(a,e,ops,R)
    local i=a.inst
    local plant=here(a,e)
    if not plant then
        if dist(i:GetPosition(),e)<14^2 then return "gone" end
        a.stage="回去看看新移的草根"
        walk(a,e,2)
        return true
    end
    if not plant.components.pickable:CanBeFertilized() then e.fed=true return false end
    local nutrition=held(i)
    if not nutrition then
        local key=store(a.group)
        if not key then return false end
        if not R.room(a,1,{[key]=true}) then return true end
        if ops.fromCamp(a,key,1) then return true end
        walk(a,a.group.home,5)
        return true
    end
    a.stage="给移回来的草根施肥"
    if not R.near(a,plant,1.7) then return true end
    local key=nutrition.prefab
    local n=V.count(i,key)
    a.stop(a)
    if ACTIONS.FERTILIZE.fn(BufferedAction(i,plant,ACTIONS.FERTILIZE,nutrition)) and
        not plant.components.pickable:CanBeFertilized() and V.count(i,key)<n then
        e.fed=true
        i.sg:GoToState("harvest")
        print("[Campfire] ROOT_FED",a.key,key,n-V.count(i,key))
    else a.retry=GetTime()+3 end
    return true
end
-- Keep coordinates from a real sighting through the walk home. Picking
-- a plant, a new structure or another worker's claim can invalidate it.
local function seenPatch(a,kind)
    local j,i=a.job,a.inst
    local plant=FindEntity(i,32,function(e)return natural(a,e,kind)end,nil,{"INLIMBO","FX","burning","NOCLICK"})
    if plant then
        local p=plant:GetPosition()
        j.wildRoots=j.wildRoots or {}
        j.wildRoots[kind]={x=p.x,z=p.z,expires=GetTime()+270}
    end
    return plant
end
local function gatherBatch(a,ops,R)
    local i,j,g=a.inst,a.job,a.group
    if j.gardenPoint or j.headingHome or not V.find(i,"shovel") or dist(i:GetPosition(),g.home)<32^2 or
        not TheWorld.state.isday or i.components.hunger.current<45 or i.cf.temperature<12 or i.cf.temperature>52 or
        i.components.inventory:GetNumSlots()-i.components.inventory:NumItems()<3 then return false end
    local ng=j.transplantType~="sapling" and V.count(i,"dug_grass") or 0
    local ns=j.transplantType~="grass" and V.count(i,"dug_sapling") or 0
    local loaded=ng+ns
    if loaded>=3 or loaded+(j.planted or 0)>=j.batchSize or not j.directed and #g.transplants+loaded>=12 then return false end
    for _,v in ipairs(g.transplants) do if v.key=="grass" then ng=ng+1 else ns=ns+1 end end
    local target=j.transplantType~="both" and j.transplantType or
        (held(i) or store(g)) and ng<=(ng+ns)*.65 and "grass" or "sapling"
    local plant=seenPatch(a,target)
    if not plant or not i:IsNear(plant,22) then return false end
    a.stage="这片还有"..(target=="grass" and "草根" or "树苗").."，一起带回去"
    j.digging=target
    R.work(a,plant,ops)
    return true
end
function N.step(a,ops,finish,R)
    local j,g,i=a.job,a.group,a.inst
    if not g.home or g.shard~="surface" or TheWorld.state.issummer then
        if not j.directed then S.failed(a,"nursery") end
        return finish(a,"这里暂时不适合移栽")
    end
    g.transplants=g.transplants or {}
    if not j.transplantType then
        local input=j.directed and a.task or ""
        local grass=string.find(input,"草",1,true)
        local sapling=string.find(input,"树苗",1,true) or string.find(input,"树枝",1,true)
        j.transplantType=grass and not sapling and "grass" or sapling and not grass and "sapling" or "both"
        j.batchSize=(j.requested or 0)>0 and j.target or 3
    end
    j.nurseryStart=j.nurseryStart or GetTime()
    for idx=#g.transplants,1,-1 do
        local e=g.transplants[idx]
        local visible=dist(i:GetPosition(),e)<17^2
        if visible then
            local plant=here(a,e)
            if not plant then table.remove(g.transplants,idx)
            elseif plant.components.pickable:CanBeFertilized() then e.fed=false end
        end
        if g.transplants[idx]==e and not e.fed and (held(i) or store(g)) then
            local doing=nourish(a,e,ops,R)
            if doing=="gone" then table.remove(g.transplants,idx) elseif doing then return end
        end
    end
    local typeName=j.transplantType~="sapling" and V.find(i,"dug_grass") and "grass" or
        j.transplantType~="grass" and V.find(i,"dug_sapling") and "sapling"
    if typeName then
        if gatherBatch(a,ops,R) then return end
        if not j.headingHome then
            j.headingHome=true
            local roots=V.count(i,"dug_grass")+V.count(i,"dug_sapling")
            if roots>1 then print("[Campfire] ROOT_BUNDLE",a.key,roots) end
        end
        a.stage="把带根的"..(typeName=="grass" and "草" or "树苗").."移到营地外"
        if not walk(a,g.home,23) and not j.gardenPoint then return end
        local item=V.find(i,plants[typeName])
        local spot=j.gardenPoint or site(a,item,typeName)
        if not spot then S.failed(a,"nursery") return finish(a,"留着根苗，等营地旁有合适的位置") end
        j.gardenPoint=spot
        if not walk(a,spot,1.35) then return end
        a.stop(a)
        local mark=not i:HasTag("NOBLOCK")
        if mark then i:AddTag("NOBLOCK") end
        local ok,placed=pcall(function()return ACTIONS.DEPLOY.fn(BufferedAction(i,nil,ACTIONS.DEPLOY,item,pt(spot))) end)
        if mark and i:IsValid() then i:RemoveTag("NOBLOCK") end
        if not ok then error(placed) end
        j.gardenPoint=nil
        local plant=placed and here(a,spot)
        if plant then
            spot.fed=not plant.components.pickable:CanBeFertilized()
            g.transplants[#g.transplants+1]=spot
            j.planted=(j.planted or 0)+1
            j.digging=nil
            i.sg:GoToState("build")
            print("[Campfire] ROOT_SET",a.key,typeName,spot.fed,#g.transplants)
        else a.retry=GetTime()+2 end
        return
    end
    j.headingHome=nil
    if (j.planted or 0)>=j.batchSize or not j.directed and #g.transplants>=12 then
        j.done=j.target
        local pending=0
        for _,e in ipairs(g.transplants) do if not e.fed then pending=pending+1 end end
        return finish(a,"营地旁已移栽"..#g.transplants.."株"..(pending>0 and "，其中"..pending.."株还得施肥" or "，等着再收一茬"))
    end
    if not j.directed and (j.attempts>8 or GetTime()-j.nurseryStart>375 or TheWorld.state.iswinter) then
        S.failed(a,"nursery") a.cooldown.nursery=GetTime()+200
        return finish(a,"这一趟实际移回了"..(j.planted or 0).."株")
    end
    if not V.find(i,"shovel") then j.fieldTool="shovel" return end
    local grass=0
    for _,e in ipairs(g.transplants) do if e.key=="grass" then grass=grass+1 end end
    if not held(i) and not store(g) and j.transplantType~="sapling" then
        for _,k in ipairs(fertilizer) do
            if ops.closest(a,k,24) and not i.components.inventory:IsFull() then
                a.stage="路上带些肥料"
                ops.acquire(a,k)
                return
            end
        end
    end
    local target=j.digging or (j.transplantType~="both" and j.transplantType) or
        (held(i) or store(g)) and grass<=#g.transplants*.65 and "grass" or "sapling"
    if not R.room(a,2,{shovel=true,spoiled_food=true,poop=true}) then return end
    if ops.closest(a,plants[target]) then ops.acquire(a,plants[target]) return end
    j.digging=target
    local plant=seenPatch(a,target)
    if not plant then
        local last=j.wildRoots and j.wildRoots[target]
        if last and GetTime()<last.expires and dist(i:GetPosition(),last)>18^2 then
            a.stage="回刚才看见野生根苗的地方"
            walk(a,last,16)
            return
        end
        if last then j.wildRoots[target]=nil end
        a.stage="到营地外找野生"..(target=="grass" and "草根" or "树苗")
        return ops.seek(a,target=="grass" and "cutgrass" or "twigs")
    end
    if j.transplantType=="both" then seenPatch(a,target=="grass" and "sapling" or "grass") end
    a.stage="挖野外的"..(target=="grass" and "草根" or "树苗")
    R.work(a,plant,ops)
end
return N
