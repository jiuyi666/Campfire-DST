-- Facts for the next planning turn. A route is a preference, never an item,
-- a claim to a finished building, or permission to spend a player's stock.
local Plans={}
local Vitals=require("campfire_vitals")
local tasks={
    gold={"goldnugget"},
    magic={"tophat","silk","rabbit","boards"},silk={"silk"},livewood={"livinglog"},
    shadow={"livinglog","purplegem","redgem","bluegem","nightmarefuel","petals_evil"},
    fuelgem={"nightmarefuel","petals_evil"},purple={"purplegem","redgem","bluegem"},
    thule={"thulecite","thulecite_pieces"},lantern={"lightbulb","lantern"},
    ancient={"thulecite","thulecite_pieces"},mail={"thulecite","nightmarefuel"},
    club={"livinglog","thulecite","nightmarefuel"},crown={"thulecite","nightmarefuel"},
}
local paths={
    tradeGold={part="goldnugget",sites={"pigking"}},
    living={part="livinglog",sites={"living"}},
    flowers={part="nightmarefuel",sites={"evil"}},
    nightmare={part="nightmarefuel",sites={"nightmare"}},
    ruinsFuel={part="nightmarefuel",sites={"fuelstatue","nightmare","grave"}},
    graves={part="purplegem",sites={"grave"}},
    ruinsGems={part="purplegem",sites={"gems","bishop"}},
    bishop={part="purplegem",sites={"bishop"}},
    weeds={part="purplegem",sites={"weed"}},
    silkWeed={part="silk",sites={"weed"}},
    lureSpider={part="silk",sites={"silkbeast","den"}},
    huntSpider={part="silk",sites={"silkbeast","den"}},
    statues={part="thulecite",sites={"fuelstatue","gems"}},
}
local function clock()
    return math.floor((TheWorld.state.cycles+TheWorld.state.time)*TUNING.TOTAL_DAY_TIME)
end
local function canUse(j,choice)
    for _,k in ipairs(tasks[j.goal] or {}) do if k==choice.part then return true end end
    return false
end
function Plans.select(a,method)
    local j=a.job
    local route=paths[method]
    if not j or j.noTrade and method=="tradeGold" or not route or not canUse(j,route) or j.emergency or j.engaged then return false end
    local now=clock()
    if j.source==method and now<(j.sourceUntil or 0)-15 then return true end
    j.previousSource=j.source or j.previousSource
    j.source=method
    j.sourceUntil=now+(method=="ruinsFuel" and 260 or 110)
    j.sourceSince=now
    a.search=nil a.way=nil a.knownAfter=0 a.retry=nil
    print("[Campfire] PLAN_ROUTE",a.key,j.goal,method,route.part)
    return true
end
function Plans.preferred(a,key)
    local j=a.job
    if not j or not j.source or not paths[j.source] then return end
    local option=paths[j.source]
    if clock()>=(j.sourceUntil or 0) or not canUse(j,option) then
        j.previousSource=j.source j.source=nil
        return
    end
    if key and key~=option.part then return end
    return option,j.source
end
-- Remember an unfinished objective across voluntary breaks. Resume by
-- reassessing live supplies, since a teammate may have finished it meanwhile.
function Plans.pause(a,replacement)
    local j=a.job
    if not j or j.directed or j.emergency or not tasks[j.goal] or replacement==j.goal or
        not (a.group.journey and a.group.journey.active) then return end
    a.backlog={goal=j.goal,missing=a.need or "",short=a.deficit or 0,paused=clock(),
        via=j.source or j.previousSource,reason=replacement}
    print("[Campfire] PLAN_PAUSE",a.key,j.goal,replacement)
end
function Plans.resume(a,goal)
    if not a.backlog or a.backlog.goal~=goal then return end
    if a.job then a.job.previousSource=a.backlog.via end
    a.backlog=nil
    print("[Campfire] PLAN_RETURN",a.key,goal)
end
function Plans.observe(a,data)
    local old,j=a.backlog,a.job
    local now=clock()
    if old and data.active and tasks[old.goal] and now>=old.paused and now-old.paused<5*TUNING.TOTAL_DAY_TIME then
        data.unfinished={goal=old.goal,missing=old.missing,short=old.short,via=old.via,reason=old.reason,age=now-old.paused}
    end
    if not j or j.emergency or not tasks[j.goal] then return end
    local first=not j.probe
    local p=j.probe or {start=now,last=now,counts={}}
    j.probe=p
    local progress
    for _,key in ipairs(tasks[j.goal]) do
        local amount=Vitals.count(a.inst,key)
        if not first and amount>(p.counts[key] or 0) then progress=key end
        p.counts[key]=math.max(amount,p.counts[key] or 0)
    end
    if progress then
        p.last=now p.gain=progress
        -- Only actual inventory gains can extend the time spent on a project.
        if not j.directed and now-p.start<2*TUNING.TOTAL_DAY_TIME then
            j.reviewUntil=math.max(j.reviewUntil or 0,GetTime()+175)
        end
    end
    local _,source=Plans.preferred(a)
    data.pursuit={goal=j.goal,missing=a.need or "",short=a.deficit or 0,age=math.max(0,now-p.start),
        idle=math.max(0,now-p.last),gain=p.gain,source=source,previous=j.previousSource,
        canDescend=data.canDescend,fetching=j.fetchFuel==true or j.fetchGem==true,readyToFight=a.inst.components.sanity:IsCrazy(),
        waiting=a.problem or ""}
end
return Plans
