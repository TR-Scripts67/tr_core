local _, shared = ...
local QBCore = exports['qb-core']:GetCoreObject()

local bridge = {}

function bridge.getCount(item, metadata)
    local data = QBCore.Functions.GetPlayerData()
    local count = 0

    for _, slot in pairs(data and data.items or {}) do
        if slot.name == item and shared.matches(slot.info, metadata) then count = count + slot.amount end
    end

    return count
end

function bridge.getItem(name)
    local def = QBCore.Shared.Items[name:lower()]
    return def and shared.itemOf(def)
end

function bridge.getImage(name)
    local def = QBCore.Shared.Items[name:lower()]
    return def and def.image and ('nui://qb-inventory/html/images/%s'):format(def.image)
end

function bridge.openStash(id)
    TriggerServerEvent(('%s:tr_openStash'):format(TR.resource), id)
end

function bridge.close()
    TriggerServerEvent(('%s:tr_closeInventory'):format(TR.resource))
end

function bridge.setBusy() end

return bridge
