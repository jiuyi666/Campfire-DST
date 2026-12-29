local Trip=require("campfire_trip")
local Plans=require("campfire_plans")
local json = require("json")
local Vitals = require("campfire_vitals")
local Skills = require("campfire_skills")
local Missions = require("campfire_missions")
local Survival = require("campfire_survival")
local Continuity=require("campfire_continuity")
local Delivery=require("campfire_delivery")
local Nav=require("campfire_navigation")
local Combat=require("campfire_combat")
local Raid=require("campfire_raid")
local Research=require("campfire_research")
local Journey=require("campfire_journey")
local Passage=require("campfire_passage")
local Activity=require("campfire_activity")
local Fishing=require("campfire_fishing")
local Amend=require("campfire_amend")
local Rest=require("campfire_rest")
local Party = {}
local names = {lin = "林野", man = "小满"}
local resources = {grass = "grass", sapling = "twigs",sapling_moon="twigs",carrot_planted="food", berrybush = "food", berrybush2 = "food", berrybush_juicy = "food"}
local items = {cutgrass = "grass", twigs = "twigs", berries = "food", berries_juicy = "food"}
local labels = {follow = "跟随", wait = "等待", stay = "原地留守", escort = "持续跟随", deliver = "送回物品", food = "摘浆果", grass = "采草", twigs = "采树枝"}
local function endpoint(path)
    return (Party.testServer and TheNet:IsDedicated() and "http://127.0.0.1:17848" or "http://127.0.0.1:17846")..path
end
local groups = {}
function Party.at(owner) return groups[owner] end
function Party.watchWorld(world,keep)
    Continuity.init(world,groups,keep)
end
local reservations = {}
for name, label in pairs(Skills.labels) do labels[name] = label end
for key,val in pairs(Research.labels) do labels[key]=val end
labels.mission="执行任务"
labels.raid="挑战首领"
labels.fish="钓鱼"
labels.trapstock="备兔子陷阱"
labels.assist="帮搭档备料"
labels.fishsticks="做炸鱼排" labels.surfnturf="做海鲜牛排"
labels.trailmix="做什锦干果"
labels.dumplings="包饺子"
labels.axe="做斧头"
labels.pickaxe="做镐"
labels.flint="捡燧石"
labels.gold="采金矿"
labels.solo="独立行动"
labels.continue="继续"
labels.withdraw="安全撤开"
for key,label in pairs({boards="合成木板",herd="野牛",pighouse="建猪人房",pigskin="捡猪皮",charcoal="收木炭",meatballs="做肉丸",soup="煮肉汤",bunnystew="兔肉炖菜"}) do labels[key]=label end

local function valid(entity)
    return entity and entity:IsValid()
end

local function speak(agent, message)
    if valid(agent.inst) and message ~= "" then
        local line = names[agent.key] .. " · " .. message
        agent.inst.components.talker:Say(line, 4, true, true)
        if Party.notify and valid(agent.owner) and (agent.group.mode~="spatial" or agent.inst:IsNear(agent.owner,22)) then Party.notify(agent.owner, line) end
        if not string.find(message,"【系统】",1,true) and valid(agent.owner) then
            agent.said=message
            agent.lastspoken=GetTime()
            agent.spokenTurn=agent.group.turn
            local recent=agent.group.lastLines
            table.insert(recent,names[agent.key].."说："..message)
            if #recent>3 then table.remove(recent,1) end
            if agent.inst.sg:HasStateTag("idle") and (agent.action=="stay" or agent.action=="wait") then
                agent.inst.sg:GoToState("talk")
            end
            local pos=agent.inst:GetPosition()
            local origin=agent.owner:GetPosition()
            local distance=math.sqrt(agent.inst:GetDistanceSqToInst(agent.owner))
            local lines=agent.group.lines
            local right=agent.owner.cf_view or {-.707,.707}
            local pan=((pos.x-origin.x)*right[1]+(pos.z-origin.z)*right[2])/12
            if #lines<5 then table.insert(lines,{role=agent.key,say=message,mood=agent.mood,distance=distance,pan=math.max(-1,math.min(1,pan))}) end
        end
        print("[Campfire]", agent.key, message)
    end
end

local function stop(agent)
    if agent.target and reservations[agent.target] == agent then
        reservations[agent.target] = nil
    end
    agent.target = nil
    agent.moving = nil
    if valid(agent.inst) then agent.inst.components.locomotor:Stop() end
end

local function clear(agent,leaving)
    if agent.iceFishing then require("campfire_icehole").cancel(agent) end
    Rest.wake(agent)
    Fishing.cancel(agent)
    if not leaving and agent.job and agent.job.voyage then require("campfire_sea").cancel(agent) end
    if not leaving and agent.job and agent.job.chess then require("campfire_chess").release(agent) end
    Combat.cancel(agent)
    agent.invite=nil agent.combatInvite=nil
    agent.watching=nil agent.lastHerdNotice=nil
    agent.way=nil agent.knownAfter=0
    agent.bring=nil agent.expects=nil
    agent.revision = agent.revision + 1
    agent.pending = nil
    agent.action = nil
    agent.drops = nil
    agent.destination = nil
    agent.fireSpot=nil
    agent.buildSpot=nil agent.lastSite=nil agent.problem=nil agent.pigAlert=nil
    agent.requestBreak=nil agent.comeWarm=nil
    agent.rested = nil
    agent.stocking = nil
    agent.before = nil
    agent.job=nil
    agent.stage=nil
    agent.search=nil
    agent.findLamp=nil agent.reachTorch=nil
    agent.waitfor=nil
    agent.retry=nil
    agent.request=nil
    agent.modelWait=nil
    agent.fedAtPost=nil
    agent.retryModel=nil
    agent.followup=nil
    agent.intent=nil
    agent.fresh=nil
    agent.detour=nil
    agent.suspended=nil
    agent.chain=nil agent.queued=nil
    agent.notice=nil
    agent.noticeSent=nil
    if valid(agent.inst) then agent.inst.cf_orderFood=nil agent.inst.cf_cookingOrder=nil end
    agent.deficit=nil agent.need=nil agent.offer=nil
    agent.reviewAt=nil
    agent.seeking=nil
    agent.returnPath=nil
    Nav.reset(agent)
    agent.retreating=nil agent.exitTrail=nil agent.returnLit=nil agent.cooling=nil agent.coolStage=nil
    agent.reheating=nil
    agent.nightSafe=nil
    agent.aim=nil
    stop(agent)
end

local function bag(agent) return Vitals.bag(agent.inst) end

local function pickable(agent, entity)
    return valid(entity) and resources[entity.prefab] and entity.components.pickable
        and entity.components.pickable:CanBePicked() and not entity:HasTag("burning")
        and not entity:HasTag("withered") and not entity:HasTag("INLIMBO")
        and (not reservations[entity] or reservations[entity] == agent)
        and entity:IsOnValidGround()
end

local function scan(agent)
    local pos = agent.inst:GetPosition()
    local counts = {grass = 0, twigs = 0, food = 0}
    local nearest = {}
    for _, entity in ipairs(TheSim:FindEntities(pos.x, 0, pos.z, agent.key=="man" and 19 or 15, {"pickable"}, {"INLIMBO", "NOCLICK"})) do
        if pickable(agent, entity) then
            local kind = resources[entity.prefab]
            counts[kind] = counts[kind] + 1
            if not nearest[kind] or agent.inst:GetDistanceSqToInst(entity) < agent.inst:GetDistanceSqToInst(nearest[kind]) then
                nearest[kind] = entity
            end
        end
    end
    return counts, nearest
end

local function approach(agent, entity, radius)
    if agent.inst:IsNear(entity, radius) then
        if agent.moving then agent.inst.components.locomotor:Stop() end
        agent.moving = nil
        return true
    end
    local h=agent.group.home
    local p=entity:GetPosition()
    if Nav.obstructed(agent,p) or h and ((p.x-h.x)^2+(p.z-h.z)^2<24*24 and not agent.inst:IsNear(entity,12) or not agent.inst:IsNear(entity,42)) then
        Nav.steer(agent,Nav.home(agent,p))
        return false
    end
    if agent.moving ~= entity or GetTime() > (agent.nextpath or 0) then
        agent.inst.components.locomotor:GoToEntity(entity, nil, true)
        agent.moving = entity
        agent.nextpath = GetTime() + 1.5
    end
    return false
end

local function finish(agent, result)
    Fishing.cancel(agent)
    Combat.cancel(agent)
    agent.watching=nil
    local last=agent.action
    if last and last~="mission" then agent.lastjob=last end
    if agent.automatic and (string.find(result,"寻找不到",1,true) or string.find(result,"未解锁",1,true) or string.find(result,"开阔",1,true)) and last then Survival.failed(agent,last) end
    stop(agent)
    agent.action = nil
    agent.drops = nil
    agent.stocking = nil
    agent.destination = nil
    agent.rested = nil
    agent.result = result
    agent.event = result
    agent.lastdone = result
    agent.buildSpot=nil agent.lastSite=nil agent.problem=nil agent.pigAlert=nil
    agent.aim=nil agent.task="" agent.retry=nil agent.reviewAt=nil
    agent.requestBreak=nil agent.comeWarm=nil
    agent.recent=agent.recent or {}
    table.insert(agent.recent,result)
    if #agent.recent>4 then table.remove(agent.recent,1) end
    agent.job=nil
    agent.inst.cf_orderFood=nil
    agent.inst.cf_cookingOrder=nil
    agent.need=nil agent.deficit=nil agent.offer=nil
    agent.stage=nil
    agent.next = GetTime() + (agent.automatic and 2.5 or 10)
    print("[Campfire]", agent.key, result)
end

local function harvest(agent)
    local plant = agent.target
    if not plant.components.pickable.droppicked then return plant.components.pickable:Pick(agent.inst) end
    local drops = {}
    local function remember(_, data)
        if data and data.loot and items[data.loot.prefab] and (items[data.loot.prefab] == agent.action or agent.job) then
            table.insert(drops, data.loot)
        end
    end
    agent.inst:ListenForEvent("loot_prefab_spawned", remember, plant)
    local picked = plant.components.pickable:Pick(agent.inst)
    agent.inst:RemoveEventCallback("loot_prefab_spawned", remember, plant)
    if #drops > 0 then
        agent.drops = drops
        agent.pickuptime = GetTime() + 1
        agent.pickupdeadline = GetTime() + 7
    end
    return picked
end

local function collectDrops(agent)
    if GetTime() < agent.pickuptime then return end
    local item = agent.drops[#agent.drops]
    if not valid(item) or item:IsInLimbo() or not item.components.inventoryitem
        or item.components.inventoryitem:IsHeld() or GetTime() > agent.pickupdeadline then
        table.remove(agent.drops)
    elseif approach(agent, item, 1.6) then
        local ledger=agent.job and agent.job.oreOrder
        local before=ledger and item.prefab=="goldnugget" and Vitals.count(agent.inst,"goldnugget")
        local picked=ACTIONS.PICKUP.fn(BufferedAction(agent.inst, item, ACTIONS.PICKUP))
        if picked and before then ledger.found=ledger.found+math.max(0,Vitals.count(agent.inst,"goldnugget")-before) end
        table.remove(agent.drops)
    end
    if #agent.drops == 0 then
        agent.drops = nil
        stop(agent)
    end
end

local function execute(agent)
    local action = agent.action
    if not action or action == "wait" or action == "stay" or agent.inst.sg:HasStateTag("busy") then return end
    if agent.drops then
        collectDrops(agent)
    elseif action=="mission" then
        Missions.step(agent)
    elseif action=="solo" then
        agent.stop(agent)
    elseif action == "stock" then
        local counts = scan(agent)
        local countsHeld = bag(agent)
        local wanted
        for _,kind in ipairs({"food","twigs","grass"}) do
            if counts[kind]>0 and (not wanted or countsHeld[kind]<countsHeld[wanted]) then wanted=kind end
        end
        if not wanted then return finish(agent,"附近没有可储备资源") end
        agent.stocking = true
        agent.action = wanted
    elseif Skills.labels[action] then
        Skills.execute(agent,action)
    elseif action == "follow" or action == "escort" then
        approach(agent, agent.owner, 3.5)
    elseif action == "deliver" then
        if approach(agent, agent.owner, 2.3) then
            local manifest = Vitals.release(agent.inst,agent.before)
            finish(agent, manifest and "已放在玩家脚边：" .. manifest or "没有可交付物品")
        end
    else
        if not pickable(agent, agent.target) then
            stop(agent)
            local _, nearest = scan(agent)
            agent.target = nearest[action]
            if not agent.target then
                if agent.stocking then
                    finish(agent,"已留作储备")
                elseif agent.collected > 0 then
                    agent.action = "deliver"
                else
                    finish(agent, "附近无目标，无法" .. labels[action])
                end
                return
            end
            agent.deadline = GetTime() + 9
            reservations[agent.target] = agent
        end
        if GetTime() > agent.deadline then
            finish(agent, "未能靠近目标，请调整位置")
            return
        end
        if approach(agent, agent.target, 1.6) then
            agent.inst:FacePoint(agent.target.Transform:GetWorldPosition())
            local picked = harvest(agent)
            stop(agent)
            if not picked then
                finish(agent, "采集失败")
                return
            end
            agent.inst.sg:GoToState("harvest")
            agent.collected = agent.collected + 1
            agent.result = "已采集" .. action .. "共" .. agent.collected .. "次"
            if agent.collected >= 3 then
                if agent.stocking then
                    if agent.drops then agent.action="waitstock"
                    else finish(agent,"已留作储备") end
                else agent.action = "deliver" end
            end
        end
    end
end

local function offline(agent,info)
    agent.revision=agent.revision+1
    agent.pending=nil
    if agent.group.deciding==agent then agent.group.deciding=nil end
    -- Missions.protect needs an empty input slot. Only the latest unaccepted
    -- order can wait here. A new order, a pause or leaving the team clears it.
    local request=agent.request
    if request and not request.aside then
        local goal=request.goal
        if goal~="chat" and goal~="recipe" and goal~="status" and goal~="inventory" and goal~="supply"
            and goal~="withdraw" and goal~="stay" and goal~="escort" and goal~="guard" then
            agent.modelWait=request
        end
    end
    agent.request=nil
    agent.followup=nil
    local reason=type(info)=="table" and info.reason or ""
    local delay=type(info)=="table" and tonumber(info.retryAfter) or 0
    delay=math.max(12,math.min(120,delay or 0))
    if reason=="quota" or reason=="billing" then delay=120 end
    agent.retryModel=GetTime()+delay*math.max(1,TheSim:GetTimeScale() or 1)
    -- The player already changed this stance locally. Losing the spoken
    -- acknowledgement must not re-enable autonomous work on reconnection.
    local held=agent.action=="stay" or agent.action=="escort" or agent.action=="guard" and agent.next==math.huge
    agent.next=held and math.huge or GetTime()+18
    if not agent.failed then
        local note=reason=="quota" and "今日模型请求已到上限，请房主查看模型设置。"
            or reason=="auth" and "模型认证失败，请房主检查设置。"
            or reason=="limited" and "模型服务正忙，稍后重试。"
            or "模型暂时不可用，稍后重试。"
        speak(agent,"【系统】"..note)
    end
    agent.online=false
    agent.failed=true
end

local function accept(agent,answer,request)
    local selected=answer.action
    if request and agent.group.guestTrip and (selected=="escort" or selected=="guard" or selected=="share") then
        local visit=agent.group.guestTrip
        Trip.requestHome(visit,agent.key,selected)
        Party.comeBack(agent.group)
        return
    end
    if not request and selected=="flee" and valid(agent.giant) and agent.inst:IsNear(agent.giant,34) then
        agent.aim=answer.aim
        agent.giantReview=GetTime()+84
        agent.reviewAt=GetTime()+24
        agent.search=nil agent.way=nil
        if agent.job then agent.action="mission" end
        return
    end
    if selected=="continue" then
        if not request and agent.job then
            agent.aim=answer.aim
            Missions.steer(agent,answer.bearing)
            if agent.job.directed or agent.job.project or agent.job.emergency or agent.job.goal=="food" then Missions.reconsider(agent,answer.method) end
        end
        return
    end
    -- Evading a passing enemy is a choice about this route, not a decision
    -- to throw away a day's work. The next review can still change the plan.
    if not request and selected=="flee" and agent.job and (agent.job.project or agent.job.directed or agent.job.emergency) then
        local enemy=agent.enemy or agent.hazard and agent.hazard.entity
        if valid(enemy) then agent.blocked[enemy.GUID]=GetTime()+68 end
        local old=agent.job.goal
        Combat.fallback(agent,"先躲开，安全了再接着干")
        agent.caution.enemy=enemy
        agent.action="mission"
        agent.search=nil agent.way=nil
        agent.knownAfter=0 agent.reviewAt=GetTime()+31
        agent.aim=answer.aim
        Nav.reset(agent)
        print("[Campfire] BREAK_AWAY",agent.key,old)
        return
    end
    local directed=request and request.goal~="strategy"
    if not request then Plans.pause(agent,selected) end
    clear(agent)
    agent.collected=0
    agent.automatic=not directed
    agent.task=directed and request.text or ""
    agent.aim=answer.aim
    if request and not directed then agent.wish=request.text agent.wishUntil=GetTime()+600 end
    Missions.steer(agent,answer.bearing)
    if selected=="solo" then
        agent.separate=true
        agent.next=GetTime()+.4
        return
    end
    if selected=="withdraw" then
        Combat.fallback(agent,"听你的，先脱战")
        agent.action="stay" agent.next=math.huge
        return
    end
    if Missions.supports(selected) then
        local command=directed and request or {goal=selected,qty=answer.qty}
        command.method=answer.method
        if selected=="raid" then command.boss=command.boss or answer.boss end
        command.goal=selected
        command.directed=directed or false
        if not directed and answer.project then
            agent.plannedDay=TheWorld.state.cycles
            command.project=true
            print("[Campfire] DAY_PLAN",agent.key,agent.plannedDay+1,selected,agent.aim or "")
        end
        Missions.start(agent,command)
        if not directed then Plans.resume(agent,selected) end
        return
    end
    agent.action=selected
    agent.before=selected~="deliver" and bag(agent) or nil
    local permanent=selected=="stay" or selected=="escort" or selected=="guard" and request
    agent.next=permanent and math.huge or GetTime()+(selected=="explore" and 22 or 28)
end

local socialTopics={camp=true,lab=true,pot=true,science=true,magic=true,shadow=true,aid=true,trade=true,
    victory=true,rescued=true,reunion=true,meal=true,ancient=true,ruinshat=true,armorruins=true,ruins_bat=true}
-- One turn at most, tied to something that really happened. Never enqueue
-- work or keep an unsolicited reply when a human takes the floor.
local function react(agent,source,topic)
    local g=agent.group
    if not socialTopics[topic] or g.mode=="mute" or GetTime()<(g.nextExchange or 0) or not source or source=="" then return end
    local peer=g[agent.key=="lin" and "man" or "lin"]
    if not peer or not valid(peer.inst) or peer.paused or peer.inst.cf.down or peer.request or peer.duel or peer.caution then return end
    if g.mode=="spatial" and (not agent.inst:IsNear(peer.inst,18) or not agent.inst:IsNear(g.owner,21) or not peer.inst:IsNear(g.owner,21)) then return end
    local now=GetTime()
    peer.listenFor={who=agent.key,said=source,event=topic,turn=g.turn,after=now+1.3,expires=now+math.max(14,4*TheSim:GetTimeScale())}
    g.nextExchange=now+math.max(125,2.5*(g.interval or 55))
end
local function pickUpConversation(a)
    local t=a.listenFor
    if not t then return end
    local g,i=a.group,a.inst
    local partner=g[t.who]
    local now=GetTime()
    if now>t.expires or g.turn~=t.turn or not partner or partner.said~=t.said or g.mode=="mute" or a.request or
        not valid(partner.inst) or partner.inst.cf.down or partner.paused or a.queued or a.bell or a.caution or a.duel or
        a.prey or a.hazard or a.drops or a.fishing or i.components.hunger.current<42 or i.cf.temperature<10 or
        i.components.health:GetPercent()<.5 or Vitals.dark(i) or g.passage or
        g.mode=="spatial" and (not i:IsNear(partner.inst,18) or not i:IsNear(g.owner,21)) then a.listenFor=nil return end
    if now<t.after or a.pending or g.deciding or g.routing or a.job and a.job.emergency or i.sg:HasStateTag("busy") then return end
    a.listenFor=nil
    a.request={goal="chat",text=t.said,aside=t.event,after=t.who,nextSpeaker=true,reply=true,turn=g.turn}
end
local function decide(agent)
    if agent.retryModel and agent.retryModel>GetTime() then return end
    local nearby=scan(agent)
    local life=Skills.observe(agent,nearby)
    if agent.injury and GetTime()-(agent.hurtAt or 0)<55 then life.injury=agent.injury end
    local request=agent.request
    local message=request and request.text or ""
    local active=agent.job and agent.job.goal or agent.action or "idle"
    local held=bag(agent)
    local review=not request and agent.job or nil
    if agent.wishUntil and GetTime()>agent.wishUntil then agent.wish=nil agent.wishUntil=nil end
    if not agent.group.home then Survival.establish(agent.group) end
    local turn=agent.group.turn
    local state={
        role=agent.key,session=agent.group.session,day=TheWorld.state.cycles+1,
        phase=TheWorld.state.phase,season=TheWorld.state.season,
        distance=math.floor(math.sqrt(agent.inst:GetDistanceSqToInst(agent.owner))),
        bag=held,nearby=nearby,result=agent.result,message=message,life=life,review=review~=nil,
        partner=agent.heard,current=active,event=agent.event or "",step=agent.stage or labels[active] or "",
        requested=request and request.goal or "",canSpeak=request and request.reply or false,aside=request and request.aside or nil,
        recipeKey=request and request.recipeKey or "",supply=request and request.supply or "",lastOrder=agent.lastOrder,offerSeen=agent.offer~=nil and agent.offer.seen or false,
        boss=request and request.boss or "",fromBag=request and request.fromBag==true or false,joint=request and request.joint or nil,
        team=agent.group.lin and agent.group.man and "both" or agent.key,
        branch=agent.group.shard,task=agent.task or "",last=agent.lastjob or "",done=agent.lastdone or "",
        free=agent.separate or false,recipient=request and request.recipient or "",dawn=request and request.dawn or false,
        qty=request and request.qty or agent.job and agent.job.target or 0,unit=request and request.unit or agent.job and agent.job.unit or "",deliver=request and request.deliver or false,
        worked=agent.job and agent.job.worked or 0,doneGoal=agent.lastjob or "",trade=agent.trade or "",
        destination=request and request.destination or agent.job and agent.job.destination or "",
        herdAll=request and request.herdAll or false,cheap=request and request.cheap or false,
        noTrade=request and request.noTrade or false,noMonster=request and request.noMonster or false,
    }
    Survival.describe(agent,state)
    Missions.describe(agent,state)
    require("campfire_experience").describe(agent,state)
    if state.journey and agent.giantChoice then state.journey.encounter=agent.giantChoice end
    if not request and state.journey and agent.combatInvite then
        local activeCall=Raid.current(agent.group) or Raid.appointment(agent.group)
        if activeCall and activeCall.id==agent.combatInvite.id and agent.combatInvite.untiltime>GetTime() then state.journey.invite=agent.combatInvite end
        agent.combatInvite=nil
    end
    state.considerDay=not request and not review and TheWorld.state.isday and agent.plannedDay~=TheWorld.state.cycles
    state.project=agent.job and agent.job.project and (agent.job.reviewUntil or 0)>GetTime() or false
    state.nextSpeaker=request and request.nextSpeaker or false
    if state.nextSpeaker and state.mate then
        local speaker=agent.group[request.after]
        if not speaker or speaker.spokenTurn~=turn then state.mate.said="" end
    end
    state.milestone=agent.milestone or ""
    state.lastLines=agent.group.mode~="spatial" and agent.group.lastLines or {}
    if not request then
        local urgent=life.health<38 or life.hunger<28 or life.enemy~="" or state.captain and (state.captain.hp<28 or state.captain.satiety<22)
        local opening=agent.milestone and GetTime()>=(agent.group.quietUntil or 0)
        state.canSpeak=opening or GetTime()>=agent.group.nextchat and GetTime()>=agent.speakafter and (urgent or agent.event~=nil or review~=nil)
        agent.reviewAt=GetTime()+78
        agent.group.deciding=agent
    end
    agent.revision=agent.revision+1
    local revision=agent.revision
    agent.pending=GetTime()+math.max(25,20*(TheSim:GetTimeScale() or 1))
    local function response(body,success,status)
        if agent.group.deciding==agent and revision==agent.revision then agent.group.deciding=nil end
        if not valid(agent.inst) or not valid(agent.owner) or revision~=agent.revision then return end
        agent.pending=nil
        if request and request.aside and (turn~=agent.group.turn or not agent.group[request.after] or agent.group[request.after].said~=message) then
            if agent.request==request then agent.request=nil end
            return
        end
        if not request and agent.duel and agent.duel.defending then return end
        if state.journey and state.journey.encounter and
            (not valid(agent.giant) or not agent.inst:IsNear(agent.giant,36) or Journey.id(agent.giant)~=state.journey.encounter) then
            agent.reviewAt=GetTime()+5
            return
        end
        if review and (agent.job~=review or agent.drops or agent.inst.cf.down) then return end
        local ok,answer=pcall(json.decode,body or "")
        if not success or status~=200 or not ok or type(answer)~="table" or not labels[answer.action]
            or type(answer.say)~="string" or #answer.say>240 then
            print("[Campfire] request failed",status,success)
            if request and request.aside then agent.request=nil return end
            offline(agent,ok and answer or nil)
            return
        end
        agent.failed=false
        agent.retryModel=nil
        agent.online=true
        agent.request=nil
        agent.message=""
        if agent.event==state.event then agent.event=nil end
        if state.partner==agent.heard then agent.heard="" end
        if type(answer.mood)=="string" then agent.mood=answer.mood end
        if type(answer.bond)=="number" then agent.bond=answer.bond end
        local followup=agent.followup
        agent.followup=nil
        if (not request or request.goal=="strategy") and answer.action=="raid" and Raid.satisfied(agent.group,answer.boss) then
            agent.request=followup
            agent.next=GetTime()+.8 agent.reviewAt=GetTime()+2
            agent.combatInvite=nil
            agent.event=Journey.name(answer.boss).."刚被解决了，重新看一下接下来做什么"
            print("[Campfire] RAID_CLOSED",agent.key,answer.boss)
            return
        end
        if (not request or request.goal=="strategy") and Survival.project[answer.action] then
            local friend=agent.group[agent.key=="lin" and "man" or "lin"]
            if Survival.inspect(agent.group,true)[answer.action] and not (answer.action=="chest" and Survival.canExpand(agent.group)) or Survival.goal(friend)==answer.action then
                agent.next=GetTime()+1
                agent.reviewAt=GetTime()+5
                agent.event="伙伴已接手"..Survival.label[answer.action].."，重新分工"
                return
            end
        end
        accept(agent,answer,request)
        if followup then agent.request=followup end
        if answer.action=="continue" and not agent.action then agent.next=GetTime()+10 end
        print("[Campfire] MODEL",agent.key,answer.action)
        if Party.testServer then
            print("[Campfire] CHOICE",agent.key,request and request.goal or review and "review" or "auto",answer.choices or 0,answer.action,answer.bearing or "",answer.aim or "")
        end
        if not (request and request.aside) and state.milestone==agent.milestone then agent.milestone=nil end
        if request and request.aside and answer.say=="" and Party.testServer then
            print("[Campfire] BANTER_LISTEN",agent.key,request.after,request.aside)
        end
        if answer.say~="" and state.canSpeak and turn==agent.group.turn and (not request or request.turn==turn)
            and not followup and (request or state.milestone~="" and GetTime()>=(agent.group.quietUntil or 0) or GetTime()>=agent.group.nextchat) then
            speak(agent,answer.say)
            if not request then react(agent,answer.say,state.milestone) end
            if request and request.aside then print("[Campfire] BANTER",agent.key,request.after,request.aside) end
            agent.group.quietUntil=GetTime()+12
            local interval=agent.group.interval
            agent.speakafter=GetTime()+interval
            agent.group.nextchat=GetTime()+(request and math.min(interval,18) or interval)
        end
    end
    local ok=pcall(function() TheSim:QueryServer(endpoint("/decide"),response,"POST",json.encode(state)) end)
    if not ok then offline(agent) end
end

local function tick(agent)
    if agent.group.boarding or agent.inst.sg:HasStateTag("devoured") then return end
    if agent.inst.components.drownable and require("campfire_sea").checkWater(agent) then return end
    if agent.doze and Rest.check(agent) then return end
    if not valid(agent.owner) or agent.inst.cf.down or agent.paused then
        if agent.action or agent.pending then clear(agent) end
        return
    end
    if agent.modelWait and not agent.request and not agent.pending and not agent.duel
        and not agent.drops and not (agent.job and agent.job.emergency)
        and GetTime()>=(agent.retryModel or 0) then
        agent.request=agent.modelWait
        agent.modelWait=nil
        if agent.request.turn~=agent.group.turn then agent.request.reply=false end
    end
    if not agent.modelWait then pickUpConversation(agent) end
    if agent.queued and not agent.modelWait and not agent.pending and not agent.request and not agent.job and not agent.duel and not agent.drops then
        local order=agent.queued
        agent.queued=nil
        if order.recipient and (order.recipient=="lin" or order.recipient=="man") and not agent.group[order.recipient] then
            agent.event="下一单的交接对象已经离队"
            if Party.notify then Party.notify(agent.owner,agent.event) end
        else
            order.turn=agent.group.turn
            order.reply=false
            agent.request=order
            agent.task=order.text or ""
            agent.next=GetTime()
        end
    end
    if agent.pending and GetTime()>=agent.pending then offline(agent) end
    if not agent.duel and agent.inst:GetCurrentPlatform() and require("campfire_sea").passenger(agent) then
        if agent.request and not agent.pending then decide(agent) end
        return
    elseif agent.aboardAt and not agent.inst:GetCurrentPlatform() then
        agent.aboardAt=nil agent.aboardJob=nil agent.stage=nil
        agent.knownAfter=0 agent.next=GetTime()+.4
    end
    if agent.iceFishing and require("campfire_icehole").tick(agent) then return end
    if agent.fishing and Fishing.tick(agent) then return end
    if Missions.exitWindow(agent) then return end
    if require("campfire_hearth").backupLight(agent) then return end
    if agent.caution and Combat.evade(agent) then return end
    if agent.duel then
        if not agent.pending and agent.request then decide(agent) end
        return
    end
    if Raid.watch(agent,decide) then
        if agent.request and not agent.pending then decide(agent) end
        return
    end
    if not agent.request and not agent.duel and (agent.returnBoat or agent.inst:GetCurrentPlatform()) and
        require("campfire_sea").recover(agent) then return end
    if agent.job and agent.job.voyage and agent.inst:GetCurrentPlatform() and not agent.request and not agent.duel then
        if not agent.inst.sg:HasStateTag("busy") then Missions.step(agent) end
        return
    end
    if Nav.unstick(agent) then return end
    if agent.offer and not agent.job and not agent.pending and not agent.request and not agent.inst.cf.down then
        local offer=agent.offer
        if offer.key and offer.key~="" then
            agent.suspended={action=agent.action,task=agent.task}
            Missions.start(agent,{goal="pickup",directed=true})
            agent.offer=offer
        end
    end
    Missions.abortTrip(agent)
    if require("campfire_firewatch").step(agent) then return end
    if Missions.aid(agent) then return end
    if Rest.try(agent) then return end
    if Skills.reflex(agent) then return end
    if not agent.job and agent.lootSpot and not agent.request and Combat.loot(agent) then return end
    Raid.consider(agent)
    if agent.group.journey and agent.group.journey.active and agent.group.shard=="surface" then
        require("campfire_research").notifyTrip(agent)
    end
    if Missions.protect(agent) then return end
    if agent.group.passage and Passage.step(agent) then return end
    if agent.waitfor and GetTime()<agent.waitfor then stop(agent) return end
    if agent.notice then
        if GetTime()>=(agent.nextnotice or 0) then
            speak(agent,agent.notice)
            agent.nextnotice=GetTime()+110
        end
        agent.notice=nil
    end
    if agent.action=="waitstock" and not agent.drops then finish(agent,"已留作储备") end
    local now=GetTime()
    local review=agent.job and agent.action=="mission"
        and now>=(agent.reviewAt or math.huge) and not agent.target
    local peer=agent.group.deciding
    local ourTurn=not peer or peer==agent or not valid(peer.inst) or not peer.pending
    local request=agent.request
    local first=request and request.after and agent.group[request.after]
    local waitForPeer=first and not first.failed and not first.paused and not first.inst.cf.down and
        first.request and first.request.turn==request.turn and now<(request.waitUntil or 0)
    if not agent.pending and not agent.drops and (not agent.retryModel or now>=agent.retryModel)
        and not waitForPeer and (agent.request or ourTurn and (not agent.job and now>=agent.next or review)) then decide(agent) end
    if agent.action then execute(agent) end
end

local function guarded(agent,fn)
    if agent.fault or not valid(agent.owner) then return end
    local ok,problem=pcall(fn,agent)
    if not ok then
        print("CF_FAULT",agent.key,problem)
        agent.fault=true
        agent.paused=true
        clear(agent)
        speak(agent,"【系统】动作暂停，请用 /cf resume 重试。")
    end
end

local function dismiss(group, key, departing, parked)
    local agent = group[key]
    if agent then
        if departing then agent.marked=nil end
        if agent.seaBoat then require("campfire_sea").depart(agent) end
        clear(agent,departing)
        if valid(agent.inst) then
            if not departing then
                if not parked then agent.inst.components.inventory:DropEverything() end
                group.away[key]=agent.inst:GetSaveRecord()
            end
            agent.inst:Remove()
        end
        group[key] = nil
    end
end

local function invite(owner, group, key, saved)
    if group[key] and valid(group[key].inst) then return end
    local record=saved and saved.actor or group.away[key]
    local inst = record and SpawnSaveRecord(record) or SpawnPrefab("campfire_" .. key)
    if not inst then return end
    group.away[key]=nil
    inst.persists=false
    if owner.migrationpets then table.insert(owner.migrationpets,inst) end
    local pos = group.landing or owner:GetPosition()
    -- On the same shard keep the real work site or downed location.
    -- Rejoining the party must not act as a recall or bypass a rescue.
    local at=group.resumingHere and saved and (saved.place or saved.actor)
    if at and type(at.x)=="number" and type(at.z)=="number" and TheWorld.Map:IsPassableAtPoint(at.x,0,at.z) then
        inst.Transform:SetPosition(at.x,0,at.z)
    else
        local offset = FindWalkableOffset(pos, key == "lin" and 0 or PI, 2.5, 10, true, true)
        inst.Transform:SetPosition((offset and pos + offset or pos):Get())
    end
    local agent = {
        inst = inst, owner = owner, group = group, key = key, next = GetTime() + (key == "lin" and .1 or 1.2),
        message = "", heard = "", result = "刚入队", revision = 0, speakafter = 0,
        blocked={},claims=reservations, approach=approach, stop=stop, finish=finish,harvest=harvest,notify=Party.notify,
        replan=Missions.block,afterwork=Missions.afterWork,separate=saved and saved.separate or false,
        task=saved and saved.task or "",paused=saved and saved.paused or false,
        trade=saved and saved.trade or "",lastjob=saved and saved.lastjob,lastdone=saved and saved.lastdone,
        mood=saved and saved.mood or "平静",bond=saved and saved.bond or 50,landmarks=saved and saved.landmarks or {},
    }
    group[key] = agent
    require("campfire_shadows").attach(agent)
    require("campfire_tracking").attach(agent)
    require("campfire_burrow").attach(agent)
    inst.entity:SetCanSleep(false)
    if saved then
        agent.result=saved.result or "回到队伍"
        agent.queued=saved.queued
        if saved.job and Missions.supports(saved.job.goal) then
            Missions.start(agent,{text=saved.task,goal=saved.job.goal},saved.job)
            agent.suspended=saved.suspended
        elseif saved.action=="stay" or saved.action=="escort" or saved.action=="guard" then
            agent.action=saved.action
            agent.next=math.huge
        end
    end
    inst:ListenForEvent("attacked",function(_,data)
        local attacker=data and data.attacker
        agent.attacker=attacker
        agent.lastsafe=nil
        local duel=agent.duel
        if duel and attacker==agent.prey then
            local now=GetTime()
            if duel.boss and agent.inspectDuel and valid(attacker) then
                print("[Campfire] INCOMING",agent.key,attacker.prefab,duel.state or "",math.floor(30*(now-(duel.changed or now))),
                    math.floor(10*math.sqrt(agent.inst:GetDistanceSqToInst(attacker))),duel.hits)
                if attacker.sg and (attacker.prefab=="shrouden" or attacker.prefab=="charlie_boss") then
                    print("[Campfire] SHADOW_IN",agent.key,attacker.sg.currentstate.name,math.floor(attacker.sg:GetTimeInState()*30),
                        math.floor(math.sqrt(agent.inst:GetDistanceSqToInst(attacker))*10),
                        math.floor((attacker:GetAngleToPoint(agent.inst.Transform:GetWorldPosition())-attacker.Transform:GetRotation()+540)%360-180),agent.inst.sg.currentstate.name)
                end
            end
            if now-(duel.lastInjury or -20)<5.2 then
                duel.reposition=now+1.65
                duel.lastInjury=nil
                print("[Campfire] SIDE_STEP",agent.key,attacker.prefab)
            else duel.lastInjury=now end
        end
        if valid(attacker) and attacker~=agent.prey and not attacker:HasTag("player") and not attacker:HasTag("campfire_friend") then
            agent.hazard={entity=attacker,untiltime=GetTime()+7}
            if agent.job and agent.target and agent.blocked and (agent.action=="wood" or agent.action=="mine") then
                agent.blocked[agent.target.GUID]=GetTime()+55
                Missions.block(agent,"干活时被袭击，换个安全位置")
            end
        end
    end)
    inst:ListenForEvent("healthdelta",function(_,data)
        if not data or not data.oldpercent or not data.newpercent or data.newpercent>=data.oldpercent then return end
        local cause=tostring(data.cause or (agent.attacker and agent.attacker.prefab) or "unknown")
        local amount=math.floor((data.oldpercent-data.newpercent)*inst.components.health.maxhealth+.5)
        if amount<=0 then return end
        agent.hurtAt=GetTime()
        agent.injury=cause
        if Party.testServer and (amount>=3 or agent.lastHurtKind~=cause or (agent.logDamage or 0)<GetTime()) then
            print("[Campfire] HURT",agent.key,cause,amount,math.floor(inst.components.health.currenthealth),agent.action or "-")
            agent.lastHurtKind=cause
            agent.logDamage=GetTime()+15
        end
        if not agent.duel and inst.components.health:GetPercent()<.60 and amount>=6 then
            agent.event="受伤了，需要拉开距离补血"
            agent.reviewAt=math.min(agent.reviewAt or math.huge,GetTime()+1)
        end
    end)
    inst:ListenForEvent("campfire_stranded",function()
        guarded(agent,require("campfire_sea").stranded)
    end)
    inst:ListenForEvent("onhitother",function(_,d)
        local duel=agent.duel
        local o=d and d.target
        if not duel or not duel.deck or not duel.throwing or not o or not valid(o) or not d.damage or d.damage<=0 then return end
        if o==agent.prey or o.prefab=="crabking_icewall" and agent.prey and agent.prey:IsValid() and o:IsNear(agent.prey,10) then
            duel.last=GetTime()
        end
    end)
    inst:ListenForEvent("killed",function(_,d)
        if d and d.victim then Journey.kill(agent,d.victim) end
    end)
    inst:ListenForEvent("cf_down",function()
        Journey.loss(agent)
        clear(agent)
        Continuity.update(groups)
        agent.result="重伤倒下，等待救赎之心"
        agent.event=agent.result
        speak(agent,"【系统】重伤倒下，需要救赎之心。")
        local other=group[key=="lin" and "man" or "lin"]
        if group.passage then Passage.cancel(group) end
        group.tripDelay=GetTime()+135
        if other and not other.paused and not other.inst.cf.down then
            if not other.request and not other.duel and not other.caution and not other.drops and not other.suspended
                and other.job and not other.job.directed and not other.job.emergency and not other.job.engaged then
                clear(other)
                other.task=""
            end
            other.event=names[key].."倒下了，需要救赎之心"
            other.next=GetTime()
            other.reviewAt=GetTime()+1
            print("[Campfire] RALLY_CANCEL",other.key,key)
        end
    end)
    inst:ListenForEvent("cf_rescued",function()
        Continuity.update(groups)
        agent.result="队友救了我"
        agent.milestone="rescued"
        agent.event=agent.result
        agent.next=GetTime()
    end)
    inst:ListenForEvent("cf_received",function(_,data)
        agent.result="收到队友给的"..(data.prefab or "材料")
        agent.event=agent.result
        if not agent.job and agent.next~=math.huge then agent.next=GetTime()+1 end
    end)
    inst:ListenForEvent("onremove", function()
        if agent.target then reservations[agent.target] = nil end
        if group[key] == agent then group[key] = nil end
    end)
    inst:DoPeriodicTask(.35, function() guarded(agent,tick) end)
    inst:DoPeriodicTask(1, function() guarded(agent,Activity.scan) end)
    inst:DoPeriodicTask(2*FRAMES, function() if agent.duel or agent.caution then guarded(agent,Combat.frame) end end)
    inst:DoPeriodicTask(1, function() guarded(agent,Vitals.check) end)
end

local function descriptor(agent)
    local inst=agent.inst
    local status = inst.cf.down and "重伤" or agent.paused and "暂停" or agent.failed and "离线" or agent.retreating and "赶回火坑" or agent.nightSafe and "守火等天亮" or agent.reheating and "烤火回温" or agent.stage or agent.pending and "思考" or labels[agent.action] or "等待"
    return {label=status, hp=inst.components.health:GetPercent(), food=inst.components.hunger:GetPercent(),
        mind=inst.cf.spirit/inst.cf.maxspirit, mood=agent.mood,bond=agent.bond,aim=agent.aim or "",
        bag=Vitals.bag(inst),progress=Missions.progress(agent),problem=agent.problem or "",last=agent.lastOrder and agent.lastOrder.summary or agent.lastdone or ""}
end

local function refresh(owner,group)
    if not valid(owner) then return end
    local status={}
    for _,key in ipairs({"lin","man"}) do
        if group[key] and valid(group[key].inst) then status[key]=descriptor(group[key]) end
    end
    if group.guestTrip and Trip.frame(group,status) then return end
    if group.departed and group.remoteFrame then status=group.remoteFrame.actors or {} end
    if Party.render and (status.lin or status.man or group.visible) then Party.render(owner,group.hud and status or {}) end
    group.visible=status.lin or status.man
    if not (status.lin or status.man or group.panel) or group.waiting and group.waiting>GetTime() then return end
    local body={session=group.session,epoch=group.epoch,mode=group.mode,actors=status,lines=group.lines,interrupt=group.interrupt or false,
        lobby=group.panel or false,turn=group.turn,trades={}}
    for _,key in ipairs({"lin","man"}) do
        local member=group[key]
        if member and member.tradePending then body.trades[key]={day=TheWorld.state.cycles+1,text=member.tradePending} end
    end
    group.lines={}
    group.interrupt=false
    group.waiting=GetTime()+6
    local function receive(data,success,code)
        if not valid(owner) or groups[owner]~=group then return end
        group.waiting=nil
        if not success or code~=200 then group.waiting=GetTime()+6 return end
        for key,trade in pairs(body.trades) do
            if group[key] and group[key].tradePending==trade.text then group[key].tradePending=nil end
        end
        local ok,result=pcall(json.decode,data or "")
        if ok and type(result)=="table" then
            local controls={lin=true,man=true,both=true,recall=true,stop=true,resume=true,here=true,radio=true,spatial=true,mute=true,cut=true}
            if controls[result.command] then Party.command(owner,result.command)
            elseif type(result.input)=="string" and result.input~="" and #result.input<=512 then Party.message(group,result.input,false) end
        end
    end
    TheSim:QueryServer(endpoint("/pulse"),receive,"POST",json.encode(body))
end

function Party.detach(owner)
    local group=groups[owner]
    if not group then return end
    Trip.detach(group)
    if group.pulse then group.pulse:Cancel() end
    dismiss(group,"lin",true)
    dismiss(group,"man",true)
    groups[owner]=nil
    Continuity.update(groups)
end

-- Ownership changes only on acceptance by the other shard. Keep the
-- captain's channel alive, and remove the old bodies without dropping gear.
function Party.vacate(group)
    group.passage=nil
    group.boarding=nil
    group.deciding=nil group.routing=nil group.queue=nil
    group.away={}
    dismiss(group,"lin",true)
    dismiss(group,"man",true)
    group.lines={}
    Continuity.update(groups)
end
function Party.comeBack(g)
    if not g.guestTrip then return end
    for _,k in ipairs({"lin","man"}) do
        if g[k] and g[k].inst.cf.down then
            local friend=g[k=="lin" and "man" or "lin"]
            if friend and not friend.inst.cf.down then
                Passage.cancel(g)
                if not (friend.job and friend.job.goal=="rescuecrew") then
                    clear(friend)
                    friend.paused=false
                    Missions.start(friend,{goal="rescuecrew",text="先救起搭档，再一起回来",directed=true})
                    friend.job.internalTransit=true
                end
                g.recallAfterAid=true
                Trip.notifyCaptain(g,"有人倒地，我先救搭档，再一起往出口走。")
                print("[Campfire] TRIP_AID_FIRST",friend.key,k)
            else
                g.recallAfterAid=nil
                Trip.notifyCaptain(g,"另一层的同伴都倒下了。需要你过洞带救赎之心来救人。")
            end
            return
        end
    end
    g.recallAfterAid=nil
    Passage.cancel(g)
    for _,k in ipairs({"lin","man"}) do
        local a=g[k]
        if a then
            clear(a)
            a.paused=false
            Missions.start(a,{goal=g.shard=="caves" and "ascend" or "descend",text="经洞口回到队长所在的世界",directed=true})
            a.job.internalTransit=true
        end
    end
    g.independent=true
    print("[Campfire] TRIP_RETURN",g.shard)
end
local function create(owner,saved)
    local shard=TheWorld:HasTag("cave") and "caves" or "surface"
    local group={
        owner=owner,session=saved and saved.session or (tostring(math.random(10000000,99999999)).."-"..tostring(math.random(10000000,99999999))),
        shard=shard,homes=saved and saved.homes or {},away=saved and saved.away or {},
        hud=(saved and saved.hud~=false) or (not saved and (not Party.settings or Party.settings.hud)),
        mode=saved and saved.mode or (Party.settings and Party.settings.voice or "radio"),lines={},nextchat=0,
        friends=saved and saved.friends or false,interval=Party.settings and Party.settings.interval or 55,lastLines={},
    }
    group.home=group.homes[shard]
    group.gardens=saved and saved.gardens or {}
    group.journey=saved and saved.journey or nil
    Journey.state(group)
    group.byShard=saved and saved.byShard or {}
    local localData=group.byShard[shard] or {}
    group.sectors=localData.sectors
    group.traps=localData.traps or {}
    group.warrens=localData.warrens or {}
    group.areas=localData.areas or {}
    group.rocky=localData.rocky or {}
    group.ponds=localData.ponds or {}
    group.transplants=localData.transplants or {}
    group.entry=localData.entry
    group.caveTrail=localData.caveTrail
    group.land=localData.land or {}
    group.fuelPlots=localData.fuelPlots or {}
    group.allowCoal=Party.settings and Party.settings.coal==true
    group.sightings=localData.sightings
    group.turn=saved and saved.turn or 0
    group.independent=saved and saved.independent==true or false
    if saved then group.gateChoice=saved.gateChoice end
    group.completedTrip=saved and saved.completedTrip
    group.recallAfterAid=saved and saved.recallAfterAid or nil
    group.built=localData.built or saved and saved.shard==shard and saved.built or {}
    groups[owner]=group
    owner:ListenForEvent("onremove",function() Party.detach(owner) end)
    owner:ListenForEvent("ms_becameghost",function()
        if groups[owner]~=group then return end
        Continuity.update(groups)
        for _,key in ipairs({"lin","man"}) do
            local agent=group[key]
            if agent then
                if agent.action=="escort" or agent.action=="guard" or agent.action=="stay" or agent.action=="follow"
                    or agent.request and (agent.request.goal=="escort" or agent.request.goal=="stay" or agent.request.goal=="guard") then clear(agent) end
                if agent.job and agent.job.delivery and agent.job.recipient~="man" and agent.job.recipient~="lin" then
                    agent.job.delivery=false
                    agent.job.recipient=""
                end
                if agent.suspended then agent.suspended.action=nil end
                agent.event="队长变成了幽灵"
                agent.milestone="ghost"
                if not agent.job then agent.next=GetTime() else agent.reviewAt=GetTime()+1 end
            end
        end
    end)
    owner:ListenForEvent("ms_respawnedfromghost",function()
        if groups[owner]~=group then return end
        Continuity.update(groups)
        for _,key in ipairs({"lin","man"}) do
            local a=group[key]
            if a then a.event="队长复活了" a.milestone="reunion" end
        end
    end)
    group.epoch=tostring(owner.GUID).."-"..tostring(math.random(100000,999999))
    group.pulse=owner:DoPeriodicTask(.85,function() refresh(owner,group) end)
    return group
end

function Party.connect(owner)
    if not valid(owner) then return end
    local client=owner.userid and owner.userid~="" and TheNet:GetClientTableForUser(owner.userid) or nil
    if client and client.admin then
        local group=groups[owner] or create(owner)
        group.panel=true
        print("[Campfire] PANEL ready")
    elseif not client and (owner.cfPanelRetries or 0)<6 then
        owner.cfPanelRetries=(owner.cfPanelRetries or 0)+1
        owner:DoTaskInTime(1.5,Party.connect)
    end
end

function Party.save(owner)
    local group=groups[owner]
    if not group then return end
    if group.departed then
        return {session=group.session,departed=group.departed,mode=group.mode,shard=group.shard,hud=group.hud,
            independent=group.independent,gateChoice=group.gateChoice,turn=group.turn,friends=group.friends}
    end
    group.homes[group.shard]=group.home
    local data={session=group.session,homes=group.homes,mode=group.mode,friends=group.friends,away=group.away,hud=group.hud,focus=group.focus,shard=group.shard}
    local travel=group.passage
    if travel and travel.notified then
        local gate=travel.gate and travel.gate:IsValid() and travel.gate.components.worldmigrator
        data.crossing={who=travel.who,goal=travel.goal,escaping=travel.escaping,x=travel.x,z=travel.z,gate=gate and gate.id or nil}
    end
    data.independent=group.independent
    data.gateChoice=group.gateChoice
    data.completedTrip=group.completedTrip
    data.recallAfterAid=group.recallAfterAid
    data.turn=group.turn
    data.gardens=group.gardens
    data.journey=group.journey
    local sightings={}
    for kind,points in pairs(group.sightings or {}) do
        local entries={}
        for id,p in pairs(points) do
            if GetTime()-p.time<850 then table.insert(entries,{id=id,p=p}) end
        end
        table.sort(entries,function(a,b) return a.p.time>b.p.time end)
        sightings[kind]={}
        for i=1,math.min(15,#entries) do sightings[kind][entries[i].id]=entries[i].p end
    end
    group.byShard[group.shard]={built=group.built,sectors=group.sectors,sightings=sightings,traps=group.traps,warrens=group.warrens,areas=group.areas,rocky=group.rocky,ponds=group.ponds,transplants=group.transplants,entry=group.entry,land=group.land,caveTrail=group.caveTrail,fuelPlots=group.fuelPlots}
    data.byShard=group.byShard
    data.built=group.built
    for _,key in ipairs({"lin","man"}) do
        local agent=group[key]
        if agent and valid(agent.inst) then
            Rest.wake(agent)
            Combat.save(agent)
            Fishing.cancel(agent)
            local pos=agent.inst:GetPosition()
            data[key]={actor=agent.inst:GetSaveRecord(),place={x=pos.x,z=pos.z},task=agent.task,paused=agent.paused,result=agent.result,
                mood=agent.mood,bond=agent.bond,landmarks=agent.landmarks,job=agent.job,action=agent.action,separate=agent.separate,queued=agent.queued,
                trade=agent.trade,lastjob=agent.lastjob,lastdone=agent.lastdone,suspended=agent.suspended,
                experiences=agent.experiences,aim=agent.aim,backlog=agent.backlog,recent=agent.recent,wish=agent.wish,wishUntil=agent.wishUntil,lastOrder=agent.lastOrder,plannedDay=agent.plannedDay}
        end
    end
    return data
end

function Party.restore(owner,saved,landing)
    -- json.decode may also return the byte offset as its second value.
    if type(landing)=="number" then landing=nil end
    if groups[owner] or not saved or not saved.session then return end
    local group=create(owner,saved)
    if saved.departed then
        Trip.restoreHome(group,saved.departed)
        return group
    end
    group.landing=landing
    group.resumingHere=saved.shard==group.shard and not landing
    if saved.completedTrip then Trip.receivedBefore(saved.session,saved.completedTrip) end
    Passage.arrived(saved,group)
    group.focus=saved.focus
    for _,key in ipairs({"lin","man"}) do
        if saved[key] then
            if saved.shard~=group.shard and saved[key].job then
                local point=landing or owner:GetPosition()
                saved[key].job.origin={x=point.x,z=point.z}
                saved[key].job.attempts=0
            end
            invite(owner,group,key,saved[key])
            if group[key] then
                group[key].aim=saved[key].aim
                group[key].backlog=saved[key].backlog
                group[key].lastOrder=saved[key].lastOrder
                group[key].plannedDay=saved[key].plannedDay
                group[key].recent=saved[key].recent
                group[key].experiences=saved[key].experiences
                group[key].wish=saved[key].wish
                group[key].wishUntil=saved[key].wishUntil
            end
        end
    end
    group.landing=nil
    local restored=group.resumingHere
    group.resumingHere=nil
    owner:DoTaskInTime(.5,function()
        if landing or restored or groups[owner]~=group then return end
        for _,key in ipairs({"lin","man"}) do
            local agent=group[key]
            if agent and valid(agent.inst) and not agent.inst:IsNear(owner,20) then
                agent.inst.Transform:SetPosition(owner.Transform:GetWorldPosition())
            end
        end
    end)
    return group
end

local function assign(group,live,guest,routes,turn)
    if routes.notice and Party.notify then Party.notify(group.owner,routes.notice) end
    if not guest then group.focus=routes.focus or group.focus end
    for _,key in ipairs({"lin","man"}) do
        local agent=group[key]
        local route=routes.orders[key]
        if live[key] and agent and valid(agent.inst) and not agent.inst.cf.down then
            if type(route)=="table" and type(route.goal)=="string" then
                if route.missing then
                    if Party.notify then Party.notify(group.owner,"交接对象不在队中。") end
                elseif not guest and route.goal=="amend" then
                    local note=Amend.apply(agent,route,turn)
                    if note and route.reply and turn==group.turn then speak(agent,note) end
                elseif guest then
                    if not agent.job and not agent.request and agent.action~="stay" and agent.action~="escort" then
                        agent.heard="附近朋友建议："..route.text
                        agent.next=GetTime()
                    end
                else
                    if route.graduate then
                        Journey.begin(group)
                        if group.gateChoice==nil and Party.settings and Party.settings.independentJourney then
                            group.independent=true
                            if Party.testServer then print("[Campfire] INDEPENDENT_JOURNEY",group.shard) end
                        end
                    end
                    if route.settle then
                        Journey.pause(group)
                        if group.gateChoice==nil and not group.guestTrip then group.independent=false end
                        for _,who in ipairs({"lin","man"}) do if group[who] then group[who].backlog=nil end end
                    end
                    route.turn=turn
                    if route.joint or route.jointHerd then route.jointId=group.epoch.."-"..turn end
                    if route.goal=="herd" then
                        local p=agent.owner:GetPosition()
                        route.placeAt={x=p.x,z=p.z}
                    end
                    if route.after then route.waitUntil=GetTime()+12*TheSim:GetTimeScale() end
                    local conversational=route.goal=="chat" or route.goal=="status" or route.goal=="inventory" or route.goal=="recipe" or route.goal=="supply"
                    if route.goal=="supply" then Missions.offer(agent,route.supply) end
                    if route.free then agent.separate=true end
                    if route.goal=="escort" then agent.separate=false end
                    -- A question during model latency must not cancel the order it is asking about.
                    if conversational and agent.request and not agent.request.aside and not route.cancelEscort then
                        agent.followup=route
                    else
                        if not conversational and group.passage and route.goal~="descend" and route.goal~="ascend" then Passage.cancel(group) end
                        if not conversational or route.free and (agent.action=="follow" or agent.action=="escort") then clear(agent) end
                        agent.pending=nil
                        agent.revision=agent.revision+1
                        agent.retryModel=nil
                        agent.heard=""
                        agent.request=route
                        if route.goal=="withdraw" then
                            if agent.group.journey then agent.group.journey.watch=nil end
                            agent.group.fightCall=nil
                            Combat.fallback(agent,"听你的，先脱战")
                        end
                        -- A clear movement instruction applies as soon as it has been routed.
                        -- Model latency can delay an acknowledgement, never the stop itself.
                        if route.goal=="stay" or route.goal=="escort" or route.goal=="guard" then
                            agent.stop(agent)
                            agent.action=route.goal
                            agent.next=math.huge
                            agent.automatic=false
                            agent.aim=route.goal=="stay" and "留在原地等你" or route.goal=="escort" and "跟着队长走" or "在旁边掩护"
                            if not route.reply then agent.request=nil end
                        end
                        agent.fault=false
                        agent.paused=false
                        if not conversational then agent.task=route.text end
                    end
                    print("[Campfire] ORDER",key,route.goal,route.recipient or "-",route.qty or 0)
                end
            elseif not guest and (routes.exclusive=="man" or routes.exclusive=="lin") and routes.exclusive~=key
               and (agent.action=="escort" or agent.action=="follow" or agent.request and agent.request.goal=="escort") then
                clear(agent)
                agent.separate=true
                agent.task=""
                agent.next=GetTime()+1
            end
        end
    end
end

local function dispatch(group)
    if group.routing or not group.queue or #group.queue==0 or groups[group.owner]~=group then return end
    local entry=table.remove(group.queue,1)
    group.routing=entry
    local function receive(body,success,status)
        if group.routing~=entry or groups[group.owner]~=group then return end
        group.routing=nil
        if entry.timer then entry.timer:Cancel() end
        local ok,routes=pcall(json.decode,body or "")
        if not success or status~=200 or not ok or type(routes)~="table" or type(routes.orders)~="table" then
            -- /orders only parses text. A retry cannot apply the old route twice because
            -- each attempt owns a separate token and matching callback.
            if not entry.retried and not entry.guest and entry.turn==group.turn then
                table.insert(group.queue,1,{text=entry.text,live=entry.live,turn=entry.turn,retried=true})
                print("[Campfire] ROUTE_RETRY",status)
            elseif entry.turn==group.turn and Party.notify then
                print("[Campfire] ROUTE_FAILED",status)
                Party.notify(group.owner,"本机服务未就绪，请重试。")
            end
        else
            assign(group,entry.live,entry.guest,routes,entry.turn)
        end
        dispatch(group)
    end
    entry.timer=group.owner:DoTaskInTime(6*math.max(1,TheSim:GetTimeScale() or 1),function() receive("",false,0) end)
    local ok=pcall(function()
        TheSim:QueryServer(endpoint("/orders"),receive,"POST",
            json.encode({text=entry.text,party=entry.live,focus=group.focus or ""}))
    end)
    if not ok then receive("",false,0) end
end
local function cancelRoutes(group)
    if group.routing and group.routing.timer then group.routing.timer:Cancel() end
    group.queue={}
    group.routing=nil
end
function Party.message(group,message,guest)
    if group.boarding then Trip.abort(group) end
    if group.departed then
        if not guest then Trip.command(group,message) end
        return
    end
    if not guest then
        group.turn=group.turn+1
        group.interrupt=true
        group.lines={}
        group.quietUntil=GetTime()+12
        group.nextchat=math.max(group.nextchat,group.quietUntil)
        if message=="stop" or message=="resume" then cancelRoutes(group) end
    end
    local live={}
    for _,key in ipairs({"lin","man"}) do
        local agent=group[key]
        if agent and valid(agent.inst) then
            if not guest then
                agent.listenFor=nil
                if agent.request and agent.request.aside then
                    agent.pending=nil agent.revision=agent.revision+1 agent.request=nil
                end
            end
            if not guest and (message=="stop" or message=="resume") then
                clear(agent)
                agent.fault=false
                agent.paused=message=="stop"
                agent.task=""
                agent.wish=nil
                agent.heard=""
                agent.next=GetTime()
            elseif not agent.inst.cf.down and (not guest or not agent.paused and agent.inst:IsNear(guest,14)) and
                (group.mode~="spatial" or agent.inst:IsNear(group.owner,22)) then
                live[key]=true
            end
        end
    end
    if not (live.lin or live.man) then return end
    group.queue=group.queue or {}
    if #group.queue>=10 then
        if Party.notify and not guest then Party.notify(group.owner,"小队正忙，稍后再说。") end
        return
    end
    table.insert(group.queue,{text=message,guest=guest,live=live,turn=group.turn})
    dispatch(group)
end

function Party.guest(caller,message)
    if #message==0 or #message>400 then return end
    if caller.cf_nextguest and caller.cf_nextguest>GetTime() then return end
    caller.cf_nextguest=GetTime()+4
    for owner,group in pairs(groups) do
        if group.friends and valid(owner) and caller:IsNear(owner,20) then Party.message(group,message,caller) end
    end
end

function Party.command(owner, message)
    local group = groups[owner] or create(owner)
    if group.boarding then Trip.abort(group) end
    if message=="stop" or message=="resume" then group.recallAfterAid=nil end
    if Trip.command(group,message) then return group end
    if message=="leave" or message=="recall" or message=="lin" or message=="man" then cancelRoutes(group) end
    if message=="stop" or message=="resume" or message=="leave" or message=="recall" then Passage.cancel(group) end
    if message=="毕业进度" or message=="journey" then
        local progress=Journey.summary(group)
        if Party.notify then Party.notify(owner,progress.text.." · "..progress.stage) end
        if Party.testServer then print("[Campfire] JOURNAL",progress.text) end
    elseif message=="cut" then
        group.turn=group.turn+1
        group.interrupt=true
        group.lines={}
    elseif message=="help" or message=="" then
        if Party.notify then
            Party.notify(owner,"/cf freegate 同伴自行过洞，/cf togethergate 随队长同行。")
            Party.notify(owner,"篝火 · /cf both 邀请两人，/cf lin 或 /cf man 单独邀请。")
            Party.notify(owner,"/cf 林野砍树，小满挖矿 ｜ bag 背包 ｜ status 状态 ｜ here 营地 ｜ recall 召回")
            Party.notify(owner,"/cf stop 暂停 ｜ resume 自主 ｜ radio 开黑 ｜ spatial 距离 ｜ mute 静音 ｜ leave 离队")
        end
    elseif message=="bag" or message=="背包" or message=="林野背包" or message=="小满背包" then
        for _,key in ipairs({"lin","man"}) do
            local a=group[key]
            if a and valid(a.inst) and (message=="bag" or message=="背包" or message==names[key].."背包") then
                local summary=Vitals.summary(a.inst)
                if Party.notify then
                    for _,row in ipairs(summary) do Party.notify(owner,names[key].." · "..row) end
                    if a.job then Party.notify(owner,Missions.progress(a)) end
                end
                if Party.testServer then print("[Campfire] BAG",key,table.concat(summary," / ")) end
            end
        end
    elseif message == "both" or message == "lin" or message == "man" then
        group.panel=true
        group.turn=group.turn+1
        group.interrupt=true
        group.lines={}
        Survival.establish(group)
        for _, key in ipairs({"lin", "man"}) do
            if message == "both" or message == key then invite(owner, group, key) else dismiss(group, key, false, true) end
        end
        if message~="both" then group.focus=message end
        Continuity.update(groups)
        print("[Campfire] ROSTER",message)
    elseif message == "leave" then
        for _,key in ipairs({"lin","man"}) do
            if not group[key] and group.away[key] then invite(owner,group,key) end
        end
        dismiss(group, "lin")
        dismiss(group, "man")
        Continuity.update(groups)
    elseif message=="recall" then
        group.turn=group.turn+1
        group.lines={}
        group.interrupt=true
        for _,key in ipairs({"lin","man"}) do
            local agent=group[key]
            if agent and valid(agent.inst) and not agent.inst.cf.down then
                clear(agent)
                agent.fault=false
                agent.paused=false
                agent.message=""
                agent.heard=""
                agent.task=""
                local point=owner:GetPosition()
                local delta=FindWalkableOffset(point,key=="lin" and 0 or PI,2.8,10,true,true)
                if delta then agent.inst.Transform:SetPosition((point+delta):Get()) end
                agent.next=GetTime()
            end
        end
    elseif message=="here" then
        local pos=owner:GetPosition()
        if group.home and pos:DistSq(Vector3(group.home.x,0,group.home.z))>225 then
            group.sectors=nil
            group.gardens[group.shard]=nil
            group.built={}
        end
        group.home={x=pos.x,z=pos.z}
        group.campScan=nil
        for _,key in ipairs({"lin","man"}) do if group[key] then group[key].trailPoints=nil end end
        if Party.notify then Party.notify(owner,"已记下本区域营地。") end
    elseif message=="hud" or message=="friends" then
        group[message]=not group[message]
        if Party.notify then Party.notify(owner,(message=="hud" and "状态栏" or "附近好友对话") .. (group[message] and "已开启" or "已关闭")) end
    elseif message=="radio" or message=="spatial" or message=="mute" then
        group.mode=message
        if Party.notify then Party.notify(owner,"篝火语音 · "..message) end
    elseif not (group.lin or group.man) then
        if Party.notify then Party.notify(owner,"输入 /cf both、/cf lin 或 /cf man 邀请同伴") end
    elseif message=="status" then
        for _, key in ipairs({"lin", "man"}) do
            local agent = group[key]
            if agent and valid(agent.inst) then
                local counts = bag(agent)
                local status = descriptor(agent).label
                local vitals=agent.inst.components
                speak(agent, "【系统】" .. status .. " · 血"..math.floor(vitals.health.currenthealth).." 饥"..math.floor(vitals.hunger.current).." 神"..math.floor(agent.inst.cf.spirit).." 草" .. counts.grass .. " 枝" .. counts.twigs .. " 食" .. counts.food)
            end
        end
    else Party.message(group,message,false) end
    return group
end

return Party
