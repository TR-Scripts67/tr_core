local keys = exports.qbx_vehiclekeys
local bridge = {}

function bridge.hasKeys(src, vehicle, plate) return keys:HasKeys(src, vehicle) end
function bridge.giveKeys(src, vehicle, plate) keys:GiveKeys(src, vehicle) end
function bridge.removeKeys(src, vehicle, plate) keys:RemoveKeys(src, vehicle) end
function bridge.setLocked(src, vehicle, plate, locked) keys:SetLockState(vehicle, locked and 'lock' or 'unlock') end

return bridge
