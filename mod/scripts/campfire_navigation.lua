-- Record the route actually walked. For longer returns the locomotor sometimes gives
-- up on a bay. Look for connected ground in small steps and keep the chosen turns
-- until they have really been reached. No resources or unexplored entities are queried.
local Nav={}
local function dist(p,q) return (p.x-q.x)^2+(p.z-q.z)^2 end
local function vec(p) return Vector3(p.x,0,p.z) end
local caps={ignorewalls=false,ignorecreep=true,allowocean=false}
local function clearGround(p,q)
    if not TheWorld.Pathfinder:IsClear(p.x,0,p.z,q.x,0,q.z,caps) then return false end
    local n=math.ceil(math.sqrt(dist(p,q))/1.75)
    for i=1,n do
        if not TheWorld.Map:IsPassableAtPoint(p.x+(q.x-p.x)*i/n,0,p.z+(q.z-p.z)*i/n) then return false end
    end
    return true
end
function Nav.track(a)
    local now=GetTime()
    if (a.trackAfter or 0)>now then return end
    a.trackAfter=now+.55
    local p=a.inst:GetPosition()
    local h=a.group.shard=="caves" and a.group.entry or a.group.home
    if not h then return end
    local path=a.trailPoints or {}
    a.trailPoints=path
    if dist(p,h)<64 then a.trailPoints={{x=p.x,z=p.z}} a.backtrack=nil return end
    if #path>0 and dist(path[#path],p)<30 then return end
    for i=math.max(1,#path-90),#path-1 do
        if dist(path[i],p)<52 and clearGround(path[i],p) then
            while #path>i do path[#path]=nil end
            break
        end
    end
    if #path>=260 then table.remove(path,1) end
    path[#path+1]={x=p.x,z=p.z}
end
local function push(queue,item)
    local i=#queue+1
    while i>1 do
        local parent=math.floor(i/2)
        if queue[parent].score<=item.score then break end
        queue[i]=queue[parent]
        i=parent
    end
    queue[i]=item
end
local function pop(queue)
    local first=queue[1]
    local last=table.remove(queue)
    if #queue>0 then
        local i=1
        while i*2<=#queue do
            local child=i*2
            if child<#queue and queue[child+1].score<queue[child].score then child=child+1 end
            if last.score<=queue[child].score then break end
            queue[i]=queue[child]
            i=child
        end
        queue[i]=last
    end
    return first
end
local steps={{1,0},{0,1},{-1,0},{0,-1},{1,1},{-1,1},{-1,-1},{1,-1}}
-- A sighting is useful until it grows stale or we deliberately commit to
-- that fight. Never steer through its radius to straighten a turn.
function Nav.risk(a)
    local r,j=a.giantRisk,a.job
    if not r or (r.untiltime or 0)<=GetTime() or a.duel then return end
    if j and j.goal=="raid" and j.boss==r.id and j.method~="withdraw" and (j.retryAfter or 0)<=GetTime() then return end
    return r
end
local function safeLeg(p,q,r)
    if not r then return true end
    local radius=r.radius or 24
    local x,z=q.x-p.x,q.z-p.z
    local k=(r.x-p.x)*x+(r.z-p.z)*z
    local d=dist(p,r)
    if d<radius^2 then
        -- We can start inside the margin. Allow only tangential/outward
        -- steps until we reach its edge, never a chord across the circle.
        return k<=0 and dist(q,r)>d
    end
    local t=math.max(0,math.min(1,k/math.max(.001,x*x+z*z)))
    return (p.x+x*t-r.x)^2+(p.z+z*t-r.z)^2>=radius^2
end
function Nav.unsafe(a,q)
    local r=Nav.risk(a)
    return r and dist(q,r)<(r.radius or 24)^2 or false
end
function Nav.obstructed(a,q)
    return not safeLeg(a.inst:GetPosition(),q,Nav.risk(a))
end
local function groundRoute(start,goal,spacing,risk)
    local queue,visited={},{}
    local root={x=start.x,z=start.z,i=0,k=0,g=0,score=0}
    push(queue,root)
    visited[0]=root
    local mark=0
    while #queue>0 and mark<1450 do
        local q=pop(queue)
        if not q.closed then
            q.closed=true
            mark=mark+1
            if safeLeg(q,goal,risk) and (dist(q,goal)<spacing*spacing*4 and (not risk or clearGround(q,goal)) or mark%6==1 and dist(q,goal)<10000 and clearGround(q,goal)) then
                local path={vec(goal)}
                while q.prev do
                    if not safeLeg(q.prev,path[#path],risk) or not clearGround(q.prev,path[#path]) then table.insert(path,vec(q)) end
                    q=q.prev
                end
                return path
            end
            for k,dir in ipairs(steps) do
                local i,j=q.i+dir[1],q.k+dir[2]
                local key=i*10000+j
                local prev=visited[key]
                local g=q.g+(k>4 and 1.4142 or 1)*spacing
                if not prev or not prev.closed and prev.g>g then
                    local p={x=start.x+i*spacing,z=start.z+j*spacing}
                    if safeLeg(q,p,risk) and TheWorld.Map:IsPassableAtPoint(p.x,0,p.z) and clearGround(q,p) then
                        if prev then prev.closed=true end
                        p.i=i p.k=j p.g=g p.prev=q p.score=g+1.16*math.sqrt(dist(p,goal))
                        visited[key]=p
                        push(queue,p)
                    end
                end
            end
        end
    end
end
local function reverseTrail(a,pos,goal)
    local path=a.trailPoints or {}
    if #path<2 or dist(path[1],goal)>900 then return end
    local turns={vec(goal)}
    for _,p in ipairs(path) do
        if not clearGround(turns[#turns],p) then
            local last=turns.prev
            if last and dist(turns[#turns],last)>1 then table.insert(turns,vec(last)) end
        end
        turns.prev=p
    end
    if not clearGround(pos,turns[#turns]) and turns.prev and dist(pos,turns.prev)<80*80 then table.insert(turns,vec(turns.prev)) end
    turns.prev=nil
    return turns
end
function Nav.reset(a)
    a.route=nil a.navPoint=nil a.navAfter=nil a.navSide=nil a.navLast=nil
    a.clearWay=nil a.walkSample=nil
    a.backtrack=nil a.navStuck=nil
end
-- If the pathfinder keeps returning the same bay, step physically back
-- along a recent walkable segment before trying a new course.
function Nav.unstick(a)
    local i,now=a.inst,GetTime()
    if a.duel or a.caution or i.sg:HasStateTag("busy") or a.drops or a.fishing or a.request or not a.moving then
        a.walkSample=nil a.clearWay=nil
        return false
    end
    local p=i:GetPosition()
    local walk=a.walkSample
    if a.clearWay then
        if now<a.clearWay.untiltime and dist(p,a.clearWay.dest)>1 then
            i.components.locomotor:RunInDirection(i:GetAngleToPoint(a.clearWay.dest:Get()))
            return true
        end
        a.clearWay=nil
        a.walkSample=nil a.route=nil a.navAfter=nil a.nextpath=nil
        i.components.locomotor:Stop()
        return false
    end
    if not walk or dist(walk.pos,p)>1.6 or now-walk.at>12 then
        a.walkSample={pos=p,at=now}
        return false
    end
    if now-walk.at<4.2 then return false end
    local trail=a.trailPoints or {}
    local prior
    for n=#trail,math.max(1,#trail-12),-1 do
        local r=dist(p,trail[n])
        if r>=5^2 and r<=14^2 then prior=vec(trail[n]) break end
    end
    a.walkFails=(a.walkFails or 0)+1
    local wanted=prior and i:GetAngleToPoint(prior:Get())*DEGREES or math.random()*2*PI
    if a.walkFails%2==0 then wanted=wanted+1.37 end
    local dest
    for _,r in ipairs({4.8,3.2,1.8}) do
        for n=0,15 do
            local alpha=wanted+(n%2==0 and 1 or -1)*math.ceil(n/2)*PI/8
            local q=p+Vector3(math.cos(alpha)*r,0,-math.sin(alpha)*r)
            if TheWorld.Map:IsPassableAtPoint(q:Get()) and not TheWorld.Map:IsGroundTargetBlocked(q) and
                safeLeg(p,q,Nav.risk(a)) and (clearGround(p,q) or r<2) then dest=q break end
        end
        if dest then break end
    end
    a.walkSample=nil
    if not dest then return false end
    if a.job and a.walkFails%3==0 then
        if a.way and a.way.pos then a.way.pos.retry=now+210 end
        a.way=nil a.search=nil
        a.problem="这里被挡住了，试着绕开"
        a.reviewAt=math.min(a.reviewAt or math.huge,now+1)
    end
    a.clearWay={dest=dest,untiltime=now+1.2}
    i.components.locomotor:RunInDirection(i:GetAngleToPoint(dest:Get()))
    print("[Campfire] BACKSTEP",a.key,a.walkFails)
    return true
end
function Nav.home(a,point)
    local pos,now=a.inst:GetPosition(),GetTime()
    local distance=math.sqrt(dist(pos,point))
    local risk=Nav.risk(a)
    if distance<5 and safeLeg(pos,point,risk) then a.route=nil return point end
    if risk and Nav.unsafe(a,point) then
        -- Wait on the outside of a contested goal. Callers may make a
        -- different choice, such as lighting a campfire where they are.
        local length=math.sqrt(dist(pos,risk))
        local margin=(risk.radius or 24)+3
        if length<=margin+1 then return pos end
        local edge=Vector3(risk.x+(pos.x-risk.x)*margin/length,0,risk.z+(pos.z-risk.z)*margin/length)
        if clearGround(pos,edge) then return edge end
        return pos
    end
    local r=a.route
    if r and (r.risk~=risk or dist(r.goal,point)>(risk and 4 or 30) or now-r.time>10 or dist(r.last,pos)>65*65) then r=nil end
    if not r then
        r={risk=risk,goal=vec(point),last=pos,time=now,progress=now,best=math.huge,tries=0}
        a.route=r
    end
    r.last=pos r.time=now
    if r.side and now<r.sideUntil and safeLeg(pos,r.side,risk) then return r.side end
    if risk and r.recheck and now<r.recheck then return pos end
    r.recheck=nil
    local turns=r.turns
    if not turns or now-r.progress>4.2 then
        if turns then
            r.tries=r.tries+1
            print("[Campfire] DETOUR",a.key,math.floor(distance),r.tries)
        end
        if r.tries==0 and safeLeg(pos,point,risk) and (distance<19 or clearGround(pos,point)) then turns={vec(point)}
        elseif not risk and r.tries==0 and (a.retreating or a.exitTrail) then turns=reverseTrail(a,pos,point) end
        if r.tries>0 or not turns then
            local spacing=r.tries%2==0 and 7 or 4
            if risk then
                turns=groundRoute(pos,point,5,risk) or groundRoute(pos,point,3,risk)
                if not turns then
                    if safeLeg(pos,point,risk) then turns={vec(point)}
                    else r.turns=nil r.recheck=now+2 return pos end
                elseif #turns>1 and not safeLeg(pos,point,risk) and (a.bypassLog or 0)<=now then
                    a.bypassLog=now+8
                    print("[Campfire] GIANT_BYPASS",a.key,risk.id,#turns,math.floor(distance))
                end
            else
                turns=groundRoute(pos,point,spacing) or reverseTrail(a,pos,point) or {vec(point)}
            end
        end
        r.turns=turns
        r.best=math.huge r.progress=now
        if #turns>1 then print("[Campfire] WAYPOINTS",a.key,#turns,math.floor(distance)) end
        if r.tries>0 then
            local angle=a.inst:GetAngleToPoint(point:Get())*DEGREES+(r.tries%2==0 and .56 or -.56)*PI
            local delta=FindWalkableOffset(pos,angle,5,12,true,true)
            if delta and safeLeg(pos,pos+delta,risk) then r.side=pos+delta r.sideUntil=now+.77 return r.side end
        end
    end
    while #turns>1 and safeLeg(pos,turns[#turns-1],risk) and (dist(pos,turns[#turns])<14 or clearGround(pos,turns[#turns-1])) do
        table.remove(turns)
        r.best=math.huge r.progress=now
    end
    local target=#turns>1 and turns[#turns] or point
    if risk and not safeLeg(pos,target,risk) then
        r.turns=nil
        return pos
    end
    if risk and #turns>1 and dist(pos,target)<1 then r.turns=nil end
    local remain=math.sqrt(dist(pos,target))
    if remain+1.2<r.best then r.best=remain r.progress=now end
    return target
end
function Nav.steer(a,pt)
    local now=GetTime()
    if now<(a.navAfter or 0) and a.navPoint and a.moving==a.navPoint and dist(a.navPoint,pt)<2 then return end
    a.navPoint=pt
    a.navAfter=now+1.65
    a.inst.components.locomotor:GoToPoint(pt,nil,true)
    a.moving=pt
end
return Nav
