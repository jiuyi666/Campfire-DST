-- A selected encounter has an identity and location. Keep travel, equipment,
-- withdrawal and kill accounting separate from attacks. No scripted damage.
local Vitals=require("campfire_vitals")
local Survival=require("campfire_survival")
local Journey=require("campfire_journey")
local Craft=require("campfire_craft")
local Nav=require("campfire_navigation")
local Kite=require("campfire_kite")
local Activity=require("campfire_activity")
local Encounters=require("campfire_encounters")
local Chess=require("campfire_chess")
local Burrow=require("campfire_burrow")
local Raid={}
local function valid(e) return e and e:IsValid() and not e:IsInLimbo() end
local function alive(e)
    return valid(e) and not e.defeated and not (e.prefab=="sharkboi" and e.components.trader) and e.components.health and not e.components.health:IsDead() and
        not e:HasTag("player") and not e:HasTag("campfire_friend") and not e:HasTag("companion") and
        (not e.components.follower or not e.components.follower:GetLeader())
end
local function kind(e) return e.sg and e.sg.currentstate and e.sg.currentstate.name or "" end
local triggers={sharkboi={"icehole"},warg={"tracks"},klaus={"sack"},beequeen={"queenHive"},toadstool={"toad"},toadstool_dark={"toad"},dragonfly={"dragonpit"},eyeofterror={"terrarium"},
    twinofterror1={"terrarium"},twinofterror2={"terrarium"},daywalker={"pillar"},stalker_atrium={"gate","atrium"}}
local cave={minotaur=true,stalker=true,stalker_atrium=true,toadstool=true,toadstool_dark=true,daywalker=true,worm_boss=true,
    worm_boss_shadow=true,bat_boss_shadow=true,rocky_boss_shadow=true,shrouden=true,charlie_boss=true}
local guarding={beequeen={beeguard=true},dragonfly={lavae=true},spiderqueen={spider=true,spider_warrior=true},
    warg={hound=true,firehound=true,icehound=true},moose={mossling=true},lordfruitfly={fruitfly=true},
    stalker_atrium={stalker_minion=true,stalker_heart=true},eyeofterror={eyeofterror_mini=true},toadstool={mushroomsprout=true}}
local heads={"lunarplanthat","voidclothhat","dreadstonehat","ruinshat","footballhat","wathgrithrhat"}
local bodies={"armor_lunarplant","armor_voidcloth","armordreadstone","armormarble","armorruins","armorwood"}
local blades={"sword_lunarplant","voidcloth_scythe","ruins_bat","nightsword","hambat","tentaclespike","spear"}
local function first(i,choices)
    for _,name in ipairs(choices) do
        local item=Vitals.usableGear(i,name)
        if item then return item end
    end
end
local function remaining(item)
    return item and item.components.armor and item.components.armor:GetPercent() or 0
end
local function protection(i,slot) return remaining(i.components.inventory:GetEquippedItem(slot)) end
local function swap(a,slot,gear)
    local i=a.inst
    local inv=i.components.inventory
    local current=inv:GetEquippedItem(slot)
    local best,score=nil,-1
    local currentpct=remaining(current)
    local grade=40
    for rank,k in ipairs(gear) do if current and current.prefab==k then grade=rank end end
    for _,item in pairs(inv.itemslots) do
        if item.components.armor then
            for rank,k in ipairs(gear) do
                local pct=remaining(item)
                if item.prefab==k and pct>0 and (not current or currentpct<.12 and pct>currentpct or rank<grade and pct>.25) then
                    local value=pct+(4-rank)*.34
                    if value>score then best,score=item,value end
                end
            end
        end
    end
    if best and best.components.equippable and inv:Equip(best) then
        print("[Campfire] REARM",a.key,best.prefab,math.floor(100*remaining(best)))
        return true
    end
    return false
end
local function keepShade(a)
    if a.duel or a.prey or (a.helmetUntil or 0)>GetTime() then return false end
    local hat=a.inst.components.inventory:GetEquippedItem(EQUIPSLOTS.HEAD)
    return hat and (hat.prefab=="strawhat" or hat.prefab=="eyebrellahat" or hat.prefab=="icehat") and
        (a.inst.cf.temperature>36 or (TheWorld.state.temperature or 0)>42)
end
local function resuit(a)
    if a.duel or a.prey or alive(a.giant) and a.inst:IsNear(a.giant,27) then a.helmetUntil=GetTime()+5 end
    return swap(a,EQUIPSLOTS.BODY,bodies) or not keepShade(a) and swap(a,EQUIPSLOTS.HEAD,heads)
end
local function stage(a,s)
    if a.stage~=s then a.stage=s print("[Campfire] RAID",a.key,a.job.boss or "-",s) end
end
local function wait(a,s,t)
    if a.problem~=s then
        a.problem=s a.event=s a.reviewAt=GetTime()+1
    end
    stage(a,s)
    a.stop(a)
    a.retry=GetTime()+(t or 3)
end
-- A giant can cross a work site between two ordinary planning turns.
-- Keep the work order and the actual hostile separate. The player model
-- chooses whether to *start* an encounter. Spacing cannot wait for speech.
local roaming={deerclops=true,bearger=true,moose=true,warg=true,minotaur=true,spiderqueen=true,
    mutatedwarg=true,mutatedbearger=true,mutateddeerclops=true}
local function observeGiant(a)
    local i,now=a.inst,GetTime()
    if (a.nextGiantScan or 0)>now then
        if alive(a.giant) and i:IsNear(a.giant,32) then return a.giant end
        return
    end
    a.nextGiantScan=now+.48
    a.giant=FindEntity(i,31,function(e)
        return roaming[Journey.id(e)] and alive(e) and not e:HasTag("invisible")
    end,{"_combat"},{"INLIMBO","player","campfire_friend","FX"})
    return a.giant
end
local function breakLine(a,e)
    local i=a.inst
    local p=i:GetPosition()
    local q=e:GetPosition()
    local heading=(i:GetAngleToPoint(q:Get())+180)*DEGREES
    local home=a.group.home
    local best,score
    for _,turn in ipairs({0,.45,-.45,.91,-.91,1.32,-1.32,1.7,-1.7}) do
        local theta=heading+turn
        local dx,dz=math.cos(theta),-math.sin(theta)
        local reach=0
        for step=2,14,2 do
            if not TheWorld.Map:IsPassableAtPoint(p.x+dx*step,0,p.z+dz*step) then break end
            reach=step
        end
        if reach>=4 then
            local dest=p+Vector3(dx*reach,0,dz*reach)
            local d=math.sqrt(dest:DistSq(q))
            -- Do not kite a seasonal giant through the camp.
            if home and (dest.x-home.x)^2+(dest.z-home.z)^2<18^2 then d=d-4 end
            if not score or d>score then best,score=dest,d end
        end
    end
    if best then Nav.steer(a,best) else
        local offset=FindWalkableOffset(p,heading,5,12,true,true)
        if offset then Nav.steer(a,p+offset) end
    end
end
function Raid.watch(a,decide)
    if a.duel or a.bell or a.prey or a.fishing or a.inst.cf.down or a.paused or a.action=="stay" then return false end
    local i,now,j=a.inst,GetTime(),a.job
    local e=observeGiant(a)
    if not e then a.watchingGiant=nil return false end
    local id=Journey.id(e)
    local range=math.sqrt(i:GetDistanceSqToInst(e))
    local chasing=e.components.combat and e.components.combat.target==i
    local committed=j and j.goal=="raid" and j.boss==id
    local movingAway=not committed or j.retryAfter and j.retryAfter>now or j.method=="withdraw"
    local near=range<(chasing and 28 or 19)
    local hit=i.components.health:GetPercent()
    local strength=i.components.hunger.current
    if not i.sg:HasStateTag("busy") and range<=28 then
        resuit(a)
        if Vitals.dark(i) then Vitals.light(i) end
    end
    local shield=protection(i,EQUIPSLOTS.BODY)
    local helmet=protection(i,EQUIPSLOTS.HEAD)
    local fit=hit>=.68 and strength>=51 and i.cf.temperature>=7 and i.cf.temperature<58 and
        shield>=.31 and shield+helmet>=.51 and first(i,blades) and not Vitals.dark(i)
    if committed and not movingAway and (fit or not near) then return false end
    if not a.watchingGiant or a.watchingGiant~=e then
        Journey.note(a,e)
        a.watchingGiant=e
        a.event="看见"..Journey.name(id).."，先把手里的活放一放"
        a.knownAfter=0
        print("[Campfire] GIANT_SEEN",a.key,id,math.floor(range),j and j.goal or "-",math.floor(shield*100))
    end
    local g=a.group
    if not committed and g.journey and g.journey.active and fit and not a.suspended and
        not (j and (j.directed or j.emergency or j.goal=="raid" or j.goal=="rescuecrew" or j.goal=="herd")) and
        not a.request and not a.pending and not a.drops and not g.passage and not g.deciding and
        not (g.journey.done and g.journey.done[id]) and now>=(a.giantReview or 0) and now>=(a.retryModel or 0) then
        a.giantReview=now+68
        a.giantChoice=id
        decide(a)
        a.giantChoice=nil
    end
    local r=a.giantRisk
    local p=e:GetPosition()
    local margin=chasing and 31 or 24
    if not r or r.id~=id or (p.x-r.x)^2+(p.z-r.z)^2>=3^2 or margin~=r.radius or now>(r.untiltime or 0) then
        a.giantRisk={x=p.x,z=p.z,at=now,id=id,radius=margin,untiltime=now+65}
    else r.untiltime=now+65 end
    if not near then return false end
    if a.target and a.blocked then a.blocked[a.target.GUID]=now+65 end
    if a.target or a.action=="mine" or a.action=="wood" then
        a.stop(a)
        if j then a.action="mission" end
    end
    if not a.lastGiantBreak or a.lastGiantBreak<now-5 then
        a.lastGiantBreak=now
        a.search=nil a.way=nil a.knownAfter=0
        Nav.reset(a)
        print("[Campfire] GIANT_SPACE",a.key,id,math.floor(range),j and j.goal or "-")
    end
    if not i.sg:HasStateTag("busy") then
        a.stage="先离"..Journey.name(id).."远一点"
        if range>14 and (hit<.68 and Vitals.recover(i,true) or strength<65 and Vitals.eat(i)) then return true end
        breakLine(a,e)
    end
    return true
end
-- Put one real encounter on the shared channel. An invitation can
-- prompt a new decision. It never cancels a player order or moves a peer.
local eyes={eyeofterror=true,twinofterror1=true,twinofterror2=true}
-- The planner can answer a few seconds after a companion lands a kill.
-- Revalidate against the live ledger before spending a second summoning item.
function Raid.satisfied(g,id)
    local j=g.journey
    if not j or not j.active or not id or not j.done or not j.done[id] then return false end
    if id=="twinofterror1" or id=="twinofterror2" then
        return j.done.twinofterror1~=nil and j.done.twinofterror2~=nil
    end
    if Chess.isBoss(id) then
        return j.done.shadow_knight~=nil and j.done.shadow_bishop~=nil and j.done.shadow_rook~=nil
    end
    return true
end
local function nightCountdown()
    local clock=TheWorld.net and TheWorld.net.components.clock
    return TheWorld.state.isnight and 0 or clock and clock:GetTimeUntilPhase("night")
end
function Raid.planNight(a,o)
    local j,g=a.job,a.group
    if not j or j.directed or j.joined or not eyes[j.boss] or not g.journey or not g.journey.active or
        not valid(o) or not o.is_on or not TheWorld.state.isday then return false end
    local left=nightCountdown()
    if not left or left<132 then return false end
    local p=o:GetPosition()
    g.journey.watch={who=a.key,id=j.boss,x=p.x,z=p.z,day=TheWorld.state.cycles+1,phase="watch"}
    g.fightCall=nil
    j.defer="盒中泰拉已打开，天黑前再集合"
    a.event="晚上要打"..Journey.name(j.boss).."，白天先去准备"
    print("[Campfire] NIGHT_DATE",a.key,j.boss,math.floor(left))
    return true
end
function Raid.appointment(g)
    local info=g.journey
    local u=info and info.watch
    if not u then return end
    if not info.active or u.day~=TheWorld.state.cycles+1 or Raid.satisfied(g,u.id) then
        info.watch=nil return
    end
    if g.shard=="surface" then return u end
end
function Raid.signal(a,entity,phase)
    local g,j=a.group,a.job
    local partner=g[a.key=="lin" and "man" or "lin"]
    if g.journey and phase=="combat" and j and g.journey.watch and g.journey.watch.id==j.boss then g.journey.watch=nil end
    if not j or j.goal~="raid" or not entity or not valid(entity) or not partner or
        not g.journey or not g.journey.active or j.directed or j.joined or Raid.satisfied(g,j.boss) or partner.paused or partner.inst.cf.down or
        g.mode=="spatial" and not a.inst:IsNear(partner.inst,18) then return end
    local p=entity:GetPosition()
    local previous=g.fightCall
    local same=previous and previous.who==a.key and previous.serial==j.serial and previous.id==j.boss
    local sent=same and previous.sent or nil
    local first=not same or previous.phase~=phase
    local ttl=phase=="night" and TUNING.TOTAL_DAY_TIME or 95
    g.fightCall={who=a.key,id=j.boss,serial=j.serial,phase=phase,x=p.x,z=p.z,untiltime=GetTime()+ttl,sent=sent}
    if first then print("[Campfire] TEAM_CALL",a.key,partner.key,j.boss,phase) end
end
function Raid.current(g)
    local u=g.fightCall
    local host=u and g[u.who]
    local j=host and (host.suspended and host.suspended.job or host.job)
    if not u or u.untiltime<GetTime() or not j or host.inst.cf.down or host.paused or j.goal~="raid" or
       j.serial~=u.serial or j.boss~=u.id or j.defer or Raid.satisfied(g,u.id) then
        g.fightCall=nil return
    end
    return u
end
function Raid.consider(a)
    local g,j,i=a.group,a.job,a.inst
    local u=Raid.current(g) or Raid.appointment(g)
    local watch=u and u.phase=="watch"
    if watch then
        local left=nightCountdown()
        if not left or left>85 or u.sent and u.sent[a.key] and GetTime()-u.sent[a.key]<42 then return end
    end
    if not u or not watch and (u.who==a.key or u.sent and GetTime()-u.sent<165) or a.suspended or a.duel or a.caution or
        a.hazard or a.bell or a.prey or a.target or a.fishing or a.pending or a.request or a.drops or
        a.action=="stay" or a.action=="guard" or a.action=="escort" or i.sg:HasStateTag("busy") or
        j and (j.goal=="raid" or j.directed or j.emergency or j.goal=="rescuecrew" or j.goal=="herd") or
        i.components.health:GetPercent()<.7 or i.components.hunger.current<50 or i.cf.temperature<8 or
        i.cf.temperature>56 or Vitals.dark(i) or g.mode=="spatial" and (not g[u.who] or not i:IsNear(g[u.who].inst,18)) then return end
    local d=math.sqrt(i:GetPosition():DistSq(Vector3(u.x,0,u.z)))
    if d>((watch or u.phase=="night") and 370 or 195) then return end
    if watch then u.sent=u.sent or {} u.sent[a.key]=GetTime() else u.sent=GetTime() end
    a.combatInvite={id=u.id,phase=u.phase,dist=math.floor(d),untiltime=GetTime()+22}
    a.event=watch and "快到约好守夜的时间了，想想今晚能不能打"..Journey.name(u.id) or (u.who=="lin" and "林野" or "小满")..(u.phase=="night" and "叫我天黑前会合，一起打" or "那边正在打")..Journey.name(u.id)
    a.reviewAt=GetTime() a.next=GetTime()
    print("[Campfire] TEAM_INVITE",a.key,u.id,math.floor(d))
end
local function ready(a,ops,research)
    local i=a.inst
    local j=a.job
    local b=Vitals.bag(i)
    local hp=i.components.health:GetPercent()
    local food=i.components.hunger.current
    if resuit(a) then return false end
    if hp<.68 then
        if Vitals.recover(i) then return false end
        stage(a,"先回血再上")
        if ops.closest(a,"spidergland") then ops.acquire(a,"spidergland")
        elseif ops.closest(a,"food") then ops.acquire(a,"food")
        elseif Vitals.find(i,"blue_cap") then Vitals.eat(i,Vitals.find(i,"blue_cap"))
        elseif a.group.shard=="surface" then
            research.battleRecovery(a,ops)
        else
            a.problem="伤没养好，找蓝蘑菇、腺体或补血的食物"
            ops.food(a)
        end
        return false
    end
    if j.healSince then j.healSince=nil j.kitDish=nil i.cf_cookingOrder=nil end
    local quickFight=roaming[j.boss] and alive(a.giant) and i:IsNear(a.giant,31) or eyes[j.boss] and TheWorld.state.isnight
    if food<(quickFight and 50 or 68) then
        if b.food>0 then Vitals.eat(i) else ops.food(a) end
        return false
    end
    if i.cf.temperature<5 or Vitals.dark(i) and not Vitals.light(i) then return false end
    if not first(i,blades) or protection(i,EQUIPSLOTS.BODY)==0 then
        if not ops.tech(a,1) then return false end
        if protection(i,EQUIPSLOTS.BODY)==0 then ops.equipment(a,"armor")
        elseif b.pigskin and (b.meat or 0)>=2 and Survival.inspect(a.group).lab then research.construct(a,"hambat",ops)
        else ops.equipment(a,"spear") end
        return false
    end
    if not j.engaged and not keepShade(a) and protection(i,EQUIPSLOTS.HEAD)<.1 and not first(i,heads) and b.pigskin and Survival.inspect(a.group).lab then
        research.construct(a,"football",ops)
        return false
    end
    if not j.engaged and not Vitals.canLight(i) and i.cf.torch<25 then
        if b.grass<2 then ops.resource(a,"cutgrass",2) return false end
        if b.twigs<2 then ops.resource(a,"twigs",2) return false end
    end
    if not j.engaged and not j.battleReady then
        local kit=require("campfire_loadout")
        if not kit.prepare(a,ops,research) then return false end
    end
    local reserve=first(i,bodies)
    if not j.engaged and protection(i,EQUIPSLOTS.BODY)<.32 and not reserve then
        if not ops.supply(a,"armorwood") then return false end
        Craft.execute(a,"armor",true,true)
        return false
    end
    return true
end
local function spotted(a,id)
    local p=Journey.currentSighting(a.group,id)
    if not p then return end
    return Vector3(p.x,0,p.z)
end
local function trading(e)
    return valid(e) and e.prefab=="antlion" and e.components.trader and not e.components.combat
end
local function probe(a,j)
    if not j.boss then return end
    if Burrow.kind(j.boss) then
        local piece=Burrow.find(a.inst,j.boss)
        if piece then Journey.note(a,piece) end
        return piece
    end
    local p=a.inst:GetPosition()
    local best,d
    for _,e in ipairs(TheSim:FindEntities(p.x,0,p.z,40,nil,{"INLIMBO","FX","player","campfire_friend"})) do
        if Journey.id(e)==j.boss and (alive(e) or trading(e)) then
            Journey.note(a,e)
            if a.inst:IsNear(e,29) then Activity.activate(e) end
            local distance=a.inst:GetDistanceSqToInst(e)
            if not d or distance<d then best,d=e,distance end
        end
    end
    if best then
        local pos=best:GetPosition()
        j.sighting={x=pos.x,z=pos.z,zone=a.group.shard}
    end
    return best
end
function Raid.begin(a,j,command)
    local g=a.group
    j.boss=j.boss or command.boss
    if not Journey.index[j.boss] then
        local p=a.owner:GetPosition()
        local min
        for _,e in ipairs(TheSim:FindEntities(p.x,0,p.z,37,{"epic"},{"INLIMBO","FX","player"})) do
            local d=e:GetDistanceSqToInst(a.owner)
            local id=Journey.id(e)
            if Journey.index[id] and alive(e) and (not min or d<min) then j.boss=id min=d Journey.note(a,e) end
        end
    end
    if not command.directed and not j.directed and Raid.satisfied(g,j.boss) and not j.startKills then
        j.defer="搭档已经打完了，不用再开一场"
        print("[Campfire] RAID_CLOSED",a.key,j.boss)
    end
    local u=Raid.current(g)
    if u and u.who~=a.key and u.id==j.boss and not j.directed and not command.directed then
        j.joined=true
        print("[Campfire] TEAM_JOIN",a.key,u.who,j.boss)
    end
    j.startKills=j.startKills or (Journey.state(g).counters[j.boss] or 0)
    if j.boss=="wagboss_robot" and (not j.directed and not command.directed and g.journey.active or
        command.text and string.find(command.text,"天体后裔",1,true) and not string.find(command.text,"别",1,true) and not string.find(command.text,"不要",1,true)) then
        j.fightScion=true
        j.scionCount=Journey.state(g).counters.alterguardian_phase4_lunarrift or 0
    end
    if not j.twins and (command.twins or j.boss=="twinofterror1" and not command.directed and not j.directed) then
        local counters=Journey.state(g).counters
        j.twins={twinofterror1=counters.twinofterror1 or 0,twinofterror2=counters.twinofterror2 or 0}
    end
    j.target=(j.twins or j.fightScion) and 2 or j.chess and j.chess.trio and 3 or 1
    Chess.begin(a,j,command,Journey.state(g).counters)
    j.directed=command.directed or j.directed
    j.project=true j.reviewUntil=GetTime()+420
    j.startTime=j.startTime or GetTime()
    j.engaged=nil
end
local offshore={malbatross=true,crabking=true}
local function takeOffAmulet(a)
    local i=a.inst
    local saved=a.atriumSuit
    a.atriumSuit=nil
    if not i or not i:IsValid() or not i.components.inventory then return end
    local inv=i.components.inventory
    local body=inv:GetEquippedItem(EQUIPSLOTS.BODY)
    if body and body.prefab=="purpleamulet" then
        if saved and saved:IsValid() and saved.components.inventoryitem.owner==i and inv:Equip(saved) then
            print("[Campfire] ARMOR_BACK",a.key,saved.prefab)
        else swap(a,EQUIPSLOTS.BODY,bodies) end
    end
end
function Raid.endSession(a)
    if a.atriumSuit then takeOffAmulet(a) end
    if a.rapid then
        a.rapid=nil
        a.inst.components.combat:SetAttackPeriod(a.key=="lin" and 1.1 or 1.25)
    end
end
local function strike(a,e,chosen)
    local i=a.inst
    local weapon=chosen or first(i,blades)
    local c=i.components.combat
    if not alive(e) or not weapon or not c:CanAttack(e) then return false end
    -- Hold the real weapon so its own prefab can activate speed and set
    -- effects. Never dislodge a light source or another required hand item.
    if weapon.components.equippable and (weapon.prefab=="sword_lunarplant" or weapon.prefab=="voidcloth_scythe" or weapon.prefab=="ruins_bat") and
        not i.components.inventory:GetEquippedItem(EQUIPSLOTS.HANDS) and i.components.inventory:Equip(weapon) then
        print("[Campfire] WIELD",a.key,weapon.prefab,weapon.components.finiteuses and weapon.components.finiteuses:GetUses() or 0)
        if not c:CanAttack(e) then return false end
    end
    local worm=Burrow.controller(e)
    local victim=worm or e
    local hp=victim.components.health.currenthealth
    local wasActive=not e.defeated and e.hostile
    a.stop(a)
    i:FacePoint(e.Transform:GetWorldPosition())
    c:StartAttack()
    c:DoAttack(e,weapon)
    Journey.hit(a,victim,hp)
    if i:IsValid() and not i.cf.down then i.sg:GoToState("attack") end
    if worm then
        if a.duel and victim:IsValid() and victim.components.health.currenthealth<hp then
            local d=a.duel
            d.hits=d.hits+1 d.last=GetTime()
            if d.hits==1 or d.hits%25==0 or victim.components.health:IsDead() then
                print("[Campfire] BOSS_HIT",a.key,victim.prefab,d.hits,math.floor(victim.components.health.currenthealth),math.floor(i.components.health.currenthealth),weapon.prefab)
            end
        end
        return true
    end
    if valid(e) and (not alive(e) or e.components.health.currenthealth<hp) then
        local d=a.duel
        if not d then return true end
        if e.prefab=="sharkboi" and hp>1 and e.components.health.currenthealth<=1 and e==a.prey then
            -- A surrender can follow the end of a busy animation. Only
            -- the actor whose strike brought this fish to one HP may log it.
            d.finalBlow=e.GUID
            d.stoppedAt=GetTime()
        end
        if wasActive and hp>1 and (e.prefab=="daywalker" or e.prefab=="daywalker2") and e.defeated and
            e.components.health.currenthealth<=1 and e==a.prey then
            d.finalBlow=e.GUID
            Journey.mark(a,e.prefab,"defeat",e)
        end
        if alive(e) and (e.prefab=="toadstool" or e.prefab=="toadstool_dark") then
            -- Its ordinary retarget scan excludes pets. Let a real,
            -- damaging blow provoke retaliation through Combat's own
            -- eligibility checks. Never replace an existing target.
            local other=e.components.combat
            if other and not other.target and other:CanTarget(i) and other:ShouldAggro(i) then
                other:SuggestTarget(i)
            end
        end
        d.hits=d.hits+1
        d.last=GetTime()
        if d.hits==1 or d.hits%25==0 or not alive(e) then
            print("[Campfire] BOSS_HIT",a.key,e.prefab,d.hits,math.floor(e.components.health.currenthealth),math.floor(i.components.health.currenthealth),weapon.prefab)
        end
        if not alive(e) then
            a.lastTargetDeath={x=e:GetPosition().x,z=e:GetPosition().z,after=GetTime()+1.2}
        end
        return true
    end
    return false
end
-- Focus only on channelers and minions belonging to this Fuelweaver.
-- Use a real Nightmare Amulet while clearing the shield. Having sanity
-- artificially set low would skip the equipment cost and exposed torso.
local function atrium(a,e,c,now)
    local d,i=a.duel,a.inst
    local inv=i.components.inventory
    local shield=e.hasshield
    if a.atriumSuit and (not shield or i.components.health:GetPercent()<.60) then
        takeOffAmulet(a)
        return true
    end
    local h=i.components.health:GetPercent()
    local peer=a.group[a.key=="lin" and "man" or "lin"]
    local team=peer and peer.duel and peer.prey==e and not peer.inst.cf.down
    local amulet=Vitals.find(i,"purpleamulet")
    local tag=i.components.sanity:IsCrazy()
    if shield and not tag and amulet and h>=.65 and protection(i,EQUIPSLOTS.HEAD)>.17 and not a.atriumSuit then
        local body=inv:GetEquippedItem(EQUIPSLOTS.BODY)
        if body and body.components.armor and amulet.components.fueled and not amulet.components.fueled:IsEmpty() and inv:Equip(amulet) then
            a.atriumSuit=body
            d.last=now
            print("[Campfire] SHIELD_AMULET",a.key,math.floor(amulet.components.fueled:GetPercent()*100))
            return true
        end
    end
    if (d.ritualScan or 0)<=now then
        d.ritualScan=now+.16
        d.channel=nil d.snack=nil
        local p=i:GetPosition()
        local best,meal
        for _,o in ipairs(TheSim:FindEntities(p.x,0,p.z,27,{"_combat"},{"INLIMBO","NOCLICK","player","campfire_friend","FX"})) do
            if (o.prefab=="shadowchanneler" or o.prefab=="stalker_minion") and alive(o) and
                o.components.entitytracker and o.components.entitytracker:GetEntity("stalker")==e and
                not o:HasTag("notarget") and not o.components.health:IsInvincible() and i.components.combat:CanTarget(o) then
                local r=i:GetDistanceSqToInst(o)
                if o.prefab=="shadowchanneler" then
                    if not best or r<best then d.channel=o best=r end
                elseif (r<9^2 or e:IsNear(o,9)) and (not meal or r<meal) then d.snack=o meal=r end
            end
        end
    end
    local target=shield and alive(d.channel) and d.channel or nil
    if not target and alive(d.snack) and (shield or not team or a.key=="man" or i:IsNear(d.snack,3.1)) then target=d.snack end
    if not target and not shield then return false end
    local gate=e.components.entitytracker and e.components.entitytracker:GetEntity("stargate")
    if gate and not gate:IsObjectInAtriumArena(i) then a.approach(a,gate,5) return true end
    local imminent=e.sg and e.sg:HasStateTag("attack") and e.components.combat.target==i and i:IsNear(e,5)
    if imminent and (d.shieldDodge or 0)<now then d.shieldDodge=now+.26 c.dodge(a,e) return true end
    if target then
        local kind=target.prefab
        stage(a,kind=="shadowchanneler" and "先打掉维持护盾的暗影之手" or "拦住给织影者回血的影子")
        if strike(a,target) then
            print("[Campfire] SHIELD_BREAK",a.key,kind,e.components.commander:GetNumSoldiers())
            d.ritualScan=0
        elseif not i:IsNear(target,1.8) then a.approach(a,target,1.5)
        else a.stop(a) end
        return true
    end
    if team and peer.atriumSuit then d.last=now end
    if i:IsNear(e,4) then c.dodge(a,e) else a.stop(a) end
    stage(a,tag and "等暗影之手现身" or "护盾还在，掩护搭档破盾")
    return true
end
local function hostileAdds(a,main)
    local i=a.inst
    local p=i:GetPosition()
    local best,d,n=nil,math.huge,0
    local ids=guarding[Journey.id(main)] or {}
    for _,o in ipairs(TheSim:FindEntities(p.x,0,p.z,10,{"_combat"},{"INLIMBO","FX","NOCLICK","campfire_friend","player","wall","structure"})) do
        if o~=main and alive(o) and o.components.combat.target==i then
            n=n+1
            local ds=o:GetDistanceSqToInst(i)
            if ids[o.prefab] and ds<d then d=ds best=o end
        end
    end
    return best,n
end
-- No assumptions about the current target's HP, attack period or damage.
-- Use the combat state graph and the live attack range to decide when to move.
local function begins(str,needle) return str:sub(1,#needle)==needle end
local function hazards(name)
    return begins(name,"attack") or begins(name,"pound") or begins(name,"slam") or
        begins(name,"charge") or begins(name,"bite") or begins(name,"spore") or begins(name,"leap") or
        begins(name,"cast") or begins(name,"spin") or begins(name,"roll") or begins(name,"swoop") or
        begins(name,"mushroom") or begins(name,"laser") or begins(name,"flame")
end
local function trapBehind(a,e,padding)
    local i=a.inst
    local ep=e:GetPosition()
    local angle=e.Transform:GetRotation()*DEGREES
    local p=ep+Vector3(-math.cos(angle)*padding,0,math.sin(angle)*padding)
    if TheWorld.Map:IsPassableAtPoint(p:Get()) and i:GetPosition():DistSq(p)>1.4 then
        i.components.locomotor:RunInDirection(i:GetAngleToPoint(p:Get()))
        a.moving=e
        return true
    end
    return false
end
function Raid.frame(a,c)
    local i,d,e,j=a.inst,a.duel,a.prey,a.job
    if d and d.deck then
        local sea=require("campfire_sea")
        local boat=i:GetCurrentPlatform()
        local hp=i.components.health:GetPercent()
        if not j or j.goal~="raid" or not j.voyage or boat~=a.seaBoat or not valid(boat) then
            c.release(a) a.stop(a) return
        end
        local now=GetTime()
        if valid(e) and i:IsNear(e,32) and not Activity.running(e) then Activity.activate(e) end
        if alive(e) and e.prefab=="crabking" and i:IsNear(e,18) and hp>.6 and
            boat.components.health:GetPercent()>.55 and require("campfire_crab").interrupt(a,e) then return end
        if sea.repair(a,boat,now) then return end
        if not valid(e) and e and e:IsValid() and e:IsInLimbo() and j.boss=="malbatross" and now-d.last<12 then
            a.stop(a) a.stage="等它浮出水面再上"
            return
        end
        if alive(e) and e.prefab=="malbatross" and not i:IsNear(e,35) and now-d.last<16 and
            hp>=.62 and boat.components.health and boat.components.health:GetPercent()>.57 then
            a.stop(a)
            a.stage="等邪天翁俯冲回来，不追出返航范围"
            return
        end
        if not alive(e) or Journey.id(e)~=j.boss or not i:IsNear(e,38) or
            hp<.47 or not first(i,blades) or i.cf.temperature<6 or i.cf.temperature>63 or
            i.components.hunger.current<25 or boat.components.health and boat.components.health:GetPercent()<.43 or
            now-d.last>45 or now-j.voyage.boarded>(j.boss=="crabking" and 565 or 365) or j.voyage.strokes>315 or Vitals.dark(i) and not Vitals.light(i) then
            print("[Campfire] SEA_REASON",a.key,alive(e) and "live" or "gone",valid(e) and math.floor(math.sqrt(i:GetDistanceSqToInst(e))) or -1,
                math.floor(i.components.health.currenthealth),math.floor(i.components.hunger.current),math.floor(i.cf.temperature),first(i,blades) and "armed" or "empty",
                math.floor(now-d.last),math.floor(now-j.voyage.boarded),j.voyage.strokes)
            j.engaged=nil
            c.release(a)
            sea.breakOff(a,(Journey.state(a.group).counters[j.boss] or 0)>(j.startKills or 0) and "打完了，划回原来的岸" or "海上不宜久留，先返航")
            return
        end
        if i.sg:HasStateTag("busy") then return end
        if resuit(a) or hp<.75 and Vitals.recover(i,true) or i.components.hunger.current<53 and Vitals.eat(i) then return end
        if protection(i,EQUIPSLOTS.BODY)+protection(i,EQUIPSLOTS.HEAD)<.08 then
            c.release(a) j.engaged=nil sea.breakOff(a,"防具顶不住了，先返航") return
        end
        if e.prefab=="crabking" then
            local crab=require("campfire_crab")
            if crab.ranged(a,e,sea) or crab.guard(a,e,sea,first(i,blades)) then return end
        end
        local attack=not e.components.health:IsInvincible() and sea.readyToStrike(a,e,first(i,blades))
        if attack and strike(a,e,attack) then return end
        sea.steerInFight(a,e)
        return
    end
    if d and d.worm and j and j.goal=="raid" and j.boss==d.worm.prefab then
        e=Burrow.focus(a,GetTime())
        if not e then
            if d.worm:IsValid() and not d.worm.components.health:IsDead() and GetTime()-d.last<7 and
                i.components.health:GetPercent()>.55 and not Vitals.dark(i) then
                a.stage="等下一处土堆冒出来" a.stop(a) return
            end
            j.engaged=nil j.nextLook=GetTime()+.5 c.release(a) a.stop(a) return
        end
    end
    if j and j.goal=="raid" and j.boss=="sharkboi" and valid(e) and e.prefab=="sharkboi" and
        e.components.health and e.components.health.currenthealth<=1 then
        a.stop(a)
        local conceded=(e.sg and e.sg:HasStateTag("defeated")) or e.components.trader~=nil
        if conceded and d and d.finalBlow==e.GUID then Journey.mark(a,"sharkboi","defeat",e) end
        d.stoppedAt=d.stoppedAt or GetTime()
        if conceded or GetTime()-d.stoppedAt>11 then
            c.release(a)
            if not conceded then j.defer="还没等到大霜鲨认输，先不算赢" end
        else stage(a,"等大霜鲨停手认输") end
        return
    end
    if not j or j.goal~="raid" or not alive(e) or Journey.id(e)~=j.boss then
        -- A first or second phase death creates a different, native
        -- entity after a delay. Keep this single order and wait nearby.
        if j and d and valid(e) and e.components.health and e.components.health:IsDead() and
           (e.prefab=="alterguardian_phase1" or e.prefab=="alterguardian_phase2") then
            j.nextPhase=e.prefab=="alterguardian_phase1" and "alterguardian_phase2" or "alterguardian_phase3"
            j.phaseUntil=GetTime()+18
            j.engaged=nil
            a.knownAfter=0
            print("[Campfire] LUNAR_WAIT",a.key,j.nextPhase)
        end
        if j and d and d.hits>0 and not valid(e) and
            not ((a.group.journey.counters[j.boss] or 0)>(j.twins and j.twins[j.boss] or j.startKills or 0)) then
            j.engaged=nil
            if j.boss=="eyeofterror" or j.boss=="twinofterror1" or j.boss=="twinofterror2" then
                j.reviewUntil=GetTime()+TUNING.TOTAL_DAY_TIME+50
                j.orbOpened=nil
                j.nights=(j.nights or 0)+1
                if j.nights>2 and not j.directed then j.defer="几晚没拿下，先休整" end
            end
            a.event="目标已离开，不能算击败"
            print("[Campfire] LOST_BOSS",a.key,j.boss,d.hits)
        end
        c.release(a)
        a.stop(a)
        if j then j.nextLook=GetTime()+1.6 end
        return
    end
    local now=GetTime()
    if (j.boss=="wagboss_robot" or j.boss=="alterguardian_phase4_lunarrift") and Kite.orbital(a,e,c,now) then return end
    if not a.atriumSuit and resuit(a) then return end
    local shade=e.prefab=="charlie_boss" or e.prefab=="shrouden"
    local hazardous=shade and e.sg and (e.sg:HasStateTag("attack") or e.sg:HasStateTag("jumping") or
        e.sg.currentstate.name=="hit" and e.canvinecounter or e.sg.currentstate.name:find("teleport",1,true) or
        e.sg.currentstate.name:find("optic_blast",1,true))
    if not hazardous and not i.sg:HasStateTag("busy") and i.components.health:GetPercent()<.76 and (d.healAt or 0)<now and
        e.components.combat and (e.components.combat:GetCooldown()>1.1 or e.components.combat.target~=i or
        i.components.health:GetPercent()<.58 and not (e.sg and e.sg:HasStateTag("attack"))) then
        d.healAt=now+1.4
        if Vitals.recover(i) then return end
    end
    local canStabilize=shade and i.components.health.currenthealth>31 and
        (Vitals.find(i,"surfnturf") or Vitals.find(i,"perogies") or Vitals.find(i,"dragonpie"))
    if i.components.health:GetPercent()<.48 and not canStabilize or not first(i,blades) or
        protection(i,EQUIPSLOTS.BODY)+protection(i,EQUIPSLOTS.HEAD)<.06 or i.cf.temperature<2 or i.cf.temperature>65 or
        i.components.hunger.current<16 or Vitals.dark(i) and not Vitals.light(i) then
        j.engaged=nil
        return c.fallback(a,"脱离战斗，补充装备和食物")
    end
    if d.worm then return Burrow.fight(a,e,c,strike) end
    if j.boss=="alterguardian_phase1_lunarrift" and require("campfire_lunarcage").capture(a,e,c) then return end
    if j.boss=="daywalker" and not e.hostile then
        if i.sg:HasStateTag("busy") then return end
        d.last=now
        local p=e:GetPosition()
        d.unbound=true
        local best,dist
        for _,leech in ipairs(TheSim:FindEntities(p.x,0,p.z,27,{"shadowcreature"},{"INLIMBO","NOCLICK"})) do
            if leech.prefab=="shadow_leech" and alive(leech) and leech.components.entitytracker and
               leech.components.entitytracker:GetEntity("daywalker")==e and not (leech.sg and
               (leech.sg:HasStateTag("noattack") or leech.sg:HasStateTag("temp_invincible"))) then
                Activity.activate(leech)
                local score=i:GetDistanceSqToInst(leech)+leech.components.health:GetPercent()*64
                if not best or score<dist then best,dist=leech,score end
            end
        end
        if best then
            stage(a,i.components.sanity:IsCrazy() and "清掉落地的暗影寄生虫" or "守着疯猪，等能看清寄生虫再动手")
            local before=best.components.health.currenthealth
            if strike(a,best) then
                print("[Campfire] LEECH_HIT",a.key,math.floor(before),best:IsValid() and math.floor(best.components.health.currenthealth) or 0)
            else a.approach(a,best,1.45) end
        elseif e.HasLeechAttached and e:HasLeechAttached() then
            stage(a,"把寄生虫从疯猪身上震下来")
            if not strike(a,e) then a.approach(a,e,2.25) end
        else
            stage(a,"等疯猪恢复后再迎战")
            if i:IsNear(e,5) then c.dodge(a,e) else a.stop(a) end
        end
        return
    end
    if d.unbound then
        d.unbound=nil
        stage(a,"迎战"..Journey.name(j.boss))
    end
    if j.boss=="sharkboi" and e.components.health:IsInvincible() and e.sg and e.sg:HasStateTag("fin") then
        if not i.sg:HasStateTag("busy") then
            if i:IsNear(e,3.4) then c.dodge(a,e) else a.stop(a) end
        end
        return
    end
    local idleLimit=j.boss=="sharkboi" and 50 or j.boss=="alterguardian_phase4_lunarrift" and 34 or shade and 64 or 22
    if now-d.last>idleLimit and not (kind(e)=="pound" or e.sg and e.sg:HasStateTag("attack")) then
        j.engaged=nil j.retryAfter=now+6
        return c.fallback(a,"这次没打进去，先拉开再找机会")
    end
    if i.sg:HasStateTag("busy") then return end
    if j.boss=="stalker_atrium" and atrium(a,e,c,now) then return end
    local co=e.components.combat
    if not co then return c.fallback(a,"等目标显形再打") end
    if (d.scan or 0)<=now then
        d.scan=now+.3
        d.add,d.count=hostileAdds(a,e)
    end
    local state=kind(e)
    local cd=co:GetCooldown()
    local hp=e.components.health
    local dist=math.sqrt(i:GetDistanceSqToInst(e))
    local period=co.min_attack_period or 3
    local range=math.sqrt(co:CalcHitRangeSq(i))
    local radius=e:GetPhysicsRadius(.5)
    local attack=i.components.combat
    local touch=math.sqrt(attack:CalcAttackRangeSq(e))
    local facing=e:GetAngleToPoint(i.Transform:GetWorldPosition())
    local angle=math.abs(((facing-e.Transform:GetRotation()+180)%360)-180)
    local tag=e.sg and e.sg:HasStateTag("attack")
    local telegraph=tag or hazards(state)
    if state~=d.state then
        d.state=state d.changed=now
        if telegraph then d.dodges=d.dodges+1 end
    end
    if j.chess and Chess.position(a,e,now,telegraph,c.dodge) then return end
    if e.prefab=="shrouden" or e.prefab=="charlie_boss" then
        return require("campfire_shadowduel").step(a,e,c,now,state,cd,dist,touch,strike)
    end
    local lead=co.target==i
    local slug=j.boss
    if not hp:IsInvincible() and ((d.count or 0)<2 or slug=="wagboss_robot" or slug=="alterguardian_phase4_lunarrift" or slug=="mutatedwarg" or slug=="mutatedbearger" or slug=="mutateddeerclops" or slug=="alterguardian_phase1" or slug=="alterguardian_phase1_lunarrift" or slug=="daywalker" or slug=="minotaur" or slug=="beequeen" or slug=="dragonfly" or slug=="toadstool" or slug=="toadstool_dark")
        and Kite.step(a,e,c,now,state,telegraph,cd,dist,range,touch,strike) then return end
    local sweep=slug=="deerclops" or slug=="mutateddeerclops" or slug=="moose" or slug=="sharkboi" or slug=="bearger"
    local dash=state:find("charge",1,true) or state:find("roll",1,true) or state:find("leap",1,true) or state:find("swoop",1,true)
    local area=state:find("slam",1,true) or state:find("pound",1,true) or state:find("spin",1,true) or state:find("stomp",1,true)
    local warn=telegraph and now-(d.changed or now)<(sweep and 1.5 or 1.05)
    local prep=lead and cd>0 and cd<math.min(period*.46,math.max(.6,(range-touch+2)/6+.3))
    if dash and dist<15 and angle<95 then
        local side=i:GetAngleToPoint(e.Transform:GetWorldPosition())+(a.key=="lin" and 93 or -93)
        local dest=i:GetPosition()+Vector3(math.cos(side*DEGREES)*3,0,-math.sin(side*DEGREES)*3)
        if TheWorld.Map:IsPassableAtPoint(dest:Get()) then i.components.locomotor:RunInDirection(side) a.moving=e return end
    end
    if warn and sweep and not area and dist<touch+1.4 and angle<118 and trapBehind(a,e,radius+.9) then return end
    if (d.reposition or 0)>now or (d.count or 0)>=5 and (not lead or dist<6) or
        (warn or prep) and (not sweep or angle<115 or area) and dist<math.max(5,range+1.7,area and 10 or 0) then
        c.dodge(a,e)
        return
    end
    if alive(d.add) and (j.method=="clearAdds" or d.count>1 or dist>touch+1) and i:IsNear(d.add,4.5) then
        if strike(a,d.add) then return end
    end
    if hp:IsInvincible() then
        if dist<range+2 then c.dodge(a,e) else a.stop(a) end
        return
    end
    if (not lead or cd>.6 or period<1.25 or sweep and angle>115 or (not telegraph and not d.landed)) and strike(a,e) then
        d.landed=true return
    end
    if i.components.hunger.current<60 and dist>range+1 and Vitals.eat(i) then return end
    local tryBait=lead and cd==0 and d.landed and not telegraph and co:GetAttackRange()>touch
    local destination=tryBait and math.sqrt(co:CalcAttackRangeSq(i))-.25 or touch-.18
    if dist>destination then
        if dist>13 then a.approach(a,e,3.1)
        else i.components.locomotor:RunInDirection(i:GetAngleToPoint(e.Transform:GetWorldPosition())) a.moving=e end
    elseif lead and not telegraph and cd==0 and (now-d.last)>3 then
        if not strike(a,e) then a.stop(a) end
    else a.stop(a) end
end
local function engage(a,e)
    local j=a.job
    if not alive(e) or Journey.id(e)~=j.boss or e:HasTag("player") then return end
    if not Activity.running(e) then
        return wait(a,"这边的目标还没活动，先观察周围",4)
    end
    a.stop(a)
    a.inst.components.combat:SetAttackPeriod(TUNING.WILSON_ATTACK_PERIOD or .4)
    a.rapid=true
    j.engaged=true
    a.prey=e
    a.duel={boss=true,hits=0,dodges=0,last=GetTime()}
    if not j.arena or j.arena.guid~=e.GUID then
        local origin=e:GetPosition()
        if (e.prefab=="toadstool" or e.prefab=="toadstool_dark") and e.components.knownlocations then
            local field=e.components.knownlocations:GetLocation("spawnpoint")
            if field and field:DistSq(origin)<25*25 then origin=field end
        end
        j.arena={x=origin.x,z=origin.z,guid=e.GUID}
    end
    a.duel.centre=Vector3(j.arena.x,0,j.arena.z)
    a.problem=nil a.escape=nil
    stage(a,"迎战"..Journey.name(j.boss))
    Raid.signal(a,e,"combat")
    a.duel.worm=Burrow.controller(e)
    local foe=a.duel.worm or e
    print("[Campfire] BOSS_BEGIN",a.key,foe.prefab,foe.GUID,math.floor(foe.components.health.currenthealth),math.floor(a.inst.components.health.currenthealth))
end
function Raid.onDeck(a,b,v)
    local i,j=a.inst,a.job
    if not offshore[j.boss] then return false end
    local sea=require("campfire_sea")
    if (Journey.state(a.group).counters[j.boss] or 0)>(j.startKills or 0) then
        sea.breakOff(a,"海上这场结束了，沿原路回岸")
        return false
    end
    if GetTime()-(v.boarded or v.start)>215 or i.components.health:GetPercent()<.65 or
        i.cf.temperature<9 or i.cf.temperature>60 or i.components.hunger.current<45 or
        TheWorld.state.isnight or b.components.health and b.components.health:GetPercent()<.75 then
        sea.breakOff(a,"船和人的状态不适合再追，先返航")
        return false
    end
    local foe=probe(a,j)
    if foe then
        if i:IsNear(foe,32) then Activity.activate(foe) end
        if j.boss=="crabking" and require("campfire_crab").awaken(a,foe,sea) then return true end
        if not i:IsNear(foe,25) then
            stage(a,"从水面靠近"..Journey.name(j.boss))
            return sea.steerInFight(a,foe)
        end
        engage(a,foe)
        if a.duel then
            a.duel.deck=true
            print("[Campfire] DECK_DUEL",a.key,foe.prefab,foe.GUID,b.GUID)
        end
        return true
    end
    stage(a,"沿岸看海面，给返程留好时间")
    return false
end
local function tribute(a,e,ops)
    local i,j=a.inst,a.job
    Activity.activate(e)
    if (e.cf_tribute or 0)>GetTime() or kind(e)=="fighttribute" then
        a.stop(a)
        stage(a,"暖石已送出，等蚁狮应战")
        return
    end
    local now=GetTime()
    local partner=a.group[a.key=="man" and "lin" or "man"]
    local rock=Vitals.find(i,"heatrock")
    if partner and not partner.paused and not partner.inst.cf.down and partner.job and partner.job.boss=="antlion" and
       partner.inst:IsNear(e,28) and (not rock and Vitals.find(partner.inst,"heatrock") or
       a.key=="man" and not rock and not Vitals.find(partner.inst,"heatrock")) then
        stage(a,"等搭档交暖石，留出走位空间")
        a.stop(a)
        return
    end
    if not rock then
        stage(a,"做一颗暖石给蚁狮")
        if not ops.tech(a,2) then return end
        ops.equipment(a,"heatrock")
        return
    end
    local t=rock.currentTempRange
    if t==4 then j.heatStart=j.heatStart or now else j.heatStart=nil end
    if t and (t==1 or t==5 or t==4 and (now-j.heatStart>2.2 or i:IsNear(e,5))) then
        j.chargingRock=now+3
        stage(a,"把暖石交给蚁狮")
        if not a.approach(a,e,math.max(3.25,e:GetPhysicsRadius(0)+1.7)) then return end
        if e.components.trader:AcceptGift(i,rock,1) then
            e.cf_tribute=GetTime()+12
            i.sg:GoToState("harvest")
            print("[Campfire] TRIBUTE",a.key,t,e.GUID)
        else
            a.retry=GetTime()+1.2
            print("[Campfire] TRIBUTE_REJECTED",a.key,t,kind(e))
        end
        return
    end
    local camp=Survival.inspect(a.group)
    local cold=camp.coolpit
    if cold and valid(cold) and i:IsNear(cold,20) and cold.components.fueled and
        (t==2 or (TheWorld.state.temperature or 20)>70 and (t or 3)<=3) then
        if cold.components.fueled:GetPercent()<.35 and require("campfire_hearth").stoke(a,cold,.55) then return end
        if not cold.components.fueled:IsEmpty() then
            a.cooler=cold
            stage(a,"把暖石放冷到能激怒蚁狮")
            if a.approach(a,cold,1.24) then a.stop(a) end
            return
        end
    end
    local hot=FindEntity(i,17,function(o)
        return (o.prefab=="firepit" or o.prefab=="campfire") and o.components.fueled and not o.components.fueled:IsEmpty()
    end,nil,{"INLIMBO"})
    if hot then
        stage(a,"先烤热暖石再给蚁狮")
        j.chargingRock=now+2.4
        if a.approach(a,hot,1.12) then
            a.stop(a)
            if hot.components.fueled:GetPercent()<.75 then require("campfire_hearth").stoke(a,hot,.75) end
        end
        return
    end
    if not i:IsNear(e,7) then a.approach(a,e,6) return end
    if not ops.supply(a,"campfire") then return end
    stage(a,"在安全的空地生火烤暖石")
    local done=require("campfire_skills").campfire(a)
    if done and done~="已生起营火" then wait(a,done,3) end
end
local function activate(a,o,tag,ops,research)
    local j=a.job
    if tag=="icehole" then return require("campfire_icehole").step(a,o,ops,research) end
    if tag=="queenHive" or tag=="toad" then
        if not o.components.workable or not o.components.workable:CanBeWorked() then
            if tag=="toad" and o.cf_crewWorking then return wait(a,"等蟾蜍钻出来",1) end
            if tag=="toad" then
                -- Empty holes stay on the map. Look for another cap instead
                -- of spending the whole expedition at the first hole.
                a.blocked[o.GUID]=GetTime()+TUNING.TOTAL_DAY_TIME
                a.knownAfter=0 a.way=nil
                return wait(a,"这个洞口没长出蘑菇，换一个地方找",2)
            end
            return wait(a,"蜂巢还没恢复",12)
        end
        if tag=="toad" and j.boss=="toadstool_dark" and not (o._dark and o._dark:value()) then
            if (j.releasedAt or -20)+15>GetTime() then return wait(a,"等毒气被蘑菇吸收",1) end
            if Vitals.find(a.inst,"canary_poisoned") then return require("campfire_birds").release(a,o) end
            if j.releasedAt then
                j.releasedAt=nil
                j.defer="没等到蘑菇变异，需要重新准备金丝雀"
                return
            end
            return wait(a,"等搭档把金丝雀带过来",3)
        end
        if tag=="toad" and j.boss=="toadstool_dark" and not j.darkSeen then
            j.darkSeen=true
            print("[Campfire] CAP_CHANGED",a.key,o.GUID)
        end
        if tag=="toad" and a.inst:IsNear(o,6) and not o.cf_crewWorking and o:IsAsleep() then
            o.cf_crewWorking=true
            o.entity:SetCanSleep(false)
            o:DoTaskInTime(18,function(cap)
                cap.cf_crewWorking=nil
                cap.entity:SetCanSleep(true)
            end)
        end
        stage(a,tag=="queenHive" and "敲开巨型蜂巢" or "砍开巨型蘑菇")
        research.work(a,o,ops)
        if tag=="toad" and o:IsValid() then Activity.capHit(o) end
        return
    end
    if tag=="pillar" and o.GetPrisoner and o:GetPrisoner() then return Encounters.prison(a,o:GetPrisoner(),ops,research) end
    if tag=="terrarium" then return Encounters.box(a,o,ops,research) end
    if tag=="sack" then return Encounters.klaus(a,o,ops,research) end
    if tag=="dragonpit" then
        if not a.approach(a,o,13) then return end
        a.blocked[o.GUID]=GetTime()+85 a.knownAfter=0
        return ops.seek(a,"boss_dragonfly")
    end
    return wait(a,"找到了线索，继续确认怎么开战",8)
end
local function birdKeeper(a)
    local peer=a.group[a.key=="man" and "lin" or "man"]
    if not peer or peer.inst.cf.down or peer.paused or not peer.job or peer.job.boss~="toadstool_dark" then return true end
    local function progress(m)
        return m.job.releasedAt and 4 or Vitals.find(m.inst,"canary_poisoned") and 3 or
            Vitals.find(m.inst,"canary") and 2 or m.inst.cf.cageKit and 1 or 0
    end
    local mine,theirs=progress(a),progress(peer)
    return mine>theirs or mine==theirs and a.key=="lin"
end
function Raid.step(a,ops,finish,research)
    local j=a.job
    local g=a.group
    local target=j.boss
    if j.voyage and offshore[target] then
        return require("campfire_sea").step(a,ops,finish,research)
    end
    if j.defer then return finish(a,j.defer) end
    if not target or not Journey.index[target] then
        return finish(a,"附近没认出目标，告诉我首领的名字吧")
    end
    local data=Journey.state(g)
    if not j.directed and not j.engaged and roaming[target] and not Journey.currentSighting(g,target) and
        not probe(a,j) and not (target=="warg" and (j.trackLead or research.nearest(a,{"tracks"}))) then
        return finish(a,"上次见到"..Journey.name(target).."已经是很久以前了，等有新线索再去")
    end
    if j.fightScion and target=="wagboss_robot" and (data.counters[target] or 0)>(j.startKills or 0) then
        j.done=1
        j.boss="alterguardian_phase4_lunarrift"
        target=j.boss
        j.startKills=j.scionCount or 0
        j.sighting=nil j.arena=nil j.nextLook=nil j.engaged=nil j.nextPhase=target j.phaseUntil=GetTime()+24
        a.knownAfter=0 a.lootSpot=nil
        print("[Campfire] SCION_WATCH",a.key,j.startKills)
    end
    if j.chess then
        if Chess.advance(a,j,data.counters) then
            a.milestone="victory"
            return finish(a,j.chess.trio and "三个暗影棋子都击败了" or "击败了"..Journey.name(target))
        end
        target=j.boss
        if Chess.held(a) then return Chess.step(a,ops,research) end
    elseif j.twins then
        local first=(data.counters.twinofterror1 or 0)>j.twins.twinofterror1
        local second=(data.counters.twinofterror2 or 0)>j.twins.twinofterror2
        j.done=(first and 1 or 0)+(second and 1 or 0)
        if first and second then
            a.milestone="victory"
            return finish(a,"双子魔眼两个都解决了")
        end
        local nextEye=first and "twinofterror2" or "twinofterror1"
        if target~=nextEye then
            j.boss=nextEye target=nextEye j.sighting=nil j.arena=nil j.nextLook=nil j.engaged=nil
            a.knownAfter=0 a.lootSpot=nil
            print("[Campfire] TWIN_SWITCH",a.key,j.boss,j.done)
        end
    elseif data.counters[target] and data.counters[target]>(j.startKills or 0) then
        if target=="minotaur" and Encounters.prize(a,research,false) then return end
        j.done=j.fightScion and 2 or 1
        a.milestone="victory"
        return finish(a,j.fightScion and "战争瓦器人和天体后裔都打完了" or "击败了"..Journey.name(target))
    end
    if (j.nextLook or 0)>GetTime() or (j.retryAfter or 0)>GetTime() then return end
    if j.method=="withdraw" then
        j.method="prepare" j.engaged=nil
        return wait(a,"先撤出战场恢复体力",9)
    end
    if a.duel then return end
    if target=="alterguardian_phase1_lunarrift" and not require("campfire_lunarcage").ready(a,ops,research) then return end
    if target=="toadstool_dark" and not j.darkSeen and not j.releasedAt and not probe(a,j) then
        local cap=research.nearest(a,{"toad"})
        if cap and cap._dark and cap._dark:value() then
            j.darkSeen=true
            print("[Campfire] CAP_CHANGED",a.key,cap.GUID)
        elseif birdKeeper(a) then
            if not require("campfire_birds").canary(a,ops,research) then return end
        elseif a.group.shard=="surface" then
            if ready(a,ops,research) then wait(a,"我备好装备，等搭档带上金丝雀",3) end
            return
        end
    end
    if j.nextPhase then
        local nextBoss=probe(a,j)
        if nextBoss and nextBoss.prefab==j.nextPhase and not nextBoss:HasTag("NOCLICK") and not (nextBoss.sg and nextBoss.sg:HasStateTag("noattack")) then
            print("[Campfire] LUNAR_PHASE",a.key,j.nextPhase,nextBoss.GUID)
            j.nextPhase=nil j.phaseUntil=nil
        elseif (j.phaseUntil or 0)>GetTime() then
            stage(a,j.fightScion and "天体后裔要出现了，先看看伤势" or "等天体英雄变形，先照顾伤势")
            a.stop(a)
            if a.inst.components.health:GetPercent()<.82 and Vitals.recover(a.inst,true) then return end
            if a.inst.components.hunger.current<65 then Vitals.eat(a.inst) end
            return
        else j.nextPhase=nil j.phaseUntil=nil end
    end
    if not ready(a,ops,research) then return end
    local e=probe(a,j)
    if offshore[target] and g.shard=="surface" and (not e or TheWorld.Map:IsOceanAtPoint(e.Transform:GetWorldPosition())) then
        if target=="crabking" and not j.voyage and not require("campfire_crab").prepare(a,ops,research) then return end
        j.seaRange=j.seaRange or 80
        return require("campfire_sea").step(a,ops,finish,research)
    end
    if target=="sharkboi" and not e then
        -- Ice fishing holes are ground targets. The game's NOCLICK tag
        -- prevents walking up to the hole as if it were a pickup.
        local hole=FindEntity(a.inst,36,function(o)
            return o.prefab=="icefishing_hole" and o:HasTag("virtualocean")
        end,{"oceanfishingfocus"},{"INLIMBO","FX"})
        if hole then return require("campfire_icehole").step(a,hole,ops,research) end
    end
    local appointment=not e and eyes[target] and Raid.appointment(g)
    if appointment and appointment.id==target then
        local pt=Vector3(appointment.x,0,appointment.z)
        if a.inst:GetPosition():DistSq(pt)>12^2 then
            stage(a,"回到约好的守夜地点")
            Nav.steer(a,Nav.home(a,pt))
            return
        end
        local o=research.nearest(a,{"terrarium"})
        if valid(o) and o.is_on then return Encounters.box(a,o,ops,research) end
        g.journey.watch=nil
    end
    if e then
        if target=="daywalker" and e.chained then return Encounters.prison(a,e,ops,research) end
        if trading(e) then return tribute(a,e,ops) end
        if a.inst:IsNear(e,12) then return engage(a,e) end
        stage(a,"接近"..Journey.name(target))
        a.approach(a,e,8)
        return
    end
    if (target=="stalker" or target=="stalker_forest" or target=="stalker_atrium") and not spotted(a,target) then
        return require("campfire_fossils").step(a,ops,research,Encounters)
    end
    local call=j.joined and Raid.current(g)
    if call and call.who~=a.key and call.id==target then
        local point=Vector3(call.x,0,call.z)
        if a.inst:GetPosition():DistSq(point)>6^2 then
            stage(a,"去和搭档会合")
            Nav.steer(a,Nav.home(a,point))
        else
            a.stop(a)
            stage(a,"和搭档一起等"..Journey.name(target))
            j.nextLook=GetTime()+.5
        end
        return
    elseif j.joined and not j.engaged and not j.directed then
        return finish(a,"搭档已经离开战场，先回去照看营地")
    end
    if target=="daywalker" and g.shard=="surface" and not Vitals.find(a.inst,"multitool_axe_pickaxe") and
        not Vitals.find(a.inst,"pickaxe_lunarplant") and not research.multitool(a,ops) then return end
    if cave[target] and g.shard~="caves" then research.portal(a,ops,true) return end
    if not cave[target] and g.shard=="caves" and Journey.index[target].where~="rift" then research.portal(a,ops,false) return end
    local isEye=target=="eyeofterror" or target=="twinofterror1" or target=="twinofterror2"
    if isEye and data.orbBack and data.orbBack>TheWorld.state.cycles+TheWorld.state.time and not j.directed then
        return finish(a,"盒中泰拉还没冷却好")
    end
    local last=spotted(a,target)
    if last and a.inst:GetPosition():DistSq(last)>28*28 then
        stage(a,"沿上次见过的方向搜索")
        Nav.steer(a,Nav.home(a,last))
        return
    end
    if last and not e and a.inst:GetPosition():DistSq(last)<26*26 and data.seen[target] then
        data.seen[target]=nil
        j.engaged=nil
        if target=="stalker" or target=="stalker_forest" or target=="stalker_atrium" then return end
        j.sighting=nil
        if not j.directed and not isEye then return finish(a,"上次见过"..Journey.name(target).."的地方已经找不到它了") end
    end
    if (target=="eyeofterror" or target=="twinofterror1" or target=="twinofterror2") and Vitals.find(a.inst,"terrarium") then
        return Encounters.box(a,nil,ops,research)
    end
    if target=="klaus" and not j.directed and not j.engaged and GetTime()-(j.startTime or GetTime())>180 and not j.bossKeyUsed then
        a.cooldown=a.cooldown or {}
        a.cooldown.raid_klaus=GetTime()+TUNING.TOTAL_DAY_TIME
        return finish(a,"还没找到鹿角，等新的线索")
    end
    if j.chess then return Chess.step(a,ops,research) end
    if target=="warg" and not j.directed and not j.engaged and
        ((j.followed or 0)>=2 and GetTime()>(j.checkPreyAfter or 0) or
        GetTime()-(j.startTime or GetTime())>TUNING.TOTAL_DAY_TIME*1.2) then
        data.wargAfter=TheWorld.state.cycles+TheWorld.state.time+3
        print("[Campfire] CHANGE_HUNT",a.key,j.followed or 0)
        return finish(a,"脚印没有带到座狼那儿，先回去补给")
    end
    if target=="warg" and require("campfire_hunt").tracks(a,ops,true) then return end
    local routes={"boss_"..target}
    for _,tag in ipairs(triggers[target] or {}) do table.insert(routes,tag) end
    local o,tag=research.route(a,routes,Journey.name(target),ops)
    if not o then return end
    if tag=="boss_"..target then return end
    activate(a,o,tag,ops,research)
end
function Raid.describe(a,s)
    local j=a.job
    if not j or j.goal~="raid" then return end
    local e=a.prey
    s.encounter={name=Journey.name(j.boss),id=j.boss,mode=j.method,phase=alive(e) and kind(e) or "",engaged=a.duel~=nil,
        hp=alive(e) and math.floor(e.components.health.currenthealth) or nil,defense=math.floor(100*protection(a.inst,EQUIPSLOTS.BODY)),
        guards=a.duel and a.duel.count or 0,prep=j.prep,ready=j.battleReady==true}
end
return Raid
