-- Server-only custodian for a crew visiting a different shard than
-- its human captain. This is not a player, follower or target.
local Trip=require("campfire_trip")
local function fn()
    local e=CreateEntity()
    e.entity:AddTransform()
    e.entity:SetCanSleep(false)
    e:AddTag("NOCLICK")
    e:AddTag("notarget")
    e:AddTag("NOBLOCK")
    e:AddTag("CLASSIFIED")
    e:AddTag("campfire_waystation")
    e.persists=true
    e.OnSave=function(i,data)
        data.trip=Trip.saveHost(i)
    end
    e.OnLoad=function(i,data)
        if data and data.trip then Trip.loadHost(i,data.trip)
        else i:DoTaskInTime(0,i.Remove) end
    end
    return e
end
return Prefab("campfire_waystation",fn)
