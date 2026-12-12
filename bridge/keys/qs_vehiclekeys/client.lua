local keys = exports['qs-vehiclekeys']
local bridge = {}

-- GetKey asks the server every time; this one keeps its answer for 5 s.
function bridge.hasKeys(vehicle, plate) return keys:CanUseVehicle(vehicle) end

return bridge
