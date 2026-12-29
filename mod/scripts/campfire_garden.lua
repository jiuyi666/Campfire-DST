-- Only a tile opened by this squad is tended. Never commandeer existing farms.
local Vitals=require("campfire_vitals")
local Nav=require("campfire_navigation")
local Garden={}
local Survival=require("campfire_survival")
local function seed(item)
    return item.components.farmplantable~=nil and (item.prefab=="seeds" or item.prefab:match("_seeds$")~=nil)
end
local function active(e) return e and e:IsValid() and not e:IsInLimbo() end
local function centre(g)
    local p=g.gardens and g.gardens[g.shard]
    if p then return Vector3(p.x,0,p.z) end
end
local function inside(e,pt)
    local x,_,z=TheWorld.Map:GetTileCenterPoint(e.Transform:GetWorldPosition())
    return x==pt.x and z==pt.z
end
local function inspect(g)
    local pt=centre(g)
    local view={soil=0,ripe=0,tend=0,growing=0}
    if not pt then return view end
    view.planted=true
    local targets={}
    for _,e in ipairs(TheSim:FindEntities(pt.x,0,pt.z,3,nil,{"INLIMBO","FX","burning"})) do
        if inside(e,pt) then
            local co=e.components
            if e.prefab=="farm_plow" then
                if e:IsAsleep() then e.entity:SetCanSleep(false) end
                view.busy=true
            elseif e.prefab=="farm_soil" and e:HasTag("soil") and not e._plow then
                view.soil=view.soil+1 targets.soil=e
            elseif e.plant_def and e.prefab:match("^farm_plant_") then
                if co.pickable and co.pickable:CanBePicked() and not e.is_oversized then
                    view.ripe=view.ripe+1 targets.ripe=e
                else
                    view.growing=view.growing+1
                    if co.farmplanttendable and co.farmplanttendable.tendable then
                        view.tend=view.tend+1 targets.tend=e
                    end
                end
            end
        end
    end
    if not view.busy and TheWorld.Map:GetTileAtPoint(pt:Get())~=WORLD_TILES.FARMING_SOIL and GetTime()>(g.waitPlow or 0) then
        g.gardens[g.shard]=nil
        return {soil=0,ripe=0,tend=0,growing=0}
    end
    return view,targets,pt
end
function Garden.describe(a,state)
    local info=inspect(a.group)
    info.seeds=0
    for _,item in pairs(a.inst.components.inventory.itemslots) do
        if seed(item) then info.seeds=info.seeds+(item.components.stackable and item.components.stackable:StackSize() or 1) end
    end
    if info.seeds==0 then
        local box=Survival.store(a.group,"seeds")
        if box then info.stored=Survival.available(box,"seeds") end
    end
    info.allowed=not TheWorld:HasTag("cave") and a.group.home~=nil and (info.planted or a.group.built.camp==true or a.group.built.science==true)
    state.garden=info
end
function Garden.takeReady(a)
    local _,t=inspect(a.group)
    local crop=t and t.ripe
    if not crop then return false end
    a.stage="去收自家菜地的熟菜"
    if not a.approach(a,crop,1.85) then return true end
    a.stop(a)
    local name=crop.prefab
    if not crop.components.pickable:Pick(a.inst) then return false end
    a.inst.sg:GoToState("harvest")
    print("[Campfire] HARVEST",a.key,name)
    return true
end
local function spot(a,item)
    local g=a.group
    local x,_,z=TheWorld.Map:GetTileCenterPoint(g.home.x,0,g.home.z)
    for r=2,3 do
        for i=-r,r do
            for j=-r,r do
                if math.max(math.abs(i),math.abs(j))==r then
                    local p=Vector3(x+i*4,0,z+j*4)
                    if item.components.deployable:CanDeploy(p,nil,a.inst) and
                        #TheSim:FindEntities(p.x,0,p.z,4,nil,{"INLIMBO","FX"},{"structure","wall","farm_plant","multiplayer_portal","fire","player"})==0 then
                        return p
                    end
                end
            end
        end
    end
end
local function walk(a,p)
    if a.inst:GetPosition():DistSq(p)<6.25 then return true end
    Nav.steer(a,Nav.home(a,p))
    return false
end
local function tillSpot(pt,inst,job)
    -- Previously nine fixed offsets could all be blocked by a random plow
    -- pattern. Stay on the same plot and keep the widest usable gap.
    local occupied=TheSim:FindEntities(pt.x,0,pt.z,4.3,nil,{"INLIMBO","FX"},{"soil","farm_plant","farm_debris","structure"})
    local best,score
    local pos=inst:GetPosition()
    local chosen=job.hoePoint
    -- On a small plot the actor itself may obstruct a different soil patch
    -- on each tick. Prefer any legal nearby gap and keep the walking target.
    for x=-6,6 do
        for z=-6,6 do
            local p=pt+Vector3(x*.29,0,z*.29)
            local clear=3.6
            for _,o in ipairs(occupied) do clear=math.min(clear,o:GetPosition():DistSq(p)) end
            local range=p:DistSq(pos)
            local merit=clear-.002*(x*x+z*z)-math.sqrt(range)*.12
            if range<2.35^2 then merit=merit+10 end
            if chosen and (p.x-chosen.x)^2+(p.z-chosen.z)^2<.02 and GetTime()<chosen.expiry then merit=merit+4 end
            if job.hoeReject and job.hoeReject.untiltime>GetTime() and (p.x-job.hoeReject.x)^2+(p.z-job.hoeReject.z)^2<.6 then merit=merit-16 end
            if (not score or merit>score) and clear>.95*.95 and TheWorld.Map:CanTillSoilAtPoint(p.x,0,p.z,false) then
                best,score=p,merit
            end
        end
    end
    return best
end
-- Calls supplied by Missions perform ordinary pathing, material gathering and crafting.
function Garden.step(a,ensure,find,finish)
    local g,inst,job=a.group,a.inst,a.job
    local inv=inst.components.inventory
    local view,t,pt=inspect(g)
    if not g.home or TheWorld:HasTag("cave") then return finish(a,"这里不适合开田") end
    if not view.planted then
        if not job.directed and not (g.built.camp or g.built.science) then return finish(a,"先在自家营地安顿下来") end
        local item=Vitals.find(inst,"farm_plow_item")
        if not item then return ensure("plow") end
        a.stage="找空地开田"
        if not job.plot then
            local p=spot(a,item)
            if not p then return finish(a,"营地旁没找到适合开田的空地") end
            job.plot={x=p.x,z=p.z}
        end
        local pos=Vector3(job.plot.x,0,job.plot.z)
        if not walk(a,pos) then return end
        a.stop(a)
        if not item.components.deployable:CanDeploy(pos,nil,inst) then job.plot=nil return end
        local tool=inv:RemoveItem(item,false)
        if not tool.components.deployable:Deploy(pos,inst) then
            if tool:IsValid() then inv:GiveItem(tool) end
            return finish(a,"耕地机没能放下")
        end
        g.gardens=g.gardens or {}
        g.gardens[g.shard]=job.plot
        g.waitPlow=GetTime()+18
        -- Its drilling timer starts on animover. No human may be close enough to wake the machine.
        for _,e in ipairs(TheSim:FindEntities(pos.x,0,pos.z,1)) do
            if e.prefab=="farm_plow" then e.entity:SetCanSleep(false) end
        end
        inst.sg:GoToState("build")
        print("[Campfire] PLOW",a.key,pos.x,pos.z)
        return
    end
    if view.busy then
        a.stage="等耕地机"
        job.waiting=(job.waiting or 0)+1
        if job.waiting>=125 then return finish(a,"耕地机还在工作，过会儿再来") end
        return
    end
    local function doAt(e,label)
        a.stage=label
        if not active(e) or not a.approach(a,e,1.85) then return false end
        inst:FacePoint(e.Transform:GetWorldPosition())
        a.stop(a)
        return true
    end
    if t.ripe then
        if not doAt(t.ripe,"收菜") then return end
        local plant=t.ripe.prefab
        if not t.ripe.components.pickable:Pick(inst) then return finish(a,"没有收获") end
        job.harvested=(job.harvested or 0)+1
        inst.sg:GoToState("harvest")
        print("[Campfire] HARVEST",a.key,plant)
        return
    end
    if t.tend then
        if not doAt(t.tend,"照看作物") then return end
        if not t.tend.components.farmplanttendable:TendTo(inst) then return finish(a,"暂时不用照看") end
        inst.sg:GoToState("talk")
        job.tended=(job.tended or 0)+1
        print("[Campfire] TEND",a.key)
        return
    end
    local seedItem=job.boss=="toadstool_dark" and Vitals.find(inst,"pumpkin_seeds") or inv:FindItem(seed)
    local done="照看了菜地，种下"..(job.sown or 0).."颗，收了"..(job.harvested or 0).."株"
    if (job.sown or 0)>=4 or not seedItem and (job.sown or job.harvested or job.tended) then return finish(a,done) end
    if view.growing>=6 then return finish(a,done) end
    local gap=not t.soil and tillSpot(pt,inst,job)
    if not t.soil and not gap then
        if seedItem and (job.waitGap or 0)<3 then
            job.waitGap=(job.waitGap or 0)+1
            a.retry=GetTime()+1.5
            a.stage="等地块空出来"
            return
        end
        return finish(a,done..(seedItem and "，剩下的种子等空地" or ""))
    end
    if not seedItem then
        a.stage="找种子"
        return find("seeds")
    end
    if not t.soil then
        local hoe=Vitals.find(inst,"farm_hoe")
        if not hoe then return ensure("hoe") end
        local p=gap
        a.stage="锄地"
        if not job.lastHoe or job.lastHoe+5<GetTime() then
            job.lastHoe=GetTime()
            print("[Campfire] TILL_SITE",a.key,math.floor(p.x),math.floor(p.z),math.floor(math.sqrt(inst:GetPosition():DistSq(p))))
        end
        if inst:GetPosition():DistSq(p)>2.45^2 then
            local goal=job.hoePoint
            if not goal or (goal.x-p.x)^2+(goal.z-p.z)^2>.02 then
                local delta=FindWalkableOffset(p,inst:GetAngleToPoint(p:Get())*DEGREES+PI,1.6,12,true,true)
                local stand=delta and p+delta or p
                goal={x=p.x,z=p.z,px=stand.x,pz=stand.z,expiry=GetTime()+5}
                job.hoePoint=goal
            elseif GetTime()>goal.expiry then
                job.hoeReject={x=p.x,z=p.z,untiltime=GetTime()+7}
                job.hoePoint=nil Nav.reset(a)
                return
            end
            Nav.steer(a,Nav.home(a,Vector3(goal.px,0,goal.pz)))
            return
        end
        a.stop(a)
        job.hoePoint=nil
        inst:FacePoint(p:Get())
        if not hoe.components.farmtiller:Till(p,inst) then
            job.hoeReject={x=p.x,z=p.z,untiltime=GetTime()+4}
            return
        end
        hoe.components.finiteuses:Use(1)
        inst.sg:GoToState("build")
        print("[Campfire] TILL",a.key)
        return
    end
    if not doAt(t.soil,"播种") then return end
    if not ACTIONS.PLANTSOIL.fn(BufferedAction(inst,t.soil,ACTIONS.PLANTSOIL,seedItem)) then return finish(a,"这次没种下去") end
    job.sown=(job.sown or 0)+1
    inst.sg:GoToState("harvest")
    print("[Campfire] SOW",a.key,job.sown)
end
return Garden
