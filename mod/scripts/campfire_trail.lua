-- A notebook of cave edges seen while walking. Only local, visible scenery and
-- connected ground in a 30-unit radius are sampled. No world graph or seed data.
local Trail={}
local size=18
local function key(x,z) return math.floor(x/size).."/"..math.floor(z/size) end
local function d2(p,q) return (p.x-q.x)^2+(p.z-q.z)^2 end
local function material(x,z)
    local tile=TheWorld.Map:GetTileAtPoint(x,0,z)
    if tile==WORLD_TILES.BRICK or tile==WORLD_TILES.TILES or tile==WORLD_TILES.TRIM then return 5 end
    if tile==WORLD_TILES.MUD then return 2 end
    if tile==WORLD_TILES.FUNGUS or tile==WORLD_TILES.FUNGUSRED or tile==WORLD_TILES.FUNGUSGREEN then return 1 end
    if tile==WORLD_TILES.UNDERROCK then return 1 end
    return 0
end
local hints={"菌林或岩层","泥地","苔藓地","洞穴香蕉或猴群","远古地砖","破损发条或雕像","远古祭坛"}
local function ruinsPiece(e)
    return e and (e.prefab=="chessjunk1" or e.prefab=="chessjunk2" or e.prefab=="chessjunk3" or
        e.prefab=="bishop_nightmare" or e.prefab=="rook_nightmare" or e.prefab=="knight_nightmare")
end
local function grade(near,p)
    local rank=material(p.x,p.z)
    if near.altar or near.broken then rank=7
    elseif near.gems or near.fuelstatue or near.sacred then rank=6
    elseif rank==5 and (near.lightpost or near.scrap or near.wallruins) then rank=6
    elseif near.jungle then rank=math.max(4,rank)
    elseif near.moss then rank=math.max(3,rank)
    elseif near.scrap or near.lightpost or near.wallruins or ruinsPiece(near.chess) or ruinsPiece(near.bishop) then
        -- One damaged clockwork can stand next to an ordinary entrance.
        -- It is not an altar, a jungle or a reason to exhaust the whole area.
        rank=math.max(rank,1)
    end
    return rank
end
local function path(p,q)
    local n=math.max(1,math.ceil(math.sqrt(d2(p,q))/2.4))
    for k=1,n do
        if not TheWorld.Map:IsPassableAtPoint(p.x+(q.x-p.x)*k/n,0,p.z+(q.z-p.z)*k/n) then return false end
    end
    return true
end
function Trail.observe(a,near)
    if a.group.shard~="caves" then return end
    local now=GetTime()
    local p=a.inst:GetPosition()
    if a.lastScanPoint and d2(p,a.lastScanPoint)<49 and (a.scanAgain or 0)>now then return end
    a.lastScanPoint=p a.scanAgain=now+9
    local g=a.group
    local map=g.caveTrail or {cells={},peak=0}
    g.caveTrail=map
    map.cells=map.cells or {} map.peak=map.peak or 0
    local rank=grade(near,p)
    require("campfire_gates").clue(g,p,rank)
    if rank>map.peak then
        map.peak=rank
        local witness=near.altar or near.broken or near.sacred or near.gems or near.fuelstatue or near.wallruins or
            near.lightpost or near.scrap or near.chess or near.bishop or near.jungle or near.moss
        print("[Campfire] CAVE_TRAIL",a.key,rank,hints[rank],witness and witness.prefab or "ground")
        if rank>=3 then a.event="认出"..hints[rank].."，往没探过的深处走" end
    end
    a.terrain=rank
    local k=key(p.x,p.z)
    local cells=map.cells
    local here=cells[k] or {}
    if not here.seen or not here.links then here.x=p.x here.z=p.z end
    here.r=math.max(here.r or 0,rank)
    here.t=now here.seen=true here.links=here.links or {}
    here.parent=nil here.retry=nil
    cells[k]=here
    -- Link only places the party has actually walked through. A high value
    -- clue across a chasm can be far away on foot.
    local x,z=math.floor(p.x/size),math.floor(p.z/size)
    for ix=x-2,x+2 do for iz=z-2,z+2 do
        local id=ix.."/"..iz
        local o=cells[id]
        if o and o~=here and o.seen and not here.links[id] and d2(o,p)<=30^2 and
            (d2(o,here)<30^2 and path(here,o) or id==a.lastCaveCell and d2(p,a.lastCaveStep or p)<14^2) then
            o.links=o.links or {}
            here.links[id]=true o.links[k]=true
        elseif o and not o.seen and d2(p,o)<20^2 and path(p,o) then
            o.checked=now
        end
    end end
    a.lastCaveStep=p a.lastCaveCell=k
    -- Use the last cluster of real structures to anchor the next leg.
    -- A lone chess piece at a cave entrance is not evidence for this.
    if near.sacred or near.gems or near.fuelstatue or near.scrap and rank>=5 or
        near.wallruins and rank>=5 or near.ruinspillar and rank>=5 then
        local src=near.sacred or near.gems or near.fuelstatue or near.scrap or near.wallruins or near.ruinspillar
        local q=src:GetPosition()
        map.ruins={x=q.x,z=q.z,t=now}
        -- Remember separate districts. A later statue on a cul-de-sac
        -- should not erase the unexplored side of a previous ruined wall.
        local marks=map.districts or {}
        map.districts=marks
        local match
        for _,m in ipairs(marks) do
            if d2(m,q)<74^2 then match=m break end
        end
        if not match then
            if #marks>=18 then table.remove(marks,1) end
            match={x=q.x,z=q.z}
            marks[#marks+1]=match
        end
        match.quality=math.max(match.quality or 0,near.sacred and 3 or (near.gems or near.fuelstatue) and 2 or 1)
        match.t=now
    end
    if near.altar or near.broken then
        local q=(near.altar or near.broken):GetPosition()
        map.station={x=q.x,z=q.z}
        if near.altar then map.complete={x=q.x,z=q.z} end
    end
    if near.maze or near.ruinspillar then
        map.maze={x=p.x,z=p.z,t=now}
    end
    local lead=near.gems or near.fuelstatue or near.sacred or near.wallruins or near.jungle or near.moss
    local focus=lead and lead:GetPosition()
    if rank>=3 and (near.jungle or near.moss) then
        map.heart={x=p.x,z=p.z,t=now}
    end
    -- Check narrow bridges as well as open ground. The passable end of a
    -- short ray can uncover a turn at the edge of a mud biome.
    for n=0,31 do
        local dx,dz=math.cos(n*PI/16),-math.sin(n*PI/16)
        local d=30
        local q={x=p.x+d*dx,z=p.z-d*dz}
        if not path(p,q) then
            d=21
            q={x=p.x+d*dx,z=p.z-d*dz}
        end
        local id=key(q.x,q.z)
        local slot=cells[id]
        if not (slot and slot.seen) and path(p,q) then
            local band=material(q.x,q.z)
            local score=math.max(band,rank>=3 and math.min(4,rank-1) or 0)
            if rank>=3 and band>=2 then score=math.max(math.min(rank,5),score) end
            local toward=focus and d2(q,focus)<22^2
            if toward and (near.jungle or near.moss) and band>=2 then score=math.max(4,score) end
            if not slot or score>slot.r or not cells[slot.parent] or
               slot.checked and d2(q,slot)>12^2 and score>=slot.r and (slot.tries or 0)==0 then
                q.r=score q.t=now q.tries=slot and slot.tries or 0
                q.parent=k q.band=band q.checked=slot and d2(slot,q)<12^2 and slot.checked or nil q.retry=slot and slot.retry
                q.near=not not toward
                cells[id]=q
            end
        end
    end
    if (g.pruneAt or 0)<now then
        g.pruneAt=now+48
        local list={}
        for id,site in pairs(cells) do
            local value=site.t+site.r*140+(site.seen and 320 or 0)
            list[#list+1]={id=id,value=value}
        end
        if #list>770 then
            table.sort(list,function(u,v) return u.value>v.value end)
            for n=771,#list do cells[list[n].id]=nil end
            for _,o in pairs(cells) do
                for id in pairs(o.links or {}) do if not cells[id] then o.links[id]=nil end end
            end
        end
    end
end
local wanted={altar=true,broken=true,fuelstatue=true,gems=true,thulecite=true,nightmare=true,boss_minotaur=true}
-- Estimate route lengths from recorded footpaths. Neither entities nor
-- ground outside the current view are queried by this search.
local function paths(cells,start)
    local dist,prev={[start]=0},{}
    local queue={start}
    local nextIndex=1
    while nextIndex<=#queue do
        local k=queue[nextIndex]
        nextIndex=nextIndex+1
        local o=cells[k]
        if o then
            for id in pairs(o.links or {}) do
                local neighbor=cells[id]
                if neighbor and neighbor.seen then
                    local length=dist[k]+math.sqrt(d2(o,neighbor))
                    if not dist[id] or length+.01<dist[id] then
                        prev[id]=k dist[id]=length queue[#queue+1]=id
                    end
                end
            end
        end
    end
    return dist,prev
end
-- Follow a chain of tiles we have actually been through when returning
-- to camp or a workshop. Recompute on a new trip or a missed junction.
local function knownLine(a,goal)
    local map=a.group.caveTrail
    if a.group.shard~="caves" or not map or not map.cells then return end
    local p=a.inst:GetPosition()
    local start=key(p.x,p.z)
    local cells=map.cells
    if not cells[start] or not cells[start].seen then start=a.lastCaveCell end
    if not start or not cells[start] or d2(p,cells[start])>36^2 then return end
    local dist,prev=paths(cells,start)
    local finish,total
    for id,d in pairs(dist) do
        local r=d2(goal,cells[id])
        if r<=34^2 and (not total or d+math.sqrt(r)<total) then
            finish=id total=d+math.sqrt(r)
        end
    end
    if not finish then return end
    local steps={}
    while finish and prev[finish] and #steps<140 do
        steps[#steps+1]=cells[finish]
        finish=prev[finish]
    end
    if finish~=start or #steps<2 then return end
    return {steps=steps,x=goal.x,z=goal.z,untiltime=GetTime()+math.min(460,36+total/3.5),distance=total}
end
function Trail.revisit(a,goal,purpose)
    local now,p=GetTime(),a.inst:GetPosition()
    if d2(p,goal)<33^2 then a.retrace=nil return goal end
    local track=a.retrace
    if track and (track.untiltime<=now or d2(track,goal)>9 or track.name~=purpose) then a.retrace=nil track=nil end
    if not track and (a.nextRetrace or 0)<=now then
        track=knownLine(a,goal)
        a.nextRetrace=now+6
        if track then
            track.name=purpose
            a.retrace=track
            print("[Campfire] CAVE_RETURN_PATH",a.key,purpose,#track.steps,math.floor(track.distance))
        end
    end
    if not track then return goal end
    local steps=track.steps
    local n=#steps
    -- Pick a visible shortcut to the most advanced reachable step.
    for k=math.max(1,n-6),n do
        if d2(steps[k],p)<30^2 and path(p,steps[k]) then
            while #steps>k do steps[#steps]=nil end
            break
        end
    end
    while #steps>0 and d2(steps[#steps],p)<8^2 do steps[#steps]=nil end
    local nextStep=steps[#steps]
    if not nextStep or d2(nextStep,p)>62^2 then a.retrace=nil return goal end
    if track.leg~=nextStep then
        track.leg=nextStep track.at=now
    elseif now-track.at>12 then
        a.retrace=nil a.nextRetrace=now+19
        return goal
    end
    return Vector3(nextStep.x,0,nextStep.z)
end
local rewards={1,11,24,30,38,42,48}
local function pick(a,kind,bias)
    local map=a.group.caveTrail
    if a.group.shard~="caves" or not map or not wanted[kind] then return end
    local p=a.inst:GetPosition()
    local mate=a.group[a.key=="lin" and "man" or "lin"]
    local best,top
    local now=GetTime()
    local start=key(p.x,p.z)
    local dist,prev=paths(map.cells,map.cells[start] and map.cells[start].seen and start or a.lastCaveCell or start)
    local origin=a.group.entry
    for id,o in pairs(map.cells) do
        if not o.seen and not o.checked and (o.retry or 0)<=now then
            local d=math.sqrt(d2(p,o))
            if d<19 and path(p,o) then o.checked=now
            elseif (d<720 or map.districts and d<1050 and dist[o.parent]) and (not a.failedPoint or (a.avoidUntil or 0)<now or d2(o,a.failedPoint)>20^2) then
                local reward=rewards[o.r] or 0
                local walks=dist[o.parent]
                local travel=walks and math.max(d,walks+16) or d
                local cost=travel*.039+math.max(0,travel-320)*.021+(o.tries or 0)*8+(not walks and d>45 and 6 or 0)
                local progress=math.min(d/28,1)*2
                if origin and d>0 then
                    progress=progress+math.max(-2,math.min(4,(math.sqrt(d2(origin,o))-math.sqrt(d2(origin,p)))/17))
                end
                if o.band==5 then progress=progress+(kind=="boss_minotaur" and 8 or 4.5) end
                local maze=map.maze
                if maze and kind=="boss_minotaur" then
                    progress=progress+math.max(0,32-math.sqrt(d2(o,maze))*.11-math.max(0,now-maze.t)*.012)
                end
                if o.band==2 then progress=progress+4 end
                if o.near then progress=progress+5 end
                if map.station and (kind=="fuelstatue" or kind=="gems" or kind=="thulecite") then
                    local r=math.sqrt(d2(o,map.station))
                    -- Mineral exploration radiates out from the actual last
                    -- workstation instead of returning to the entrance.
                    progress=progress+math.max(0,38-r*.102)
                    if r>420 and o.r<3 then cost=cost+12 end
                end
                if map.ruins and kind~="boss_minotaur" then
                    local r=math.sqrt(d2(o,map.ruins))
                    local age=math.max(0,now-map.ruins.t)
                    if r<230 and age<780 then
                        progress=progress+(24+math.max(0,14-r*.085))*(1-age/790)
                    elseif r>355 and age<240 and (o.band or 0)<5 then cost=cost+17 end
                end
                if kind~="boss_minotaur" and map.districts then
                    local memory=0
                    for _,m in ipairs(map.districts) do
                        local r=math.sqrt(d2(o,m))
                        if r<235 then
                            local weight=(kind=="altar" or kind=="broken") and 47 or 31
                            local value=weight+2*(m.quality or 1)-r*.108
                            if r>165 then value=value-(r-165)*.19 end
                            memory=math.max(memory,value)
                        end
                    end
                    if memory>0 then
                        -- Keep yesterday's fork in consideration even when
                        -- the current side branch led away from the ruins.
                        progress=progress+memory*(walks and 1 or .72)
                        if o.band==5 then progress=progress+7 end
                    end
                end
                local h=map.heart
                if h then
                    local away=math.sqrt(d2(o,h))
                    local age=math.max(0,now-h.t)
                    progress=progress+math.max(0,16-away*.069-age*.019)
                    if away>280 and age<175 and o.r<2 then cost=cost+7 end
                end
                local x,z=math.floor(o.x/size),math.floor(o.z/size)
                local explored=0
                for ix=x-1,x+1 do for iz=z-1,z+1 do
                    local neighbor=map.cells[ix.."/"..iz]
                    if neighbor and (neighbor.seen or neighbor.checked) then explored=explored+1 end
                end end
                cost=cost+explored*1.25
                if bias and d>0 then
                    local dx,dz=(o.x-p.x)/d,(o.z-p.z)/d
                    progress=progress+(dx*math.cos(bias)-dz*math.sin(bias))*((a.untilBearing or 0)>now and 6 or 2)
                end
                if mate and mate.search and d2(o,mate.search.point)<45^2 then cost=cost+11 end
                local s=reward+progress-cost
                if not best or s>top then best,top=o,s end
            end
        end
    end
    return best,top,prev,dist
end
function Trail.travel(a,destination)
    local line=a.caveRoute
    if not line or line.goal~=destination or line.due<GetTime() then return destination end
    local p=a.inst:GetPosition()
    while #line.steps>0 do
        local step=line.steps[#line.steps]
        if d2(p,step)<9^2 or d2(p,destination)<25^2 then table.remove(line.steps)
        elseif #line.steps>1 and d2(p,line.steps[#line.steps-1])<28^2 and path(p,line.steps[#line.steps-1]) then
            table.remove(line.steps)
        else return Vector3(step.x,0,step.z) end
    end
    a.caveRoute=nil
    return destination
end
function Trail.destination(a,kind)
    a.caveRoute=nil
    local site,score,prev,dist=pick(a,kind,a.searchHeading)
    if not site or score< -22 then return end
    local d=math.sqrt(d2(site,a.inst:GetPosition()))
    local goal=Vector3(site.x,0,site.z)
    local walked=dist[site.parent]
    if walked and d>45 then
        local steps={}
        local id=site.parent
        while id and prev[id] and #steps<90 do
            steps[#steps+1]=a.group.caveTrail.cells[id]
            id=prev[id]
        end
        if #steps>0 then a.caveRoute={goal=goal,steps=steps,due=GetTime()+math.min(235,22+walked/3.4)} end
    end
    site.tries=(site.tries or 0)+1
    site.retry=GetTime()+math.max(38,(walked or d)/3.6+20)
    if d>52 or site.r>=3 then print("[Campfire] CAVE_EDGE",a.key,site.r,math.floor(d),kind) end
    return goal
end
function Trail.describe(a,s,direction)
    local map=a.group.caveTrail
    if a.group.shard~="caves" or not map then return end
    local site=pick(a,"altar")
    local p=a.inst:GetPosition()
    s.at=hints[a.terrain] or "洞穴岔路"
    s.best=hints[map.peak] or "还没发现遗迹线索"
    if site then
        s.frontier={side=direction(site.x-p.x,site.z-p.z),steps=math.floor(math.sqrt(d2(p,site))),clue=hints[site.r] or "未探岔路"}
    end
end
return Trail
