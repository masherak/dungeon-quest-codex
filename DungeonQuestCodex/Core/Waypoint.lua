local _, ns = ...

local L = ns.L

function ns:CanWaypoint(loc)
    return loc ~= nil and loc.m ~= nil and loc.x ~= nil and loc.y ~= nil
end

function ns:SetWaypoint(loc, title)
    if not ns:CanWaypoint(loc) then
        return false
    end
    title = title or ns.TITLE
    local x, y = loc.x / 100, loc.y / 100
    local where = ns:LocationText(loc)
    if TomTom and TomTom.AddWaypoint then
        local ok = pcall(TomTom.AddWaypoint, TomTom, loc.m, x, y, { title = title, from = ns.TITLE, persistent = false })
        if ok then
            ns:Print(L.WAYPOINT_SET:format(title, where))
            return true
        end
    end
    if C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
        if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(loc.m) then
            ns:Print(L.WAYPOINT_UNSUPPORTED:format(ns:MapName(loc.m)))
            return false
        end
        local ok = pcall(function()
            C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(loc.m, x, y))
            if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
                C_SuperTrack.SetSuperTrackedUserWaypoint(true)
            end
        end)
        if ok then
            ns:Print(L.WAYPOINT_SET:format(title, where))
            return true
        end
    end
    ns:Print(L.WAYPOINT_FAILED:format(where))
    return false
end

function ns:ShowOnMap(loc)
    if not ns:CanWaypoint(loc) then
        return false
    end
    if InCombatLockdown and InCombatLockdown() then
        ns:Print(L.MAP_COMBAT)
        return false
    end
    if OpenWorldMap then
        local ok = pcall(OpenWorldMap, loc.m)
        return ok
    end
    return false
end
