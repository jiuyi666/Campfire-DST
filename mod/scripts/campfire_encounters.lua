-- Environmental encounter triggers. Observe an existing site, use the
-- game's own trade/activation/work actions and wait for the creature itself.
-- Never spawn a combatant, award a kill or change a boss's health.
local Vitals=require("campfire_vitals")
local Nav=require("campfire_navigation")
local Encounters={}
local antlers={"deer_antler1","deer_antler2","deer_antler3"}
local function wait(a,s,delay)
    a.stage=s
    a.stop(a)
    a.retry=GetTime()+(delay or 2)
    if a.problem~=s then
        a.problem=s a.event=s a.reviewAt=GetTime()+2
        print("[Campfire] CLUE",a.key,a.job.boss,s)
    end
end
local function loose(a,names,ops)
    for _,k in ipairs(names) do
        if ops.closest(a,k) then ops.acquire(a,k) return true end
    end
    return false
end
-- The guardian drops its chest after the death animation. The irreplaceable
-- key can stay there until it is needed for the atrium. No routine transfer
-- looks through a human's storage or fabricates a key from a kill counter.
function Encounters.prize(a,research,collect)
    local j=a.group.journey
    local p=j and j.guardPrize
    local i=a.inst
    if not p or p.zone~=a.group.shard or p.taken or not collect and (p.owner~=a.key or p.checked) then return false end
    if not collect and GetTime()-p.seenAt>35 then return false end
    local center=Vector3(p.x,0,p.z)
    if i:GetPosition():DistSq(center)>22^2 then
        if not collect then return false end
        a.stage="回守护者倒下的地方取钥匙"
        Nav.steer(a,Nav.home(a,center))
        return true
    end
    local chest=FindEntity(i,30,function(o)
        return o.prefab=="minotaurchest" and o.components.container and not o:HasTag("burnt")
            and not o:HasTag("burning") and o:GetPosition():DistSq(center)<18^2
    end,nil,{"INLIMBO","FX"})
    if not chest then
        if GetTime()-p.seenAt<14 then
            a.stop(a)
            a.stage="等守护者的宝箱出现"
            return true
        end
        return false
    end
    a.stage=collect and "取远古钥匙" or "看看守护者宝箱里有什么"
    if not a.approach(a,chest,2.15) then return true end
    local box=chest.components.container
    a.stop(a)
    if box:IsOpen() or box.readonlycontainer then return false end
    local key=box:FindItem(function(o)return o.prefab=="atrium_key" end)
    if not p.checked then
        local location=chest:GetPosition()
        p.x=location.x p.z=location.z p.checked=true p.key=key~=nil
        print("[Campfire] GUARD_CHEST",a.key,p.key)
        a.event=key and "远古钥匙在守护者的宝箱里，记下地方了" or "宝箱里没找到远古钥匙"
        i.sg:GoToState("harvest")
        return true
    end
    if not collect or not key then return false end
    if not research.room(a,1,{shadowheart=true,fossil_piece=true}) then return true end
    if i.components.inventory:CanAcceptCount(key,1)>0 then
        local item=box:RemoveItem(key,true)
        if item then
            i.components.inventory:GiveItem(item,nil,i:GetPosition())
            if item.components.inventoryitem.owner==i then
                p.taken=true
                i.sg:GoToState("harvest")
                print("[Campfire] GUARD_KEY",a.key)
                return true
            elseif not item.components.inventoryitem:IsHeld() then box:GiveItem(item,nil,chest:GetPosition()) end
        end
    end
    return false
end
-- There are multiple pillars. Crack each one, then set them vibrating in
-- quick succession. Only the game's prisoner graph can break the chains.
function Encounters.prison(a,prisoner,ops,research)
    local i,j=a.inst,a.job
    if not prisoner or not prisoner:IsValid() or not prisoner.chained then return end
    if not research.multitool(a,ops) then return end
    local pick=Vitals.find(i,"multitool_axe_pickaxe") or Vitals.find(i,"pickaxe_lunarplant")
    if not pick or not pick.components.tool or not pick.components.tool:CanDoToughWork() or not pick.components.finiteuses then
        return wait(a,"这把工具敲不响石柱",3)
    end
    local p=prisoner:GetPosition()
    local chosen,top
    for _,stone in ipairs(TheSim:FindEntities(p.x,0,p.z,6.1,{"daywalker_pillar"},{"INLIMBO","NOCLICK"})) do
        local w=stone.components.workable
        if stone.GetPrisoner and stone:GetPrisoner()==prisoner and not stone:IsResonating() and
            w and w:CanBeWorked() and w:GetWorkAction()==ACTIONS.MINE and
            (not a.claims[stone] or a.claims[stone]==a) and (a.blocked[stone.GUID] or 0)<GetTime() then
            local rank=(w:GetWorkLeft()>1 and 1000 or 0)-i:GetDistanceSqToInst(stone)
            if not chosen or rank>top then chosen,top=stone,rank end
        end
    end
    if not chosen then return wait(a,"石柱在响，退开等锁链松动",.38) end
    local w=chosen.components.workable
    a.stage=w:GetWorkLeft()>1 and "用斧镐凿开石柱" or "依次敲响石柱"
    if not research.near(a,chosen,chosen:GetPhysicsRadius(1.2)+1.7) then return end
    local inv=i.components.inventory
    local held=inv:GetEquippedItem(EQUIPSLOTS.HANDS)
    if not inv:Equip(pick) or inv:GetEquippedItem(EQUIPSLOTS.HANDS)~=pick then return wait(a,"得先腾手拿工具",1) end
    local uses=pick.components.finiteuses:GetUses()
    -- The native pillar checks both the worker tag and the equipped tool.
    -- Keep the tag scoped to this single action, as for the bee hive.
    local attach=not i:HasTag("player")
    if attach then i:AddTag("player") end
    local ok,result=pcall(function()
        return ACTIONS.MINE.fn(BufferedAction(i,chosen,ACTIONS.MINE,pick))
    end)
    if attach and i:IsValid() then i:RemoveTag("player") end
    if not ok then error(result) end
    if result and pick:IsValid() and pick.components.finiteuses:GetUses()==uses then
        pick.components.finiteuses:OnUsedAsItem(ACTIONS.MINE,i,chosen)
    end
    local left=pick:IsValid() and pick.components.finiteuses:GetUses() or 0
    if held and held:IsValid() and held.components.inventoryitem.owner==i then inv:Equip(held)
    elseif inv:GetEquippedItem(EQUIPSLOTS.HANDS)==pick then
        local back=inv:Unequip(EQUIPSLOTS.HANDS)
        if back then inv:GiveItem(back,nil,i:GetPosition()) end
    end
    a.stop(a)
    if result then
        i.sg:GoToState("pick")
        j.lastPillar=GetTime()
        print("[Campfire] PILLAR",a.key,chosen.GUID,uses-left,chosen:IsValid() and chosen:IsResonating() or false)
    else a.blocked[chosen.GUID]=GetTime()+1 end
end
function Encounters.klaus(a,sack,ops,research)
    local j,i=a.job,a.inst
    local t=sack.components.entitytracker
    local live=t and t:GetEntity("klaus")
    if live and live:IsValid() then
        if not i:IsNear(sack,14) then a.approach(a,sack,8) return end
        return wait(a,"礼物袋旁有脚步声，等克劳斯靠近",1)
    end
    local antler
    for _,name in ipairs(antlers) do antler=antler or Vitals.find(i,name) end
    if not antler then
        if loose(a,antlers,ops) then return end
        if j.bossKeyUsed and j.bossKeyUsed+20>GetTime() then return wait(a,"刚试了鹿角，等克劳斯出来") end
        local deer=research.nearest(a,{"stag"})
        if deer and deer.hasantler and not deer.components.follower then
            local tree=FindEntity(deer,12,function(o)
                return o.components.workable and o.components.workable:CanBeWorked()
            end,{"tree"},{"INLIMBO","burning","stump"})
            if tree then
                local p=deer:GetPosition()
                local v=p-tree:GetPosition()
                if v:LengthSq()>.25 then
                    local pos=p+v:GetNormalized()*2.7
                    if TheWorld.Map:IsPassableAtPoint(pos:Get()) then
                        a.stage="站到无眼鹿和树的另一侧，等脱落的鹿角"
                        Nav.steer(a,pos)
                        return
                    end
                end
            end
        end
        if not j.tellKey or j.tellKey+120<GetTime() then
            j.tellKey=GetTime()
            a.notice="礼物袋要用无眼鹿掉下的角，我先在附近找找。"
        end
        return ops.seek(a,"deer_antler1")
    end
    if not research.near(a,sack,2.2) then return end
    local k=antler.prefab
    local before=Vitals.count(i,k)
    -- A regular antler is deliberately the wrong key. It is consumed when
    -- the owner of the sack appears. Don't spend the true key to loot it.
    ACTIONS.USEKLAUSSACKKEY.fn(BufferedAction(i,sack,ACTIONS.USEKLAUSSACKKEY,antler))
    if Vitals.count(i,k)<before then
        j.bossKeyUsed=GetTime()
        print("[Campfire] DEER_KEY",a.key,k)
        i.sg:GoToState("harvest")
    end
    wait(a,"在礼物袋周围等克劳斯",2)
end
function Encounters.box(a,o,ops,research)
    local i,j=a.inst,a.job
    local inv=i.components.inventory
    if o and o.prefab=="terrariumchest" then
        if not research.near(a,o,2.2) then return end
        local box=o.components.container
        local orb=box and not box:IsOpen() and box:FindItem(function(v) return v.prefab=="terrarium" end)
        if not orb then
            a.blocked[o.GUID]=GetTime()+250 a.knownAfter=0
            return wait(a,"这只箱子里没有能拿的盒子",2)
        end
        if inv:CanAcceptCount(orb,1)<1 and not research.room(a,1) then return end
        local actual=box:RemoveItem(orb,true)
        if actual then
            inv:GiveItem(actual,nil,i:GetPosition())
            i.sg:GoToState("harvest")
            a.knownAfter=0 a.stop(a)
            print("[Campfire] TERRARIUM_TAKEN",a.key)
        end
        return
    end
    local held=Vitals.find(i,"terrarium")
    if held then
        local home=a.group.home
        if home and i:GetPosition():DistSq(Vector3(home.x,0,home.z))>24^2 then
            a.stage="把盒中泰拉带回队友附近"
            Nav.steer(a,Nav.home(a,Vector3(home.x,0,home.z)))
            return
        end
        local placed=inv:DropItem(held,true,false,i:GetPosition())
        if placed then
            a.stop(a) a.knownAfter=0 i.sg:GoToState("harvest")
            placed.cf_terrarium=a.group.session
            print("[Campfire] TERRARIUM_SET",a.key)
        end
        return
    end
    if not o or not o:IsValid() then return end
    if not research.near(a,o,2.2) then return end
    local requestTwins=j.boss=="twinofterror1" or j.boss=="twinofterror2"
    local crimson=o._iscrimson and o._iscrimson:value()
    local timer=o.components.worldsettingstimer
    local remaining=timer and timer:GetTimeLeft("cooldown")
    if remaining and remaining>0 then
        local day=TheWorld.state.cycles+TheWorld.state.time
        a.group.journey.orbBack=day+remaining/TUNING.TOTAL_DAY_TIME
        if not j.directed then
            j.defer="盒中泰拉还在冷却，先做其他事"
            return
        end
        return wait(a,"盒子还要冷却，大约"..math.ceil(remaining/TUNING.TOTAL_DAY_TIME).."天",math.min(60,remaining))
    end
    if requestTwins and not crimson and not j.directed and TheWorld.state.isautumn then
        j.defer="夜太短，等长夜再开双子"
        return
    end
    if o.is_on or o._summoning_fx~=nil then
        if require("campfire_raid").planNight(a,o) then return end
        require("campfire_raid").signal(a,o,"night")
        if not a.owner:IsNear(i,29) and TheWorld.state.isnight and a.owner:IsOnPassablePoint() then
            a.stage="盒子开着，回队长附近迎敌"
            a.approach(a,a.owner,9)
            return
        end
        return wait(a,"盒中泰拉已经打开，等夜里眼球出现",3)
    end
    if requestTwins and not crimson then
        local fuel=Vitals.find(i,"nightmarefuel")
        if not fuel then
            a.stop(a)
            return research.obtain(a,"nightmarefuel",1,ops)
        end
        if o.components.trader and o.components.trader:AcceptGift(i,fuel,1) then
            print("[Campfire] CRIMSON",a.key)
            i.sg:GoToState("harvest")
            return
        end
        return wait(a,"盒子现在不能接收噩梦燃料，等冷却",12)
    end
    if not requestTwins and crimson then return wait(a,"这个盒子已经变红了，现在会召来双子",15) end
    local act=o.components.activatable
    if act and act.inactive and not o.is_on then
        act:DoActivate(i)
        if o.is_on then
            j.orbOpened=true
            local raid=require("campfire_raid")
            if not raid.planNight(a,o) then raid.signal(a,o,"night") end
            print("[Campfire] TERRARIUM_ON",a.key,j.boss,TheWorld.state.phase)
            i.sg:GoToState("harvest")
            return
        end
    end
    wait(a,"等盒子恢复后再开",10)
end
return Encounters
