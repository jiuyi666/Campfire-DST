-- The heart, fossils and key are real items. Only the game's mound and
-- stargate traders decide if the corresponding creature can be revived.
local V=require("campfire_vitals")
local Nav=require("campfire_navigation")
local Survival=require("campfire_survival")
local F={}
local function valid(e)return e and e:IsValid() and not e:IsInLimbo() end
local function wait(a,t,seconds)
    a.stage=t
    if a.problem~=t then
        a.problem=t a.event=t
        a.reviewAt=math.min(a.reviewAt or math.huge,GetTime()+2)
        print("[Campfire] FOSSIL_NEED",a.key,a.job.boss,t)
    end
    a.stop(a)
    a.retry=GetTime()+(seconds or 2)
end
local function walk(a,p)
    local pt=Vector3(p.x,0,p.z)
    Nav.steer(a,Nav.home(a,pt))
end
local function give(a,trader,k)
    local i=a.inst
    local unit=V.find(i,k)
    if not unit or not trader or not trader:AbleToAccept(unit,i,1) then return false end
    local n=V.count(i,k)
    return trader:AcceptGift(i,unit,1) and V.count(i,k)==n-1
end
local function nearby(a,center)
    if not center then return end
    local i=a.inst
    if (i:GetPosition().x-center.x)^2+(i:GetPosition().z-center.z)^2>22^2 then return end
    for _,o in ipairs(TheSim:FindEntities(center.x,0,center.z,2,nil,{"INLIMBO","FX"})) do
        if o.prefab=="fossil_stalker" and o.components.repairable and (not o.cf_skeleton or o.cf_skeleton==a.group.session) then return o end
    end
end
local function place(a,gate)
    local i=a.inst
    local home=a.group.home
    local mid=gate and gate:GetPosition() or i:GetPosition()
    local fossil=V.find(i,"fossil_piece")
    if not fossil or not fossil.components.deployable then return end
    for _,range in ipairs({4.1,5.8,7}) do
        for step=1,16 do
            local angle=step*PI/8
            local q=mid+Vector3(math.cos(angle)*range,0,math.sin(angle)*range)
            -- The active gate defines the ritual arena. The cave arrival point
            -- can be nearby without being a base. Still check players and buildings.
            if (gate or not home or (home.x-q.x)^2+(home.z-q.z)^2>24^2) and
                #TheSim:FindEntities(q.x,0,q.z,16,nil,{"INLIMBO","FX","campfire_friend"},{"player","playerbuilt","fire","campfire"})==0 and
                fossil.components.deployable:CanDeploy(q,nil,i) then
                return {x=q.x,z=q.z}
            end
        end
    end
end
local function deploy(a,p)
    local i=a.inst
    local pt=Vector3(p.x,0,p.z)
    if i:GetPosition():DistSq(pt)>1.1^2 then walk(a,p) return true end
    a.stop(a)
    local stack=V.find(i,"fossil_piece")
    if not stack then a.job.foundation=nil return false end
    -- Deploy spacing ignores the acting player. Mark only this companion
    -- nonblocking for the synchronous action, keeping all other obstacles.
    local mark=not i:HasTag("NOBLOCK")
    if mark then i:AddTag("NOBLOCK") end
    local ok,placed=pcall(function()
        return ACTIONS.DEPLOY.fn(BufferedAction(i,nil,ACTIONS.DEPLOY,stack,pt))
    end)
    if mark and i:IsValid() then i:RemoveTag("NOBLOCK") end
    if not ok then error(placed) end
    if placed then
        local mound=nearby(a,p)
        if mound then
            mound.cf_skeleton=a.group.session
            a.job.skeleton=p
            a.job.foundation=nil
            a.stop(a)
            i.sg:GoToState("build")
            print("[Campfire] FOSSIL_BASE",a.key,mound.moundsize)
        end
        return true
    end
    a.job.foundation=nil
    return false
end
local function partner(a)
    local m=a.group[a.key=="lin" and "man" or "lin"]
    if m and valid(m.inst) and not m.paused and not m.inst.cf.down and m.job and m.job.goal=="raid" and m.job.boss==a.job.boss then return m end
end
-- The assembler is the person carrying the heart. Partners assigned to
-- the same ritual can bring separate stacks. Transfer only the shortage,
-- at arm's length, and never borrow items from a different order.
local function combine(a,k,n,ops,R)
    local held=V.count(a.inst,k)
    if held>=n then return false end
    local m=partner(a)
    if not m or m.suspended or m.request or m.duel or m.bell or m.prey or m.drops or m.hazard or
        m.lootSpot or m.inst.sg:HasStateTag("busy") or V.count(m.inst,k)<1 then return false end
    if not V.canStack(a.inst,k) and not R.room(a,1,{fossil_piece=true,shadowheart=true,atrium_key=true,purpleamulet=true}) then return true end
    if not a.approach(a,m.inst,2.25) then a.stage="和搭档凑齐仪式材料" return true end
    local got=ops.transfer(m,a,k,math.min(n-held,V.count(m.inst,k)))
    if got<=0 then return false end
    print("[Campfire] RITUAL_SHARE",m.key,a.key,k,got)
    a.stop(a)
    a.inst.sg:GoToState("harvest")
    return true
end
local function source(a,k,ops,R)
    if V.find(a.inst,k) then return true end
    if ops.closest(a,k) then
        if R.room(a,1,{fossil_piece=true,shadowheart=true,atrium_key=true}) then ops.acquire(a,k) end
        return false
    end
    local box=Survival.stock(a.group,k)
    if box then
        if not a.inst:IsNear(box,27) then walk(a,box:GetPosition()) return false end
        if R.room(a,1,{fossil_piece=true,shadowheart=true,atrium_key=true}) then ops.fromCamp(a,k,1) end
        return false
    end
end
local function gateReady(a,ops,R,E)
    local i=a.inst
    local gate=R.nearest(a,{"gate"})
    if gate then require("campfire_activity").activate(gate) end
    if gate and gate.IsWaitingForStalker and gate:IsWaitingForStalker() then return gate end
    if combine(a,"atrium_key",1,ops,R) then return end
    local key=source(a,"atrium_key",ops,R)
    if key==false then return end
    if not key then
        if a.job.unlocked and GetTime()-(a.job.socketAt or 0)<12 then wait(a,"等远古大门亮起来",1) return end
        if E.prize(a,R,true) then return end
        wait(a,"先打远古守护者，从它的宝箱取远古钥匙",8)
        if not a.job.directed then a.job.defer="还缺远古钥匙，先找守护者" end
        return
    end
    gate=R.route(a,{"gate"},"远古大门",ops)
    if not gate or not R.near(a,gate,2.2) then return end
    if give(a,gate.components.trader,"atrium_key") then
        i.sg:GoToState("build")
        print("[Campfire] GATE_KEY",a.key)
        a.job.unlocked=true a.job.socketAt=GetTime()
    else wait(a,"大门暂时不能插钥匙",6) end
end
function F.step(a,ops,R,E)
    local j,g,i=a.job,a.group,a.inst
    if j.awakened then
        if GetTime()-j.awakened<14 then wait(a,"等骨架站起来",1)
        else j.defer="这次没找到苏醒后的骨架，不算战胜" end
        return
    end
    local m=partner(a)
    local heart=V.find(i,"shadowheart")
    if m and not j.skeleton and (m.job.skeleton or m.job.awakened or
        (V.find(m.inst,"shadowheart") and (not heart or m.key=="lin"))) then
        if i:IsNear(m.inst,7) then wait(a,"守在搭档身边，等骨架起身",1)
        else walk(a,m.inst:GetPosition()) end
        return
    end
    if not heart then
        if source(a,"shadowheart",ops,R)==false then return end
        if m and m.inst:IsNear(i,10) and V.find(m.inst,"shadowheart") then return end
        wait(a,"得先解决暗影棋子，拿到暗影心脏",10)
        if not j.directed then j.defer="缺暗影心脏，先去准备棋子" end
        return
    end
    local forest=j.boss=="stalker_forest"
    local atrium=j.boss=="stalker_atrium"
    if atrium and g.shard=="surface" and not V.find(i,"purpleamulet") and not (m and V.find(m.inst,"purpleamulet")) then
        local known=source(a,"purpleamulet",ops,R)
        if known==false then return end
        if not known and (Survival.inspect(g).shadow or i.cf.learned.purpleamulet) then
            if not R.construct(a,"amulet",ops) then return end
        elseif not known and not i.components.sanity:IsCrazy() then
            wait(a,"得先开四本，做梦魇护符才能看清护盾里的影子",8)
            if not j.directed then j.defer="先做出梦魇护符再去大门" end
            return
        end
    end
    if not j.skeleton and combine(a,"fossil_piece",8,ops,R) then return end
    if atrium and g.shard=="surface" and not V.find(i,"atrium_key") then
        if combine(a,"atrium_key",1,ops,R) or source(a,"atrium_key",ops,R)==false then return end
    end
    local placed=j.skeleton
    if placed then
        if i:GetPosition():DistSq(Vector3(placed.x,0,placed.z))>18^2 then walk(a,placed) return end
        if not nearby(a,placed) then
            j.skeleton=nil
            return wait(a,"刚才的骨架不在原地了",3)
        end
    elseif V.count(i,"fossil_piece")<8 then
        if g.shard=="surface" and not ops.closest(a,"fossil_piece") and not Survival.stock(g,"fossil_piece") then
            R.portal(a,ops,true)
        else R.obtain(a,"fossil_piece",8,ops) end
        return
    end
    if (g.shard=="surface")~=forest then R.portal(a,ops,not forest) return end
    local gate
    if atrium then
        gate=gateReady(a,ops,R,E)
        if not gate then return end
    end
    if not i.components.areaaware then i:AddComponent("areaaware") end
    local area=i.components.areaaware
    area:UpdatePosition(i.Transform:GetWorldPosition())
    local inAtrium=not not area:CurrentlyInTag("Atrium")
    if not forest and inAtrium~=atrium then
        if gate then walk(a,gate:GetPosition()) else ops.seek(a,"stalagmite") end
        return
    end
    if not placed then
        j.foundation=j.foundation or place(a,gate)
        if not j.foundation then
            a.stage="离营地远一点找空地摆骨架"
            if gate then walk(a,gate:GetPosition()) else ops.seek(a,"fossil_stalker") end
            return
        end
        a.stage="用第一块化石搭骨架"
        deploy(a,j.foundation)
        return
    end
    local mound=nearby(a,placed)
    if not mound or not R.near(a,mound,2.35) then return end
    if mound.form~=1 then
        if mound.cf_skeleton~=g.session then return wait(a,"骨架造型不对，得另找材料重搭",8) end
        if not V.find(i,"hammer") then j.fieldTool="hammer" return end
        R.work(a,mound,ops)
        if not valid(mound) then j.skeleton=nil end
        return
    end
    if mound.moundsize<8 then
        local before=mound.moundsize
        if combine(a,"fossil_piece",8-before,ops,R) then return end
        local piece=V.find(i,"fossil_piece")
        if not piece then R.obtain(a,"fossil_piece",8-before,ops) return end
        if mound.components.repairable:Repair(i,piece) and mound.moundsize>before then
            a.stop(a)
            i.sg:GoToState("build")
            a.stage="拼骨架 "..mound.moundsize.."/8"
            print("[Campfire] FOSSIL_BUILD",a.key,mound.moundsize,V.count(i,"fossil_piece"))
        else wait(a,"化石拼不上，先检查这一块",3) end
        return
    end
    if not TheWorld.state.isnight then return wait(a,"骨架拼好了，等夜里再放心脏",6) end
    if i.components.health:GetPercent()<.7 or i.components.hunger.current<50 or
        (i.cf.torch+V.reserveSeconds(i)<85 and not V.canmake(i,"torch")) then
        return wait(a,"先补好状态和照明再叫醒骨架",4)
    end
    if give(a,mound.components.trader,"shadowheart") then
        j.awakened=GetTime()
        a.knownAfter=0
        a.stop(a) i.sg:GoToState("build")
        print("[Campfire] FOSSIL_HEART",a.key,j.boss,V.count(i,"shadowheart"))
    else wait(a,"现在还不能唤醒这副骨架",4) end
end
return F
