local keys = exports['Renewed-Vehiclekeys']
local bridge = {}

function bridge.hasKeys(src, vehicle, plate) return keys:hasKey(src, plate) end
function bridge.giveKeys(src, vehicle, plate) keys:addKey(src, plate) end
function bridge.removeKeys(src, vehicle, plate) keys:removeKey(src, plate) end
-- No export for it: its docs lock with this state bag. Without the key fob's sound, as it is done from inside.
function bridge.setLocked(src, vehicle, plate, locked)
    Entity(vehicle).state:set('vehicleLock', { lock = locked and 2 or 1, sound = false }, true)
end

return bridge
