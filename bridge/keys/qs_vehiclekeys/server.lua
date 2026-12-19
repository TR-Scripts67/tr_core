local keys = exports['qs-vehiclekeys']
local bridge = {}

-- Not HasKeys, which hands an owner without a key one.
function bridge.hasKeys(src, vehicle, plate) return keys:HasVehicleAccess(src, plate) end
function bridge.giveKeys(src, vehicle, plate) keys:GiveKeys(src, vehicle) end
function bridge.removeKeys(src, vehicle, plate) keys:RemoveKeys(src, vehicle) end
function bridge.setLocked(src, vehicle, plate, locked) keys:SetLockState(vehicle, locked and 'lock' or 'unlock') end

return bridge
