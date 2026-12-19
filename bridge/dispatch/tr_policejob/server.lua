-- While tr_policejob is stopped its alerts go out as they do without a dispatch script.
local _, shared = ...
local bridge = {}

function bridge.alert(alert)
    if GetResourceState('tr_policejob') ~= 'started' then return shared.notify(alert) end
    exports.tr_policejob:alert({
        coords = alert.coords,
        title = alert.title,
        message = alert.message,
        code = alert.code,
        name = alert.name,
        priority = alert.priority,
        jobs = alert.jobs,
        street = alert.street ~= '' and alert.street or nil,
        source = alert.source,
        radius = alert.blip.radius > 0 and alert.blip.radius or nil,
        vehicle = alert.vehicle,
        person = alert.person,
        weapon = alert.weapon,
    })
end

return bridge
