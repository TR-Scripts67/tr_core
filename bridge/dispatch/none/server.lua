local _, shared = ...
local bridge = {}

function bridge.alert(alert) shared.notify(alert) end

return bridge
