require("stategraphs/commonstates")

local states = {
    State {
        name = "idle",
        tags = { "idle", "canrotate" },
        onenter = function(inst)
            inst.components.locomotor:StopMoving()
            inst.AnimState:PlayAnimation("idle_loop", true)
        end,
    },
}

-- Let the game choose a shore, handle the equipped item and apply
-- drowning costs. No direct teleport to the launch point or free raft.
CommonStates.AddSinkAndWashAshoreStates(states,{washashore={"down","hurt"}},nil,{
    sink_onenter=function(i)
        i.cfInWater=true
        print("[Campfire] SEA_SINK",i.prefab)
    end,
    washashore_onenter=function(i)
        i.cfInWater=nil
        i:PushEvent("campfire_stranded")
        i:DoTaskInTime(2.5,function(o)
            if o.sg and o.sg.currentstate.name=="washed_ashore" then o.sg:GoToState("idle") end
        end)
    end,
})
CommonStates.AddVoidFallStates(states,{voiddrop="hurt"})
CommonStates.AddWalkStates(states)
CommonStates.AddRunStates(states)
CommonStates.AddHopStates(states,false,{loop="run_loop",pst="harvest"})
table.insert(states,State{
    name="row",tags={"busy","rowing"},
    onenter=function(i) i.components.locomotor:StopMoving() i.AnimState:PlayAnimation("harvest") i.sg:SetTimeout(.65) end,
    ontimeout=function(i)i.sg:GoToState("idle")end,
})
table.insert(states,State{
    name="angling",
    tags={"fishing","busy","canrotate"},
    onenter=function(i)
        i.components.locomotor:StopMoving()
        i.AnimState:PlayAnimation("harvest")
        i.AnimState:PushAnimation("idle_loop",true)
    end,
})
for _, name in ipairs({"harvest","axe","pick","attack","hurt","eat","cheer","build","talk","wave"}) do
    CommonStates.AddSimpleActionState(states, name, name, 10 * FRAMES, {"busy"}, "idle", {})
end
table.insert(states, State{
    name="sleeping",
    tags={"busy","bedroll","sleeping"},
    onenter=function(i)
        i.components.locomotor:StopMoving()
        i.AnimState:PlayAnimation("down",true)
    end,
})
table.insert(states,State{
    name="wakeup",
    tags={"busy"},
    onenter=function(i)
        i.AnimState:PlayAnimation("idle_loop",true)
        i.sg:SetTimeout(.3)
    end,
    ontimeout=function(i) i.sg:GoToState("idle") end,
})
table.insert(states, State{
    name = "down",
    tags = {"busy", "down"},
    onenter = function(inst)
        inst.components.locomotor:StopMoving()
        inst.AnimState:PlayAnimation("down", true)
    end,
})
-- Follow the actual devourer. Its stomach inflicts native combat and
-- sanity damage. No simulated kill, countdown escape or inventory transfer.
local function emerged(i,source,data)
    local where=source and source:IsValid() and source:GetPosition() or i:GetPosition()
    local ang=(data and data.rot or 0)*DEGREES
    local range=data and data.radius or 1
    local d=FindWalkableOffset(where,ang,range,18,true,true)
    if not d then d=FindWalkableOffset(where,ang,range+1.5,18,true,true) end
    if d then i.Transform:SetPosition((where+d):Get()) end
    i.sg:GoToState(i.cf.down and "down" or "ejected")
end
table.insert(states,State{
    name="devoured",tags={"devoured","invisible","noattack","busy","nointerrupt","notalking"},
    onenter=function(i,data)
        i.sg.statemem.attacker=data.attacker
        -- The same swallowed actor must not re-enter another mouth or
        -- be hit by external spikes while inside. The worm still calls
        -- combat:GetAttacked for every chew and drains sanity normally.
        i.sg.statemem.removeClick=not i:HasTag("NOCLICK")
        i.sg.statemem.removeAttack=not i:HasTag("noattack")
        if i.sg.statemem.removeClick then i:AddTag("NOCLICK") end
        if i.sg.statemem.removeAttack then i:AddTag("noattack") end
        i.components.locomotor:Stop()
        i:ClearBufferedAction()
        i:Hide()
        i.DynamicShadow:Enable(false)
        i.Physics:SetActive(false)
        print("[Campfire] SWALLOWED",i.prefab,data.attacker.prefab,math.floor(i.components.health.currenthealth))
    end,
    onupdate=function(i)
        local o=i.sg.statemem.attacker
        if not o or not o:IsValid() then emerged(i) return end
        i.Transform:SetPosition(o.Transform:GetWorldPosition())
    end,
    events={
        EventHandler("spitout",function(i,data)
            print("[Campfire] SPAT_OUT",i.prefab,math.floor(i.components.health.currenthealth))
            emerged(i,data and data.spitter or i.sg.statemem.attacker,data)
        end),
    },
    onexit=function(i)
        if i.sg.statemem.removeClick then i:RemoveTag("NOCLICK") end
        if i.sg.statemem.removeAttack then i:RemoveTag("noattack") end
        i.Physics:SetActive(true)
        i:Show()
        i.DynamicShadow:Enable(true)
    end,
})
table.insert(states,State{
    name="ejected",tags={"knockback","busy","nointerrupt"},
    onenter=function(i)
        i.AnimState:PlayAnimation("hurt")
        i.sg:SetTimeout(1.05)
    end,
    ontimeout=function(i) i.sg:GoToState(i.cf.down and "down" or "idle") end,
})
local swallow=EventHandler("devoured",function(i,data)
    if not data or not data.attacker or not data.attacker:IsValid() or i.sg:HasStateTag("devoured") then return end
    i.sg:GoToState("devoured",data)
end)
return StateGraph("campfire_friend", states, {swallow,CommonHandlers.OnLocomote(true, true),CommonHandlers.OnHop(),CommonHandlers.OnSink(),CommonHandlers.OnFallInVoid()}, "idle")
