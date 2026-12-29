-- Cooperative travel through a live, reciprocal worldmigrator link.
-- Only server shards can send these messages. The captain never moves.
-- Travel is opt-in. Normal player-led migration remains a separate path.
local json=require("json")
local Trip={}
local P,send
local homes,visits,inbound,outbound,receipts={},{},{},{},{}
local CHUNK=1800
local MAX_PARTS=900
local activeWorld
local keys={"lin","man"}
local function valid(o) return o and o:IsValid() end
local function localID() return tostring(TheShard:GetShardId()) end
local function same(a,b) return tostring(a)==tostring(b) end
local function capable(peer) return peer and peer~=localID() and Shard_IsWorldAvailable(tostring(peer)) end
local function id(v) return type(v)=="string" and #v<=48 and string.match(v,"^%d+%-%d+$") end
local function collect(text)
    if type(text)~="string" then return end
    local ok,body=pcall(json.decode,text)
    if ok and type(body)=="table" then return body end
end
local function tell(peer,k,session,token,seq,data)
    if send and capable(peer) then send(tostring(peer),k,session,token,seq or 0,data or "") end
end
local function notice(g,text)
    if g and valid(g.owner) and P.notify then P.notify(g.owner,text) end
end
local function underAttack(a)
    local threat=a.hazard
    if not threat then return false end
    local e=threat.entity
    if not valid(e) or (threat.untiltime or 0)<GetTime() or
        e.components.health and e.components.health:IsDead() or not e:IsNear(a.inst,13) then
        a.hazard=nil return false
    end
    return true
end
Trip.underAttack=underAttack
local function distanceOK(g,gate)
    if not g or not valid(g.owner) or not valid(gate) or not gate.components.worldmigrator then return false end
    local count=0
    for _,key in ipairs(keys) do
        local a=g[key]
        if a then
            if not valid(a.inst) or a.inst.cf.down or a.paused or a.duel or a.bell or underAttack(a) or a.drops or
                a.fishing or not a.inst:IsNear(gate,3.6) then return false end
            count=count+1
        end
    end
    local m=gate.components.worldmigrator
    return count>0 and m:IsLinked() and m:IsActive() and capable(tostring(m.linkedWorld))
end
-- A destination may be a closed entrance. Use the game's paired
-- activation, then look up the replacement portal on the next tick.
local function landing(h,peer,activate)
    for _,o in pairs(Ents) do
        local m=o.components.worldmigrator
        if m and valid(o) and m:IsLinked() and same(m.id,h.to) and m:IsDestinationForPortal(peer,tonumber(h.from)) then
            if m:IsActive() then return o end
            if activate and o.prefab=="cave_entrance" and not h.opening then
                h.opening=true
                m:ActivatedByOther()
            end
            return
        end
    end
end
local function slices(text)
    local list={}
    local at=1
    while at<=#text do
        local edge=math.min(#text,at+CHUNK-1)
        -- Keep each fragment valid UTF-8, including the last character.
        if edge<#text then
            while edge>at and text:byte(edge+1)>=128 and text:byte(edge+1)<192 do edge=edge-1 end
        end
        list[#list+1]=text:sub(at,edge)
        at=edge+1
    end
    return list
end
local function stopSending(tx)
    if tx.task then tx.task:Cancel() tx.task=nil end
    outbound[tx.session]=nil
    if tx.g then tx.g.boarding=nil end
end
local function reject(tx,reason)
    if tx.committed then return end
    tell(tx.peer,"cancel",tx.session,tx.token)
    stopSending(tx)
    local g=tx.g
    if g then
        local r=g.passage
        if r and g.independent and reason~="owner left" and reason~="command" then
            r.notified=nil r.retryAt=GetTime()+1.1
            r.attempts=(r.attempts or 0)+1
            if r.attempts==1 then notice(g,"过洞中断了，队伍还在原处，安全后会重试。") end
        elseif r then r.notified=nil end
    end
    print("[Campfire] TRIP_ABORT",reason)
end
local function markGhost(anchor,yes)
    if not valid(anchor) then return end
    if yes and not anchor:HasTag("playerghost") then
        anchor:AddTag("playerghost") anchor:PushEvent("ms_becameghost")
    elseif not yes and anchor:HasTag("playerghost") then
        anchor:RemoveTag("playerghost") anchor:PushEvent("ms_respawnedfromghost")
    end
end
local function reviveVisit(v)
    if not v or not valid(v.anchor) then return end
    if v.group then return v.group end
    if not v.saved then return end
    local g=P.restore(v.anchor,v.saved)
    if g then
        g.independent=true g.guestTrip=v
        g.returningFrom=localID()
        v.group=g v.saved=nil
        print("[Campfire] TRIP_VISIT",g.shard,g.lin and 1 or 0,g.man and 1 or 0)
    end
    return g
end
local function pauseVisit(v)
    if not v or not v.group or v.group.boarding or not valid(v.anchor) then return end
    v.saved=P.save(v.anchor)
    P.detach(v.anchor)
    v.group=nil
    print("[Campfire] TRIP_STANDBY")
end
function Trip.saveHost(anchor)
    local v=anchor.cfTrip
    if not v then return end
    local record=v.saved or P.save(anchor)
    if not record then return end
    return {peer=v.peer,token=v.token,session=v.session,saved=record,returning=v.returning}
end
function Trip.loadHost(anchor,data)
    if not data or not id(data.session) or not id(data.token) or not data.saved or data.saved.session~=data.session then return end
    local existing=visits[data.session]
    if existing and valid(existing.anchor) then anchor:DoTaskInTime(0,anchor.Remove) return end
    local v={peer=tostring(data.peer),session=data.session,token=data.token,anchor=anchor,saved=data.saved,seen=GetTime(),returning=data.returning}
    visits[data.session]=v anchor.cfTrip=v
    print("[Campfire] TRIP_RELOAD",data.saved.shard)
end
local function removeVisit(v)
    visits[v.session]=nil
    if valid(v.anchor) then
        if v.group then P.detach(v.anchor) end
        v.anchor.cfTrip=nil v.anchor:Remove()
    end
end
local function meetOwner(g)
    local r=g.departed
    local v=r and visits[g.session]
    if not v or v.token~=r.token or not valid(g.owner) or v.returning then return false end
    local body=v.saved or P.save(v.anchor)
    if not body then return false end
    local owner=g.owner
    body.independent=g.independent
    body.gateChoice=g.gateChoice
    body.recallAfterAid=nil
    body.turn=math.max(body.turn or 0,g.turn or 0)
    removeVisit(v)
    homes[g.session]=nil g.departed=nil
    P.detach(owner)
    local arrived=P.restore(owner,body)
    if arrived then
        local down=arrived.lin and arrived.lin.inst.cf.down or arrived.man and arrived.man.inst.cf.down
        notice(arrived,down and "你已到同一层，倒地的同伴还在原处，需要救赎之心。" or "你已到同一层，队伍在原地继续行动。")
        print("[Campfire] TRIP_REUNION",arrived.shard)
    end
    return arrived~=nil
end
function Trip.restoreHome(g,trip)
    if not trip or not id(trip.token) then return end
    g.departed=trip homes[g.session]=g g.remoteSeen=GetTime()
    g.panel=true
    g.heartbeatAt=0
    g.owner:DoTaskInTime(.25,function()
        if valid(g.owner) and g.departed and same(g.departed.peer,localID()) then meetOwner(g) end
    end)
end
function Trip.detach(g)
    local tx=outbound[g.session]
    if tx and tx.g==g and not tx.committed then reject(tx,"owner left") end
    if g.departed and homes[g.session]==g then
        local r=g.departed
        if tx and tx.g==g and tx.committed then stopSending(tx) end
        tell(r.peer,"offline",g.session,r.token)
        homes[g.session]=nil
    end
end
-- The route notebook can take several seconds to cross. Capture the
-- two physical bodies again at the instant ownership changes. Weather,
-- hunger, fuel use, lost items and real damage must follow the travellers.
local function sendCommit(tx)
    for n,chunk in ipairs(tx.fresh or {}) do
        tell(tx.peer,"final",tx.session,tx.token,n,chunk)
    end
    tell(tx.peer,"commit",tx.session,tx.token,tx.fresh and #tx.fresh or 0)
end
local function pump(tx)
    if outbound[tx.session]~=tx then return end
    local now=GetTime()
    if tx.committed and not tx.repeating then
        if now>=(tx.again or 0) then
            sendCommit(tx)
            tx.again=now+2
        end
        return
    end
    if not tx.committed then
        if now>tx.expiry or not distanceOK(tx.g,tx.gate) or not tx.g.passage then return reject(tx,"interrupted") end
        -- A downed, actively attacked or absent party member is rejected
        -- by distanceOK. Passive losses are captured in the final record.
    end
    if tx.index==0 then
        tell(tx.peer,"begin",tx.session,tx.token,#tx.parts,json.encode(tx.header))
        tx.index=1
    end
    for _=1,6 do
        local part=tx.parts[tx.index]
        if not part then break end
        tell(tx.peer,"part",tx.session,tx.token,tx.index,part)
        tx.index=tx.index+1
    end
    if tx.index>#tx.parts and now>=(tx.again or 0) then
        tell(tx.peer,"check",tx.session,tx.token)
        tx.again=now+1
    end
end
function Trip.offer(g,req)
    if not send or not g.independent or g.departed or g.boarding or not distanceOK(g,req.gate) then return false end
    local v=g.guestTrip
    if visits[g.session] and not v then return false end
    local m=req.gate.components.worldmigrator
    local peer=tostring(m.linkedWorld)
    if v and peer~=v.peer then return false end
    local ok,body=pcall(function() return json.encode(P.save(g.owner)) end)
    if not ok or not body or #body>CHUNK*(MAX_PARTS-4) then return false end
    local token=tostring(g.owner.GUID).."-"..tostring(math.random(10000000,99999999))
    local parts=slices(body)
    local tx={session=g.session,peer=peer,token=token,parts=parts,index=0,gate=req.gate,g=g,
        expiry=GetTime()+18+#parts*.2,
        header={from=tonumber(m.id),to=tonumber(m.receivedPortal),size=#body,final=true,ghost=g.owner:HasTag("playerghost"),
                home=v and v.token or nil}}
    if not tx.header.from or not tx.header.to or #parts>MAX_PARTS then return false end
    g.boarding=true outbound[g.session]=tx
    tx.task=TheWorld:DoPeriodicTask(2*FRAMES,function() pump(tx) end,0)
    print("[Campfire] TRIP_BEGIN",g.shard,tx.header.from,tx.header.to,#parts,#body)
    return true
end
function Trip.abort(g)
    local tx=outbound[g.session]
    if tx and tx.g==g and not tx.committed then reject(tx,"command") end
end

local function recover(session,peer,hold,g,v)
    if not hold or not capable(peer) or outbound[session] or not hold.body or not id(hold.token) then return end
    local p={session=session,peer=peer,token=hold.token,header=hold.header,parts=slices(hold.body),index=0,
        committed=true,repeating=true,g=g,visit=v,fresh=hold.fresh and slices(hold.fresh) or nil}
    outbound[session]=p
    p.task=TheWorld:DoPeriodicTask(2*FRAMES,function() pump(p) end,0)
end
local function committed(tx)
    if not tx.committed then
        local g=tx.g
        if not distanceOK(g,tx.gate) or not g.passage then return reject(tx,"left entrance") end
        local ok,latest=pcall(function()
            local items={}
            for _,k in ipairs(keys) do
                local a=g[k]
                if a then items[k]=a.inst:GetSaveRecord() end
            end
            return json.encode(items)
        end)
        if not ok or not latest or #latest>CHUNK*60 then return reject(tx,"body size") end
        tx.fresh=slices(latest)
        local hold={header=tx.header,token=tx.token,body=table.concat(tx.parts),fresh=latest}
        if P.testServer then
            print("[Campfire] TRIP_VITALS",tx.token,g.lin and math.floor(g.lin.inst.components.health.currenthealth) or 0,
                g.man and math.floor(g.man.inst.components.health.currenthealth) or 0,#tx.fresh)
        end
        tx.visit=g.guestTrip
        if tx.visit then
            tx.visit.saved=collect(hold.body)
            tx.visit.returning=hold
        else
            Trip.restoreHome(g,{peer=tx.peer,token=tx.token,pending=hold,alive=true})
        end
        tx.committed=true
        P.vacate(g)
        print("[Campfire] TRIP_OUT",g.shard,tx.token)
    end
    tx.repeating=nil tx.again=GetTime()+2
    sendCommit(tx)
end
local function complete(tx)
    if not tx.committed then return end
    stopSending(tx)
    if tx.visit then
        removeVisit(tx.visit)
    else
        local g=homes[tx.session]
        if g and g.departed and g.departed.token==tx.token then
            g.departed.pending=nil
            g.heartbeatAt=0
            notice(g,"他们已经到了另一层。正常喊名字就能联系，输入 /cf recall 可以叫他们回来。")
        end
    end
    print("[Campfire] TRIP_ACK",tx.session,tx.token)
end
local function prepare(rx)
    if not rx.body then
        for n=1,rx.n do
            if not rx.parts[n] then tell(rx.peer,"missing",rx.session,rx.token,n) return end
        end
        local raw=table.concat(rx.parts)
        if #raw~=rx.head.size then return end
        local b=collect(raw)
        if not b or b.session~=rx.session or b.departed or not (b.lin or b.man) then return end
        for _,k in ipairs(keys) do
            local m=b[k]
            if m and (type(m)~="table" or type(m.actor)~="table" or m.actor.prefab~="campfire_"..k) then return end
        end
        rx.body=b
    end
    if not landing(rx.head,rx.peer,true) then return end
    tell(rx.peer,"ready",rx.session,rx.token)
end
local function arrive(rx,count)
    local gate=landing(rx.head,rx.peer,true)
    if not gate or not rx.body then return end
    local here=gate:GetPosition()
    local body=rx.body
    if rx.head.final then
        if count<1 or count>60 or count%1~=0 or not rx.fresh then return end
        for n=1,count do if not rx.fresh[n] then return end end
        local final=collect(table.concat(rx.fresh,"",1,count))
        if not final then return end
        for _,key in ipairs(keys) do
            local record=final[key]
            if body[key] then
                if type(record)~="table" or record.prefab~="campfire_"..key or not record.data then return end
            elseif record then return end
        end
        for _,key in ipairs(keys) do if body[key] then body[key].actor=final[key] end end
    end
    local g
    if rx.head.home then
        local old=homes[rx.session]
        if not old or not valid(old.owner) or not old.departed or old.departed.token~=rx.head.home then return end
        local captain=old.owner
        local requested=old.departed.command
        local returnPolicy,choice=old.independent,old.gateChoice
        homes[rx.session]=nil old.departed=nil
        P.detach(captain)
        g=P.restore(captain,body,here)
        if not g then return end
        g.completedTrip=rx.token
        g.independent=returnPolicy g.gateChoice=choice
        g.panel=true
        notice(g,"队伍已从洞口回来。")
        if requested and requested~="" then
            captain:DoTaskInTime(.5,function(o) if valid(o) then P.command(o,requested) end end)
        end
    else
        if visits[rx.session] or homes[rx.session] then return end
        local anchor=SpawnPrefab("campfire_waystation")
        if not valid(anchor) then return end
        anchor.Transform:SetPosition(here:Get())
        local v={session=rx.session,token=rx.token,peer=rx.peer,anchor=anchor,saved=body,seen=GetTime()}
        visits[rx.session]=v anchor.cfTrip=v
        markGhost(anchor,rx.head.ghost)
        g=reviveVisit(v)
        if not g then return end
    end
    receipts[rx.token]={peer=rx.peer,session=rx.session,untiltime=GetTime()+3*TUNING.TOTAL_DAY_TIME}
    inbound[rx.session]=nil
    tell(rx.peer,"arrived",rx.session,rx.token)
    print("[Campfire] TRIP_IN",g.shard,rx.token,math.floor(here.x),math.floor(here.z))
end
local function remoteOrder(v,s)
    if v.returning then return end
    local g=reviveVisit(v)
    if not g or v.returning or type(s)~="string" or #s>512 then return end
    if s=="return" then
        P.comeBack(g)
        return
    end
    P.command(v.anchor,s)
end
function Trip.receive(shard,kind,session,token,seq,msg)
    local peer=tostring(shard)
    if not TheWorld or not TheWorld.ismastersim or not id(session) or not id(token) or not capable(peer) or
        type(kind)~="string" or type(msg)~="string" or #msg>12288 or type(seq)~="number" then return end
    local tx=outbound[session]
    local rx=inbound[session]
    local v=visits[session]
    local h=homes[session]
    if tx and tx.token==token and tx.peer==peer then
        if kind=="ready" then committed(tx) return
        elseif kind=="arrived" then complete(tx) return
        elseif kind=="missing" and tx.parts[seq] then tell(peer,"part",session,token,seq,tx.parts[seq]) return
        elseif kind=="again" and tx.committed and not tx.repeating then tx.index=0 tx.repeating=true tx.again=0 return
        elseif kind=="refused" and not tx.committed then reject(tx,"peer unavailable") return end
    end
    if v and v.peer==peer and v.token==token then
        if kind=="ping" then
            v.seen=GetTime()
            if not v.returning then markGhost(v.anchor,seq==1) reviveVisit(v) end
        elseif kind=="offline" then pauseVisit(v)
        elseif kind=="order" then remoteOrder(v,msg)
        elseif kind=="check" or kind=="commit" or kind=="begin" then tell(peer,"arrived",session,token) end
        return
    end
    if h and h.departed and h.departed.peer==peer and h.departed.token==token then
        if kind=="frame" then
            local b=collect(msg)
            if not b or type(b.actors)~="table" then return end
            h.remoteFrame=b h.remoteSeen=GetTime()
            h.departed.alive=b.alive==true
            h.mode=b.mode or h.mode
            if b.turn and b.turn>=h.turn then
                h.turn=b.turn
                if h.mode=="radio" then
                    for _,line in ipairs(b.lines or {}) do
                        if #h.lines<5 then h.lines[#h.lines+1]=line end
                    end
                end
            end
        elseif kind=="intent" then
            local role,action=msg:match("^(%a+)%-(%a+)$")
            local cmd=({escort="跟着我",guard="掩护我",share="分我点吃的"})[action]
            if cmd and (role=="lin" or role=="man") then h.departed.command=(role=="lin" and "林野" or "小满")..cmd end
        elseif kind=="note" then notice(h,msg) end
        if kind=="frame" or kind=="note" then return end
    end
    local receipt=receipts[token]
    if receipt and (not receipt.peer or receipt.peer==peer) and receipt.session==session then
        if kind=="begin" or kind=="commit" or kind=="check" then tell(peer,"arrived",session,token) end
        return
    end
    if kind=="begin" then
        local header=collect(msg)
        if not header or not tonumber(header.from) or not tonumber(header.to) or
            type(header.size)~="number" or header.size>MAX_PARTS*CHUNK or seq<1 or seq>MAX_PARTS or seq%1~=0 then return end
        if header.home then
            if not h or not h.departed or h.departed.token~=header.home or h.departed.peer~=peer then
                tell(peer,"refused",session,token)
                return
            end
        elseif h or v then tell(peer,"refused",session,token) return end
        if rx and rx.token~=token and rx.expires>GetTime() then tell(peer,"refused",session,token) return end
        inbound[session]={peer=peer,token=token,session=session,n=seq,parts={},head=header,expires=GetTime()+100}
        return
    end
    if not rx or rx.token~=token or rx.peer~=peer then
        if kind=="commit" then tell(peer,"again",session,token) end
        return
    end
    if kind=="cancel" then inbound[session]=nil
    elseif kind=="part" and #msg<=CHUNK and seq%1==0 and seq>0 and seq<=rx.n then rx.parts[seq]=msg
    elseif kind=="final" and rx.head.final and #msg<=CHUNK and seq%1==0 and seq>0 and seq<=60 then
        rx.fresh=rx.fresh or {}
        rx.fresh[seq]=msg
    elseif kind=="check" then prepare(rx)
    elseif kind=="commit" then arrive(rx,seq) end
end

function Trip.requestHome(v,role,action)
    if v and (role=="lin" or role=="man") then
        tell(v.peer,"intent",v.session,v.token,0,role.."-"..action)
    end
end
function Trip.notifyCaptain(g,line)
    local v=g and g.guestTrip
    if v then tell(v.peer,"note",v.session,v.token,0,line) else notice(g,line) end
end
function Trip.note(owner,line)
    local v=owner and owner.cfTrip
    if not v then return false end
    if v.group and (v.group.mode~="spatial" or string.find(line,"【系统】",1,true)) then
        tell(v.peer,"note",v.session,v.token,0,string.sub(line,1,500))
    end
    return true
end
function Trip.frame(g,actors)
    local v=g.guestTrip
    if not v then return false end
    if v.returning or not capable(v.peer) then return true end
    local alive=false
    for _,key in ipairs(keys) do
        if actors[key] then
            actors[key].label=(g.shard=="caves" and "洞穴 · " or "地面 · ")..actors[key].label
            alive=alive or not g[key].inst.cf.down
        end
    end
    local data={actors=actors,mode=g.mode,alive=alive,turn=g.turn,lines=g.mode=="radio" and g.lines or {}}
    local payload=json.encode(data)
    if #payload>10000 then data.lines={} payload=json.encode(data) end
    if #payload<=12288 then tell(v.peer,"frame",g.session,v.token,0,payload) end
    g.lines={}
    return true
end
function Trip.command(g,text)
    if text=="自由过洞" or text=="freegate" or text=="同行过洞" or text=="togethergate" then
        g.independent=text=="自由过洞" or text=="freegate"
        g.gateChoice=g.independent
        if g.departed then
            if not g.independent then Trip.command(g,"recall") end
        else
            if g.passage then g.passage.notified=nil end
            notice(g,g.independent and "同伴到齐后可以自己过洞，队长留在原地。" or "等队长过洞再一起走。")
        end
        return true
    end
    local r=g.departed
    if not r then return false end
    if not capable(r.peer) or r.pending then
        notice(g,"另一层还没有接通，物品和队伍会留在原来的记录里。")
        return true
    end
    local message=text
    if text=="recall" or text=="leave" or text=="here" or text=="lin" or text=="man" or text=="both" or
        text=="回来" or text=="回到我身边" or text=="回我这" or text=="回我这儿" then
        r.command=(text=="回来" or text=="回到我身边" or text=="回我这" or text=="回我这儿") and "recall" or text
        message="return"
    elseif text=="hud" then g.hud=not g.hud return true
    elseif text=="friends" then g.friends=not g.friends return true end
    g.interrupt=true g.lines={}
    if message~="return" and #message>512 then notice(g,"这条指令太长了，分两句说吧。") return true end
    tell(r.peer,"order",g.session,r.token,0,message)
    return true
end
function Trip.receivedBefore(session,token)
    if id(session) and id(token) then
        receipts[token]={session=session,untiltime=GetTime()+3*TUNING.TOTAL_DAY_TIME}
    end
end
function Trip.visitForSave(session) return visits[session] end
function Trip.lookup(session)
    local v=visits[session]
    return v and v.group or homes[session]
end
function Trip.bind(p,transport)
    P=p send=transport
end
function Trip.world(w)
    if w==activeWorld then return end
    if activeWorld then homes,visits,inbound,outbound,receipts={},{},{},{},{} end
    activeWorld=w
    w:DoPeriodicTask(1,function()
        local now=GetTime()
        for session,g in pairs(homes) do
            if not valid(g.owner) or not g.departed then
                homes[session]=nil
            elseif same(g.departed.peer,localID()) then meetOwner(g)
            elseif (g.heartbeatAt or 0)<=now then
                local r=g.departed
                g.heartbeatAt=now+4
                if r.pending then recover(session,r.peer,r.pending,g) end
                tell(r.peer,"ping",session,r.token,g.owner:HasTag("playerghost") and 1 or 0)
            end
        end
        for session,v in pairs(visits) do
            if not valid(v.anchor) then visits[session]=nil
            elseif v.returning then recover(session,v.peer,v.returning,nil,v)
            elseif v.group and now-v.seen>45 then pauseVisit(v)
            elseif v.group and v.group.recallAfterAid and not v.group.boarding then
                local g=v.group
                if g.lin and g.man and not g.lin.inst.cf.down and not g.man.inst.cf.down then
                    P.comeBack(g)
                elseif not (g.lin and g.man) or g.lin.inst.cf.down and g.man.inst.cf.down then
                    g.recallAfterAid=nil
                    Trip.notifyCaptain(g,"没能把搭档救起来，需要你过洞支援。")
                end
            end
        end
        for k,rx in pairs(inbound) do if rx.expires<now then inbound[k]=nil end end
        for k,r in pairs(receipts) do if r.untiltime<now then receipts[k]=nil end end
    end)
end
return Trip
