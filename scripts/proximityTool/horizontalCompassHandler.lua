local I = require("openmw.interfaces")
local async = require("openmw.async")
local util = require("openmw.util")
local self = require("openmw.self")

local realTimer = require("scripts.proximityTool.realTimer")
local config = require("scripts.proximityTool.config")
local commonData = require("scripts.proximityTool.common")
local mainMenu = require("scripts.proximityTool.ui.mainMenu")

local activeMarkers = require("scripts.proximityTool.activeMarkers")

---@type HorizontalCompass.Interface
local interface = nil

local this = {}

this.markers = {}


async:newUnsavableSimulationTimer(0.1, function ()
    if not I.HorizontalCompassByValcule or not config.data.horizontalCompassIntegration then return end
    ---@type HorizontalCompass.Interface
    interface = I.HorizontalCompassByValcule

    config.data.ui.hideHUDAlt = true
    I.proximityTool.destroyMenu()

    interface.subscribeAllMarkersRemoved(function ()
        this.markers = {}

        for mId, markerData in activeMarkers.iterator() do
            this.registerMarker(markerData)
        end
    end)

    for mId, markerData in activeMarkers.iterator() do
        this.registerMarker(markerData)
    end
end)


local function getTexturePath(params, zDistance)
    if not params.textureB_ then return params.texture end

    if zDistance > 200 then
        return params.textureD_
    elseif zDistance < -200 then
        return params.textureU_
    else
        return params.textureB_
    end
end


---@param activeMarker proximityTool.activeMarker
function this.registerMarker(activeMarker)
    if not interface then return end

    ---@type proximityTool.activeMarkerData?
    local topRecord = activeMarker.topIconMarker or activeMarker.topMarker
    if not topRecord or not topRecord.isValid then
        this.unregisterMarker(activeMarker.id)
        return
    end

    local mId = activeMarker.id
    local rec = topRecord.record
    local icon = rec.icon
    local iconUp = rec.iconU ---@diagnostic disable-line: undefined-field
    local iconDown = rec.iconD ---@diagnostic disable-line: undefined-field
    local distance, distance2D, heightDiff, obj = activeMarker:getDistancesToPlayer()

    if this.markers[mId] then
        local id = this.markers[mId].id
        if id then
            interface.removeMarker(id)
        end
        this.markers[mId] = nil
    end

    local propSize
    if rec and rec.iconRatio then
        local ratio = rec.iconRatio
        if ratio == 0 then ratio = 0.1 end
        propSize = util.vector2(0.9 / ratio, 0.9)
    end

    local iconColor
    -- override icon for quest guider markers
    if not icon and rec and rec.userData and rec.userData.type == "tracking" then
        icon = commonData.qgMapMarkerIconPath
        iconUp = commonData.qgMapMarkerUpIconPath
        iconDown = commonData.qgMapMarkerDownIconPath
        iconColor = rec.nameColor and util.color.rgb(rec.nameColor[1] or 1, rec.nameColor[2] or 1, rec.nameColor[3] or 1) or nil
        propSize = nil
    elseif icon == commonData.qgDoorIconPath then
        icon = commonData.qgMapMarkerDoorIconPath
        iconColor = rec.nameColor and util.color.rgb(rec.nameColor[1] or 1, rec.nameColor[2] or 1, rec.nameColor[3] or 1) or nil
        propSize = nil
    elseif icon == commonData.qgGiverIconPath then
        icon = commonData.qgMapGiverIconPath
        propSize = nil
    end

    if not icon or not obj then
        this.unregisterMarker(activeMarker.id)
        return
    end

    iconColor = iconColor or rec.iconColor and util.color.rgb(rec.iconColor[1] or 1, rec.iconColor[2] or 1, rec.iconColor[3] or 1) or nil

    ---@type HorizontalCompass.Markers.createMarker.params
    local params = {
        texture = icon,
        propSize = propSize or util.vector2(0.9, 0.9),
        object = obj,
        color = iconColor,
        name = topRecord.name,
        alpha = rec.alpha,
        bottom = (rec.priority or 0) < -1000 or nil,
        priority = activeMarker.priority,
        textureB_ = iconUp and iconDown and icon or nil,
        textureU_ = iconUp,
        textureD_ = iconDown,
        topRecord_ = rec,
        activeMarker_ = activeMarker
    }
    if iconUp then
        params.texture = getTexturePath(params, heightDiff)
    end

    local markerId = interface.createMarker(params)

    local hide = (distance > activeMarker.proximity) or (activeMarker.alpha <= 0) or activeMarker.hidden
    if hide then
        interface.updateMarkerAlpha(markerId, 0, true) ---@diagnostic disable-line: param-type-mismatch
    end

    this.markers[mId] = params
end


---@param activeMarkerId string
function this.unregisterMarker(activeMarkerId)
    if not interface then return end

    local markerParams = this.markers[activeMarkerId]
    if not markerParams then return end

    this.markers[activeMarkerId] = nil

    local markerId = markerParams.id
    if markerId then
        interface.removeMarker(markerId)
    end
end


function this.update()
    if not interface then return end

    local removed = {}

    local function processMarker(activeMarkerId, markerParams)
        local activeMarker = markerParams.activeMarker_ or activeMarkers.get(activeMarkerId)
        if not activeMarker or not activeMarker.isValid or not activeMarker.topMarker then
            table.insert(removed, activeMarkerId)
            return
        end

        local distance, zDistance, obj = activeMarker:getDistancesToPlayerSimple()
        if not distance then
            table.insert(removed, activeMarkerId)
            return
        end

        if activeMarker.topMarker.record ~= markerParams.topRecord_ then
            this.unregisterMarker(activeMarkerId)
            this.registerMarker(activeMarker)
            return
        end

        if obj then
            markerParams.object = obj
        end

        local hide = (distance > activeMarker.proximity) or (activeMarker.alpha <= 0) or activeMarker.hidden
        local alpha = hide and 0 or activeMarker.alpha
        if activeMarker.lastHorCmpAlpha ~= alpha then
            interface.updateMarkerAlpha(markerParams.id or "", alpha)
            activeMarker.lastHorCmpAlpha = alpha ---@diagnostic disable-line: inject-field
        end
        if distance < 4096 then
            local texture = getTexturePath(markerParams, zDistance)
            if activeMarker.lastHorCmpTexture ~= texture then
                interface.updateMarkerTexture(markerParams.id or "", texture)
                activeMarker.lastHorCmpTexture = texture ---@diagnostic disable-line: inject-field
            end
        end
    end

    for activeMarkerId, markerParams in pairs(this.markers) do
        processMarker(activeMarkerId, markerParams)
    end

    for _, mId in pairs(removed) do
        this.unregisterMarker(mId)
    end
end



return this