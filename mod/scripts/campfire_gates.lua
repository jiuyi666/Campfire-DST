-- Remember what each route led to after the team really used a portal.
-- Never read the generation seed, a map graph, or destinations in another shard.
local Gates={}
local Nav=require("campfire_navigation")
local function distance(p,q) return math.sqrt((p.x-q.x)^2+(p.z-q.z)^2) end
local function key(p) return tostring(math.floor(p.x+.5))..":"..tostring(math.floor(p.z+.5)) end
local function tick()return math.floor((TheWorld.state.cycles+TheWorld.state.time)*TUNING.TOTAL_DAY_TIME) end
function Gates.arrive(g,tour)
    local j=g.journey
    if not j or not j.active or not tour then return end
    j.gates=j.gates or {}
    if g.shard=="caves" then
        if not tour.x or not tour.z then return end
        local k=key(tour)
        local prev=j.gates[k]
        if not prev then
            prev={x=tour.x,z=tour.z,tries=0,peak=0,weak=0,gate=tour.gate}
            j.gates[k]=prev
        end
        j.routeIn={key=k,begin=tick(),peak=0,far=0,first=prev.peak,light=tour.goal=="lantern"}
        prev.trips=(prev.trips or 0)+1
        print("[Campfire] GATE_ENTRY",tour.gate or "-",prev.trips,prev.peak)
        return
    end
    local trip=j.routeIn
    j.routeIn=nil
    local rec=trip and j.gates[trip.key]
    if not rec then return end
    local duration=math.max(0,tick()-trip.begin)
    if not trip.light and (duration>=76 or trip.far>=75) then
        rec.tries=rec.tries+1
        if trip.peak>=5 or trip.peak>trip.first then rec.weak=0 else rec.weak=math.min(rec.weak+1,5) end
    end
    rec.last=tick()
    rec.peak=math.max(rec.peak,trip.peak)
    if trip.oreDistance then rec.oreDistance=math.min(rec.oreDistance or math.huge,trip.oreDistance) end
    if trip.altarDistance then rec.altarDistance=math.min(rec.altarDistance or math.huge,trip.altarDistance) end
    print("[Campfire] GATE_RETURN",rec.gate or "-",duration,trip.peak,rec.weak,math.floor(trip.far))
end
function Gates.clue(g,p,rank)
    local j=g.journey
    local trip=j and j.routeIn
    if not trip or not g.entry then return end
    local advance=distance(p,g.entry)
    trip.far=math.max(trip.far,advance)
    if rank>=6 then trip.oreDistance=math.min(trip.oreDistance or math.huge,math.floor(advance)) end
    if rank==7 then trip.altarDistance=math.min(trip.altarDistance or math.huge,math.floor(advance)) end
    trip.peak=math.max(trip.peak,rank)
end
local function compare(a)
    local g,i=a.group,a.inst
    local j=g.journey
    if not j or not j.active or g.shard~="surface" or not j.gates or not next(j.gates) or not g.land then return end
    local p=i:GetPosition()
    local best,score,unvisited,clue,nearest,seen
    local existing={}
    local function check(o,open)
        if not o.x or not o.z or o.retry and o.retry>GetTime() then return end
        local k=key(o)
        if existing[k] then return end
        local rank=j.gates[k]
        local d=distance(o,p)
        local r=rank and rank.peak or 0
        if d>(r>=5 and 665 or 440) then return end
        existing[k]=true
        seen=(seen or 0)+1
        local visits=rank and rank.tries or 0
        local repeats=rank and rank.weak or 0
        local work=rank and (rank.altarDistance or rank.oreDistance)
        local estimate=math.floor(d+(work or 0))
        local choice={x=o.x,z=o.z,range=math.floor(d),rank=r,uses=visits,miss=repeats,gate=rank and rank.gate or nil,
            cave=work,estimate=estimate}
        if not nearest or d<nearest.range then nearest=choice end
        if visits==0 and (not unvisited or d<unvisited.range) then unvisited=choice end
        if r>=2 and (not clue or r>clue.rank or r==clue.rank and estimate<clue.estimate) then clue=choice end
        -- A station or ancient floor is a strong lead. Short raids for bulbs
        -- do not disqualify an entrance. Penalise repeated empty surveys.
        local value=(r==7 and 1980 or r>=5 and 1400 or r>=3 and 495 or r==2 and 165 or r*35)+
            (visits==0 and 120 or 0)+(open and 16 or 0)-estimate-math.min(3,repeats)*(r>=5 and 0 or 170)
        if not score or value>score then best=choice score=value end
    end
    for _,k in ipairs({"down","sink"}) do
        for _,o in pairs(g.land[k] or {}) do check(o,k=="down") end
    end
    for _,o in pairs(j.gates) do check(o,true) end
    if seen and seen>1 then return {best=best,clue=clue,other=unvisited,near=nearest,count=seen} end
end
local groups={descend=true,ancient=true,mail=true,club=true,crown=true,thule=true}
function Gates.describe(a,data)
    if not a.job or not groups[a.job.goal] then return end
    local route=compare(a)
    if route then
        data.gates={seen=route.count,shortest=route.near.range,stale=route.near.miss,
            best=route.clue and route.clue.rank or 0,toClue=route.clue and route.clue.range,
            fresh=route.other and route.other.range,fromClue=route.clue and route.clue.cave,
            nearRank=route.near.rank,fromNear=route.near.cave}
    end
end
function Gates.select(a,method)
    if not a.job or not groups[a.job.goal] or a.job.directed or a.job.emergency or
        a.group.passage or a.group.shard~="surface" then return false end
    local k=({otherGate="other",ruinsGate="clue",closeGate="near"})[method]
    if not k then return false end
    local choices=compare(a)
    if not choices or not choices[k] then return false end
    if not a.job.gateTrail then a.job.entryChoice=k end
    return true
end
function Gates.follow(a)
    local j,g,i,now=a.job,a.group,a.inst,GetTime()
    if not j or not groups[j.goal] or j.directed or j.emergency or g.shard~="surface" or g.passage or
        not g.journey or not g.journey.active or not g.independent or j.normalGate then return false end
    if not j.gateTrail then
        local routes=compare(a)
        if not routes then return false end
        local choice=routes[j.entryChoice or "best"] or routes.best
        if not choice or choice.range<25 or choice.range>280 and
            (i.components.hunger.current<72 or i.cf.temperature<13 or not TheWorld.state.isday) then
            j.normalGate=true
            return false
        end
        choice.untiltime=now+choice.range/3.5+38
        j.gateTrail=choice
        print("[Campfire] GATE_ROUTE",a.key,j.entryChoice or "best",choice.gate or "-",choice.rank,choice.range,choice.miss)
    end
    local goal=j.gateTrail
    local d=distance(i:GetPosition(),goal)
    if d<24 or now>goal.untiltime or i.cf.temperature<9 or i.components.hunger.current<48 then
        j.normalGate=true j.gateTrail=nil a.knownAfter=0
        if d<24 then a.way=nil end
        return false
    end
    a.stage=goal.rank>=5 and "回到通向远古区的洞口" or goal.uses>0 and "去上回有线索的洞口" or "换个没探过的洞口"
    if a.target then a.stop(a) end
    Nav.steer(a,Nav.home(a,Vector3(goal.x,0,goal.z)))
    return true
end
return Gates
