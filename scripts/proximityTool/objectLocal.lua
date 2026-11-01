local self = require('openmw.self')
local core = require('openmw.core')
local Item = require("openmw.types").Item

local lastOnActiveTimestamp = 0

local function onInit(dt)
    lastOnActiveTimestamp = dt.tm or 0
end

local function onInactive()
    if not self.cell then return end
    core.sendGlobalEvent("proximityTool:objectInactive", {self, self.id, self.recordId})
    lastOnActiveTimestamp = 0
end

local function onActivated()
    if self:isValid() then
        if Item.objectIsInstance(self) then
            core.sendGlobalEvent("proximityTool:objectInactive", {self, self.id, self.recordId})
        else
            core.sendGlobalEvent("proximityTool:checkObjectStatus", {self, self.id, self.recordId})
        end
        lastOnActiveTimestamp = 0
    end
end

local function onActive()
    if core.getRealTime() - lastOnActiveTimestamp > 0.5 then
        core.sendGlobalEvent("proximityTool:objectActive", self)
    end
end


return {
    engineHandlers = {
        onInit = onInit,
        onInactive = onInactive,
        onActivated = onActivated,
        onActive = onActive,
    },
    eventHandlers = {

    },
}