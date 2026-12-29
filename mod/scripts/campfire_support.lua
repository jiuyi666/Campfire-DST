-- Offers of help are made from a currently reported shortage. The model can
-- choose a different project. Only a physical item exchange fulfils an offer.
local Vitals=require("campfire_vitals")
local Survival=require("campfire_survival")
local Support={}
local raw={cutgrass=6,twigs=5,log=8,rocks=6,flint=3,goldnugget=3,ice=6}
local special={spidergland=1,petals_evil=4,silk=6,livinglog=3,nightmarefuel=7,redgem=1,bluegem=1,purplegem=1,lightbulb=4,thulecite=4,marble=6,pigskin=2}
local protected={lightbulb=2,cutgrass=3,twigs=3,log=2,flint=1,ice=2}
local function other(a)
    local m=a.group[a.key=="lin" and "man" or "lin"]
    if not m or not m.inst:IsValid() or m.inst.cf.down or m.paused or m.duel or m.bell or
        (a.group.mode=="spatial" and not a.inst:IsNear(m.inst,20)) then return end
    return m
end
local function original(m)
    return m and (m.suspended and m.suspended.job or m.job)
end
local function enough(i,k) return math.max(0,Vitals.count(i,k)-(protected[k] or 0)) end
-- Radio reports are scoped to the current travelling group. They describe
-- materials that can actually be shared and never grant remote possession.
local resources={"horrorfuel","voidcloth","voidcloth_boomerang","lightbulb","shadowheart","fossil_piece","atrium_key","purpleamulet","purplegem","bluegem","redgem","livinglog","nightmarefuel","petals_evil","thulecite","thulecite_pieces","silk","rabbit","tophat","boards","gears"}
local research={magic=true,shadow=true,crown=true,mail=true,club=true}
local gather={silk="silk",livewood="livinglog",fuelgem="nightmarefuel",purple="purplegem",thule="thulecite"}
function Support.spareBulbs(m,recipient)
    local n=Vitals.count(m.inst,"lightbulb")
    local keep=2
    if m.group.shard=="surface" and recipient and recipient.inst and not Vitals.bag(recipient.inst).lantern then
        local battery=Vitals.bag(m.inst).lantern_pct or 0
        if battery>=65 then keep=0 elseif battery>=44 then keep=1 end
    end
    return math.max(0,n-keep)
end
local function available(m,key,request)
    if not m or m.request or m.drops or m.prey then return 0 end
    local j=original(m)
    if j and (j.directed or j.joint or j.jointHerd or j.fromBag or j.goal=="raid" or
        j.goal=="assist" and (not j.offer or j.offer.who~=request.key or j.offer.name~=key)) then return 0 end
    if j and research[j.goal] and not (request.job and request.job.directed) then
        if j.goal=="shadow" and (key=="livinglog" or key=="nightmarefuel" or key=="purplegem" or key=="redgem" or key=="bluegem" or key=="petals_evil") or
            j.goal=="magic" and (key=="rabbit" or key=="boards" or key=="silk" or key=="tophat") or
            (j.goal=="mail" or j.goal=="crown" or j.goal=="club") and (key=="nightmarefuel" or key=="thulecite" or key=="livinglog") then return 0 end
    end
    if key=="lightbulb" then return Support.spareBulbs(m,request) end
    return enough(m.inst,key)
end
local function allocated(m,k)
    local j=original(m)
    if not j or j.directed or j.fromBag or j.joint or not m or m.inst.cf.down then return 0 end
    if j.goal=="shadow" and (k=="redgem" or k=="bluegem" or k=="purplegem" or k=="livinglog" or k=="nightmarefuel" or k=="petals_evil")
       or j.goal=="magic" and (k=="rabbit" or k=="silk" or k=="tophat" or k=="boards") then
        return Vitals.count(m.inst,k)
    end
    return 0
end
function Support.covered(a,k)
    local m=other(a)
    return math.max(0,allocated(m,k)-available(m,k,a))
end
function Support.pool(a)
    local m=other(a)
    local lockers=Survival.stores(a.group)
    local team={mate={},box={},prepared={}}
    if m then
        team.role=m.key
        team.distance=math.floor(math.sqrt(a.inst:GetDistanceSqToInst(m.inst)))
        team.job=original(m) and original(m).goal or ""
    end
    for _,key in ipairs(resources) do
        local n=available(m,key,a)
        if n>0 then team.mate[key]=n end
        local reserved=math.max(0,allocated(m,key)-n)
        if reserved>0 then team.prepared[key]=reserved end
        for _,storage in ipairs(lockers) do
            local stock=Survival.available(storage,key)
            if stock>0 then team.box[key]=(team.box[key] or 0)+stock end
        end
    end
    return team
end
function Support.total(a,key)
    local sum=Vitals.count(a.inst,key)+available(other(a),key,a)
    for _,storage in ipairs(Survival.stores(a.group)) do sum=sum+Survival.available(storage,key) end
    return sum
end
-- The builder walks to the carrier. A short, renewable invitation lets a
-- free carrier meet halfway. It expires if the builder replans or gets hurt.
function Support.meet(a,key,n,ops)
    local m=other(a)
    local j=a.job
    if not j or (a.meetAfter or 0)>GetTime() or not m or m.hazard or m.caution or m.suspended or m.job and m.job.emergency then return end
    local spare=available(m,key,a)
    if spare<1 then return end
    local distance=math.sqrt(a.inst:GetDistanceSqToInst(m.inst))
    local underway=m.job and m.job.goal=="assist"
    local lamp=key=="lightbulb" and a.group.shard=="surface" and not Vitals.bag(a.inst).lantern and
        (j.goal=="lantern" or j.goal=="descend" or j.fetchGem or j.fetchFuel or a.group.passage or research[j.goal])
    if distance>42 and not (lamp or research[j.goal] or j.directed or underway or j.method=="askMate") then return end
    if distance>700 or distance>20 and (a.inst.components.hunger.current<42 or a.inst.cf.temperature<7) then return end
    if m.job and m.job.goal==j.goal and not (lamp or j.directed or underway) then return end
    local now=GetTime()
    local r=a.meeting
    if not r or r.job~=j.serial or r.key~=key or r.mate~=m.key then
        r={job=j.serial,key=key,mate=m.key,last=now,best=distance,limit=now+45+distance/2.7}
        a.meeting=r
        print("[Campfire] MEET",a.key,m.key,key,n,math.floor(distance))
    end
    if distance+1<r.best then r.best=distance r.last=now end
    if now>r.limit or now-r.last>24 then
        a.meeting=nil a.meetAfter=now+35 m.invite=nil
        return
    end
    a.stage="跟"..(m.key=="lin" and "林野" or "小满").."凑"..Vitals.label(key)
    if a.target then a.stop(a) end
    if not underway and (not m.job or gather[m.job.goal] or not m.job.project) then
        m.invite={who=a.key,key=key,job=j.serial,expires=now+1.8}
    end
    if distance<6 and not underway then m.waitfor=now+1.1 end
    if not a.approach(a,m.inst,2.15) then return false end
    if underway then return false end
    local got=ops.transfer(m,a,key,math.min(spare,n))
    m.waitfor=nil m.invite=nil a.meeting=nil
    if got>0 then
        a.stop(a) a.noProgress=now
        if lamp then print("[Campfire] LAMP_LINK",m.key,a.key,got,Vitals.count(m.inst,key)) end
        if m.job and gather[m.job.goal]==key and not m.job.directed then
            m.job.contributed=(m.job.contributed or 0)+got
        end
        return false
    end
    a.meetAfter=now+10
end
function Support.respond(a)
    local ticket=a.invite
    if not ticket then return false end
    local m=other(a)
    local i=a.inst
    if not m or not m.job or m.job.serial~=ticket.job or m.need~=ticket.key or ticket.who~=m.key or
        ticket.expires<GetTime() or available(a,ticket.key,m)<1 or a.request or a.suspended or a.duel or a.bell or a.prey or
        a.hazard or a.caution or a.drops or a.fishing or a.lootSpot or a.group.passage or a.paused or
        a.action=="stay" or a.action=="guard" or a.action=="escort" or a.job and (a.job.directed or a.job.emergency or a.job.goal=="assist") or
        i.components.hunger.current<44 or i.cf.temperature<9 or Vitals.dark(i) then a.invite=nil return false end
    if i.sg:HasStateTag("busy") then return true end
    if a.target then a.stop(a) if a.job then a.action="mission" end end
    a.stage="把"..Vitals.label(ticket.key).."带给搭档"
    a.approach(a,m.inst,2.15)
    return true
end
function Support.offer(a)
    local m=other(a)
    local job=original(m)
    if not m or not job or m.suspended or job.goal=="assist" or job.joint or job.jointHerd or job.emergency
        or not (job.directed or job.project or job.method=="askMate") or job.fromBag or not m.need or not m.deficit or m.deficit<=0 then return end
    if job.recipient==a.key or (a.assistAfter or 0)>GetTime() then return end
    local k=m.need
    local limit=raw[k] or special[k]
    if not limit then return end
    local have=available(a,k,m)
    if k=="lightbulb" and a.group.shard~="caves" and have==0 then return end
    if k=="thulecite" and a.group.shard~="caves" and have==0 then return end
    if k=="ice" and TheWorld.state.issummer and have==0 then return end
    if special[k] and have==0 and k~="silk" and k~="livinglog" and k~="lightbulb" and k~="marble" then return end
    local distance=math.floor(math.sqrt(a.inst:GetDistanceSqToInst(m.inst)))
    if distance>480 or a.inst.components.hunger.current<55 or a.inst.cf.temperature<10 then return end
    return {who=m.key,name=k,count=math.min(limit,m.deficit),carried=have,forGoal=job.goal,distance=distance,serial=job.serial}
end
function Support.start(a)
    local j=a.job
    j.offer=j.offer or Support.offer(a)
    if j.offer then
        j.assistUntil=GetTime()+math.min(250,95+j.offer.distance/3.5)
        j.target=j.offer.count
        print("[Campfire] ASSIST_BEGIN",a.key,j.offer.who,j.offer.name,j.target)
    end
end
function Support.step(a,ops,research,finish)
    local j,i=a.job,a.inst
    local m=other(a)
    local job=original(m)
    local req=j.offer
    local function done(why)
        a.assistAfter=GetTime()+24
        return finish(a,why)
    end
    if not req or not m or not job or job.goal~=req.forGoal or job.serial~=req.serial or m.key~=req.who or
        j.assistUntil and GetTime()>j.assistUntil then return done("搭档手上的活变了，我先留着物资") end
    if m.suspended then
        if not j.waitSince then j.waitSince=GetTime() end
        if GetTime()-j.waitSince>12 then return done("等搭档缓过来再接着帮") end
    else
        j.waitSince=nil
        if m.need~=req.name or not m.deficit or m.deficit<=0 then return done("搭档已经有办法了，多的东西我留着") end
    end
    local key=req.name
    local needed=math.max(1,math.min(req.count,m.deficit or req.count))
    local free=enough(i,key)
    if free==0 or free<needed and not i:IsNear(m.inst,20) and not j.assistReturning then
        local want=needed+(protected[key] or 0)
        if special[key] then research.obtain(a,key,want,ops)
        else ops.resource(a,key,want) end
        return
    end
    j.assistReturning=true
    a.stage="给"..(m.key=="lin" and "林野" or "小满").."送"..Vitals.label(key)
    if a.target then a.stop(a) end
    if i:IsNear(m.inst,6) and not m.duel and not m.prey then m.waitfor=GetTime()+1.1 end
    if not a.approach(a,m.inst,2.15) then return end
    local n=ops.transfer(a,m,key,math.min(free,needed))
    m.waitfor=nil
    if n==0 then return done("搭档背包没有合适的空位") end
    j.done=n
    m.retry=nil
    if m.job then m.job.waitingUntil=nil end
    m.reviewAt=GetTime()+1
    print("[Campfire] ASSIST_GIVEN",a.key,m.key,key,n)
    return done(a.trade)
end
return Support
