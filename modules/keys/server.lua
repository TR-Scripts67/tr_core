local keys = ...
local bridge = TR.bridge('keys')

---@class TRKeys : TRKeysShared
---@cast keys TRKeys

---@param src integer
---@param vehicle integer
---@return boolean
function keys.hasKeys(src, vehicle)
    if not DoesEntityExist(vehicle) then return false end
    return bridge.hasKeys(src, vehicle, keys.plate(vehicle)) == true
end

---@param src integer
---@param vehicle integer
function keys.giveKeys(src, vehicle)
    if not DoesEntityExist(vehicle) then return end
    bridge.giveKeys(src, vehicle, keys.plate(vehicle))
end

---@param src integer
---@param vehicle integer
function keys.removeKeys(src, vehicle)
    if not DoesEntityExist(vehicle) then return end
    bridge.removeKeys(src, vehicle, keys.plate(vehicle))
end

---Starts the engine without giving keys (a hotwire). false when the keys script can't do that.
---@param src integer
---@param vehicle integer
---@return boolean supported
function keys.startEngine(src, vehicle)
    if not DoesEntityExist(vehicle) or not bridge.startEngine then return false end
    bridge.startEngine(src, vehicle, keys.plate(vehicle))
    return true
end

---Locks or unlocks through the keys script, so its own lock state agrees. src is the player asking: zyke locks from
---their game. Scripts with no way of their own (and qb-vehiclekeys, which does the same) get GTA's lock.
---@param src integer
---@param vehicle integer
---@param locked boolean
function keys.setLocked(src, vehicle, locked)
    if not DoesEntityExist(vehicle) then return end
    if bridge.setLocked then
        bridge.setLocked(src, vehicle, keys.plate(vehicle), locked)
    else
        SetVehicleDoorsLocked(vehicle, locked and 2 or 1)
    end
end

return keys
