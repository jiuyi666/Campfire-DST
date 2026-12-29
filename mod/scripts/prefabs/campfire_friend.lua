local Vitals = require("campfire_vitals")
local function retire(inst)
    inst.components.inventory:DropEverything()
    inst:Remove()
end

local function makefriend(key, health)
    local build = "campfire_" .. key
    local assets = {Asset("ANIM", "anim/" .. build .. ".zip")}
    local function create()
        local inst = CreateEntity()
        inst.entity:AddTransform()
        inst.entity:AddAnimState()
        inst.entity:AddSoundEmitter()
        inst.entity:AddLight()
        inst.Light:SetRadius(3.2)
        inst.Light:SetIntensity(.83)
        inst.Light:SetFalloff(.63)
        inst.Light:SetColour(1,.68,.32)
        inst.Light:Enable(false)
        inst.entity:AddDynamicShadow()
        inst.DynamicShadow:SetSize(1.25, .65)
        inst.entity:AddNetwork()
        local physics = MakeCharacterPhysics(inst, 50, .45)
        physics:SetCollisionMask(COLLISION.WORLD, COLLISION.OBSTACLES, COLLISION.SMALLOBSTACLES, COLLISION.GIANTS)
        inst.Transform:SetFourFaced()
        inst.AnimState:SetBank(build)
        inst.AnimState:SetBuild(build)
        inst.AnimState:PlayAnimation("idle_loop", true)
        inst:AddTag("companion")
        inst:AddTag("campfire_friend")
        -- Large cave worms keep devourable actors alive for the real
        -- chewing and ejection events instead of deleting an ordinary mob.
        inst:AddTag("devourable")
        inst:AddComponent("talker")
        inst.components.talker.offset = Vector3(0, -360, 0)
        inst.entity:SetPristine()
        if not TheWorld.ismastersim then return inst end

        inst.entity:AddLightWatcher()
        inst:AddComponent("locomotor")
        inst.components.locomotor.walkspeed = 4
        inst.components.locomotor.runspeed = 7
        inst:AddComponent("embarker")
        inst:AddComponent("health")
        inst.components.health:SetMaxHealth(health)
        inst:AddComponent("combat")
        inst:AddComponent("inventory")
        if TheWorld.has_ocean and not TheWorld:HasTag("cave") then
            inst:AddComponent("drownable")
            inst.components.drownable:SetCustomTuningsFn(function() return TUNING.DROWNING_DAMAGE.DEFAULT end)
            inst.components.drownable:SetOnTakeDrowningDamageFn(function(i,cost)
                if i.cf then i.cf.wet=math.max(i.cf.wet or 0,cost.WETNESS or 0) end
            end)
        end
        inst:AddComponent("sleepingbaguser")
        inst:AddComponent("inspectable")
        inst:SetStateGraph("SGcampfire_friend")
        Vitals.init(inst,key)
        inst:ListenForEvent("death", retire)
        inst.OnLoad = function(loaded,data)
            Vitals.restore(loaded,data)
            if not data or not data.life then loaded:DoTaskInTime(0, retire) end
        end
        inst.OnSave = function(saved, data)
            data.campfire = true
            data.life = saved.cf
        end
        return inst
    end
    return Prefab("campfire_" .. key, create, assets)
end

return makefriend("lin", 175), makefriend("man", 150)
