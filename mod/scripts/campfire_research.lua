local Plans=require("campfire_plans")
-- Material and prototyping actions shared by free play, explicit requests and long expeditions.
local Vitals=require("campfire_vitals")
local Craft=require("campfire_craft")
local Survival=require("campfire_survival")
local Hunt=require("campfire_hunt")
local Nav=require("campfire_navigation")
local Journey=require("campfire_journey")
local Combat=require("campfire_combat")
local Support=require("campfire_support")
local Pack=require("campfire_pack")
local Trail=require("campfire_trail")
local Expedition=require("campfire_expedition")
local Workshop=require("campfire_workshop")
local Research={}
Research.labels={flinger="搭雪球发射器",coolpack="预制随身冷火",nursery="移栽草根和树苗",umbrella="做雨伞",winterstock="备冬用的柴草",sail="沿岸探路",multitool="制作多用斧镐",heal="补血养伤",rescuecrew="备救赎之心救搭档",magic="做三本",shadow="做四本",ancient="找远古伪科学站",crown="铥矿皇冠",mail="铥矿甲",club="铥矿棒",
   silk="收集蛛丝",livewood="找活木",fuelgem="收集噩梦燃料",purple="找紫宝石",thule="采铥矿",shovel="做铲子",hammer="做锤子",
   football="做橄榄球头盔",hambat="做火腿棒",blade="做暗夜剑",marble="做大理石甲",lantern="做提灯",
   descend="寻找落水洞",ascend="找洞穴出口",fridge="做冰箱"}
Research.goods={silk="silk",livewood="livinglog",fuelgem="nightmarefuel",purple="purplegem",thule="thulecite"}
local names={
    voidcloth_boomerang="虚空回旋镖",horrorfuel="纯粹恐惧",voidcloth="暗影碎布",
    green_cap="绿蘑菇",cactus_meat="仙人掌肉",blue_cap="蓝蘑菇",rabbit="活兔子",silk="蛛丝",livinglog="活木",nightmarefuel="噩梦燃料",petals_evil="恶魔花瓣",redgem="红宝石",bluegem="蓝宝石",purplegem="紫宝石",
    dug_grass="草根",dug_sapling="树苗",fossil_piece="化石碎片",shadowheart="暗影心脏",atrium_key="远古钥匙",purpleamulet="梦魇护符",
    thulecite="铥矿",thulecite_pieces="铥矿碎片",lightbulb="荧光果",meat="大肉",marble="大理石",pigskin="猪皮",tophat="高礼帽",
    greengem="绿宝石",orangegem="橙宝石",yellowgem="黄宝石",spidergland="蜘蛛腺体",gears="齿轮",moonrocknugget="月岩",houndstooth="犬牙",
    nightmarebeak="尖喙",beefalowool="牛毛",boneshard="骨头碎片",walrus_tusk="海象牙",trunk_winter="冬象鼻",trunk_summer="象鼻",
}
Research.names=names
local sites={
    shadow_forge="shadowforge",pigking="pigking",
    icefishing_hole="icehole",klaus_sack="sack",deer="stag",deer_antler1="antler",deer_antler2="antler",deer_antler3="antler",
    livingtree="living",flower_evil="evil",spiderden="den",spider="silkbeast",spider_warrior="silkbeast",spider_hider="silkbeast",
    spider_spitter="silkbeast",spider_dropper="silkbeast",tumbleweed="weed",mound="grave",pighead="head",mermhead="head",
    cave_entrance="sink",cave_entrance_open="down",cave_exit="up",ancient_altar="altar",ancient_altar_broken="broken",
    dropperweb="maze",pandoraschest="maze",pillar_ruins="ruinspillar",minotaurchest="guardianbox",
    chessjunk1="scrap",chessjunk2="scrap",chessjunk3="scrap",sacred_chest="sacred",wall_ruins="wallruins",
    lichen="moss",cave_banana_tree="jungle",monkeybarrel="jungle",monkey="jungle",nightmarelight="lightpost",ruins_chair="lightpost",ruins_table="lightpost",
    flower_cave="bulb",flower_cave_double="bulb",flower_cave_triple="bulb",
    ruins_statue_head="gems",ruins_statue_head_nogem="fuelstatue",ruins_statue_mage="gems",ruins_statue_mage_nogem="fuelstatue",
    marbletree="marblerock",marblepillar="marblerock",statue_marble="marblerock",
    knight="chess",bishop="bishop",rook="chess",knight_nightmare="chess",bishop_nightmare="bishop",rook_nightmare="chess",
    stalagmite="stalagmite",stalagmite_full="stalagmite",stalagmite_med="stalagmite",stalagmite_low="stalagmite",
    stalagmite_tall="stalagmite",stalagmite_tall_full="stalagmite",stalagmite_tall_med="stalagmite",stalagmite_tall_low="stalagmite",
    nightmarebeak="nightmare",crawlingnightmare="nightmare",crawlinghorror="nightmare",terrorbeak="nightmare",
    flower="wildflower",green_mushroom="greenpatch",blue_mushroom="bluepatch",dirtpile="tracks",tallbird="largegame",koalefant_summer="largegame",koalefant_winter="largegame",rabbithole="rabbit",beehive="hive",beequeenhivegrown="queenHive",beequeenhive="hiveBase",toadstool_cap="toad",
    dragonfly_spawner="dragonpit",lava_pond="dragonpit",terrarium="terrarium",terrariumchest="terrarium",chesspiece_knight="sculpture",
    cave_entrance_ruins="sink",resurrectionstone="stone",daywalker_pillar="pillar",moonbase="moonbase",atrium_gate="gate",atrium_light="atrium",
}
require("campfire_chess").sites(sites)
local ignored={"INLIMBO","FX","NOCLICK","burning","smolder","INVISIBLE","player","campfire_friend"}
local function valid(e) return e and e:IsValid() and not e:IsInLimbo() end
local function d2(p,q) return (p.x-q.x)^2+(p.z-q.z)^2 end
local function point(p) return Vector3(p.x,0,p.z) end
local function label(a,s)
    if a.stage~=s and ((a.lastProjectLog or 0)<GetTime() or a.lastProject~=a.job.goal) then
        print("[Campfire] PROJECT",a.key,a.job and a.job.goal or "-",s)
        a.lastProjectLog=GetTime()+4 a.lastProject=a.job.goal
    end
    a.stage=s
end
local function count(a,k)
    return Vitals.count(a.inst,k)
end
local function allowed(a,e)
    if not valid(e) or not e.Transform or not e:IsOnValidGround() or (a.claims[e] and a.claims[e]~=a) or
        a.blocked and (a.blocked[e.GUID] or 0)>GetTime() or e:HasTag("player") or e:HasTag("companion") or
        e:HasTag("burnt") or e:HasTag("burning") or e:HasTag("fire") or e.cf_delivered or e==a.owner then return false end
    local co=e.components
    if co.inventoryitem and co.inventoryitem:IsHeld() then return false end
    if co.health and co.health:IsDead() then return false end
    if co.follower and co.follower:GetLeader() then return false end
    local key=sites[e.prefab]
    if key=="den" or key=="head" or key=="grave" or key=="marblerock" then
        if a.group.home and d2(a.group.home,e:GetPosition())<22^2 or e:HasTag("bedazzled") or e:HasTag("playerbuilt") then return false end
    end
    if e.defeated then return false end
    if key=="largegame" and (e:HasTag("domesticated") or e:HasTag("named") or e:HasTag("koalefant") and a.group.home and d2(a.group.home,e:GetPosition())<17^2) then return false end
    if key=="pillar" and e.GetPrisoner and not e:GetPrisoner() then return false end
    if key=="grave" and (a.inst.cf.spirit<a.inst.cf.maxspirit*.29 or (a.pauseDig or 0)>GetTime()) then return false end
    if key=="nightmare" and e.cf_shadowOwner and (e.cf_shadowOwner~=a.inst or not a.inst.components.sanity:IsCrazy()) then return false end
    if key=="wildflower" then
        return co.pickable and co.pickable:CanBePicked() and e.animname~="rose" and not e:HasTag("playerbuilt")
            and (not a.group.home or d2(a.group.home,e:GetPosition())>23^2)
    end
    if key=="bluepatch" or key=="greenpatch" then
        if not co.pickable or not co.workable then return false end
        return co.pickable.caninteractwith and co.pickable:CanBePicked() or
            (not a.group.home or d2(a.group.home,e:GetPosition())>24^2) and not e:HasTag("playerbuilt") and co.workable:CanBeWorked()
    end
    if key=="head" then
        if e.prefab~="pighead" then return false end
        local p=e:GetPosition()
        for _,v in ipairs(TheSim:FindEntities(p.x,0,p.z,10,nil,ignored)) do
            if v~=e and (v:HasTag("playerbuilt") or v.prefab=="treasurechest" or v.prefab=="pigguard" or v.prefab=="firepit" or v:HasTag("wall")) then return false end
        end
    end
    if key=="evil" or key=="bulb" or key=="weed" then return co.pickable and co.pickable:CanBePicked() end
    if key=="living" or key=="grave" or key=="head" or key=="sink" or key=="gems" or key=="fuelstatue" or key=="stalagmite" or key=="marblerock" then
        return co.workable and co.workable:CanBeWorked()
    end
    return true
end
local function observe(a)
    if a.known and (a.knownAfter or 0)>GetTime() and d2(a.knownPos,a.inst:GetPosition())<8*8 then return a.known end
    local g=a.group
    local p=a.inst:GetPosition()
    g.land=g.land or {}
    local best,dist={},{}
    a.knownAfter=GetTime()+1.2
    a.knownPos=p a.known=best
    for _,e in ipairs(TheSim:FindEntities(p.x,0,p.z,36,nil,ignored)) do
        local id=Journey.id(e)
        local t=sites[e.prefab] or Journey.index[id] and ("boss_"..id)
        if names[e.prefab] and e.components.inventoryitem then t=e.prefab end
        if t and allowed(a,e) then
            local pos=e:GetPosition()
            local d=d2(pos,p)
            if t=="broken" then d=Workshop.score(g,e,d) end
            if t=="den" and e.data and e.data.stage then d=d-e.data.stage*40 end
            if not best[t] or d<dist[t] then best[t]=e dist[t]=d end
            local cells=g.land[t] or {}
            g.land[t]=cells
            local k=math.floor(pos.x/18)..":"..math.floor(pos.z/18)
            cells[k]={x=pos.x,z=pos.z,time=GetTime()}
            if Journey.index[id] then Journey.note(a,e) end
        end
    end
    Trail.observe(a,best)
    return best
end
Research.observe=observe
local function nearest(a,types)
    local best=observe(a)
    for _,kind in ipairs(types) do
        local e=best[kind]
        if e and allowed(a,e) then return e,kind end
    end
end
Research.nearest=nearest
local function hint(a,types)
    local p=a.inst:GetPosition()
    local best,dist
    for _,kind in ipairs(types) do
        local cells=a.group.land and a.group.land[kind] or {}
        for id,o in pairs(cells) do
            local d=d2(o,p)
            if d<30^2 or (GetTime()-o.time)>TUNING.TOTAL_DAY_TIME*26 then
                cells[id]=nil
            elseif (not dist or d<dist) and d<780^2 and (o.retry or 0)<GetTime() then
                best,dist=o,d
            end
        end
    end
    return best
end
function Research.survey(a)
    if a.group.journey and a.group.journey.active or a.job and (Research.labels[a.job.goal] or a.job.goal=="pigskin" or a.job.goal=="gold" or a.job.goal=="pighouse") then observe(a) end
end
function Research.hasEffigy(a)
    return nearest(a,{"head"})~=nil or hint(a,{"head"})~=nil
end
local function route(a,types,what,ops)
    local now=GetTime()
    local p,kind=nearest(a,types)
    if p then a.way=nil return p,kind end
    if a.target then a.stop(a) end
    local w=a.way
    if w and (w.what~=what or w.expire<now or d2(a.inst:GetPosition(),w.pos)<15*15) then
        if w.expire<now then w.pos.retry=now+220 end
        w=nil a.way=nil
    end
    if not w then
        local pt=hint(a,types)
        if pt then
            w={what=what,pos=pt,expire=now+30+math.sqrt(d2(a.inst:GetPosition(),pt))/4}
            a.way=w
        end
    end
    if w then
        label(a,"回到见过"..what.."的地方")
        Nav.steer(a,Nav.home(a,point(w.pos)))
    else
        label(a,"探路找"..what)
        ops.seek(a,types[1])
    end
end
Research.route=route
local function near(a,e,range)
    if not valid(e) then a.knownAfter=0 return false end
    if e~=a.target then
        a.stop(a)
        a.target=e a.claims[e]=a
        a.goalClose=math.huge a.closingAt=GetTime()
    end
    local d=a.inst:GetDistanceSqToInst(e)
    if d+1<(a.goalClose or math.huge) then
        a.goalClose=d a.closingAt=GetTime()
    elseif GetTime()>(a.closingAt or GetTime())+12 then
        print("[Campfire] OBSTACLE",a.key,e.prefab,math.sqrt(d),range)
        a.blocked[e.GUID]=GetTime()+55
        a.stop(a) a.knownAfter=0
        return false
    end
    if not a.approach(a,e,range) then return false end
    a.inst:FacePoint(e.Transform:GetWorldPosition())
    return true
end
Research.near=near
local function advance(a)
    a.noProgress=GetTime() a.job.attempts=0 a.search=nil a.way=nil a.problem=nil a.knownAfter=0
end
local function pick(a,e)
    if not near(a,e,1.7) then return false end
    local ok,key=false,e.prefab
    if e.components.pickable then
        ok=e.components.pickable:Pick(a.inst)
        -- Flower picking charges the actor through the native sanity component.
    elseif e.components.inventoryitem and e.components.inventoryitem.canbepickedup and not e.components.inventoryitem:IsHeld() then
        ok=ACTIONS.PICKUP.fn(BufferedAction(a.inst,e,ACTIONS.PICKUP))
    end
    if not ok then a.blocked[e.GUID]=GetTime()+50 else
        advance(a)
        a.inst.sg:GoToState("harvest")
        print("[Campfire] GATHER",a.key,key)
    end
    a.stop(a)
    return ok
end
Research.pick=pick
local function tool(a,kind,ops)
    if kind=="axe" or kind=="pickaxe" then return ops.tool(a,kind) end
    if Vitals.find(a.inst,kind) then return true end
    a.job.fieldTool=kind
    if ops.fromCamp(a,kind,1) then return false end
    if kind=="shovel" and not ops.tech(a,1) then return false end
    ops.equipment(a,kind)
    return false
end
function Research.finishTool(a,ops)
    local j=a.job
    if not j or not j.fieldTool then return false end
    if tool(a,j.fieldTool,ops) then
        print("[Campfire] TOOL_READY",a.key,j.fieldTool,j.goal)
        j.fieldTool=nil
        a.knownAfter=0
        a.search=nil
        return false
    end
    return true
end
local function work(a,e,ops)
    local component=e and e.components.workable
    if not component or not component:CanBeWorked() then if e then a.blocked[e.GUID]=GetTime()+150 end return end
    local action=component:GetWorkAction()
    local using=action==ACTIONS.CHOP and "axe" or action==ACTIONS.MINE and "pickaxe" or action==ACTIONS.DIG and "shovel" or action==ACTIONS.HAMMER and "hammer"
    if not using then a.blocked[e.GUID]=GetTime()+45 return end
    if not tool(a,using,ops) then
        if a.job then a.job.fieldTool=using end
        return
    end
    local i=a.inst
    local held=Vitals.find(i,using) or Vitals.find(i,"golden"..using)
    if not held or not held.components.finiteuses then return end
    if not near(a,e,math.max(1.96,e:GetPhysicsRadius(0)+1.6)) then return end
    local drops={}
    local function remember(_,data)
        if data and data.loot and (names[data.loot.prefab] or a.job and a.job.goal=="nursery" and
            (data.loot.prefab=="cutgrass" or data.loot.prefab=="twigs")) then table.insert(drops,data.loot) end
    end
    local key=e.prefab
    i:ListenForEvent("loot_prefab_spawned",remember,e)
    i.sg:GoToState(using=="axe" and "axe" or "pick")
    local previous=component:GetWorkLeft()
    if key=="beequeenhivegrown" and a.job.goal=="raid" and a.job.boss=="beequeen" and not i:HasTag("player") then
        -- The hive filters the worker by gameplay tag. Use the companion's own
        -- body and hammer just for this hit, restoring its normal tags even on
        -- failure. The hive still owns its random rolls, work and emergence.
        i:AddTag("player")
        local worked,err=pcall(function() component:WorkedBy(i,1) end)
        if i:IsValid() then i:RemoveTag("player") end
        if not worked then error(err) end
        print("[Campfire] HIVE_HIT",a.key,previous)
    else
        component:WorkedBy(i,1)
    end
    if not valid(e) or e.components.workable~=component or component:GetWorkLeft()<previous then
        a.closingAt=GetTime()
        a.noProgress=GetTime()
    end
    if valid(e) then i:RemoveEventCallback("loot_prefab_spawned",remember,e) end
    if held:IsValid() then held.components.finiteuses:Use(1) end
    -- Check the actual sanity change before digging the next grave.
    if key=="mound" then a.pauseDig=GetTime()+2.5 end
    local j=a.job
    if sites[key]=="stalagmite" and j and (j.fetchGem or j.goal=="purple" or j.goal=="shadow") and
        (not valid(e) or not component:CanBeWorked() or component:GetWorkLeft()<=0) then
        j.gemRocks=(j.gemRocks or 0)+1
        if j.gemRocks==2 then
            a.event="石笋碰了两次运气，接着找破损主教和雕像"
            a.search=nil a.way=nil a.knownAfter=0
            a.reviewAt=math.min(a.reviewAt or math.huge,GetTime()+2)
            print("[Campfire] GEM_PIVOT",a.key,j.gemRocks)
        end
    end
    if #drops>0 and a.group.shard=="caves" and (sites[key]=="gems" or sites[key]=="fuelstatue") then
        local important={thulecite=5,nightmarefuel=4,thulecite_pieces=3}
        if a.job.fetchGem or a.job.goal=="purple" or a.job.goal=="shadow" then
            important.purplegem=9
            if not Vitals.find(i,"redgem") then important.redgem=7 end
            if not Vitals.find(i,"bluegem") then important.bluegem=7 end
        end
        local last=i.components.inventory:GetNumSlots()-i.components.inventory:NumItems()
        -- Inventory is consumed from the end of this list. Preserve both
        -- a material slot and a slot for the next lamp refill. Gems we
        -- cannot carry stay where they actually fell and may be revisited.
        for idx=#drops,1,-1 do
            local loot=drops[idx].prefab
            if not important[loot] and a.need~=loot and (last<3 or a.job.goal=="ancient" and last<=4) and
                not (a.job.fetchGem or a.job.goal=="purple" or a.job.goal=="shadow") and not Vitals.canStack(i,loot) then
                table.remove(drops,idx)
            end
        end
        table.sort(drops,function(left,right)return (important[left.prefab] or 0)<(important[right.prefab] or 0) end)
    end
    if #drops>0 then
        a.drops=drops a.pickuptime=GetTime()+.8 a.pickupdeadline=GetTime()+13
        print("[Campfire] WORK_LOOT",a.key,key,#drops)
    end
    if not valid(e) or not e.components.workable or not e.components.workable:CanBeWorked() or
        e.components.workable:GetWorkAction()~=action or #drops>0 then
        a.stop(a)
        advance(a)
    end
end
Research.work=work
local function report(a,problem)
    if a.problem~=problem then
        a.problem=problem a.event=problem
        a.reviewAt=math.min(a.reviewAt or math.huge,GetTime()+2)
        print("[Campfire] NEED",a.key,problem)
    end
    label(a,problem)
end
local function room(a,slots,keep)
    local i=a.inst
    local inv=i.components.inventory
    if inv:GetNumSlots()-inv:NumItems()>=slots then return true end
    if Pack.step(a,slots,keep,true) then return false end
    if Vitals.makeRoom(i,slots) then return true end
    report(a,"背包位置不够，先整理营地库存")
    a.retry=GetTime()+4
    return false
end
Research.room=room
local function supplies(a,name,n,ops)
    if count(a,name)>=n then return true end
    a.need=name a.deficit=n-count(a,name)
    if ops.closest(a,name) then
        if not Vitals.canStack(a.inst,name) and not room(a,1,{[name]=true}) then return false end
        label(a,"去捡"..(names[name] or name))
        ops.acquire(a,name)
        return false
    end
    -- A shortage has already subtracted stores and a partner's stock.
    -- Moving that same stack to this backpack cannot produce a new unit.
    -- Component subgoals (e.g. petals used to make fuel) still use stores.
    local j=a.job
    if j and j.stockGap==name and not j.directed and a.group.journey and a.group.journey.active then return end
    local chest=Survival.stock(a.group,name)
    if chest and chest.components.container:Has(name,1) then
        if not a.inst:IsNear(chest,30) then
            label(a,"回去取"..(names[name] or name))
            if a.target then a.stop(a) end
            Nav.steer(a,Nav.home(a,chest:GetPosition()))
            return false
        end
        if not Vitals.canStack(a.inst,name) and not room(a,1,{[name]=true}) then return false end
        if ops.fromCamp(a,name,n) then return false end
    end
    if Support.meet(a,name,n-count(a,name),ops)==false then return false end
    return nil
end
Research.supplies=supplies
local function trappers(a,ops,n)
    if count(a,"rabbit")>=n then return true end
    local j=a.job
    j.keepRabbits=true
    if not room(a,1,{rabbit=true,log=j.goal=="magic",tophat=j.goal=="magic"}) then return false end
    a.need="rabbit" a.deficit=n-count(a,"rabbit")
    local h=Hunt.observe(a)
    if h.ready==0 and not j.place and not j.checked and not a.huntDeadline and (not h.free or h.traps>=10) then
        if TheWorld.state.isspring then
            report(a,"兔洞在春天封了，先保留已有材料")
            if not j.directed then j.postpone=true end
            a.retry=GetTime()+5
            return false
        end
        if h.traps>=n-count(a,"rabbit") then
            label(a,"留着活兔等下一只进陷阱")
            a.retry=GetTime()+3
            return false
        end
        label(a,"寻找新兔洞")
        ops.seek(a,"rabbit")
        return false
    end
    Hunt.step(a,ops.supply,function(x,result)
        x.stop(x)
        x.job.place=nil x.job.checked=nil x.huntHole=nil x.huntDeadline=nil
        x.result=result
        advance(x)
        print("[Campfire] LIVE_CATCH",x.key,count(x,"rabbit"),n)
    end)
    return false
end
local function haveStation(a,key)
    local station=Survival.inspect(a.group)
    return key=="magic" and (valid(station.magic) or valid(station.shadow)) or valid(station[key])
end
local function simple(a,kind,ops)
    if not room(a,1) then return false end
    if not ops.equipment(a,kind) then return false end
    advance(a)
    return true
end
-- Draw spiders out by crossing the web. The native locomotor, creep and
-- childspawner decide if anything comes out. Don't destroy a nest for glands.
local function crossWeb(a,den)
    local i=a.inst
    require("campfire_activity").activate(den)
    local walk=a.webWalk
    local now=GetTime()
    if not walk or walk.den~=den then
        walk={den=den,began=now,crosses=0}
        a.webWalk=walk
    end
    if now-walk.began>34 or walk.crosses>=3 then
        a.blocked[den.GUID]=now+160
        a.knownAfter=0 a.webWalk=nil
        a.stop(a)
        print("[Campfire] WEB_EMPTY",a.key,den.GUID)
        return
    end
    local p=den:GetPosition()
    if walk.outward then
        if i:GetPosition():DistSq(walk.outward)<6 or now>walk.untiltime then
            walk.outward=nil walk.entered=nil
            a.stop(a)
        else
            label(a,"退到蛛网外等落单的蜘蛛")
            Nav.steer(a,walk.outward)
        end
        return
    end
    if TheWorld.GroundCreep:OnCreep(i.Transform:GetWorldPosition()) and i:IsNear(den,11) or i:IsNear(den,2.6) then
        if not walk.entered then
            walk.entered=now walk.crosses=walk.crosses+1
            print("[Campfire] WEB_STEP",a.key,den.GUID,walk.crosses)
            -- Off-screen the ground texture can be absent, while its native
            -- trigger list still contains the nest directly beneath the actor.
            -- Mirror the locomotor's enter event once per physical crossing.
            local x,y,z=i.Transform:GetWorldPosition()
            local creep=TheWorld.GroundCreep
            if not den.entity:IsAwake() and not creep:OnCreep(x,y,z) and not i.components.locomotor.wasoncreep then
                local sources=creep:GetTriggeredCreepSpawners(x,y,z)
                for _,source in ipairs(sources or {}) do
                    if source==den and den.components.childspawner and den.components.childspawner:CanSpawn() then
                        local data={target=i,spawners=sources}
                        den:PushEvent("creepactivate",data)
                        require("campfire_activity").watchWeb(a,den)
                        a.knownAfter=0
                        i:PushEvent("walkoncreep",data)
                        print("[Campfire] WEB_ENTER",a.key,den.GUID)
                        break
                    end
                end
            end
        end
        local heading=den:GetAngleToPoint(i.Transform:GetWorldPosition())*DEGREES
        local d=FindWalkableOffset(p,heading,14,16,true,true)
        if d then walk.outward=p+d walk.untiltime=now+4.8 end
        a.stop(a)
    else
        label(a,"踩蛛网引出蜘蛛")
        a.approach(a,den,2.5)
    end
end
-- One portion of monster meat can replace one full unit of meat.
-- A wild web is useful even when there are no isolated spiders in view.
function Research.webFood(a,ops)
    local i=a.inst
    if i.components.health:GetPercent()<.7 or not Vitals.find(i,"spear") or
        not i.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY) or a.prey or a.duel or a.drops then return false end
    local e,k=nearest(a,{"silkbeast","den"})
    if not e then return false end
    if not Vitals.canStack(i,"monstermeat") and not room(a,1,{meat=true,monstermeat=true}) then return true end
    if k=="den" then crossWeb(a,e)
    else Combat.harvest(a,e,ops) end
    return true
end
local function obtain(a,name,n,ops)
    local held=count(a,name)
    if held>=n then return true end
    local j=a.job
    label(a,"找"..(names[name] or name).." "..held.."/"..n)
    local supplied=supplies(a,name,n,ops)
    if supplied~=nil then return supplied end
    if name=="rabbit" then return trappers(a,ops,n) end
    local types
    if name=="livinglog" then types={"living"}
    elseif name=="petals_evil" then types={"evil"}
    elseif name=="silk" or name=="spidergland" then types={"silkbeast","den","weed"}
    elseif name=="meat" then types={"largegame"}
    elseif name=="nightmarefuel" then
        if count(a,"petals_evil")>=4 and (haveStation(a,"magic") or a.inst.cf.learned.nightmarefuel) then
            if not a.inst.cf.learned.nightmarefuel and not Survival.arrive(a,"fuelgem") then return false end
            if not Craft.possible(a.inst,"fuelgem") and not room(a,1,{petals_evil=true}) then return false end
            if Craft.execute(a,"fuelgem",true) then advance(a) end
            return false
        end
        if haveStation(a,"magic") and count(a,"petals_evil")<4 and Support.total(a,"petals_evil")>=4 and
            supplies(a,"petals_evil",4,ops)==false then return false end
        types={"fuelstatue","evil","nightmare","grave"}
    elseif name=="purplegem" then
        if count(a,"bluegem")>0 and count(a,"redgem")>0 and (haveStation(a,"magic") or a.inst.cf.learned.purplegem) then
            if not a.inst.cf.learned.purplegem and not Survival.arrive(a,"purple") then return false end
            if not Craft.possible(a.inst,"purple") and not room(a,1,{redgem=true,bluegem=true}) then return false end
            if Craft.execute(a,"purple",true) then advance(a) end
            return false
        end
        types={"gems","grave","weed","bishop","stalagmite"}
    elseif name=="thulecite" then
        local i=a.inst
        local chips=count(a,"thulecite_pieces")
        if chips>=6 then
            local station=nearest(a,{"altar","broken"})
            if station then
                if not near(a,station,3.4) then return false end
                if not Craft.possible(i,"thule") and i.components.inventory:IsFull() and
                    not room(a,1,{thulecite_pieces=true,thulecite=true}) then return false end
                if Craft.execute(a,"thule",true) then advance(a) end
                return false
            end
            local found=hint(a,{"altar","broken"})
            if found and (held+math.floor(chips/6)>=n or not nearest(a,{"gems","fuelstatue"})) then
                label(a,"带铥矿碎片回祭坛合成")
                Nav.steer(a,Nav.home(a,point(found)))
                return false
            end
        end
        local loose=ops.closest(a,"thulecite_pieces")
        if loose and (chips>0 or not i.components.inventory:IsFull()) then
            ops.acquire(a,"thulecite_pieces") return false
        end
        if not nearest(a,{"fuelstatue","gems"}) then
            local dropped=hint(a,{"thulecite","thulecite_pieces"})
            if dropped and (chips>0 or not i.components.inventory:IsFull()) then
                label(a,"去捡上次看到的铥矿和碎片")
                Nav.steer(a,Nav.home(a,point(dropped)))
                return false
            end
        end
        types={"fuelstatue","gems"}
    elseif name=="fossil_piece" then types={"stalagmite"}
    elseif name=="marble" then types={"marblerock"}
    elseif name=="gears" then types={"chess","bishop","weed"}
    elseif name=="lightbulb" then types={"bulb"}
    elseif name=="pigskin" then types={"head"}
    elseif name=="redgem" or name=="bluegem" or name=="yellowgem" or name=="orangegem" or name=="greengem" then types={"gems","grave","weed","stalagmite"}
    else return ops.resource(a,name,n) end
    local routeChoice,method=Plans.preferred(a,name)
    if routeChoice and types then
        local smart=routeChoice.sites
        -- Prefer visible opportunities. A remembered site is only a lead.
        -- Do not walk past a real drop, nor wait at a vanished enemy.
        if nearest(a,smart) or (method~="nightmare" and not nearest(a,types) and hint(a,smart)) then
            types=smart
        end
    end
    if name=="purplegem" and a.group.shard=="caves" then
        -- Normal and tall stalagmites only have a small chance of red/blue
        -- drops. Never revisit a distant fossil field for this recipe.
        local i=a.inst
        local b=Vitals.bag(i)
        local bishop=nearest(a,{"bishop"})
        local safe=(b.armor_pct or 0)>=35 and i.components.health:GetPercent()>.70 and
            (b.spear or b.hambat or b.ruins_bat) and i.components.hunger.current>42
        if safe and bishop then
            local q=bishop:GetPosition()
            for _,o in ipairs(TheSim:FindEntities(q.x,0,q.z,14,{"_combat"},ignored)) do
                if o~=bishop and (o:HasTag("hostile") or o:HasTag("monster") or o:HasTag("epic")) and
                    o.components.health and not o.components.health:IsDead() and not o:HasTag("campfire_friend") then
                    safe=false break
                end
            end
        end
        types=safe and bishop and {"bishop","gems"} or safe and {"gems","bishop"} or {"gems"}
        local rock=nearest(a,{"stalagmite"})
        if rock and (j.gemRocks or 0)<2 and (rock.prefab=="stalagmite" or rock.prefab=="stalagmite_full" or
            (rock.prefab=="stalagmite_tall" or rock.prefab=="stalagmite_tall_full") and not b.redgem) and
            i:IsNear(rock,12) and (b.pickaxe_uses or 0)>10 and b.twigs>=4 and (b.flint or 0)>=2 and
            not nearest(a,types) and not hint(a,types) then table.insert(types,"stalagmite") end
    end
    local extra=name=="nightmarefuel" and Vitals.canStack(a.inst,"petals_evil")
    if name=="nightmarefuel" and a.group.shard=="surface" then
        if TheWorld.state.isfullmoon then
            local nearby=nearest(a,{"head"})
            if nearby and a.inst:IsNear(nearby,32) then
                if not tool(a,"hammer",ops) then return false end
                label(a,"月圆敲野外猪头拿燃料")
                work(a,nearby,ops)
                return false
            end
        end
        local weed=nearest(a,{"weed"})
        if weed and not nearest(a,{"evil","nightmare"}) and a.inst:IsNear(weed,18) and
            a.inst.components.inventory:NumItems()+2<=a.inst.components.inventory:GetNumSlots() then
            label(a,"翻风滚草找花瓣")
            pick(a,weed)
            return false
        end
    end
    -- A pair left in a chest is not a third gem. Take just the missing
    -- colour when it completes the pair, otherwise leave partial sets at
    -- home until the scout has found their counterpart.
    if not extra and not Vitals.canStack(a.inst,name) and not room(a,1,{[name]=true}) then return false end
    if name=="purplegem" then
        local pair=Support.total(a,"redgem")>0 and Support.total(a,"bluegem")>0
        for _,extra in ipairs({"redgem","bluegem"}) do
            if count(a,extra)==0 and (pair or ops.closest(a,extra)) then
                local result=supplies(a,extra,1,ops)
                if result==false then return false end
            end
        end
    end
    if name=="nightmarefuel" and ops.closest(a,"petals_evil") then ops.acquire(a,"petals_evil") return false end
    -- A known spider den may be several biomes away. If its fighter starts
    -- looking for grass for a suit, finish the suit before steering back to
    -- the den. Otherwise the two targets cancel each other at the sight line.
    local nearby=nearest(a,types)
    local peaceful=nearby and (nearby.prefab=="tumbleweed" or nearby.components.workable and not nearby.components.health)
    local provision=name=="silk" or name=="spidergland" or name=="meat" or name=="gears" and nearby and sites[nearby.prefab]=="chess"
    if not peaceful and provision and not Combat.prepare(a,ops,false) then return false end
    if name=="livinglog" then
        if not ops.tool(a,"axe") then return false end
        if not Vitals.find(a.inst,"shovel") and not tool(a,"shovel",ops) then return false end
    end
    if name=="pigskin" and not tool(a,"hammer",ops) then return false end
    if (name=="marble" or name=="thulecite" or name=="fossil_piece") and not ops.tool(a,"pickaxe") then return false end
    local e,kind=route(a,types,names[name],ops)
    if not e then return false end
    if kind=="den" and (name=="spidergland" or name=="silk" and
        (method=="lureSpider" or a.job.goal=="fish" or a.job.goal=="heal" or
        a.inst.components.health:GetPercent()<.83 or (Vitals.bag(a.inst).armor_pct or 0)<55)) then crossWeb(a,e) return false end
    if kind=="weed" or kind=="bulb" or kind=="evil" then pick(a,e) return false end
    if kind=="den" or kind=="silkbeast" or kind=="nightmare" or kind=="chess" or kind=="bishop" or kind=="largegame" then
        if not (Vitals.find(a.inst,"spear") and a.inst.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY)) and not ops.tech(a,1) then return false end
        return Combat.harvest(a,e,ops)
    end
    work(a,e,ops)
    return false
end
Research.obtain=obtain
local function specialCost(a,kind,ops)
    local key=Craft.products[kind]
    if not key or not AllRecipes[key] then report(a,"当前世界没有这项配方") return false end
    local cost=Survival.cost(a.inst,key)
    if cost.ice and count(a,"ice")<cost.ice then
        a.need="ice" a.deficit=cost.ice-count(a,"ice")
        if supplies(a,"ice",cost.ice,ops)==nil then
            a.forKitchenIce=true
            label(a,"给雪球发射器备冰，还差"..a.deficit.."块")
            ops.resource(a,"ice",cost.ice)
        end
        return false
    end
    a.forKitchenIce=nil
    if cost.tophat and not Craft.wornHat(a.inst) and not Vitals.find(a.inst,"tophat") then
        if supplies(a,"tophat",1,ops)==false then return false end
        if not obtain(a,"silk",AllRecipes.tophat.ingredients[1].amount,ops) then return false end
        simple(a,"hat",ops)
        return false
    end
    if cost.tophat and cost.rabbit and count(a,"rabbit")<cost.rabbit and a.inst.cf.spirit<a.inst.cf.maxspirit*.68 and
        not a.inst.components.inventory:GetEquippedItem(EQUIPSLOTS.HEAD) then
        local hat=Vitals.find(a.inst,"tophat")
        if hat and (not hat.components.fueled or hat.components.fueled:GetPercent()>.16) and a.inst.components.inventory:Equip(hat) then
            print("[Campfire] WEAR_TOPHAT",a.key,math.floor(a.inst.cf.spirit))
            return false
        end
    end
    -- A cache full of the other ingredients is useful while looking for
    -- the missing gem. Do not carry every completed stack back into the field.
    if kind=="shadow" and a.group.shard=="surface" then
        local function available(k) return Support.total(a,k) end
        local purple=available("purplegem")>0 or available("redgem")>0 and available("bluegem")>0
        if not purple and available("livinglog")>=(cost.livinglog or 3) and count(a,"livinglog")<(cost.livinglog or 3) then
            if not obtain(a,"purplegem",cost.purplegem or 1,ops) then return false end
        end
        if purple and available("livinglog")<(cost.livinglog or 3) and available("nightmarefuel")>=(cost.nightmarefuel or 7) then
            if not obtain(a,"livinglog",cost.livinglog or 3,ops) then return false end
        end
    end
    local preferred,source=Plans.preferred(a)
    if preferred and cost[preferred.part] and cost[preferred.part]>count(a,preferred.part)
        and (source~="nightmare" or nearest(a,{"nightmare"})) and not obtain(a,preferred.part,cost[preferred.part],ops) then return false end
    for _,key in ipairs({"livinglog","purplegem","nightmarefuel","thulecite","silk","marble","meat","pigskin","lightbulb","redgem","bluegem","gears"}) do
        if cost[key] and cost[key]>0 and not obtain(a,key,cost[key],ops) then return false end
    end
    if not ops.supply(a,key) then return false end
    if cost.rabbit and not obtain(a,"rabbit",cost.rabbit,ops) then return false end
    a.need=nil a.deficit=nil
    return true
end
local function construct(a,kind,ops,spare)
    local i=a.inst
    if kind=="umbrella" and Vitals.bag(i).umbrella then return true end
    if kind=="magic" or kind=="shadow" or kind=="fridge" or kind=="flinger" then
        if haveStation(a,kind) then return true end
    elseif not spare and Vitals.find(i,Craft.products[kind]) then return true end
    if kind~="hammer" and not ops.tech(a,(kind=="football" or kind=="hambat" or kind=="marble" or kind=="lantern" or kind=="fridge" or kind=="flinger") and 2 or 1) then return false end
    if not specialCost(a,kind,ops) then return false end
    if not a.job then return false end
    if not Survival.project[kind] and not Craft.possible(i,kind,spare) and not room(a,1,Survival.cost(i,Craft.products[kind])) then return false end
    if Survival.project[kind] or Survival.tech[kind] then
        if not Survival.arrive(a,kind) then return false end
    elseif not room(a,1) then return false end
    label(a,"制作"..(Survival.label[kind] or kind))
    if Craft.execute(a,kind,true,spare) then
        advance(a)
        return true
    end
    return false
end
Research.construct=construct
-- Budget the light that is actually on hand, including bulbs that can be
-- put into a lantern. A spare lantern with zero charge is not a light.
function Research.lightBudget(i,b)
    local ready=Vitals.reserveSeconds(i)+i.cf.torch
    if b.lantern and b.lightbulb then
        local bulb=Vitals.find(i,"lightbulb")
        if bulb and bulb.components.fuel then
            ready=ready+b.lightbulb*math.max(0,math.floor(bulb.components.fuel.fuelvalue*.9))
        end
    end
    local emergency=math.floor(math.min(b.grass or 0,b.twigs or 0)/2)*(TUNING.TORCH_FUEL or 75)
    return math.floor(ready),math.floor(emergency)
end
-- Follow a visible harvest all the way to picking range. Switching
-- back to the long route on the next tick used to cancel the detour.
local function harvestable(a,e,product)
    if not valid(e) or not e.components.pickable or not e.components.pickable:CanBePicked() or
        not allowed(a,e) or e.components.pickable.product~=product or e.cf_delivered then return false end
    return not a.inst.components.inventory:IsFull() or Vitals.canStack(a.inst,product)
end
local function roadFood(a,radius)
    local i=a.inst
    local best,bestScore
    local p=i:GetPosition()
    for _,e in ipairs(TheSim:FindEntities(p.x,0,p.z,radius,{"pickable"},ignored)) do
        local k=e.components.pickable and e.components.pickable.product
        if (k=="cutlichen" or k=="cave_banana" or k=="carrot" or k=="berries" or k=="berries_juicy")
            and harvestable(a,e,k) then
            local score=i:GetDistanceSqToInst(e)+(k=="cutlichen" and i.cf.spirit<40 and 115 or 0)
            if not bestScore or score<bestScore then best,bestScore=e,score end
        end
    end
    return best
end
local function roadside(a)
    local i=a.inst
    local now=GetTime()
    local b=Vitals.bag(i)
    local pickUp=a.roadPickup
    if pickUp then
        local e=pickUp.plant
        if now>pickUp.untiltime or not harvestable(a,e,pickUp.product) or not i:IsNear(e,36) then
            if a.target==e then a.stop(a) end
            if now>pickUp.untiltime and valid(e) then a.blocked[e.GUID]=now+43 end
            a.roadPickup=nil
        elseif not a.target or a.target==e then
            label(a,pickUp.product=="lightbulb" and "顺路摘荧光果补灯" or "顺路采点洞穴口粮")
            if pick(a,e) then a.roadPickup=nil end
            return true
        end
    end
    if a.target or a.prey or a.drops or a.duel or (a.nextRoadScan or 0)>now then return false end
    a.nextRoadScan=now+1.6
    if (b.cutlichen or 0)>0 then
        local food=Vitals.find(i,"cutlichen")
        local fresh=food and food.components.perishable and food.components.perishable:GetPercent()
        local satiety=i.components.hunger.current
        if fresh and (satiety<65 or i.cf.spirit>=36 and satiety<127 and (fresh<.69 or b.cutlichen>=2))
            and Vitals.eat(i,food) then
            a.stop(a)
            print("[Campfire] TRAVEL_MEAL",a.key,"cutlichen",math.floor(fresh*100))
            return true
        end
    end
    local plant
    local charge=Research.lightBudget(i,b)
    local collecting=not b.lantern and a.job and not a.job.directed and not a.job.emergency
    local desired=collecting and 3 or a.group.journey.done and a.group.journey.done.researchlab3 and 6 or 4
    if (b.lightbulb or 0)<desired and (b.lantern or collecting) then
        local bulb=nearest(a,{"bulb"})
        if bulb and i:IsNear(bulb,(collecting or charge<285) and 33 or charge<500 and 20 or 10) and harvestable(a,bulb,"lightbulb") then
            plant=bulb
        end
    end
    if not plant and b.lantern and charge<245 and (b.lightbulb or 0)<2 and not i.components.inventory:IsFull() and
        (a.nextBrush or 0)<now then
        local remembered=hint(a,{"bulb"})
        if remembered and d2(i:GetPosition(),remembered)<108^2 then
            a.bulbRun={pos=remembered,untiltime=now+28}
            a.nextBrush=now+42
        end
    end
    if not plant and a.bulbRun then
        local dest=a.bulbRun.pos
        if now>a.bulbRun.untiltime or d2(dest,i:GetPosition())<18^2 or charge>320 then
            dest.retry=now+190 a.bulbRun=nil
        else
            a.nextRoadScan=now+.29
            label(a,"去刚才见过的荧光花旁补灯")
            Nav.steer(a,Nav.home(a,point(dest)))
            return true
        end
    end
    local hungry=i.components.hunger.current
    if not plant and b.food<3 and hungry<119 then
        plant=roadFood(a,b.food==0 and hungry<82 and 29 or b.food<=1 and 17 or 9)
    end
    if plant then
        a.bulbRun=nil
        a.roadPickup={plant=plant,product=plant.components.pickable.product,untiltime=now+13}
        if pick(a,plant) then a.roadPickup=nil end
        return true
    end
    return false
end
Research.roadside=roadside
-- An unlit traveller can take material for a first lantern back to the
-- alchemy engine. Never wander far from a rendezvous to do it.
function Research.exitBulb(a)
    local i=a.inst
    if not a.job or a.group.shard~="caves" or i.cf.torch<26 or i.cf.temperature<10 or i.components.health:GetPercent()<.68 or
        i.components.hunger.current<53 or i.cf.spirit<34 or a.hazard or a.duel or a.drops or
        a.job and (a.job.directed or a.job.evacuating) or (a.exitBulbUntil or math.huge)<GetTime() then return false end
    local b=Vitals.bag(i)
    if b.lantern or (b.lightbulb or 0)>=2 then return false end
    local bulb=nearest(a,{"bulb"})
    if not harvestable(a,bulb,"lightbulb") or not i:IsNear(bulb,10) then return false end
    a.exitBulbUntil=a.exitBulbUntil or GetTime()+5
    a.atPortal=nil
    label(a,"顺手带两颗荧光果，回家给自己做提灯")
    local before=count(a,"lightbulb")
    if pick(a,bulb) then print("[Campfire] RETURN_BULBS",a.key,before,count(a,"lightbulb")) end
    return true
end
function Research.risk(a)
    local g,i=a.group,a.inst
    if i.sg:HasStateTag("busy") then return end
    if g.shard~="caves" or require("campfire_passage").blocker(g) or not g.journey or not g.journey.active or not g.entry or
        g.passage or i.cf.down or a.duel or a.bell or a.caution or a.request or a.drops or a.fishing or a.paused or
        a.action=="stay" or a.action=="guard" or a.action=="escort" or a.job and a.job.goal=="ascend" then return end
    if (a.tripCheck or 0)>GetTime() then return end
    a.tripCheck=GetTime()+2
    local b=Vitals.bag(i)
    local remaining,standby=Research.lightBudget(i,b)
    local distance=math.sqrt(d2(i:GetPosition(),g.entry))
    local timeBack=distance/3.4+(g.lin and g.man and 63 or 42)
    local fourth=g.journey.done and g.journey.done.researchlab3
    if not fourth and not (a.job and a.job.directed) and (b.livinglog or 0)>=3 and (b.nightmarefuel or 0)>=7 and
        (b.purplegem or b.redgem and b.bluegem) then return "材料齐了，走洞口回地面做四本" end
    if i.components.health:GetPercent()<.48 then return "身上带伤，先上地面恢复" end
    if a.job and (a.job.fetchGem or a.job.fetchFuel or fourth) and distance>60 then
        local strikes=(b.spear_uses or 0)+(b.ruins_bat_uses or 0)+(b.tentaclespike_uses or 0)+(b.nightsword_uses or 0)
        if not b.hambat and strikes<24 and not (b.flint and b.twigs>=4 and b.grass>=5) and i.cf.spirit<55 then
            return "武器快断了，得留点耐久走回去"
        end
        if (b.armor_pct or 0)<16 and not b.armorwood and not b.armorruins and (b.footballhat_pct or b.ruinshat_pct or 0)<26 and i.cf.spirit<70 then
            return "没有备用甲，先回去换一件"
        end
    end
    -- Count raw sticks and grass only as a last resort. They can be spent
    -- on shelter or tools before reaching the actual exit.
    local lamp=b.lantern and Vitals.find(i,"lightbulb")
    local flower=nearest(a,{"bulb"})
    local reachable=harvestable(a,flower,"lightbulb")
    if b.lantern and not lamp and remaining<timeBack+88 and not reachable and
       remaining+standby<timeBack+165 then
        return "提灯续不上了，留足回程时间"
    end
    if fourth and b.armor_pct and b.armor_pct<18 and not b.armorwood and i.cf.spirit<42 then
        return "甲快碎了，先回营补一件"
    end
    if remaining+standby<timeBack+34 and
        not (b.lantern and remaining+standby>timeBack+8 and reachable) then
        return "灯只能撑到回程了，先撤回地面"
    end
    if i.components.hunger.current<math.min(69,36+timeBack*.14) and b.food==0 and (not Vitals.mustCook(i) or i.components.hunger.current<28) and
        (i.components.hunger.current<19 or not roadFood(a,27)) then
        return "路粮不够往返，先回地面补给"
    end
    if i.cf.spirit<12 and i.components.health:GetPercent()<.62 and not b.green_cap_cooked then return "精神和伤势都扛不住，先上去恢复" end
    if (TheWorld.state.temperature or 20)<3 and i.cf.temperature<16 then
        local stone=Vitals.find(i,"heatrock")
        local charged=stone and stone.components.temperature and stone.components.temperature:GetCurrent()>12
        local heat=not i.cf.lampActive and i.cf.torch or 0
        for _,torch in pairs(i.components.inventory.itemslots) do
            if torch.prefab=="torch" and torch.components.fueled then heat=heat+torch.components.fueled.currentfuel end
        end
        if not charged and not Vitals.canFire(i) and (i.cf.temperature<5 or heat+standby<timeBack+26) then
            return "暖石撑不了来回，趁火把还有热量先撤"
        end
    end
end
-- Both the leader and a travelling partner need light. Use actual tools and
-- ingredients, including a short first trip to pick light bulbs for the lab.
local function firstLight(a)
    local g,j=a.group,a.job
    return g.shard=="surface" and g.journey and g.journey.active and g.journey.done and g.journey.done.researchlab3 and
        ((j and j.goal=="lantern" and not Vitals.find(a.inst,"lantern")) or
            (g.passage and g.passage.goal=="lantern" and g.passage.who~=a.key and not (j and j.directed)))
end
local function longTrip(a)
    local g=a.group
    if firstLight(a) then return false end
    return g.journey and g.journey.active and g.journey.done and (g.journey.done.researchlab3 or g.journey.done.ancient_altar or
        a.job and (a.job.fetchGem or a.job.fetchFuel)) and
        not (a.job and (a.job.evacuating or a.job.goal=="ascend"))
end
local function hasRations(a)
    local i=a.inst
    local hunger=i.components.hunger.current
    local budget=hunger
    for _,item in pairs(i.components.inventory.itemslots) do
        if item.prefab~=i.cf_orderFood and Vitals.edible(item) then
            local n=item.components.stackable and item.components.stackable:StackSize() or 1
            budget=budget+n*math.max(0,item.components.edible:GetHunger(i))
        end
    end
    local gathered=a.group.passage~=nil
    -- Compare edible energy, not the number of stacks. Eating one berry on
    -- the way to the gate preserves the travel budget.
    local target=longTrip(a) and (gathered and 106 or 126) or firstLight(a) and (gathered and 82 or 96) or (gathered and 70 or 82)
    return hunger>=48 and budget>=target,math.floor(budget)
end
Research.hasRations=hasRations
-- Once a teammate chooses an expedition, tell the other player before there
-- is a rendezvous. No movement or task is assigned by the invitation.
local departureJobs={lantern=true,descend=true,ancient=true,thule=true,crown=true,club=true,mail=true}
function Research.invitation(a)
    local g,i,j=a.group,a.inst,a.job
    if g.shard~="surface" or not g.journey or not g.journey.active or not g.journey.done or
        not g.journey.done.researchlab3 or (g.tripDelay or 0)>GetTime() or g.passage or g.boarding or g.fightCall or
        a.suspended or a.request or a.paused or a.bell or a.duel or a.prey or a.hazard or a.caution or
        a.lootSpot or a.drops or a.fishing or a.iceFishing or a.buildSpot or a.offer or
        a.action=="stay" or a.action=="guard" or a.action=="escort" or
        j and (j.directed or j.emergency or j.engaged or j.voyage or j.chess or j.kitDish or j.goal=="rescuecrew" or
            j.goal=="coolpit" or j.goal=="strawhat" or j.goal=="heatrock" or j.goal=="lantern" or departureJobs[j.goal] or
            j.goal=="heal" or j.goal=="assist" or j.goal=="food" and i.components.hunger.current<75) then return end
    local m=g[a.key=="lin" and "man" or "lin"]
    if not m or m.paused or m.suspended or m.request or m.duel or m.bell or m.caution or m.hazard or
        not m.inst:IsValid() or m.inst.cf.down or not m.job or m.job.directed or m.job.emergency or
        not departureJobs[m.job.goal] or m.job.postpone or (g.mode=="spatial" and not i:IsNear(m.inst,20)) then return end
    return m
end
function Research.notifyTrip(a)
    local m=Research.invitation(a)
    if not m or m.job.serial==a.heardTrip or a.pending or a.target or a.inst.sg:HasStateTag("busy") then return end
    a.heardTrip=m.job.serial
    a.event=(m.key=="lin" and "林野" or "小满").."在收拾下洞的东西，问我这趟能不能一起走"
    if a.job then a.reviewAt=math.min(GetTime()+.15,a.reviewAt or math.huge) else a.next=GetTime() end
    print("[Campfire] TRIP_INVITE",m.key,a.key,m.job.goal)
end
-- Physical exchange only. Keep a complete travel budget for the donor
-- and give up to the missing calories, without touching order cargo.
local function travelMeal(a,ops)
    local g,i,now=a.group,a.inst,GetTime()
    if g.shard~="surface" or not longTrip(a) or a.job.kitDish or i.cf_orderFood or i.cf_cookingOrder or
        a.suspended or a.lootSpot or a.hazard or a.bell or a.prey or (a.tryTravelMeal or 0)>now then return false end
    local _,mine=hasRations(a)
    local want=g.passage and 114 or 134
    local need=want-mine
    if need<=0 then return false end
    local inv=i.components.inventory
    local function best(slots,box,available)
        local key,n,score
        for _,v in pairs(slots) do
            local k=v.prefab
            local value=Vitals.edible(v) and v.components.edible:GetHunger(i)
            local count=v.components.stackable and v.components.stackable:StackSize() or 1
            if value and value>=8 and v.components.edible:GetSanity(i)>=0 and
                (not box or Survival.available(box,k)>0) and inv:CanAcceptCount(v,1)>0 then
                local qty=math.min(count,math.ceil(need/value),math.floor(available/value),inv:CanAcceptCount(v,count))
                local benefit=math.min(qty*value,need)+(Vitals.canStack(i,k) and 9 or 0)
                if qty>0 and (not score or benefit>score) then key,n,score=k,qty,benefit end
            end
        end
        return key,n
    end
    local m=g[a.key=="lin" and "man" or "lin"]
    if m and not m.paused and m.inst:IsValid() and not m.inst.cf.down and not m.suspended and not m.request and
        not m.hazard and not m.duel and not m.bell and not m.prey and not m.drops and not m.inst.cf_orderFood and
        not m.inst.cf_cookingOrder and not m.inst.sg:HasStateTag("busy") and
        not (m.job and (m.job.directed or m.job.emergency or m.job.kitDish or m.job.engaged)) and
        i:IsNear(m.inst,14) and m.inst.components.hunger.current>=56 then
        local _,his=hasRations(m)
        local key,n=best(m.inst.components.inventory.itemslots,nil,his-want)
        if key and not Nav.obstructed(a,m.inst:GetPosition()) then
            label(a,"跟搭档分一分进洞的口粮")
            if not near(a,m.inst,2.25) then return true end
            local got=ops.transfer(m,a,key,n)
            if got>0 then
                local _,left=hasRations(m)
                local _,packed=hasRations(a)
                print("[Campfire] TRIP_MEAL",m.key,a.key,key,got,left,packed)
                a.tryTravelMeal=now+2
                return true
            end
        end
    end
    for _,box in ipairs(Survival.stores(g,true)) do
        if i:IsNear(box,32) and not Nav.obstructed(a,box:GetPosition()) then
            local key,n=best(box.components.container.slots,box,math.huge)
            if key then
                local before=count(a,key)
                if ops.fromCamp(a,key,before+n) then
                    if count(a,key)>before then
                        print("[Campfire] PACK_MEAL",a.key,key,count(a,key)-before)
                        a.tryTravelMeal=now+1
                    end
                    return true
                end
            end
        end
    end
    a.tryTravelMeal=now+3
    return false
end
-- Food for a return journey must be acquired, not just included in the
-- description of the plan. Stop side trips as soon as they compete with
-- a real danger, an incoming player order, or another diner's supplies.
local function gatherLunch(a,b,ops)
    local i,g,j,now=a.inst,a.group,a.job,GetTime()
    if not j or j.directed or a.suspended or j.engaged or g.shard~="surface" or a.prey or a.duel or
        a.hazard or a.bell or a.request or a.drops or i.cf_orderFood or a.lootSpot or
        i.components.hunger.current<45 or i.cf.temperature<9 or i.cf.temperature>54 or Vitals.dark(i) then return false end
    local kitchen=require("campfire_kitchen")
    local pot=kitchen.pot(a,false)
    if not pot or i.components.inventory:IsFull() and not j.kitDish and not j.lunchTrap then return false end
    if j.lunchDue and now>=j.lunchDue then
        j.foodChoice=nil j.lunchDue=nil
        if not j.lunchTrap then a.castWalk=nil a.fishingTo=nil end
    end
    if j.lunchTrap or b.rabbit then
        j.lunchTrap=true
        Hunt.step(a,ops.supply,function(actor,result)
            actor.stop(actor)
            j.lunchTrap=nil j.checked=nil j.place=nil j.foodChoice=nil
            j.lunchDue=nil j.trapAfter=GetTime()+16
            actor.huntDeadline=nil actor.huntHole=nil actor.result=result
            print("[Campfire] TRIP_CATCH",actor.key,count(actor,"smallmeat"))
        end,true)
        return true
    end
    if j.foodChoice=="packPlants" then return false end
    if a.target or a.roadPickup then return false end
    local menu=require("campfire_menu").plan(a,"stew")
    local h=i.components.hunger.current
    if menu.t.meat>0 then
        if menu.t.fill<3 and (b.smallmeat or b.fishmeat_small or b.meat or b.monstermeat or b.froglegs) and not i.cf_cookingOrder then
            local n=math.max(1,3-menu.t.fill)
            if Survival.stock(g,"ice") and i:IsNear(pot,25) and ops.fromCamp(a,"ice",(b.ice or 0)+n) then return true end
            if (b.pickaxe or b.goldenpickaxe) and (ops.closest(a,"glacier",23) or ops.closest(a,"ice",20)) then
                if not j.lunchIce then
                    j.lunchIce=now+23
                    print("[Campfire] TRIP_ICE",a.key,n)
                end
                if now<j.lunchIce then
                    a.forKitchenIce=true
                    ops.resource(a,"ice",(b.ice or 0)+n)
                    return true
                end
            end
        end
        return false
    end
    if not i:IsNear(pot,265) or TheWorld.state.isnight and Vitals.reserveSeconds(i)+i.cf.torch<65 then return false end
    local trap=Hunt.ready(a)
    local enough=menu.t.fill>=3 or i:IsNear(pot,50) and Survival.stock(g,"ice")~=nil
    local carrying=(b.food or 0)>=2
    local choice=j.foodChoice
    if not choice and (ops.closest(a,"food",22) or not enough and not TheWorld.state.iswinter) then return false end
    if trap and (j.trapAfter or 0)<now and choice~="packFish" and
        i:IsNear(trap,choice=="packTrap" and 146 or 105) and not Nav.obstructed(a,trap:GetPosition()) and
        i.components.inventory:GetNumSlots()-i.components.inventory:NumItems()>=2 then
        j.lunchTrap=true a.search=nil a.way=nil
        print("[Campfire] TRIP_TRAP",a.key,math.floor(h))
        return true
    end
    if b.fishingrod and not TheWorld.state.iswinter and (choice=="packFish" or enough and not carrying) then
        local F=require("campfire_fishing")
        local pond=F.describe(a)
        if pond and pond.reachable and pond.distance<=(choice=="packFish" and 170 or 85) then
            if not j.lunchDue then j.lunchDue=now+74 j.foodChoice="packFish" end
            if F.step(a,ops,Research,true) then return true end
        end
    end
    return false
end
local function armorForTrip(a,b)
    if not b.armor_pct then return false end
    if longTrip(a) then
        local shell=Pack.shell(a.inst,b)
        return (shell>=120 or b.wearing_ruins and b.armor_pct>=80) and b.armor_pct>=18
    end
    if b.armor_pct>=62 or (b.footballhat_pct or 0)>=50 and b.armor_pct>=35 then return true end
    return b.armor_pct>=20 and a.inst.components.inventory:FindItem(function(o)
        return o.components.armor and o.components.equippable and o.components.equippable.equipslot==EQUIPSLOTS.BODY and
            o.components.armor:GetPercent()>=.52
    end)~=nil
end
local function strikesLeft(i)
    local hand=i.components.inventory:GetEquippedItem(EQUIPSLOTS.HANDS)
    local n=hand and (hand.prefab=="spear" or hand.prefab=="ruins_bat" or hand.prefab=="sword_lunarplant" or hand.prefab=="voidcloth_scythe") and
        hand.components.finiteuses and hand.components.finiteuses:GetUses() or 0
    for _,o in pairs(i.components.inventory.itemslots) do
        if o.prefab=="hambat" and o.components.perishable and o.components.perishable:GetPercent()>.35 then return 200 end
        if (o.prefab=="spear" or o.prefab=="ruins_bat" or o.prefab=="tentaclespike" or o.prefab=="nightsword" or
            o.prefab=="sword_lunarplant" or o.prefab=="voidcloth_scythe") and o.components.finiteuses then
            n=n+o.components.finiteuses:GetUses()
        end
    end
    return n
end
-- After a safe retreat the materials are often back in a surface locker.
-- Reserve only one missing recipe's cost and physically retrieve it before
-- crossing. In a two-person party the other worker keeps space for loot.
local forgeList={{"crown","ruinshat"},{"mail","armorruins"},{"club","ruins_bat"}}
-- Count real charged light separately from loose grass and sticks. A
-- long expedition can use a lamp, packed torches, or a mix of both.
local function tripLight(a,b)
    if firstLight(a) then return 75,TheWorld.state.iswinter and 234 or 202 end
    local deep=longTrip(a) and a.group.shard=="surface"
    local target=deep and (a.group.passage and 102 or 140) or 0
    local reserve=deep and (TheWorld.state.iswinter and 280 or 234) or 195
    return target,reserve
end
local function workshopTarget(a)
    local j,g=a.job,a.group
    if not j then return end
    for _,row in ipairs(forgeList) do if j.goal==row[1] then return row[1],row[2] end end
    local done=g.journey and g.journey.done
    if not done or not done.ancient_altar or not g.journey.active or j.directed or
        (j.goal~="descend" and j.goal~="thule" and j.goal~="fuelgem") then return end
    local peer=g[a.key=="lin" and "man" or "lin"]
    if peer and not peer.paused and not peer.inst.cf.down and peer.job then
        local p=peer.job.goal
        if p=="mail" or p=="crown" or p=="club" or a.key=="man" and p=="descend" then return end
    end
    for _,row in ipairs(forgeList) do if not done[row[2]] then return row[1],row[2] end end
end
local function packedMaterial(a)
    local g=a.group
    if g.shard~="surface" then return end
    local task,name=workshopTarget(a)
    if not name then return end
    local cost=Survival.cost(a.inst,name)
    local inv=a.inst.components.inventory
    for _,k in ipairs({"thulecite","nightmarefuel","livinglog"}) do
        if cost[k] and count(a,k)<cost[k] then
            local locker=Survival.stock(g,k)
            if locker and (Survival.available(locker,k)>0) then return k,cost[k],locker,task end
        end
    end
    if count(a,"thulecite")<(cost.thulecite or 0) then
        local need=6*(cost.thulecite-count(a,"thulecite"))
        local chest=Survival.stock(g,"thulecite_pieces")
        if chest and count(a,"thulecite_pieces")<need and
            count(a,"thulecite_pieces")+Survival.available(chest,"thulecite_pieces")>=6 then
            return "thulecite_pieces",need,chest,task
        end
    end
end
local function loadMaterials(a,ops)
    local k,n,box,task=packedMaterial(a)
    if not k then return false end
    local i=a.inst
    a.need=k a.deficit=n-count(a,k)
    label(a,"下洞前取"..names[k].."，带去做"..Research.labels[task])
    if a.target then a.stop(a) end
    if not i:IsNear(box,23) then
        Nav.steer(a,Nav.home(a,box:GetPosition()))
        return true
    end
    if not Vitals.canStack(i,k) and not room(a,1,{thulecite=true,thulecite_pieces=true,nightmarefuel=true,livinglog=true}) then return true end
    local old=count(a,k)
    if ops.fromCamp(a,k,n) then
        if count(a,k)>old then
            print("[Campfire] FORGE_LOAD",a.key,task,k,count(a,k)-old)
            a.need=nil a.deficit=nil
        end
        return true
    end
    return false
end
local function readyToMakeLamp(a,b)
    if b.lantern or not longTrip(a) or a.group.shard~="surface" or a.job and a.job.goal=="lantern" then return false end
    return (haveStation(a,"lab") or a.inst.cf.learned.lantern) and Support.total(a,"lightbulb")>=2
end
function Research.packed(a)
    local b=Vitals.bag(a.inst)
    local seconds,spare=Research.lightBudget(a.inst,b)
    local ready,total=tripLight(a,b)
    if seconds<ready or packedMaterial(a) or readyToMakeLamp(a,b) then return false end
    if Expedition.plan(a,b,longTrip(a),firstLight(a)) then return false end
    return seconds+spare>=total and a.inst.components.health:GetPercent()>=.62 and
        (b.pickaxe or b.goldenpickaxe) and (b.spear or b.hambat or b.ruins_bat) and
        (not longTrip(a) or strikesLeft(a.inst)>=125) and (not firstLight(a) or strikesLeft(a.inst)>=65) and
        armorForTrip(a,b) and hasRations(a)
end
local heal
local function pack(a,ops)
    if a.job and a.job.kitDish and a.inst.cf_cookingOrder and not a.job.directed then
        ops.prepareFood(a,a.job.kitDish)
        return false
    end
    if Research.packed(a) then return true end
    local i=a.inst
    local b=Vitals.bag(i)
    if i.components.health:GetPercent()<.62 then
        label(a,"先补血，不带着重伤下洞")
        if Vitals.recover(i,true) then return false end
        if i.components.hunger.current<47 then ops.food(a)
        elseif a.job then
            local j=a.job
            j.campHealing=true
            heal(a,ops,function(x,message)
                if not x.job.directed then x.job.postpone=true end
                x.job.campHealing=nil x.job.healSince=nil x.job.attempts=0
                x.problem=message
                x.retry=GetTime()+3
            end)
        end
        return false
    end
    if a.job and a.job.campHealing then
        a.job.campHealing=nil a.job.kitDish=nil i.cf_cookingOrder=nil
    end
    -- Retrieve equipment left after the last expedition before making more.
    if not b.lantern and ops.fromCamp(a,"lantern",1) then return false end
    if readyToMakeLamp(a,b) then
        if count(a,"lightbulb")<2 then
            if not Vitals.canStack(i,"lightbulb") and not room(a,1,{lightbulb=true,cutgrass=true,twigs=true}) then return false end
            local can=supplies(a,"lightbulb",2,ops)
            if can==nil then
                -- Team stock is only a lead. A moving or occupied partner
                -- can decline. Never walk around the surface seeking cave plants.
                label(a,"等搭档腾出手来，差荧光果做灯")
                a.stop(a)
                a.retry=GetTime()+1.5
            end
            return false
        end
        label(a,"带回来的荧光果够了，先把自己的灯做好")
        if construct(a,"lantern",ops) then
            a.need=nil a.deficit=nil a.problem=nil
            print("[Campfire] SECOND_LAMP",a.key,count(a,"lantern"))
        end
        return false
    end
    if not b.armor_pct and ops.fromCamp(a,"armorwood",1) then return false end
    if not (b.spear or b.hambat or b.ruins_bat) and ops.fromCamp(a,"spear",1) then return false end
    if not b.armor_pct or not (b.spear or b.hambat or b.ruins_bat) then
        if not ops.tech(a,1) then return false end
        ops.equipment(a,not b.armor_pct and "armor" or "spear")
        return false
    end
    if not armorForTrip(a,b) then
        label(a,"下洞前再备一件耐用的甲")
        if not ops.tech(a,1) then return false end
        local inv=i.components.inventory
        local better=inv:FindItem(function(o)
            return o.components.armor and o.components.equippable and o.components.equippable.equipslot==EQUIPSLOTS.BODY and
                o.components.armor:GetPercent()>=.65
        end)
        if better and b.armor_pct<18 then
            inv:Equip(better)
            print("[Campfire] PACK_SUIT",a.key,better.prefab,b.armor_pct)
        elseif (b.armorwood or 0)<2 and ops.fromCamp(a,"armorwood",(b.armorwood or 0)+1) then return false
        elseif ops.supply(a,"armorwood") then
            if not Craft.possible(i,"armor",true) then
                if not room(a,1,{log=true,rope=true,cutgrass=true}) then return false end
                -- The vest may be unlocked while its intermediate rope
                -- still needs a nearby science station.
                if not ops.tech(a,1) or not Survival.arrive(a,"armor") then return false end
            end
            if Craft.execute(a,"armor",true,true) then print("[Campfire] PACK_SUIT",a.key,"armorwood",b.armor_pct) end
        end
        return false
    end
    if longTrip(a) and strikesLeft(i)<125 or firstLight(a) and strikesLeft(i)<65 then
        label(a,"下洞前多备一把长矛")
        if (b.spear or 0)<3 and ops.fromCamp(a,"spear",(b.spear or 0)+1) then return false end
        if not ops.tech(a,1) or not ops.supply(a,"spear") then return false end
        if not i.cf.learned.spear and not Survival.arrive(a,"spear") then return false end
        if not Craft.possible(i,"spear",true) then
            if not room(a,1,{rope=true,twigs=true,flint=true,cutgrass=true}) or not Survival.arrive(a,"spear") then return false end
        end
        if Craft.execute(a,"spear",true,true) then print("[Campfire] PACK_WEAPON",a.key,strikesLeft(i)) end
        return false
    end
    if not ops.tool(a,"pickaxe") then return false end
    if loadMaterials(a,ops) then return false end
    if i.components.hunger.current>=48 and Expedition.stock(a,b,longTrip(a),firstLight(a),ops,room,label) then return false end
    local remaining,spare=Research.lightBudget(i,b)
    -- Raw sticks and grass may need two *different* slots. Gather the
    -- scarce tools before food, which can spoil or be eaten while packing.
    local ready,total=tripLight(a,b)
    if remaining<ready and i.components.hunger.current>=48 then
        local inv=i.components.inventory
        if b.lantern and (b.lantern_pct or 0)<75 and ops.fromCamp(a,"lightbulb",2) then return false end
        if (b.torch or 0)<3 and ops.fromCamp(a,"torch",(b.torch or 0)+1) then return false end
        if inv:IsFull() and not room(a,1,{cutgrass=true,twigs=true,torch=true,lightbulb=true,log=true}) then return false end
        if Vitals.canmake(i,"torch") and not inv:IsFull() then
            local actual=Vitals.make(i,"torch")
            if actual and actual.components.inventoryitem.owner==i then
                label(a,"备好第二份照明再走")
                a.stop(a)
                i.sg:GoToState("build")
                print("[Campfire] TRAVEL_LIGHT",a.key,remaining,math.floor(Vitals.reserveSeconds(i)+i.cf.torch))
            end
            return false
        end
    end
    if (remaining+spare<total or remaining<ready) and i.components.hunger.current>=48 then
        local need=2*math.max(1,math.ceil((total-remaining)/(TUNING.TORCH_FUEL or 75)))
        local key=b.twigs<need and "twigs" or b.grass<need and "cutgrass"
        if key then
            label(a,key=="twigs" and "给备用火把补树枝" or "给备用火把补草")
            if not Vitals.canStack(i,key) and i.components.inventory:IsFull() and
                not room(a,1,{livinglog=true,nightmarefuel=true,thulecite=true,cutgrass=true,twigs=true}) then return false end
            if ops.fromCamp(a,key,need) then return false end
            ops.resource(a,key,need)
            return false
        end
    end
    if not hasRations(a) then
        label(a,"下洞前先备路粮")
        if i.components.hunger.current<50 and Vitals.eat(i) then return false end
        if travelMeal(a,ops) then return false end
        if longTrip(a) and gatherLunch(a,b,ops) then return false end
        if longTrip(a) and haveStation(a,"pot") and i.components.hunger.current>35 then
            local menu=require("campfire_menu")
            local meal=a.job.kitDish or menu.plan(a,"bunnystew").plan and "bunnystew" or menu.plan(a,"meatballs").plan and "meatballs"
            if meal then ops.prepareFood(a,meal) return false end
        end
        if i.components.inventory:IsFull() and not room(a,1,{livinglog=true,nightmarefuel=true,thulecite=true}) then return false end
        ops.acquire(a,"food")
        return false
    end
    if i.components.hunger.current<48 and (remaining+spare<total or remaining<ready) then Vitals.eat(i) return false end
    return Research.packed(a)
end
Research.pack=pack
local function portal(a,ops,below)
    local g=a.group
    if (g.shard=="caves")==below then return true end
    local missing=require("campfire_passage").blocker(g)
    if missing and missing~=a then
        report(a,missing.inst.cf.down and "队友倒了，先得有人把他救醒" or "队友还没准备好过洞")
        if a.job and not a.job.directed and not a.job.emergency then a.job.postpone=true end
        a.retry=GetTime()+3
        return false
    end
    if below and g.journey and g.journey.active and (not a.job.provisioned or not Research.packed(a)) then
        if Pack.step(a,2,{livinglog=true,nightmarefuel=true,thulecite=true,thulecite_pieces=true,flint=true},true) then return false end
        if not pack(a,ops) then return false end
        a.job.provisioned=true
        print("[Campfire] CAVE_PACK",a.key,a.job.goal)
    elseif not below then a.job.provisioned=nil end
    if not below and g.entry and not nearest(a,{"up"}) and d2(a.inst:GetPosition(),g.entry)>16^2 then
        local j=a.job
        j.exitUntil=j.exitUntil or GetTime()+45+math.sqrt(d2(a.inst:GetPosition(),g.entry))/2.8
        if GetTime()<j.exitUntil then
            if a.target then a.stop(a) end
            label(a,"沿来路返回洞穴出口")
            a.exitTrail=true
            Nav.steer(a,Nav.home(a,Trail.revisit(a,point(g.entry),"exit")))
            return false
        end
    end
    a.exitTrail=nil
    if below and require("campfire_gates").follow(a) then return false end
    local gate,kind=route(a,below and {"down","sink"} or {"up"},below and "落水洞" or "地面出口",ops)
    if not gate then return false end
    if kind=="sink" then
        label(a,"凿开落水洞")
        work(a,gate,ops)
        return false
    end
    local radius=math.max(2.65,gate:GetPhysicsRadius(0)+1.35)
    if not near(a,gate,radius) then return false end
    local mover=gate.components.worldmigrator
    if not mover or not mover:IsActive() or not mover:IsLinked() then
        report(a,"找到入口了，另一层世界还没连上")
        a.retry=GetTime()+12
        return false
    end
    a.stop(a)
    if ops.go and ops.go(a,gate) then return false end
    report(a,below and "找到洞口，准备下洞" or "找到出口，准备回地面")
    a.retry=GetTime()+4
    return false
end
Research.portal=portal
local function linked(a)
    local gate=nearest(a,{"down","sink"})
    if gate and gate.components.worldmigrator and gate.components.worldmigrator:IsLinked() then return true end
    return Shard_IsWorldAvailable("2") and a.group.land and (next(a.group.land.down or {}) or next(a.group.land.sink or {}))~=nil
end
local function lightTrip(a,ops)
    local i=a.inst
    local b=Vitals.bag(i)
    if b.lantern then return true end
    if a.group.shard=="surface" and not ops.tech(a,2) then return false end
    if (b.lightbulb or 0)<2 then
        if a.group.shard=="surface" and not ops.closest(a,"lightbulb") then
            if ops.fromCamp(a,"lightbulb",2) then return false end
            if Support.total(a,"lightbulb")>=2 and supplies(a,"lightbulb",2,ops)==false then return false end
            if firstLight(a) then
                if not a.job.shortTrip then
                    a.job.shortTrip=true
                    print("[Campfire] BULB_TRIP",a.key)
                end
            elseif not ops.resource(a,"cutgrass",10) or not ops.resource(a,"twigs",7) then return false end
            portal(a,ops,true)
        else obtain(a,"lightbulb",a.group.shard=="caves" and 4 or 2,ops) end
        return false
    elseif a.group.shard=="caves" and not i.cf.learned.lantern then
        local g,j=a.group,a.job
        local m=g[a.key=="lin" and "man" or "lin"]
        -- Make a second lamp possible when a safe patch is already in
        -- sight. Keep the short trip short, even if only two bulbs exist.
        if not j.directed and m and not m.paused and m.inst:IsValid() and not m.inst.cf.down and
            not m.request and not (m.job and (m.job.directed or m.job.evacuating)) and
            not g.passage and not a.hazard and not a.prey and i:IsNear(m.inst,44) and
            not Vitals.bag(m.inst).lantern and (b.lightbulb or 0)+count(m,"lightbulb")<4 and
            i.components.hunger.current>54 and i.cf.temperature>=12 and i.cf.spirit>=38 and
            i.cf.torch+Vitals.reserveSeconds(i)>45 and i.components.health:GetPercent()>.73 and
            m.inst.components.hunger.current>49 and m.inst.cf.temperature>9 and
            m.inst.cf.torch+Vitals.reserveSeconds(m.inst)>38 and not Vitals.dark(m.inst) then
            local plant=nearest(a,{"bulb"})
            if plant and i:IsNear(plant,21) and harvestable(a,plant,"lightbulb") and
                GetTime()<(j.pairBulbUntil or math.huge) then
                j.pairBulbUntil=j.pairBulbUntil or GetTime()+12
                label(a,"给搭档也带够做提灯的荧光果")
                local before=count(a,"lightbulb")
                if pick(a,plant) then print("[Campfire] PAIR_BULB",a.key,before,count(a,"lightbulb"),count(m,"lightbulb")) end
                return false
            end
        end
        portal(a,ops,false)
        return false
    end
    return construct(a,"lantern",ops)
end
-- Surface graves can all yield the same colour. Change source while
-- retaining the actual build, instead of searching empty mounds forever.
local function gemTrip(a,ops)
    local j,g,i=a.job,a.group,a.inst
    if not (j.goal=="shadow" or j.goal=="purple") then return false end
    local enough=count(a,"purplegem")>0 or count(a,"redgem")>0 and count(a,"bluegem")>0
    if g.shard=="caves" then
        if not j.fetchGem then return false end
        local b=Vitals.bag(i)
        -- A camp note can shorten this outing but never counts as
        -- spendable material. Recheck the physical box after returning.
        local pairAtHome=(j.redAtCamp and (b.bluegem or 0)>0) or (j.blueAtCamp and (b.redgem or 0)>0)
        if enough or pairAtHome or i.components.hunger.current<40 and b.food==0 then
            j.gemAfter=GetTime()+240
            portal(a,ops,false)
        elseif b.lantern or lightTrip(a,ops) then
            label(a,"在洞里找缺的宝石")
            obtain(a,"purplegem",1,ops)
        end
        return true
    end
    if enough or Support.total(a,"purplegem")>0 or
        Support.total(a,"redgem")>0 and Support.total(a,"bluegem")>0 then
        j.fetchGem=nil
        return false
    end
    if not (g.journey and g.journey.active) or not haveStation(a,"magic") or not linked(a) or
        TheWorld.state.iswinter or TheWorld.state.isautumn and (TheWorld.state.remainingdaysinseason or 20)<4 or
        (g.tripDelay or 0)>GetTime() or (j.gemAfter or 0)>GetTime() or
        j.goal=="shadow" and Support.total(a,"livinglog")<3 then return false end
    local sample=math.min(count(a,"redgem"),1)+math.min(count(a,"bluegem"),1)
    if sample~=j.gemCount then j.gemCount=sample j.gemSince=GetTime() end
    if not j.fetchGem then
        local _,via=Plans.preferred(a,"purplegem")
        if via~="ruinsGems" and (GetTime()-(j.gemSince or GetTime())<195 or nearest(a,{"grave","weed","bishop"})) then return false end
        if i.components.health:GetPercent()<.68 or i.components.hunger.current<53 then return false end
        j.fetchGem=true j.gemRocks=0
        print("[Campfire] GEM_ROUTE",a.key,count(a,"redgem"),count(a,"bluegem"))
    end
    if lightTrip(a,ops) and not i.sg:HasStateTag("busy") then
        j.redAtCamp=Survival.stock(g,"redgem")~=nil
        j.blueAtCamp=Survival.stock(g,"bluegem")~=nil
        portal(a,ops,true)
    end
    return true
end
-- With no new petals or fuel for a while, take the expedition to the ruins.
-- Bring supplies back to the original magic station instead of starting
-- another research chain underground. A single-shard world never takes this leg.
local function fuelTrip(a,ops)
    local j,g,i=a.job,a.group,a.inst
    if not (j.goal=="shadow" or j.goal=="fuelgem") then return false end
    local target=j.goal=="shadow" and 7 or (j.initial or 0)+j.target
    local total=count(a,"nightmarefuel")
    if g.shard=="caves" then
        if not j.fetchFuel and j.goal~="shadow" then return false end
        if not j.fetchFuel then return not portal(a,ops,false) end
        local b=Vitals.bag(i)
        if total<target and not b.lantern and not lightTrip(a,ops) then return true end
        local returnEarly=i.components.hunger.current<32 and b.food==0 or
            i.cf.torch<40 and not Vitals.canLight(i) and (b.lightbulb or 0)==0
        if total>=target or returnEarly then
            j.fetchFuel=not returnEarly
            j.fieldTripAt=GetTime()+210
            portal(a,ops,false)
        else
            obtain(a,"nightmarefuel",target,ops)
        end
        return true
    end
    if total>=target or Support.total(a,"nightmarefuel")+math.floor(Support.total(a,"petals_evil")/4)>=target then
        j.fetchFuel=nil return false
    end
    if TheWorld.state.iswinter or TheWorld.state.isautumn and (TheWorld.state.remainingdaysinseason or 20)<4 then
        j.fetchFuel=nil
        return false
    end
    if not haveStation(a,"magic") or j.goal=="shadow" and (count(a,"livinglog")<3 or count(a,"purplegem")==0) then return false end
    if (g.tripDelay or 0)>GetTime() then return false end
    if j.fuelAmount~=total then
        j.fuelAmount=total j.fieldTripAt=GetTime()+175
    end
    if not j.fetchFuel then
        local _,source=Plans.preferred(a,"nightmarefuel")
        if not (g.journey and g.journey.active) or source~="ruinsFuel" and GetTime()<(j.fieldTripAt or 0) or not linked(a) or
            TheWorld.state.iswinter or count(a,"petals_evil")>=4 or nearest(a,{"evil","nightmarefuel"}) then return false end
        j.fetchFuel=true
        print("[Campfire] RUINS_ROUTE",a.key,target-total)
    end
    if lightTrip(a,ops) and not i.sg:HasStateTag("busy") then portal(a,ops,true) end
    return true
end
-- Keep mining opportunities found on the way to the station. They are
-- easily lost when the actor is assigned to scout rather than collect.
local expedition={ancient=true,thule=true,crown=true,mail=true,club=true,multitool=true}
local function unclaimedChest(a)
    local i=a.inst
    local now=GetTime()
    if i.components.health:GetPercent()<.71 or i.components.hunger.current<55 or i.cf.temperature<8 or
       i.cf.spirit<28 or a.hazard or a.duel or a.lootSpot or (a.nextVault or 0)>now then return false end
    -- The native labyrinth scenario is cleared on first open. Never
    -- collect from ordinary storage or from a chest already opened.
    local chest=FindEntity(i,21,function(o)
        local scene=o.components.scenariorunner
        local box=o.components.container
        return o.prefab=="pandoraschest" and scene and scene.scriptname=="chest_labyrinth" and
            box and box:CanOpen() and not box:IsOpen() and not box.readonlycontainer and
            not o.cf_store and not o.cf_reserved and not o:HasTag("playerbuilt") and allowed(a,o)
    end,nil,ignored)
    if not chest then a.nextVault=now+2.5 return false end
    label(a,"先看一眼没开过的迷宫宝箱")
    if not near(a,chest,2.1) then return true end
    a.stop(a)
    a.nextVault=now+5
    local inv,box=i.components.inventory,chest.components.container
    box:Open(i)
    if not valid(chest) or not box:IsOpen() then return true end
    print("[Campfire] LABYRINTH_CHEST",a.key,chest.GUID)
    for _,k in ipairs({"thulecite","thulecite_pieces","nightmarefuel"}) do
        local piece=box:FindItem(function(o) return o.prefab==k end)
        local n=piece and piece.components.stackable and piece.components.stackable:StackSize() or 1
        if piece and inv:CanAcceptCount(piece,n)>=n and (k~="nightmarefuel" or count(a,k)<12) then
            local before=count(a,k)
            local item=box:RemoveItem(piece,true)
            if item then
                inv:GiveItem(item,nil,i:GetPosition())
                if valid(item) and not item.components.inventoryitem:IsHeld() then box:GiveItem(item,nil,chest:GetPosition()) end
                if count(a,k)>before then print("[Campfire] LABYRINTH_LOOT",a.key,k,count(a,k)-before) end
            end
        end
    end
    box:Close(i)
    if not i.cf.down then i.sg:GoToState("harvest") end
    return true
end
local function digRuins(a,ops)
    local i,j,g=a.inst,a.job,a.group
    if not expedition[j.goal] or g.shard~="caves" or a.drops or a.prey or a.lootSpot then return false end
    local done=g.journey and g.journey.done
    local full=nearest(a,{"altar"})
    if full and not (done and done.ancient_altar) then
        label(a,"过去确认远古伪科学站")
        if not near(a,full,2.8) then return true end
        a.stop(a)
        Workshop.confirm(a,full)
        return j.goal~="ancient"
    end
    if j.goal=="ancient" and (nearest(a,{"broken"}) or full) then return false end
    if j.goal=="thule" and count(a,"thulecite")>=(j.initial or 0)+j.target then return false end
    if i.components.hunger.current<36 or i.components.health:GetPercent()<.51 then return false end
    local quota=j.goal=="ancient" and 6 or j.goal=="thule" and j.target+(j.initial or 0) or
        (Survival.cost(i,Craft.products[j.goal] or "ruinshat").thulecite or 0)
    local held=count(a,"thulecite")
    if held>=quota or (not Vitals.canStack(i,"thulecite") and i.components.inventory:IsFull()) then return false end
    local item=ops.closest(a,"thulecite")
    if item and i:IsNear(item,17) then
        label(a,"先捡眼前的铥矿")
        ops.acquire(a,"thulecite")
        return true
    end
    local chips=ops.closest(a,"thulecite_pieces")
    local inv=i.components.inventory
    if chips and i:IsNear(chips,32) and (Vitals.canStack(i,"thulecite_pieces") or inv:GetNumSlots()-inv:NumItems()>=2) then
        label(a,"收铥矿碎片，六块能拼成一块铥矿")
        ops.acquire(a,"thulecite_pieces")
        return true
    end
    local e=nearest(a,{"fuelstatue","gems"})
    if not e and unclaimedChest(a) then return true end
    if not e and j.goal~="ancient" and count(a,"thulecite_pieces")<6 and
        (count(a,"thulecite_pieces")>0 or not inv:IsFull()) and
        i.components.health:GetPercent()>=.74 and (Vitals.bag(i).armor_pct or 0)>=43 and
        i.cf.spirit>25 and i.components.hunger.current>58 then
        local robot=nearest(a,{"bishop","chess"})
        if robot and i:IsNear(robot,20) and (robot.prefab=="bishop_nightmare" or robot.prefab=="knight_nightmare") and
           (a.researchPrey==robot or not robot.components.combat.target or robot.components.combat.target==i) then
            local p=robot:GetPosition()
            local countOther=0
            for _,r in ipairs(TheSim:FindEntities(p.x,0,p.z,11,{"_combat"},ignored)) do
                if r~=robot and valid(r) and (r:HasTag("monster") or r:HasTag("hostile") or r:HasTag("epic")) then countOther=countOther+1 end
            end
            if countOther==0 and Vitals.find(i,"spear") then
                label(a,"只打一只落单的破损发条，找碎片和燃料")
                Combat.harvest(a,robot,ops)
                return true
            end
        end
    end
    if not e or not i:IsNear(e,34) or not (Vitals.find(i,"pickaxe") or Vitals.find(i,"goldenpickaxe") or
        Vitals.canmake(i,"pickaxe")) then return false end
    label(a,"路过雕像，备修祭坛和做装备的铥矿")
    if j.dugHere~=e.GUID then
        j.dugHere=e.GUID
        print("[Campfire] RUINS_MINE",a.key,e.prefab,held,quota)
    end
    work(a,e,ops)
    return true
end
local function altar(a,ops)
    if not portal(a,ops,true) then return false end
    local saved=a.group.caveTrail and a.group.caveTrail.complete
    if saved and not nearest(a,{"altar"}) then
        if d2(a.inst:GetPosition(),saved)>26^2 then
            label(a,"回到上次修好的祭坛")
            if a.target then a.stop(a) end
            Nav.steer(a,Nav.home(a,Trail.revisit(a,point(saved),"forge")))
            return false
        end
        a.group.caveTrail.complete=nil
    end
    local e,kind=nearest(a,{"altar","broken"})
    if kind~="altar" then
        local map=a.group.caveTrail
        if e and not (map and map.repair) then Workshop.remember(a.group,e) end
        local returnTo=Workshop.retry(a,e)
        if returnTo=="blocked" then return false end
        if (returnTo or kind=="broken") and count(a,"thulecite")==0 and count(a,"thulecite_pieces")==0 then
            -- Keep searching for ore even after the bench goes out of view.
            -- Repeatedly walking back into its sight radius cancels the dig.
            obtain(a,"thulecite",1,ops)
            return false
        end
        if returnTo then
            label(a,"带矿回上次没修完的祭坛")
            if a.target then a.stop(a) end
            Nav.steer(a,Nav.home(a,Trail.revisit(a,point(returnTo),"repair")))
            return false
        end
    end
    if not e then e,kind=route(a,{"altar","broken"},"远古伪科学站",ops) end
    if not e then return false end
    if not near(a,e,2.8) then return false end
    a.stop(a)
    if kind=="broken" then
        if Workshop.pay(a,e) then
            a.inst.sg:GoToState("build")
            advance(a)
        else a.blocked[e.GUID]=GetTime()+15 end
        return false
    end
    return Workshop.confirm(a,e)
end
local function multitool(a,ops)
    local i,g=a.inst,a.group
    if Vitals.find(i,"multitool_axe_pickaxe") or Vitals.find(i,"pickaxe_lunarplant") then return true end
    for _,k in ipairs({"multitool_axe_pickaxe","pickaxe_lunarplant"}) do
        if ops.closest(a,k) or Survival.stock(g,k) then
            if supplies(a,k,1,ops)==false then return false end
        end
    end
    local recipe=AllRecipes.multitool_axe_pickaxe
    if not recipe then report(a,"这个世界没有多用斧镐配方") return false end
    for _,piece in ipairs(recipe.ingredients) do
        if piece.type=="goldenaxe" or piece.type=="goldenpickaxe" then
            if not Vitals.find(i,piece.type) then
                local tool=piece.type=="goldenaxe" and "goldaxe" or "goldpick"
                if g.shard=="caves" and not i.cf.learned[piece.type] then
                    label(a,"回地面二本备黄金工具")
                    portal(a,ops,false)
                elseif i.cf.learned[piece.type] or ops.tech(a,2) then
                    if room(a,1,{goldnugget=true}) then ops.equipment(a,tool) end
                end
                return false
            end
        end
    end
    if not portal(a,ops,true) then return false end
    local amount=Survival.cost(i,"multitool_axe_pickaxe").thulecite or 2
    if not obtain(a,"thulecite",amount,ops) or not altar(a,ops) then return false end
    if Craft.execute(a,"multitool",true) then
        advance(a)
        print("[Campfire] TOUGH_TOOL",a.key)
        return true
    end
    return false
end
Research.multitool=multitool
local function gear(a,name,ops)
    if name=="club" and a.group.shard=="surface" and count(a,"livinglog")<3 then
        obtain(a,"livinglog",3,ops)
        return false
    end
    if a.group.shard=="surface" and loadMaterials(a,ops) then return false end
    if not portal(a,ops,true) then return false end
    local key=Craft.products[name]
    local held=Vitals.find(a.inst,key)
    if held then return true end
    local cost=Survival.cost(a.inst,key)
    if name=="club" and count(a,"livinglog")<(cost.livinglog or 0) and not ops.closest(a,"livinglog") then
        local offered=supplies(a,"livinglog",cost.livinglog,ops)
        if offered==nil then
            report(a,"还缺活木，得回地面找正常树")
            portal(a,ops,false)
        end
        return false
    end
    if not specialCost(a,name,ops) then return false end
    if not a.job or not altar(a,ops) then return false end
    if not Craft.possible(a.inst,name) and not room(a,1,cost) then return false end
    if not Craft.execute(a,name,true) then return false end
    advance(a)
    local made=Vitals.find(a.inst,key)
    if made and not a.job.directed and (name=="mail" or name=="crown") then
        local slot=name=="mail" and EQUIPSLOTS.BODY or EQUIPSLOTS.HEAD
        if a.inst.components.inventory:Equip(made) and a.inst.components.inventory:GetEquippedItem(slot)==made then
            print("[Campfire] WEAR_RELIC",a.key,key)
            return true
        end
    end
    return made~=nil
end
-- Seek a real source of healing before the next expedition. Keep emergency
-- supplies or a commissioned dish separate from the food for the actor.
heal=function(a,ops,finish)
    local i,j=a.inst,a.job
    local hp=i.components.health
    if not j.healSince then
        j.healSince=GetTime() j.priorHealth=math.floor(hp.currenthealth)
        print("[Campfire] HEAL_BEGIN",a.key,j.priorHealth)
    end
    if hp:GetPercent()>=.8 or hp.maxhealth-hp.currenthealth<22 then
        print("[Campfire] HEAL_READY",a.key,j.priorHealth,math.floor(hp.currenthealth))
        j.done=1
        return finish(a,"伤养得差不多了")
    end
    if Vitals.recover(i,true) then return end
    if j.kitDish then return ops.prepareFood(a,j.kitDish) end
    if GetTime()-j.healSince>230 and not j.directed then
        Survival.failed(a,"heal")
        return finish(a,"还没找到合适的补血食物，暂时不冒险")
    end
    local b=Vitals.bag(i)
    for _,k in ipairs({"surfnturf","perogies","fishsticks","trailmix","dragonpie","blue_cap","spidergland"}) do
        if ops.closest(a,k) or Survival.stock(a.group,k) then
            if not Vitals.canStack(i,k) and not room(a,1,{[k]=true}) then return end
            if supplies(a,k,1,ops)==false then return end
        end
    end
    local mushroom=nearest(a,{"bluepatch"})
    if mushroom and i.cf.spirit>=50 then
        if not Vitals.canStack(i,"blue_cap") and not room(a,1,{blue_cap=true}) then return end
        local plant=mushroom.components.pickable
        if plant and plant.caninteractwith and plant:CanBePicked() then
            label(a,"采蓝蘑菇回血")
            return pick(a,mushroom)
        end
        if Vitals.find(i,"shovel") or haveStation(a,"science") or haveStation(a,"lab") then
            label(a,"挖野生蓝蘑菇回血")
            return work(a,mushroom,ops)
        end
    end
    if haveStation(a,"pot") and i.components.hunger.current>=42 then
        local pond=require("campfire_fishing").describe(a)
        local menu=require("campfire_menu")
        if menu.plan(a,"surfnturf").plan then return ops.prepareFood(a,"surfnturf") end
        if menu.plan(a,"fishsticks").plan or (b.fishingrod or (b.silk or 0)>=2) and pond and pond.distance<180
            and (b.ice or b.carrot or b.berries) then
            return ops.prepareFood(a,"fishsticks")
        end
        if menu.plan(a,"trailmix").plan or (b.acorn or b.acorn_cooked) and (b.berries or b.berries_juicy) and not TheWorld.state.iswinter then
            return ops.prepareFood(a,"trailmix")
        end
    end
    local spot=hint(a,{"bluepatch"})
    if spot and i.cf.spirit>=50 then
        label(a,"回见过蓝蘑菇的地方恢复")
        Nav.steer(a,Nav.home(a,point(spot)))
        return
    end
    if not j.directed and a.group.shard=="surface" and hp:GetPercent()<.66 and
        haveStation(a,"camp") and (haveStation(a,"science") or haveStation(a,"lab")) and
        not TheWorld.state.israining and not a.group.passage and (not TheWorld.state.isday or b.grass>=7) then
        if i.components.hunger.current<94 and b.food>0 and Vitals.eat(i) then return end
        if i.components.hunger.current>=80 then
            if not Vitals.find(i,"bedroll_straw") then
                if not ops.resource(a,"cutgrass",11) then return end
                local f=Survival.inspect(a.group)
                local station=f.lab or f.science
                if station and not i.cf.learned.bedroll_straw and not near(a,station,3.1) then return end
                if not Craft.possible(i,"bedroll") and not room(a,1,{cutgrass=true}) then return end
                if Craft.execute(a,"bedroll",true) then print("[Campfire] REST_PREP",a.key) return end
            elseif not TheWorld.state.isday then
                label(a,"回火边睡一觉养伤")
                if not Survival.arrive(a,"camp") then return end
                local fire=Survival.inspect(a.group).camp
                if fire and fire.components.fueled and fire.components.fueled:GetPercent()<.27 then
                    if require("campfire_hearth").stoke(a,fire,.35) then return end
                end
                if require("campfire_rest").try(a) then return end
            end
        end
    end
    if a.job and (a.job.attempts or 0)>=3 and not j.directed then
        Survival.failed(a,"heal")
        return finish(a,"没找到补血的，先靠吃饭缓一缓")
    end
    label(a,"找蓝蘑菇或蜘蛛腺体养伤")
    ops.seek(a,"bluepatch")
end
function Research.battleRecovery(a,ops)
    local j=a.job
    heal(a,ops,function(x,message)
        if x.job~=j then return end
        x.inst.cf_cookingOrder=nil
        j.kitDish=nil j.healSince=nil j.attempts=0
        if x.inst.components.health:GetPercent()<.68 then
            if j.directed then x.problem=message x.retry=GetTime()+7 x.reviewAt=GetTime()+1
            else j.defer=message end
        end
    end)
end
local function savePartner(a,ops,finish)
    local i=a.inst
    local m=a.group[a.key=="lin" and "man" or "lin"]
    if not m or not valid(m.inst) or not m.inst.cf.down then return finish(a,"搭档现在没倒下") end
    if a.group.mode=="spatial" and not i:IsNear(m.inst,20) and not a.job.casualty then
        return finish(a,"没看见搭档，得知道人在哪儿")
    end
    if not a.job.casualty then
        local p=m.inst:GetPosition()
        a.job.casualty={x=p.x,z=p.z}
        print("[Campfire] RESCUE_PLAN",a.key,m.key)
    end
    local heart=Vitals.find(i,"reviver")
    -- Cooperate with the other companion's actual pack. This only touches
    -- the fallen party member, never the captain or a delivery container.
    if not heart and not m.inst.cf_orderFood and not (m.job and m.job.directed or m.suspended and m.suspended.job and m.suspended.job.directed) then
        local needed
        if count(m,"reviver")>0 then needed={key="reviver",n=1}
        else
            for _,part in ipairs(AllRecipes.reviver.ingredients) do
                local n=part.amount-count(a,part.type)
                if n>0 and count(m,part.type)>=n then needed={key=part.type,n=n} break end
            end
        end
        if needed and (i:IsNear(m.inst,38) or not ops.closest(a,needed.key) and (a.job.attempts>1 or i:IsNear(m.inst,145))) then
            local key=needed.key
            if not Vitals.canStack(i,key) and i.components.inventory:IsFull() and not room(a,1,{spidergland=true,cutgrass=true,reviver=true}) then return end
            if a.target then a.stop(a) end
            label(a,"去搭档身边凑齐救赎之心的材料")
            if not a.approach(a,m.inst,2.12) then return end
            if ops.transfer(m,a,key,needed.n)>0 then
                a.stop(a)
                print("[Campfire] RESCUE_SUPPLY",m.key,a.key,key,needed.n)
                i.sg:GoToState("harvest")
                return
            end
        end
    end
    local hp=i.components.health.currenthealth
    if not heart and hp<80 then
        if Vitals.recover(i) then return end
        Survival.failed(a,"rescuecrew")
        return finish(a,"我也伤得不轻，先补血才能做救赎之心")
    end
    if not heart then
        if not obtain(a,"spidergland",1,ops) then return end
        for _,part in ipairs(AllRecipes.reviver.ingredients) do
            if part.type~="spidergland" and not ops.resource(a,part.type,part.amount) then return end
        end
        if not room(a,1,{spidergland=true,cutgrass=true}) then return end
        if not i:IsNear(m.inst,18) and hp>=120 and i.components.hunger.current>44 and
            (i.cf.temperature>12 and i.cf.temperature<55) and not a.hazard then
            local prepared=Vitals.make(i,"reviver")
            if prepared and prepared.components.inventoryitem.owner==i then
                i.components.health:DoDelta(-40,false,"reviver")
                print("[Campfire] HEART_COST",a.key,math.floor(hp-i.components.health.currenthealth))
                print("[Campfire] PACK_HEART",a.key)
                i.sg:GoToState("build")
                a.stop(a)
                return
            end
        end
    end
    if a.target then a.stop(a) end
    local needsWarm=m.inst.cf.temperature<9 or TheWorld.state.isnight and not TheWorld.state.isfullmoon
    if needsWarm and i:IsNear(m.inst,12) and not a.hazard and (a.job.rescueFireAt or 0)<GetTime() then
        local pit=Survival.inspect(a.group).camp
        if valid(pit) and m.inst:IsNear(pit,8) and pit.components.fueled and
            pit.components.fueled:GetPercent()<.17 and not Nav.obstructed(a,pit:GetPosition()) then
            -- Add fuel before approaching the patient so a short walk
            -- to the fire does not compete with approaching the patient.
            if not a.job.rescueFireSince then a.job.rescueFireSince=GetTime() end
            if GetTime()-a.job.rescueFireSince<6 and require("campfire_hearth").stoke(a,pit,.23) then
                print("[Campfire] RESCUE_FIRE",a.key,m.key)
                return
            end
        end
        a.job.rescueFireAt=GetTime()+15
    end
    label(a,"回去救"..(m.key=="lin" and "林野" or "小满"))
    if not a.approach(a,m.inst,2.15) then return end
    -- Do not pay for another heart into an attack that is still landing.
    -- Wait for a clean window or handle an enemy actively attacking us.
    local threat=FindEntity(m.inst,8,function(e)
        local co=e.components.combat
        if not co or not e.components.health or e.components.health:IsDead() or e.wantstodespawn then return false end
        return co.target==m.inst or (e.sg and e.sg:HasStateTag("attack") and
            (e:HasTag("epic") or co.target==i or e.sg.statemem and e.sg.statemem.target==m.inst))
    end,{"_combat"},{"INLIMBO","player","campfire_friend","companion","wall","structure"})
    if threat then
        if not a.careWarn or a.careWarn<GetTime() then
            print("[Campfire] COVER_RESCUE",a.key,threat.prefab)
            a.careWarn=GetTime()+4
        end
        a.problem="队友身边还在挨打，等攻击过去"
        label(a,"先避开攻击再用救赎之心")
        if threat.components.combat.target==i then Combat.dodge(a,threat) else a.stop(a) end
        return
    end
    if not heart then
        heart=Vitals.make(i,"reviver")
        if not heart then report(a,"还缺做救赎之心的材料") return end
        i.components.health:DoDelta(-40,false,"reviver")
        print("[Campfire] HEART_COST",a.key,math.floor(hp-i.components.health.currenthealth))
    end
    if not Vitals.revive(m.inst,i) then return finish(a,"搭档已获救") end
    i.components.inventory:ConsumeByName("reviver",1)
    Combat.changeArmor(m)
    if needsWarm then
        local fuel=Vitals.reserveSeconds(i)+i.cf.torch
        if Vitals.find(i,"torch") and not Vitals.find(m.inst,"torch") and
            (fuel>100 or Vitals.canmake(i,"torch") or count(a,"torch")>=2) and ops.transfer(a,m,"torch",1)>0 then
            print("[Campfire] RESCUE_TORCH",a.key,m.key)
        end
        if m.inst.cf.temperature<9 and Vitals.find(m.inst,"torch") then Vitals.light(m.inst,true) end
        local pit=Survival.inspect(a.group).camp
        if valid(pit) and m.inst:IsNear(pit,16) and pit.components.fueled and not pit.components.fueled:IsEmpty() then
            m.warm=pit
            m.comeWarm=GetTime()+28
        end
    end
    if Vitals.bag(i).food>=2 and Vitals.bag(m.inst).food==0 then
        ops.transfer(a,m,"food",1)
    end
    i.sg:GoToState("cheer")
    print("[Campfire] RESCUE_OK",a.key,m.key)
    a.milestone="rescued"
    a.job.done=1
    return finish(a,"用救赎之心把搭档扶起来了")
end
function Research.step(a,ops,finish)
    local j=a.job
    local kind=j.goal
    local g=a.group
    local done=false
    if g.shard=="caves" and (kind=="magic" or kind=="livewood" or kind=="purple" and not j.fetchGem or kind=="fridge" or kind=="flinger" or kind=="shadow" and not j.fetchFuel and not j.fetchGem) then
        portal(a,ops,false)
        return
    end
    if g.shard=="surface" and not haveStation(a,"magic") and
        (kind=="fuelgem" and not a.inst.cf.learned.nightmarefuel or kind=="purple" and not a.inst.cf.learned.purplegem) then
        if TheWorld.state.isspring and count(a,"rabbit")<4 and not j.directed then
            if kind=="fuelgem" and linked(a) and g.journey and g.journey.active then
                j.fetchFuel=true
                if lightTrip(a,ops) and not a.inst.sg:HasStateTag("busy") then portal(a,ops,true) end
                return
            end
            Survival.failed(a,kind)
            return finish(a,"三本不在了，春天缺活兔，先备其他材料")
        end
        if not j.rebuild then
            j.rebuild=true
            print("[Campfire] REBUILD",a.key,"magic",kind)
        end
        construct(a,"magic",ops)
        return
    end
    if j.postpone then return finish(a,a.problem or "等环境合适了再来") end
    if kind=="nursery" then return require("campfire_nursery").step(a,ops,finish,Research) end
    if kind=="coolpack" then
        local i=a.inst
        if not i.cf.coolKit then
            if not i.cf.learned.coldfire and not ops.tech(a,1) then return end
            if not ops.supply(a,"coldfire") then return end
            if not i.cf.learned.coldfire then
                local site=Survival.inspect(a.group)
                local lab=site.lab or site.science
                a.stage="回科技旁预做冷火"
                if not lab or not lab:IsValid() or not near(a,lab,4) then return end
            end
            if not Craft.packCool(a) then a.problem="冷火还没预制好，重新检查科技和材料" a.reviewAt=GetTime()+4 return end
        end
        j.done=1
        return finish(a,"冷火预制好了，出门热了就能放")
    end
    if kind=="winterstock" then return require("campfire_hearth").supplies(a,ops,finish,Research) end
    if kind=="sail" then return require("campfire_sea").step(a,ops,finish,Research) end
    if kind=="heal" then return heal(a,ops,finish) end
    if kind=="rescuecrew" then return savePartner(a,ops,finish) end
    if g.shard=="caves" and kind~="ascend" and kind~="lantern" and g.journey and g.journey.active
        and roadside(a) then return end
    if (kind=="thule" or kind=="fuelgem") and g.shard=="caves" and not j.directed and not j.emergency then
        local plan,equipment=workshopTarget(a)
        if plan then
            local cost=Survival.cost(a.inst,equipment)
            local ore=Support.total(a,"thulecite")+math.floor(Support.total(a,"thulecite_pieces")/6)
            if ore>=(cost.thulecite or 0) and Support.total(a,"nightmarefuel")>=(cost.nightmarefuel or 0)
                and Support.total(a,"livinglog")>=(cost.livinglog or 0) then
                print("[Campfire] FORGE_READY",a.key,plan,ore)
                j.done=math.max(0,count(a,Research.goods[kind])-(j.initial or 0))
                return finish(a,"够做"..(Survival.label[plan] or plan).."了，先看回祭坛的路")
            end
        end
    end
    if digRuins(a,ops) then return end
    if kind=="lantern" then
        done=lightTrip(a,ops)
    elseif gemTrip(a,ops) or fuelTrip(a,ops) then return
    elseif kind=="descend" or kind=="ascend" then
        done=portal(a,ops,kind=="descend")
    elseif kind=="ancient" then done=altar(a,ops)
    elseif kind=="multitool" then done=multitool(a,ops)
    elseif kind=="crown" or kind=="mail" or kind=="club" then
        done=gear(a,kind,ops)
    elseif Research.goods[kind] then
        local key=Research.goods[kind]
        local target=(j.initial or 0)+j.target
        j.stockGap=nil
        if not j.directed and g.journey and g.journey.active then
            local seen=g.journey.done or {}
            local quota=not seen.researchlab4 and kind=="silk" and 6 or
                not seen.researchlab3 and (kind=="livewood" and 3 or kind=="purple" and 1 or kind=="fuelgem" and 7) or
                kind=="livewood" and not seen.ruins_bat and 3
            if quota and (kind~="fuelgem" or g.shard=="surface") then
                local total=Support.total(a,key)+Support.covered(a,key)
                if kind=="fuelgem" then total=total+math.floor((Support.total(a,"petals_evil")+Support.covered(a,"petals_evil"))/4) end
                if kind=="purple" and Support.covered(a,"redgem")>=1 and Support.covered(a,"bluegem")>=1 then
                    j.done=math.max(0,count(a,key)-(j.initial or 0))
                    return finish(a,"搭档手里红蓝宝石都齐了，我去忙别的")
                end
                if kind=="silk" and Support.total(a,"tophat")+Support.covered(a,"tophat")>0 then
                    return finish(a,"高礼帽已经有了，不用再补这批蛛丝")
                end
                if total>=quota or (j.contributed or 0)>0 then
                    j.done=math.max(0,count(a,key)-(j.initial or 0))+(j.contributed or 0)
                    return finish(a,total>=quota and "队伍手里的"..names[key].."够下一步用了" or "材料已经给搭档了")
                end
                if j.stockFirst==nil then
                    j.stockFirst=total
                    print("[Campfire] NEW_SUPPLY",a.key,kind,key,total,quota)
                end
                j.stockGap=key
                local gained=math.max(0,total-j.stockFirst)
                if gained>=j.target then
                    j.done=gained
                    return finish(a,"队里又多了"..gained.."份"..names[key])
                end
                target=count(a,key)+math.min(j.target-gained,quota-total)
            end
        end
        done=obtain(a,key,target,ops)
        if not a.job then return end
        j.done=math.max(0,count(a,key)-(j.initial or 0))
        if done and not j.directed then j.target=j.done end
    else
        if (kind=="shadow" or kind=="blade") and not haveStation(a,"magic") then
            if not construct(a,"magic",ops) then return end
            return
        end
        done=construct(a,kind,ops)
    end
    if done and a.job==j then
        j.done=j.target
        return finish(a,kind=="descend" and "已经下洞了" or kind=="ascend" and "回到地面了" or
            kind=="ancient" and "找到完整远古伪科学站了" or Research.goods[kind] and ("拿到了"..j.done.."份"..names[Research.goods[kind]]) or
            "已备好"..(Survival.label[kind] or Research.labels[kind]))
    end
end
-- Flowers spoil. Once a full batch has been picked, refine at the camp
-- unless the recipe has already been prototyped and can be used in the field.
function Research.clearHead(a,ops)
    local i,j=a.inst,a.job
    if not j or j.directed or j.emergency or j.engaged or a.group.passage or a.drops or a.target or a.prey or a.duel or
        a.hazard or a.suspended or a.fishing or i.components.hunger.current<47 or i.cf.temperature<10 or i.cf.temperature>55 or
        i.cf.spirit>i.cf.maxspirit*.49 or TheWorld.state.isnight then return false end
    if Vitals.count(i,"green_cap")<2 and ops.closest(a,"green_cap",14) and
        (Vitals.canStack(i,"green_cap") or not i.components.inventory:IsFull()) then
        a.detour="green_cap"
        ops.acquire(a,"green_cap")
        return true
    end
    -- Only dig dormant wild mushrooms far from human homes. Pick ripe
    -- mushrooms normally. Do not spend commissioned food or dig farms.
    if i.cf.spirit<i.cf.maxspirit*.38 and count(a,"green_cap")==0 and not i.cf_cookingOrder and
        i.components.health.currenthealth>35 and not i.components.inventory:IsFull() then
        local patch=nearest(a,{"greenpatch"})
        local p=patch and patch.components.pickable
        if p and i:IsNear(patch,22) and (p.caninteractwith and p:CanBePicked() or
            Vitals.find(i,"shovel") and a.group.home and d2(a.group.home,patch:GetPosition())>25^2 and
            not patch:HasTag("playerbuilt") and not patch:HasTag("farmplant")) then
            local garden=FindEntity(patch,16,function(v)return v:HasTag("structure") or v:HasTag("playerbuilt") end,nil,{"INLIMBO","FX"})
            if p.caninteractwith and p:CanBePicked() then
                label(a,"摘一朵绿蘑菇，留着烤熟")
                pick(a,patch)
                return true
            elseif not garden and (a.dugCapAt or 0)<GetTime() then
                label(a,"挖野外的绿蘑菇，回去烤熟")
                work(a,patch,ops)
                if a.drops then a.dugCapAt=GetTime()+80 end
                return true
            end
        end
        if i.components.health:GetPercent()>.7 and Vitals.count(i,"cactus_meat")==0 and
            ops.closest(a,"cactus_meat",14) and not Vitals.mustCook(i) then
            a.detour="cactus_meat"
            ops.acquire(a,"cactus_meat")
            return true
        end
    end
    if (a.flowerAfter or 0)>GetTime() or i.components.health.currenthealth<14 then return false end
    local flower=nearest(a,{"wildflower"})
    if flower and i:IsNear(flower,10) and (Vitals.canStack(i,"petals") or not i.components.inventory:IsFull()) then
        if i:IsNear(flower,1.7) then
            local before=i.components.sanity.current
            if pick(a,flower) then
                a.flowerAfter=GetTime()+(i.cf.spirit<i.cf.maxspirit*.27 and 7 or 24)
                print("[Campfire] FLOWER_PICK",a.key,math.floor(i.components.sanity.current-before))
                return true
            end
        else
            a.stage="顺路采花缓缓精神"
            a.approach(a,flower,1.65)
            return true
        end
    end
    return false
end
function Research.preserve(a)
    local i,j=a.inst,a.job
    if not j or a.group.shard~="surface" or j.directed or j.emergency or a.prey or a.bell or
        a.drops or a.group.passage or a.duel or a.caution or a.target or a.hazard or i.components.hunger.current<42 or
        i.cf.temperature<10 or i.cf.temperature>59 or Vitals.dark(i) then return false end
    local p=count(a,"petals_evil")
    if p<4 then return false end
    local recipe="fuelgem"
    if not Craft.possible(i,recipe,true) then
        if not haveStation(a,"magic") and not i.cf.learned.nightmarefuel then return false end
        if i.components.inventory:IsFull() and not Vitals.canStack(i,"nightmarefuel") and not room(a,1,{petals_evil=true}) then
            return true
        end
        if not haveStation(a,"magic") then return false end
        if not Survival.arrive(a,recipe) then return true end
    end
    if Craft.possible(i,recipe,true) and Craft.execute(a,recipe,true,true) then
        advance(a)
        print("[Campfire] PRESERVE_FUEL",a.key,count(a,"nightmarefuel"))
        return true
    end
    return false
end
function Research.describe(a,s)
    local g=a.group
    if not (g.journey and g.journey.active or a.job and (Research.labels[a.job.goal] or a.job.goal=="gold") or Research.labels[s.requested] or a.request and a.request.journeyStatus) then return end
    local data=Journey.summary(g)
    data.team=Support.pool(a)
    data.chessReady=not not g.journey.chessReady
    data.newMoon=TheWorld.state.isnewmoon==true and TheWorld.state.isnight==true
    data.keyChest=not not (g.journey.guardPrize and g.journey.guardPrize.checked and g.journey.guardPrize.key and not g.journey.guardPrize.taken)
    data.learnedFuel=a.inst.cf.learned.nightmarefuel==true
    data.learnedPurple=a.inst.cf.learned.purplegem==true
    data.packed=Research.packed(a) and true or false
    local ready,food=hasRations(a)
    local primary,reserve=Research.lightBudget(a.inst,Vitals.bag(a.inst))
    local tools=Vitals.bag(a.inst)
    data.travel={food=food,rations=ready,light=primary,spare=reserve,pickUses=(tools.pickaxe_uses or 0)+(tools.goldenpickaxe_uses or 0)}
    local caveMap=g.shard=="caves" and g.caveTrail or g.byShard and g.byShard.caves and g.byShard.caves.caveTrail
    if caveMap and not caveMap.complete and caveMap.repair and caveMap.repair.missing and
        TUNING.REPAIR_THULECITE_PIECES_WORK and TUNING.REPAIR_THULECITE_PIECES_WORK>0 then
        data.travel.repairPieces=math.ceil(caveMap.repair.missing/TUNING.REPAIR_THULECITE_PIECES_WORK)
    end
    if g.shard=="surface" and longTrip(a) then
        local partner=data.team.role and g[data.team.role]
        if partner then
            local t=partner.inst
            local have,enough=hasRations(partner)
            local current,spare=Research.lightBudget(t,Vitals.bag(t))
            data.travel.invited=Research.invitation(a)==partner or nil
            data.travel.companion={food=enough,rations=have,light=current,spare=spare,stone=Vitals.find(t,"heatrock")~=nil,
                slots=t.components.inventory:GetNumSlots()-t.components.inventory:NumItems(),
                directed=not not (partner.job and partner.job.directed or partner.suspended and partner.suspended.job and partner.suspended.job.directed)}
        end
        local memory=g.byShard and g.byShard.caves and g.byShard.caves.caveTrail
        data.travel.remembered=not not (memory and memory.complete)
    end
    if g.shard=="caves" and g.entry then
        data.travel.back=math.ceil(math.sqrt(d2(a.inst:GetPosition(),g.entry))/3.4+(g.lin and g.man and 63 or 42))
    end
    data.returnedUntil=g.tripDelay and math.max(0,math.floor(g.tripDelay-GetTime())) or 0
    local observed=observe(a)
    local localKinds={}
    for k,_ in pairs(observed) do if not k:match("^boss_") then table.insert(localKinds,k) end end
    table.sort(localKinds)
    data.nearby=localKinds
    data.known={}
    for kind,places in pairs(g.land or {}) do
        if next(places) and not kind:match("^boss_") then table.insert(data.known,kind) end
    end
    table.sort(data.known)
    data.checked={}
    for id in pairs(g.journey.done) do if not Journey.index[id] then table.insert(data.checked,id) end end
    data.inSight={}
    for kind,e in pairs(observed) do
        local id=string.match(kind,"^boss_(.+)$")
        if id and Journey.index[id] and valid(e) and a.inst:IsNear(e,32) then
            table.insert(data.inSight,id)
        elseif e and Journey.index[Journey.id(e)] and a.inst:IsNear(e,32) then
            table.insert(data.inSight,Journey.id(e))
        end
    end
    data.verifiedBosses={}
    for id in pairs(g.journey.done) do if Journey.index[id] then table.insert(data.verifiedBosses,id) end end
    data.huntCooling=(g.journey.wargAfter or 0)>TheWorld.state.cycles+TheWorld.state.time
    data.orbCooling=g.journey.orbBack and g.journey.orbBack>TheWorld.state.cycles+TheWorld.state.time or false
    local appointment=require("campfire_raid").appointment(g)
    if appointment then data.orbReserved=appointment.id end
    if g.shard=="surface" then
        local hole=FindEntity(a.inst,36,function(o)return o.prefab=="icefishing_hole" end,{"oceanfishingfocus"},{"INLIMBO"})
        if hole then
            table.insert(data.known,"icehole")
            table.insert(data.nearby,"icehole")
        end
    end
    data.zone=g.shard
    if a.request and (s.requested=="status" or s.requested=="chat") then
        data.first={}
        for k,entry in pairs(g.journey.done or {}) do
            if type(entry)=="table" and entry.role and entry.day and entry.via then
                data.first[k]={day=entry.day,role=entry.role,via=entry.via,zone=entry.zone,assistDay=entry.assistDay,elapsed=entry.elapsed}
            end
        end
    end
    data.canDescend=g.shard=="surface" and linked(a) and true or false
    Plans.observe(a,data)
    require("campfire_gates").describe(a,data)
    if a.job and a.job.goal=="gold" then data.canBarter=not a.job.noTrade and require("campfire_trade").canOffer(a.inst) end
    s.journey=data
end
return Research
