-- A world-local record of observable progress. Asking for graduation opts into
-- long-range exploration. Merely seeing an epic never authorizes or credits a kill.
local Journey={}
local catalogue={
    {"deerclops","独眼巨鹿","winter"},{"bearger","熊獾","autumn"},{"moose","麋鹿鹅","spring"},{"antlion","蚁狮","summer"},
    {"dragonfly","龙蝇","lava"},{"beequeen","蜂王","hive"},{"toadstool","毒菌蟾蜍","caves"},{"toadstool_dark","悲惨的毒菌蟾蜍","caves"},
    {"leif","树精守卫","forest"},{"spiderqueen","蜘蛛女王","forest"},{"lordfruitfly","果蝇王","farm"},{"warg","座狼","hunt"},
    {"klaus","克劳斯","winter"},{"eyeofterror","恐怖之眼","terrarium"},{"twinofterror1","激光眼","terrarium"},{"twinofterror2","魔焰眼","terrarium"},
    {"daywalker","梦魇疯猪","caves"},{"daywalker2","拾荒疯猪","scrap"},{"sharkboi","大霜鲨","ocean"},
    {"malbatross","邪天翁","ocean"},{"crabking","帝王蟹","ocean"},{"minotaur","远古守护者","ruins"},
    {"shadow_knight","暗影骑士","chess"},{"shadow_bishop","暗影主教","chess"},{"shadow_rook","暗影战车","chess"},
    {"stalker","复活的骨架","fossils"},{"stalker_forest","森林骨架","fossils"},{"stalker_atrium","远古织影者","ruins"},
    {"alterguardian_phase1","天体英雄","moon"},{"alterguardian_phase1_lunarrift","天体仇灵","rift"},{"alterguardian_phase4_lunarrift","天体后裔","rift"},
    {"mutatedbearger","装甲熊獾","rift"},{"mutateddeerclops","晶体独眼巨鹿","rift"},{"mutatedwarg","附身座狼","rift"},
    {"worm_boss","巨大洞穴蠕虫","caves"},{"worm_boss_shadow","枯萎洞穴巨虫","rift"},{"bat_boss_shadow","枯萎猎犬蝙蝠","rift"},
    {"rocky_boss_shadow","枯萎岩石大师","rift"},{"shrouden","暗影憎恶","rift"},{"charlie_boss","藏影女王","rift"},
    {"vault_pillar_guard","远古戍卫塔","vault"},{"wagboss_robot","战争瓦器人","vault"}
}
local index={}
for _,row in ipairs(catalogue) do index[row[1]]={name=row[2],where=row[3]} end
local alias={leif_sparse="leif",goose="moose",alterguardian_phase2="alterguardian_phase1",alterguardian_phase3="alterguardian_phase1"}
local transitions={alterguardian_phase1=true,alterguardian_phase2=true}
local sciences={"researchlab","researchlab2","researchlab4","researchlab3","ancient_altar"}
local gear={"ruinshat","armorruins","ruins_bat"}
local events={researchlab="科学机器",researchlab2="炼金引擎",researchlab4="灵子分解器",researchlab3="暗影操控器",
    ancient_altar="完整远古伪科学站",ruinshat="铥矿皇冠",armorruins="铥矿甲",ruins_bat="铥矿棒"}
local function clock()
    return math.floor(((TheWorld.state.cycles or 0)+(TheWorld.state.time or 0))*(TUNING.TOTAL_DAY_TIME or 480))
end
local function state(g)
    g.journey=g.journey or {started=clock(),active=false,done={},seen={},counters={},deaths=0}
    return g.journey
end
function Journey.id(e)
    if e and (e.prefab=="worm_boss_dirt" or e.prefab=="worm_boss_shadow_dirt") and e.worm and e.worm:IsValid() then
        return e.worm.prefab
    end
    return e and (alias[e.prefab] or e.prefab)
end
function Journey.name(id) return events[id] or index[id] and index[id].name or id end
function Journey.begin(g)
    local j=state(g)
    if not j.active then
        j.active=true
        j.began=j.began or clock()
        print("[Campfire] JOURNEY","begin",g.session,g.lin and g.man and "both" or g.lin and "lin" or "man",TheWorld.state.cycles+1)
    end
    return j
end
function Journey.pause(g)
    local j=state(g)
    j.active=false
    print("[Campfire] JOURNEY","pause",g.session)
end
-- Keep participation on the particular living target. Another deerclops
-- or a different party must not inherit credit for an earlier skirmish.
function Journey.hit(a,e,hpBefore)
    if not e or not e:IsValid() or not index[Journey.id(e)] or not e.components.health or
        e.components.health.currenthealth>=hpBefore then return end
    local id=a.group.session
    if not id then return end
    e.cfCrewHits=e.cfCrewHits or {}
    local participants=e.cfCrewHits[id] or {}
    e.cfCrewHits[id]=participants
    participants[a.key]=participants[a.key] or TheWorld.state.cycles+1
end
function Journey.mark(a,id,verb,e)
    local g=a.group
    local j=state(g)
    if not (index[id] or events[id]) then return end
    if not e or not e:IsValid() or Journey.id(e)~=id then return end
    if index[id] then
        if (id=="worm_boss" or id=="worm_boss_shadow") and e.prefab~=id then return end
        local life=e.components.health
        if not life or transitions[e.prefab] then return end
        if id=="alterguardian_phase1_lunarrift" then
            if verb~="defeat" or life.currenthealth>1 or not e.sg or e.sg.currentstate.name~="captured" or
                not a.duel or a.duel.caughtGuardian~=e.GUID or not (e.cfCrewHits and e.cfCrewHits[g.session]) then return end
        elseif verb=="defeat" then
            local lost=(id=="daywalker" or id=="daywalker2") and e.defeated or
                id=="sharkboi" and (e.sg and e.sg:HasStateTag("defeated") or e.components.trader~=nil)
            if not lost or life.currenthealth>1 or
                not a.duel or a.prey~=e or a.duel.finalBlow~=e.GUID then return end
        elseif verb~="kill" or not life:IsDead() then return end
    elseif verb=="equip" then
        if not e.components.inventoryitem or e.components.inventoryitem.owner~=a.inst then return end
    elseif id=="ancient_altar" then
        if not e.components.prototyper or (e.components.prototyper.trees.ANCIENT or 0)<4 or not a.inst:IsNear(e,5) then return end
    elseif verb~="build" or not e.components.prototyper or not a.inst:IsNear(e,5) then return end
    if id=="minotaur" and verb=="kill" then
        local p=e:GetPosition()
        j.guardPrize={x=p.x,z=p.z,zone=g.shard,owner=a.key,seenAt=GetTime()}
    end
    j.counters[id]=(j.counters[id] or 0)+1
    if j.done[id] then return end
    local now=clock()
    j.done[id]={day=TheWorld.state.cycles+1,at=now,elapsed=math.max(0,now-(j.began or j.started)),role=a.key,
        zone=g.shard,via=verb,prefab=e.prefab}
    if verb=="kill" or verb=="defeat" then
        local crew=e.cfCrewHits and e.cfCrewHits[g.session]
        local partner=a.key=="lin" and "man" or "lin"
        if crew and crew[partner] then
            j.done[id].assistDay=crew[partner]
            print("[Campfire] TEAM_FINISH",partner,a.key,id,crew[partner],j.done[id].day,e.GUID)
        end
    end
    print("[Campfire] ACHIEVED",a.key,id,verb,j.done[id].day,j.done[id].elapsed,g.shard)
    a.event=((verb=="kill" or verb=="defeat") and "击败" or verb=="visit" and "抵达" or "做好")..Journey.name(id)
    if verb=="visit" and id=="ancient_altar" then a.milestone="ancient"
    elseif verb=="equip" and (id=="ruinshat" or id=="armorruins" or id=="ruins_bat") then a.milestone=id
    elseif verb=="kill" or verb=="defeat" then
        a.milestone="victory"
        local p=e:GetPosition()
        a.lootSpot={x=p.x,z=p.z,after=GetTime()+2.2,untiltime=GetTime()+17,boss=id}
        if id=="shadow_rook" or id=="shadow_bishop" or id=="shadow_knight" then
            print("[Campfire] CHESS_FELL",a.key,id,e.level or 0)
            a.lootSpot.evolved=e.level==3
        end
        print(verb=="kill" and "[Campfire] BOSS_KILL" or "[Campfire] BOSS_DEFEAT",a.key,id,e.GUID,math.floor(a.inst.components.health.currenthealth),j.done[id].day)
    end
end
function Journey.kill(a,e)
    if not e or not e:IsValid() or not index[Journey.id(e)] then return end
    if e.prefab=="stalker_atrium" and e.IsAtriumDecay and e:IsAtriumDecay() then return end
    if e.prefab=="klaus" and e.IsUnchained and not e:IsUnchained() then return end
    Journey.mark(a,Journey.id(e),"kill",e)
end
function Journey.note(a,e)
    local id=Journey.id(e)
    if not index[id] or (not e.components.health and id~="antlion") or
       (e.components.health and e.components.health:IsDead()) then return end
    local g=a.group
    local p=e:GetPosition()
    local j=state(g)
    j.seen[id]={x=p.x,z=p.z,at=clock(),zone=g.shard,season=TheWorld.state.season}
end
function Journey.loss(a)
    local s=state(a.group) s.deaths=s.deaths+1
    print("[Campfire] DOWN",a.key,TheWorld.state.cycles+1,s.deaths)
end
local roamingDays={leif=1,warg=1,spiderqueen=2,lordfruitfly=1,moose=3,deerclops=1.5,bearger=2,
    eyeofterror=1,twinofterror1=1,twinofterror2=1,mutatedwarg=1,mutatedbearger=1,mutateddeerclops=1}
local seasons={deerclops="winter",moose="spring",antlion="summer",klaus="winter"}
function Journey.currentSighting(g,id)
    local j=state(g)
    local o=j.seen[id]
    if not o or o.zone~=g.shard then return end
    local age=math.max(0,clock()-(o.at or 0))
    if age>8 and seasons[id] and TheWorld.state.season~=seasons[id] then return end
    if roamingDays[id] and age>roamingDays[id]*TUNING.TOTAL_DAY_TIME then return end
    return o
end
function Journey.summary(g)
    local j=state(g)
    local tech,bosses,items=0,0,0
    local nextStep
    for _,id in ipairs(sciences) do
        if j.done[id] then tech=tech+1 elseif not nextStep then nextStep=id end
    end
    for _,id in ipairs(gear) do
        if j.done[id] then items=items+1 elseif not nextStep then nextStep=id end
    end
    local spotted,ids={},{}
    for _,row in ipairs(catalogue) do
        local id=row[1]
        if j.done[id] then bosses=bosses+1
        elseif Journey.currentSighting(g,id) then table.insert(spotted,row[2]) table.insert(ids,id) end
    end
    return {active=j.active,tech=tech,items=items,kills=bosses,required=#catalogue,down=j.deaths,
        seen=spotted,ids=ids,stage=nextStep and Journey.name(nextStep) or (bosses==#catalogue and "科技、装备和首领目标全部达成" or "继续寻找未完成的首领"),
        text="科技 "..tech.."/5  远古装备 "..items.."/3  首领记录 "..bosses.."/"..#catalogue.."  倒地 "..j.deaths}
end
Journey.catalogue=catalogue
Journey.index=index
Journey.tech=sciences
Journey.gear=gear
Journey.state=state
return Journey
