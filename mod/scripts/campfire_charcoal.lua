-- Only a pine deliberately planted for this purpose may be lit. Keep the
-- provenance across a sapling's replacement and re-check the firebreak on use.
local Vitals=require("campfire_vitals")
local Nav=require("campfire_navigation")
local Coal={}
local function watch(tree)
    if tree.cf_cropAwake then return end
    tree.cf_cropAwake=true
    tree.entity:SetCanSleep(false)
    tree:DoTaskInTime(960,function(e)
        if e:IsValid() and e.cf_cropAwake then
            e.entity:SetCanSleep(true)
            e.cf_cropAwake=nil
        end
    end)
end
local function valid(o) return o and o:IsValid() and not o:IsInLimbo() end
local function burning(e)
    return e.components.burnable and e.components.burnable:IsBurning()
end
local function inCrop(p,o)
    return valid(o) and (o:GetPosition().x-p.x)^2+(o:GetPosition().z-p.z)^2<.04
end
function Coal.register(e)
    local save,load=e.OnSave,e.OnLoad
    e.OnSave=function(o,data,...)
        if o.cf_fuelCrop then data.cf_fuelCrop=o.cf_fuelCrop end
        if save then return save(o,data,...) end
    end
    e.OnLoad=function(o,data,...)
        o.cf_fuelCrop=data and data.cf_fuelCrop or nil
        if o.cf_fuelCrop and o.prefab~="pinecone_sapling" then watch(o) end
        if load then return load(o,data,...) end
    end
    if e.prefab=="pinecone_sapling" then
        e:ListenForEvent("onremove",function(o)
            if not o.cf_fuelCrop then return end
            local pos=o:GetPosition()
            for _,tree in ipairs(TheSim:FindEntities(pos.x,0,pos.z,.19,{"tree"},{"INLIMBO","stump"})) do
                if tree~=o and inCrop(pos,tree) and (tree.prefab=="evergreen" or tree.prefab=="evergreen_short") and tree.components.growable
                    and tree.components.growable.stage==1 then
                    tree.cf_fuelCrop=o.cf_fuelCrop
                    watch(tree)
                end
            end
        end)
    end
end
local function clear(a,p,tree)
    local home=a.group.home
    if home and (p.x-home.x)^2+(p.z-home.z)^2<25*25 then return false end
    if not TheWorld.Map:IsAboveGroundAtPoint(p.x,0,p.z) or not TheWorld.Map:IsPassableAtPoint(p.x,0,p.z) then return false end
    for _,o in ipairs(TheSim:FindEntities(p.x,0,p.z,10.5,nil,{"INLIMBO","FX"})) do
        if o~=tree and o~=a.inst and (o:HasTag("structure") or o:HasTag("player") or o:HasTag("wall")
            or o:HasTag("farm_plant") or o:HasTag("tree") or o:HasTag("fire") or o:HasTag("campfire_friend")
            or o:HasTag("multiplayer_portal") or o:HasTag("burning") or o:HasTag("smolder") or o:HasTag("flammable")
            or o.components.burnable or o.components.propagator or o.components.pickable or o.components.inventoryitem
            or o:HasTag("plant") or o:HasTag("CHOP_workable") or o:HasTag("burnable")) then return false end
    end
    return true
end
local function look(a,p)
    for _,e in ipairs(TheSim:FindEntities(p.x,0,p.z,.4,nil,{"INLIMBO","stump","FX"})) do
        if (e.prefab=="pinecone_sapling" or e.prefab=="evergreen" or e.prefab=="evergreen_short")
            and inCrop(p,e) and e.cf_fuelCrop==a.group.session then return e end
    end
end
local function spot(a,cone)
    local pos=a.inst:GetPosition()
    local angle=a.searchHeading or 0
    for _,r in ipairs({13,18,25,32,40}) do
        for k=0,17 do
            local dir=angle+k*PI/9
            local p=pos+Vector3(math.cos(dir)*r,0,-math.sin(dir)*r)
            if clear(a,p) and cone.components.deployable:CanDeploy(p,nil,a.inst) then return p end
        end
    end
end
local function walk(a,p,d)
    local point=Vector3(p.x,0,p.z)
    if a.inst:GetPosition():DistSq(point)<d*d then return true end
    if a.target then a.stop(a) end
    Nav.steer(a,Nav.home(a,point))
    return false
end
local function plant(a,cone)
    local j,inst=a.job,a.inst
    if j.farmSite and (GetTime()>=j.farmSite.expire or not clear(a,j.farmSite)) then j.farmSite=nil end
    if not j.farmSite then
        local p=spot(a,cone)
        if not p then return false end
        j.farmSite={x=p.x,z=p.z,expire=GetTime()+25}
    end
    local site=j.farmSite
    a.stage="找远离营地的空地种松树"
    if not walk(a,site,2.8) then return true end
    j.farmSite=nil
    local pt=Vector3(site.x,0,site.z)
    if not clear(a,pt) or not cone.components.deployable:CanDeploy(pt,nil,inst) then return false end
    local unit=inst.components.inventory:RemoveItem(cone,false)
    if not unit then return false end
    if not unit.components.deployable:Deploy(pt,inst) then
        if unit:IsValid() then inst.components.inventory:GiveItem(unit) end
        return false
    end
    a.stop(a)
    inst.sg:GoToState("harvest")
    for _,e in ipairs(TheSim:FindEntities(pt.x,0,pt.z,.3,nil,{"INLIMBO","FX"})) do
        if e.prefab=="pinecone_sapling" and inCrop(pt,e) then
            e.cf_fuelCrop=a.group.session
            table.insert(a.group.fuelPlots,{x=pt.x,z=pt.z})
            print("[Campfire] FUEL_PLANT",a.key,#a.group.fuelPlots)
            return true
        end
    end
    return true
end
function Coal.step(a,amount,ops)
    local j,inst=a.job,a.inst
    if not a.group.allowCoal or TheWorld:HasTag("cave") or TheWorld.state.issummer then return false end
    if not j.directed and j.goal~="pot" then return false end
    local max=math.min(6,math.max(1,amount-Vitals.count(inst,"charcoal")))
    local plots=a.group.fuelPlots
    local waiting,burnt,lit,usable,sapling=0
    for n=#plots,1,-1 do
        local pt=plots[n]
        local e=look(a,pt)
        if not e then table.remove(plots,n)
        elseif e:HasTag("burnt") and e.components.workable then burnt=e
        elseif burning(e) then lit=e waiting=waiting+1
        elseif e.prefab=="pinecone_sapling" then sapling=e waiting=waiting+1
        elseif clear(a,pt,e) then usable=e waiting=waiting+1
        else
            e.cf_fuelCrop=nil
            if e.cf_cropAwake then e.entity:SetCanSleep(true) e.cf_cropAwake=nil end
            table.remove(plots,n)
            print("[Campfire] FIREBREAK_CHANGED",a.key)
        end
    end
    if burnt then
        a.stage="收自种树的炭"
        if not ops.tool(a,"axe") then return true end
        if not walk(a,burnt:GetPosition(),9) then return true end
        return false
    end
    if lit and waiting>=max and not usable then a.stage="守着制炭地" end
    if lit and inst:IsNear(lit,6) then
        a.stage="离开树边等炭"
        local p=inst:GetPosition()
        local angle=(inst:GetAngleToPoint(lit.Transform:GetWorldPosition())+180)*DEGREES
        local delta=FindWalkableOffset(p,angle,7,12,true,true)
        if delta then Nav.steer(a,p+delta) end
        return true
    end
    if usable and not TheWorld.state.israining and not TheWorld.state.issnowing and not TheWorld.state.isnight then
        local torch=Vitals.find(inst,"torch")
        if not torch then
            if not ops.ingredient(a,"twigs",2) or not ops.ingredient(a,"cutgrass",2) then return true end
            torch=Vitals.make(inst,"torch")
            if torch then inst.sg:GoToState("build") a.stop(a) end
            return true
        end
        a.stage="确认自种松树四周没有可燃物"
        if not walk(a,usable:GetPosition(),2.65) then return true end
        if usable.cf_fuelCrop~=a.group.session or not clear(a,usable:GetPosition(),usable) then return false end
        a.stop(a)
        -- Outside a human client's active area evergreens shed their burnable component.
        -- Only wake the squad's own crop and let the game restore its components.
        if usable:IsAsleep() and not usable.components.burnable then
            if not usable.cf_requestedWake then
                print("[Campfire] FUEL_WAKE",a.key,usable.GUID)
                usable.cf_requestedWake=true
            end
            if usable.cf_wakeUntil and usable.cf_wakeUntil<GetTime() then
                usable.cf_fuelCrop=nil
                a.problem="这棵松树暂时不能制炭，换一棵"
                return true
            end
            usable.cf_wakeUntil=usable.cf_wakeUntil or GetTime()+3
            watch(usable)
            a.retry=GetTime()+.55
            return true
        end
        if not usable.components.burnable then
            usable.cf_fuelCrop=nil
            a.problem="这棵松树不能用来制炭"
            return true
        end
        if burning(usable) then return true end
        local ok=ACTIONS.LIGHT.fn(BufferedAction(inst,usable,ACTIONS.LIGHT,torch))
        if ok and usable.components.burnable:IsBurning() then
            print("[Campfire] FUEL_LIGHT",a.key,usable.GUID)
            inst.sg:GoToState("harvest")
            if torch.components.fueled then torch.components.fueled:DoDelta(-2) end
            a.retry=GetTime()+1.2
        else
            print("[Campfire] FUEL_WAIT",a.key,usable.GUID,ok,usable:IsAsleep())
            a.retry=GetTime()+3
        end
        return true
    end
    if waiting<max then
        local cone=Vitals.find(inst,"pinecone")
        if not cone then
            if ops.closest(a,"pinecone") then ops.acquire(a,"pinecone") return true end
            if not ops.tool(a,"axe") then return true end
            a.stage="砍松树留种"
            ops.acquire(a,"seedTree")
            return true
        end
        if #plots<8 and plant(a,cone) then return true end
        a.problem="没有合适的隔火空地，先找现成木炭"
        return false
    end
    a.stage=lit and "等自种树烧成炭" or "松树在长，先备其他料"
    if not lit and j.goal~="charcoal" then
        for _,entry in ipairs({{"rocks",9},{"twigs",8},{"cutgrass",4}}) do
            if Vitals.count(inst,entry[1])<entry[2] then ops.resource(a,entry[1],entry[2]) return true end
        end
    end
    a.stop(a)
    a.retry=GetTime()+3
    return true
end
return Coal
