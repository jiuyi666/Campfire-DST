-- Repair the three naturally placed marble sculptures using their actual
-- heavy pieces. Do not mine decorative statues or use another player's gear.
local V=require("campfire_vitals")
local Nav=require("campfire_navigation")
local Walk=require("campfire_activity")
local Chess={}
local pieces={
    shadow_knight={body="sculpture_knightbody",part="sculpture_knighthead",label="骑士头"},
    shadow_bishop={body="sculpture_bishopbody",part="sculpture_bishophead",label="主教头"},
    shadow_rook={body="sculpture_rookbody",part="sculpture_rooknose",label="战车鼻"},
}
local order={"shadow_knight","shadow_bishop","shadow_rook"}
function Chess.isBoss(k)return pieces[k]~=nil end
function Chess.sites(sites)
    for id,v in pairs(pieces) do sites[v.body]=v.body sites[v.part]=v.part end
end
local function valid(o)return o and o:IsValid() and not o:IsInLimbo() end
local function wearing(a)
    local body=a.inst.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY)
    if body then
        for id,v in pairs(pieces) do
            if body.prefab==v.part then return body,id end
        end
    end
end
function Chess.held(a)return wearing(a)~=nil end
-- Only the final, fully evolved piece drops the heart. The game sends its
-- transformation event after the death animation starts, within 25 units.
-- Lead the first two pieces back towards the others before finishing them.
-- The native levels, event, damage, and loot are never set by this mod.
function Chess.position(a,e,now,attacking,dodge)
    local j,i,d=a.job,a.inst,a.duel
    local trio=j.chess and j.chess.trio
    if not trio or not d or not pieces[e.prefab] then return false end
    local hp=e.components.health
    local desired=math.min(3,1+(j.done or 0))
    if e.level and e.level<desired and e.WantsToLevelUp and e:WantsToLevelUp() then
        d.waitLevel=d.waitLevel or now
        if now-d.waitLevel<6 then
            if attacking and i:IsNear(e,10) then dodge(a,e) else a.stop(a) end
            d.last=now
            return true
        end
    end
    if e.prefab=="shadow_rook" or hp.currenthealth>350 or i.components.health:GetPercent()<.61 then return false end
    if (d.chessScan or 0)<now then
        local p=i:GetPosition()
        d.chessScan=now+.18
        local furthest,seen=nil,0
        for _,o in ipairs(TheSim:FindEntities(p.x,0,p.z,35,{"shadowchesspiece"},{"INLIMBO","FX"})) do
            if o~=e and pieces[o.prefab] and o.components.health and not o.components.health:IsDead() then
                local r=o:GetDistanceSqToInst(e)
                if not furthest or r>furthest:GetDistanceSqToInst(e) then furthest=o end
                seen=seen+1
            end
        end
        d.farPiece=furthest d.others=seen
    end
    local o=d.farPiece
    local far=valid(o) and not o.components.health:IsDead() and not o:IsNear(e,18)
    local missing=(d.others or 0)<math.max(0,2-(j.done or 0))
    if not far and not missing then return false end
    if not d.gatherSince then
        d.gatherSince=now
        print("[Campfire] CHESS_GATHER",a.key,e.prefab,d.others or 0,far and math.floor(math.sqrt(o:GetDistanceSqToInst(e))) or -1)
    end
    if now-d.gatherSince>10 then return false end
    if attacking and i:IsNear(e,8) then dodge(a,e)
    elseif far then
        local p,q=e:GetPosition(),o:GetPosition()
        local x,z=q.x-p.x,q.z-p.z
        local t=math.min(.55,10/math.max(1,math.sqrt(x*x+z*z)))
        local dest=Vector3(p.x+x*t,0,p.z+z*t)
        if TheWorld.Map:IsPassableAtPoint(dest:Get()) and dest:DistSq(i:GetPosition())>2 then Nav.steer(a,dest)
        else a.stop(a) end
    elseif not i:IsNear(e,4) then a.approach(a,e,3.5)
    else a.stop(a) end
    d.last=now
    return true
end
local function dress(a)
    local inv=a.inst.components.inventory
    if inv:GetEquippedItem(EQUIPSLOTS.BODY) then return end
    for _,k in ipairs({"armorruins","armormarble","armorwood"}) do
        local gear=V.find(a.inst,k)
        if gear and gear.components.armor and gear.components.armor:GetPercent()>0 and inv:Equip(gear) then return end
    end
end
function Chess.release(a)
    if not a.inst or not a.inst:IsValid() then return end
    local piece=wearing(a)
    if piece then
        local inv=a.inst.components.inventory
        local item=inv:Unequip(EQUIPSLOTS.BODY)
        if item then inv:DropItem(item,true,false,a.inst:GetPosition()) end
        dress(a)
    end
end
function Chess.begin(a,j,command,counters)
    if not pieces[j.boss] or j.chess then return end
    local text=command.text or ""
    local team=command.trio or not command.directed or string.find(text,"三基佬",1,true) or
        string.find(text,"三兄弟",1,true) or string.find(text,"三棋",1,true) or string.find(text,"暗影棋子",1,true)
    j.chess={trio=not not team,base={},placed={},body={},want=j.boss}
    for _,id in ipairs(order) do j.chess.base[id]=counters[id] or 0 end
    if team then j.target=3 j.boss=order[1] end
end
function Chess.advance(a,j,counters)
    local q=j.chess
    local nextBoss,n=nil,0
    for _,id in ipairs(order) do
        if q.trio or id==q.want then
            if (counters[id] or 0)>q.base[id] then n=n+1
            elseif not nextBoss then nextBoss=id end
        end
    end
    j.done=n
    if not nextBoss then return true end
    if j.boss~=nextBoss then
        j.boss=nextBoss j.startKills=q.base[nextBoss] j.engaged=nil
        j.nextLook=nil j.sighting=nil j.arena=nil a.knownAfter=0
        print("[Campfire] CHESS_NEXT",a.key,j.boss,n)
    end
    return false
end
local function wait(a,text,sec)
    a.stop(a)
    if a.stage~=text then
        print("[Campfire] CHESS",a.key,text)
        a.stage=text a.event=text
    end
    a.retry=GetTime()+(sec or 1.5)
end
local function point(e)
    local p=e:GetPosition()
    return {x=p.x,z=p.z}
end
local function closeBody(a,id)
    local where=a.job.chess.body[id]
    if not where then return end
    local i=a.inst
    if i:GetPosition():DistSq(Vector3(where.x,0,where.z))>34^2 then return end
    for _,e in ipairs(TheSim:FindEntities(where.x,0,where.z,2,nil,{"INLIMBO","NOCLICK","playerbuilt","burning"})) do
        if e.prefab==pieces[id].body and e.components.workable then return e end
    end
end
local function ready(body)
    return valid(body) and not body.components.repairable and body.components.workable and
        body.components.workable:GetWorkLeft()>TUNING.SCULPTURE_COVERED_WORK
end
local function carry(a,part,id,R)
    local job=a.job
    local spot=job.chess.body[id]
    if not spot then Chess.release(a) return end
    local i=a.inst
    local pt=Vector3(spot.x,0,spot.z)
    local body=closeBody(a,id)
    if not body then
        if i:GetPosition():DistSq(pt)<7^2 then
            Chess.release(a)
            job.chess.body[id]=nil
            return wait(a,"那座雕像已经不在了，先把部件放稳")
        end
        a.stage="搬"..pieces[id].label.."回雕像"
        Nav.steer(a,Nav.home(a,pt))
        return
    end
    Walk.activate(body)
    if not R.near(a,body,2.38) then return end
    if ready(body) then Chess.release(a) job.chess.placed[id]=true return end
    local m=body.components.repairable
    if not m or not part.components.repairer then Chess.release(a) return end
    a.stop(a)
    if m:Repair(i,part) and ready(body) then
        job.chess.placed[id]=true
        job.chess.fetch=nil
        a.knownAfter=0
        dress(a)
        i.sg:GoToState("build")
        print("[Campfire] CHESS_REPAIR",a.key,id,body.components.workable:GetWorkLeft())
    else Chess.release(a) wait(a,"这块部件装不上，重新看雕像的缺口",3) end
end
local function pieceFor(a,id,ops,R)
    local spec=pieces[id]
    local i=a.inst
    local part=R.route(a,{spec.part},spec.label,ops)
    if not part or not part.components.repairer or part:HasTag("playerbuilt") or
        not part.components.inventoryitem or part.components.inventoryitem:IsHeld() then return end
    if TheWorld.state.isnight and not TheWorld.state.isfullmoon and
        (i.cf.lampActive or i.cf.torch>0 or V.dark(i)) then
        -- A heavy piece occupies the hands. Remember the route and do the
        -- carrying in daylight. Do not drop and re-equip a lantern all night.
        if not a.job.directed then a.job.defer="天黑了，等白天再搬剩下的雕像" end
        return wait(a,"先等天亮，背这么重的东西没法腾手提灯",5)
    end
    if not R.room(a,1,{pickaxe=true}) then return end
    if not R.near(a,part,2.2) then return end
    a.stop(a)
    local inv=i.components.inventory
    if inv:Equip(part) and inv:GetEquippedItem(EQUIPSLOTS.BODY)==part then
        a.stage="背起"..spec.label
        print("[Campfire] CHESS_CARRY",a.key,part.prefab)
        i.sg:GoToState("harvest")
    else
        a.blocked[part.GUID]=GetTime()+20
        a.knownAfter=0
        wait(a,"得先空出双手和背上的位置")
    end
end
function Chess.step(a,ops,R)
    local j,i=a.job,a.inst
    local q=j.chess
    local held,id=wearing(a)
    if held then return carry(a,held,id,R) end
    if q.activated then
        if GetTime()-q.activated>32 then
            j.defer="刚才的雕像没有出现预期的敌人，先离开这里"
        else wait(a,"雕像动了，等它现身",.6) end
        return
    end
    local friend=a.group[a.key=="lin" and "man" or "lin"]
    if a.key=="man" and friend and not friend.paused and not friend.inst.cf.down and friend.job and friend.job.chess and
        friend.job.chess.trio and q.trio then
        if not i:IsNear(friend.inst,12) then Nav.steer(a,Nav.home(a,friend.inst:GetPosition()))
        else wait(a,"帮林野守着搬雕像的路",1) end
        return
    end
    if not ops.tool(a,"pickaxe") then return end
    for _,k in ipairs(order) do
        if (q.trio or k==q.want) and not q.placed[k] and not ((a.group.journey.counters[k] or 0)>q.base[k]) then
            local spec=pieces[k]
            if q.fetch==k then return pieceFor(a,k,ops,R) end
            local body=R.route(a,{spec.body},"缺"..spec.label.."的雕像",ops)
            if not body then return end
            if body:HasTag("playerbuilt") or not body.components.workable then
                a.blocked[body.GUID]=GetTime()+120 a.knownAfter=0 return
            end
            q.body[k]=point(body)
            Walk.activate(body)
            if ready(body) then q.placed[k]=true
            elseif body.components.repairable then q.fetch=k
            else
                a.stage="凿开雕像的石壳"
                R.work(a,body,ops)
            end
            return
        end
    end
    local target=closeBody(a,j.boss)
    if not target then
        local memory=q.body[j.boss]
        if memory then
            local pt=Vector3(memory.x,0,memory.z)
            if i:GetPosition():DistSq(pt)>30^2 then Nav.steer(a,Nav.home(a,pt)) return end
        end
        return wait(a,"先在雕像周围找找有没有苏醒的棋子",3)
    end
    if not ready(target) then q.placed[j.boss]=nil return end
    for _,key in ipairs(order) do
        local o=closeBody(a,key)
        if o and i:IsNear(o,24) then Walk.activate(o) end
    end
    if not TheWorld.state.isnewmoon or not TheWorld.state.isnight then
        a.group.journey.chessReady=true
        if not j.directed then j.defer="雕像补好了，等新月夜再来" else wait(a,"雕像修好了，等新月夜再敲",7) end
        return
    end
    if not target._task then return wait(a,"等雕像开始晃动再动手",.8) end
    if not R.near(a,target,2.25) then return end
    if not i.cf.lampActive and i.cf.torch<8 and not V.light(i) then return wait(a,"先把照明补上") end
    R.work(a,target,ops)
    if not valid(target) or target._reanimatetask then
        a.group.journey.chessReady=nil
        q.activated=GetTime()
        a.knownAfter=0
        print("[Campfire] CHESS_AWAKE",a.key,j.boss)
    end
end
return Chess
