PrefabFiles = { "campfire_friend", "campfire_waystation" }
Assets = {
    Asset("ATLAS", "images/cf_lin.xml"),
    Asset("IMAGE", "images/cf_lin.tex"),
    Asset("ATLAS", "images/cf_man.xml"),
    Asset("IMAGE", "images/cf_man.tex"),
}

GLOBAL.STRINGS.NAMES.CAMPFIRE_LIN = "林野"
GLOBAL.STRINGS.NAMES.CAMPFIRE_MAN = "小满"

local party = require("campfire_party")
local continuity=require("campfire_continuity")
local trip=require("campfire_trip")
AddShardModRPCHandler(modname,"trip",function(shard,kind,session,token,seq,data)
    local ok,reason=GLOBAL.pcall(trip.receive,shard,kind,session,token,seq,data)
    if not ok then GLOBAL.print("[Campfire] TRIP_ERROR",reason) end
end)
trip.bind(party,function(shard,kind,session,token,seq,data)
    SendModRPCToShard(GetShardModRPC(modname,"trip"),shard,kind,session,token,seq,data)
end)
local keepWorld=GetModConfigData("ghost_hold")~=false
AddShardModRPCHandler(modname,"ghost_watch",function(shard,alive)
    if alive=="hold" or alive=="restore" then continuity.remote(shard,alive=="hold") end
end)
continuity.forward=function(active)
    if GLOBAL.Shard_IsWorldAvailable(GLOBAL.SHARDID.MASTER) then
        SendModRPCToShard(GetShardModRPC(modname,"ghost_watch"),GLOBAL.SHARDID.MASTER,active and "hold" or "restore")
    end
end
AddSimPostInit(function()
    if GLOBAL.TheWorld and GLOBAL.TheWorld.ismastersim then
        party.watchWorld(GLOBAL.TheWorld,keepWorld)
        trip.world(GLOBAL.TheWorld)
        require("campfire_shadows").init()
        require("campfire_tracking").init()
    end
end)
party.settings = {
    independentJourney=GetModConfigData("independent_journey")~=false,
    coal = GetModConfigData("charcoal_grove")~=false,
    voice = GetModConfigData("voice_mode") or "radio",
    interval = GetModConfigData("chat_interval") or 55,
    hud = GetModConfigData("show_team") ~= false,
}
local json = require("json")
local function rememberSquad(inst)
    if not GLOBAL.TheWorld.ismastersim then return end
    local save,load=inst.OnSave,inst.OnLoad
    -- Evidence only. No remote warning or actions while the crew is away.
    if inst.components.burnable then
        local function trace(e,phase,data)
            if not e.cf_guarded then return end
            local src=data and GLOBAL.type(data)=="table" and data.source
            local name=GLOBAL.type(src)=="table" and src.prefab or "unknown"
            local p=e:GetPosition()
            GLOBAL.print("[Campfire] CAMP_FIRE",phase,e.prefab,e.GUID,GLOBAL.math.floor(p.x),GLOBAL.math.floor(p.z),name or "unknown")
        end
        inst:ListenForEvent("onignite",function(e,data) trace(e,"ignite",data) end)
        inst:ListenForEvent("onburnt",function(e,data) trace(e,"burnt",data) end)
        inst:ListenForEvent("onextinguish",function(e,data) trace(e,"extinguish",data) end)
    end
    if inst.prefab=="treasurechest" then
        inst:ListenForEvent("itemlose",function(e)
            if e.cf_reserved then
                e:DoTaskInTime(0,function(c)
                    if c.cf_reserved and c.components.container then
                        for k in GLOBAL.pairs(c.cf_reserved) do
                            if not c.components.container:Has(k,1) then c.cf_reserved[k]=nil end
                        end
                    end
                end)
            end
        end)
    end
    inst.OnSave=function(chest,data,...)
        data.campfire_guarded=chest.cf_guarded
        data.campfire_store=chest.cf_store
        data.campfire_reserved=chest.cf_reserved
        data.campfire_trap=chest.cf_trap
        data.campfire_coop=chest.cf_coop
        data.campfire_kitchen=chest.cf_kitchen
        data.campfire_prepared=chest.cf_prepared
        data.campfire_chef=chest.cf_chef
        if save then return save(chest,data,...) end
    end
    inst.OnLoad=function(chest,data,...)
        chest.cf_guarded=data and data.campfire_guarded or nil
        chest.cf_store=data and data.campfire_store or nil
        chest.cf_reserved=data and data.campfire_reserved or nil
        chest.cf_trap=data and data.campfire_trap or nil
        chest.cf_coop=data and data.campfire_coop or nil
        chest.cf_kitchen=data and data.campfire_kitchen or nil
        chest.cf_prepared=data and data.campfire_prepared or nil
        chest.cf_chef=data and data.campfire_chef or nil
        if load then return load(chest,data,...) end
    end
end
for _,part in ipairs({"worm_boss","worm_boss_head","worm_boss_dirt","worm_boss_tail",
    "worm_boss_shadow","worm_boss_shadow_head","worm_boss_shadow_dirt","worm_boss_shadow_tail",
    "alterguardian_phase4_lunarrift","malbatross","crabking","crabking_icewall","crabking_claw","crabking_cannontower"}) do
    AddPrefabPostInit(part,function(e)
        if GLOBAL.TheWorld and GLOBAL.TheWorld.ismastersim then
            require("campfire_burrow").created(e)
        end
    end)
end
for _,k in ipairs({"researchlab","researchlab2","researchlab3","researchlab4","seafaring_prototyper","firesuppressor","pighouse"}) do
    AddPrefabPostInit(k,rememberSquad)
end
AddPrefabPostInit("treasurechest",rememberSquad)
AddPrefabPostInit("icebox",rememberSquad)
AddPrefabPostInit("trap",rememberSquad)
AddPrefabPostInit("birdtrap",rememberSquad)
AddPrefabPostInit("birdcage",rememberSquad)
AddPrefabPostInit("scarecrow",rememberSquad)
for _,k in ipairs({"ice_projectile","voidcloth_boomerang_proj"}) do
    AddPrefabPostInit(k,function(o)
        if GLOBAL.TheWorld and GLOBAL.TheWorld.ismastersim then require("campfire_crab").flight(o) end
    end)
end
local function rememberVessel(inst)
    if not GLOBAL.TheWorld.ismastersim then return end
    local save,load=inst.OnSave,inst.OnLoad
    inst.OnSave=function(boat,data,...)
        data.cf_sailing=boat.cf_sailing
        data.cf_harbor=boat.cf_harbor
        if save then return save(boat,data,...) end
    end
    inst.OnLoad=function(boat,data,...)
        boat.cf_sailing=data and data.cf_sailing or nil
        boat.cf_harbor=data and data.cf_harbor or nil
        if load then return load(boat,data,...) end
    end
end
AddPrefabPostInit("boat_grass",rememberVessel)
AddPrefabPostInit("boat",rememberVessel)
local charcoal=require("campfire_charcoal")
for _,tree in ipairs({"pinecone_sapling","evergreen","evergreen_short"}) do
    AddPrefabPostInit(tree,function(e)
        if GLOBAL.TheWorld.ismastersim and not e.cf_plotRegistered then
            e.cf_plotRegistered=true
            charcoal.register(e)
        end
    end)
end
AddPrefabPostInit("beefalo",function(inst)
    if not GLOBAL.TheWorld.ismastersim then return end
    local save,load=inst.OnSave,inst.OnLoad
    inst.OnSave=function(e,data,...)
        if e.cf_huntMark then data.cf_huntMark=e.cf_huntMark end
        if save then return save(e,data,...) end
    end
    inst.OnLoad=function(e,data,...)
        e.cf_huntMark=data and data.cf_huntMark or nil
        if load then return load(e,data,...) end
    end
end)
AddPrefabPostInit("cookpot",function(inst)
    rememberSquad(inst)
    if GLOBAL.TheWorld.ismastersim then
        inst:ListenForEvent("harvest",function() inst.cf_prepared=nil end)
        inst:ListenForEvent("itemget",function() inst.cf_prepared=nil end)
    end
end)
AddPlayerPostInit(function(inst)
    if GLOBAL.TheWorld.ismastersim and not inst.components.campfirebond then
        inst:AddComponent("campfirebond")
        inst:DoTaskInTime(2,function(player) party.connect(player) end)
    end
end)
-- The local panel checks that V is physically held in the game. Never open the mic from chat or a menu.
if not GLOBAL.TheNet:IsDedicated() then
    local ptt=require("campfire_ptt")
    ptt.bind(GLOBAL.TheInput,GLOBAL.KEY_V,function()
        local ui=GLOBAL.TheFrontEnd
        return ui and ptt.allowed(GLOBAL.ThePlayer,ui:GetActiveScreen(),ui,GLOBAL.TheInput)
    end,function(down)
        GLOBAL.TheSim:QueryServer("http://127.0.0.1:17846/ptt",function() end,"POST",json.encode({down=down}))
    end)
end
local lastHeading
AddModRPCHandler(modname,"view",function(player,rightx,rightz)
    if GLOBAL.type(rightx)=="number" and GLOBAL.type(rightz)=="number"
        and GLOBAL.math.abs(rightx)<=1.01 and GLOBAL.math.abs(rightz)<=1.01 then
        player.cf_view={rightx,rightz}
    end
end)
AddClientModRPCHandler(modname, "status", function(body)
    if GLOBAL.ThePlayer and GLOBAL.ThePlayer.HUD then
        local ok,problem = GLOBAL.pcall(function()
            local camera=GLOBAL.TheCamera
            if camera and camera.GetRightVec and camera.GetHeadingTarget and lastHeading~=camera:GetHeadingTarget() then
                lastHeading=camera:GetHeadingTarget()
                local axis=camera:GetRightVec()
                SendModRPCToServer(GetModRPC(modname,"view"),axis.x,axis.z)
            end
            require("campfire_hud")(GLOBAL.ThePlayer.HUD.controls,json.decode(body))
        end)
        if not ok then GLOBAL.print("[Campfire] HUD",problem) end
    end
end)
party.render = function(owner, data)
    if owner.userid and owner.userid ~= "" then
        SendModRPCToClient(GetClientModRPC(modname,"status"),owner.userid,json.encode(data))
    end
end
AddClientModRPCHandler(modname, "dialogue", function(line)
    if GLOBAL.ThePlayer and GLOBAL.ThePlayer.HUD then
        GLOBAL.ChatHistory:SendCommandResponse(line)
    end
end)

party.notify = function(owner, line)
    if trip.note(owner,line) then return end
    if owner.userid and owner.userid ~= "" then
        SendModRPCToClient(GetClientModRPC(modname, "dialogue"), owner.userid, line)
    end
end

local fields = {}
local optional = {}
for index = 1, 24 do
    fields[index] = index == 1 and "message" or "word" .. index
    optional[index] = true
end

AddUserCommand("cf", {
    prettyname = "篝火小队",
    desc = "both / lin / man / stop / leave / status 或中文消息",
    permission = GLOBAL.COMMAND_PERMISSION.ADMIN,
    slash = true,
    usermenu = false,
    servermenu = false,
    params = fields,
    paramsoptional = optional,
    vote = false,
    serverfn = function(params, caller)
        if caller and caller:IsValid() then
            local words = {}
            for _, field in GLOBAL.ipairs(fields) do
                if not params[field] then break end
                words[#words+1] = params[field]
            end
            party.command(caller, GLOBAL.table.concat(words, " "))
        end
    end,
})

AddUserCommand("cft", {
    prettyname = "与篝火小队对话",
    desc = "向附近开放合作的同伴说话",
    permission = GLOBAL.COMMAND_PERMISSION.USER,
    slash = true, usermenu = false, servermenu = false,
    params = fields, paramsoptional = optional, vote = false,
    serverfn = function(params,caller)
        if not caller or not caller:IsValid() then return end
        local words = {}
        for _, field in GLOBAL.ipairs(fields) do
            if not params[field] then break end
            words[#words+1] = params[field]
        end
        party.guest(caller,GLOBAL.table.concat(words," "))
    end,
})
