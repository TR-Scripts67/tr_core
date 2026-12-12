-- For the inventories with QBCore's item format: qb-inventory and qs-inventory.
local shared = {}

---Neither has metadata filters, so `info` is matched against every given key.
function shared.matches(info, metadata)
    if not metadata then return true end
    if type(info) ~= 'table' then return false end

    for key, value in pairs(metadata) do
        if info[key] ~= value then return false end
    end

    return true
end

function shared.itemOf(def)
    return { name = def.name, label = def.label, weight = def.weight, stack = not def.unique, description = def.description }
end

---@param items table<any, table>
---@param name? string lowercase
---@return TRSlot[]
function shared.slotsOf(items, name)
    local slots = {}
    for _, data in pairs(items) do
        if not name or data.name == name then
            slots[#slots + 1] = { slot = data.slot, name = data.name, count = data.amount, metadata = type(data.info) == 'table' and data.info or {} }
        end
    end
    return slots
end

---@return TRUsedSlot?
function shared.usedSlot(data)
    local slot = type(data) == 'table' and math.tointeger(tonumber(data.slot))
    if not slot then return end
    return { slot = slot, count = data.amount, metadata = data.info or {} }
end

---All or nothing: puts back what came out if a slot refuses.
---@param items table[] the slots to take from
---@param count integer
---@param take fun(slot: integer, amount: integer): boolean?
---@param putBack fun(slot: integer, amount: integer, info: table)
---@return boolean
function shared.takeFrom(items, count, take, putBack)
    local held = 0
    for _, data in ipairs(items) do held = held + data.amount end
    if held < count then return false end

    table.sort(items, function(a, b) return a.slot < b.slot end)

    local taken, remaining = {}, count
    for _, data in ipairs(items) do
        if remaining <= 0 then break end
        local amount = math.min(data.amount, remaining)
        if not take(data.slot, amount) then
            for _, back in ipairs(taken) do putBack(back.slot, back.amount, back.info) end
            return false
        end
        taken[#taken + 1] = { slot = data.slot, amount = amount, info = data.info }
        remaining = remaining - amount
    end
    return true
end

---Stashes open from the server only. Per resource, as each keeps its own stashes.
---@param open fun(src: integer, inventoryId: string, stash: TRStash)
---@return fun(id: string, data: TRStash) registerStash
---@return fun(src: integer, id: string) openStash
function shared.stashes(open)
    local stashes = {} ---@type table<string, TRStash>

    ---@return string? inventoryId
    local function resolve(src, id)
        local stash = stashes[id]
        if not stash then return end

        if stash.groups and not (TR.player.hasJob(src, stash.groups) or TR.player.hasGang(src, stash.groups)) then return end

        local owner = stash.owner
        if not owner then return id end

        local identifier = TR.player.getIdentifier(src)
        if not identifier then return end

        if owner == true then
            return ('%s:%s'):format(id, identifier)
        elseif owner == identifier then
            return ('%s:%s'):format(id, owner)
        end
    end

    local function openStash(src, id)
        local inventoryId = resolve(src, id)
        if inventoryId then open(src, inventoryId, stashes[id]) end
    end

    TR.net.on(('%s:tr_openStash'):format(TR.resource), function(src, id)
        local stash = stashes[id]
        if not stash then return end
        if stash.coords and not TR.guard.isNear(src, stash.coords, 5.0) then return end

        openStash(src, id)
    end, { schema = { { type = 'string', max = 128 } }, rateLimit = 2 })

    return function(id, data) stashes[id] = data end, openStash
end

local qsItems, watching

---Every call copies qs-inventory's whole item list, so it is kept until the list changes.
---@return table<string, table> items by lowercase name
function shared.qsItems()
    if not watching then
        watching = true
        AddEventHandler('qs-inventory:itemListUpdated', function() qsItems = nil end)
        AddEventHandler(IsDuplicityVersion() and 'onResourceStart' or 'onClientResourceStart', function(name)
            if name == 'qs-inventory' then qsItems = nil end
        end)
    end

    if not qsItems or not next(qsItems) then qsItems = exports['qs-inventory']:GetItemList() end
    return qsItems or {}
end

return shared
