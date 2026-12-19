local _, shared = ...
local inv = exports['qs-inventory']

local bridge = {}

function bridge.getCount(item, metadata)
    item = item:lower()
    local count = 0
    for _, slot in pairs(inv:getUserInventory() or {}) do
        if slot.name == item and shared.matches(slot.info, metadata) then count = count + slot.amount end
    end
    return count
end

function bridge.getItem(name)
    local def = shared.qsItems()[name:lower()]
    return def and shared.itemOf(def)
end

local FOLDERS = { 'web/dist/images', 'html/images' } -- html/images: before 4.1
local folder

function bridge.getImage(name)
    local def = shared.qsItems()[name:lower()]
    local image = def and def.image
    if not image or image:find('^https?://') then return image end

    for i = 1, folder and 0 or #FOLDERS do
        if LoadResourceFile('qs-inventory', ('%s/%s'):format(FOLDERS[i], image)) then
            folder = FOLDERS[i]
            break
        end
    end
    return ('nui://qs-inventory/%s/%s'):format(folder or FOLDERS[1], image)
end

function bridge.openStash(id)
    TriggerServerEvent(('%s:tr_openStash'):format(TR.resource), id)
end

function bridge.close()
    inv:closeInventory()
end

local QUICK_SLOTS = 5

-- It has no export for using an item, only the quick slots' own commands.
function bridge.equipWeapon(name)
    name = name:lower()
    for _, item in pairs(inv:getUserInventory() or {}) do
        local slot = math.tointeger(tonumber(item.slot))
        if item.name == name and slot and slot <= QUICK_SLOTS then
            ExecuteCommand('slot' .. slot)
            return true
        end
    end
    return false
end

function bridge.setBusy(busy)
    inv:setInventoryDisabled(busy)
end

return bridge
