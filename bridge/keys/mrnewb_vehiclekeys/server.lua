local keys = exports.MrNewbVehicleKeys
local bridge = {}

function bridge.hasKeys(src, vehicle, plate) return keys:HasKeysByPlate(src, plate) end
function bridge.giveKeys(src, vehicle, plate) keys:GiveKeysByPlate(src, plate) end
function bridge.removeKeys(src, vehicle, plate) keys:RemoveKeysByPlate(src, plate) end
function bridge.setLocked(src, vehicle, plate, locked) keys:SetVehicleLock(NetworkGetNetworkIdFromEntity(vehicle), locked and 2 or 1) end

return bridge
