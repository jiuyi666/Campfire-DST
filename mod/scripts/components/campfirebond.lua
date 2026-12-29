local Party = require("campfire_party")

local CampfireBond = Class(function(self, inst)
    self.inst = inst
end)

function CampfireBond:OnSave()
    return Party.save(self.inst)
end

function CampfireBond:OnLoad(data)
    if data and data.session then Party.restore(self.inst,data) end
end

function CampfireBond:TransferComponent(newinst)
    local data=self:OnSave()
    if data and newinst.components.campfirebond then
        Party.detach(self.inst)
        newinst.components.campfirebond:OnLoad(data)
    end
end

return CampfireBond
