-- Quasar's Inventory and Advanced Inventory both run as qs-inventory, so only what both have is used.
local _, shared = ...
local inv = exports['qs-inventory']

local bridge = {}

local function playerItems(src) return inv:GetInventory(src) or {} end

function bridge.getCount(src, item, metadata)
    item = item:lower()
    if not metadata then return inv:GetItemTotalAmount(src, item) or 0 end

    local count = 0
    for _, data in pairs(playerItems(src)) do
        if data.name == item and shared.matches(data.info, metadata) then count = count + data.amount end
    end
    return count
end

function bridge.canCarry(src, item, count)
    return inv:CanCarryItem(src, item:lower(), count) == true
end

-- It shows the item box itself.
function bridge.addItem(src, item, count, metadata)
    item = item:lower()
    if not shared.qsItems()[item] then return false, 'invalid_item' end
    if not bridge.canCarry(src, item, count) then return false, 'inventory_full' end
    if inv:AddItem(src, item, count, nil, metadata) ~= true then return false, 'failed' end
    return true
end

function bridge.removeItem(src, item, count, metadata, slot)
    item = item:lower()
    local items = {}
    for _, data in pairs(playerItems(src)) do
        if data.name == item and (not slot or data.slot == slot) and shared.matches(data.info, metadata) then items[#items + 1] = data end
    end

    return shared.takeFrom(items, count, function(from, amount)
        return inv:RemoveItem(src, item, amount, from)
    end, function(to, amount, info)
        inv:AddItem(src, item, amount, to, info)
    end)
end

function bridge.getItem(name)
    local def = shared.qsItems()[name:lower()]
    return def and shared.itemOf(def)
end

function bridge.getItems()
    local items = {}
    for name, def in pairs(shared.qsItems()) do items[name] = shared.itemOf(def) end
    return items
end

function bridge.getSlots(src, item)
    return shared.slotsOf(playerItems(src), item and item:lower())
end

-- The item's condition is in its metadata too, so it stays unless the caller sets it.
function bridge.setMetadata(src, slot, metadata)
    local item = inv:GetItemBySlot(src, slot)
    if not item then return false end

    if metadata.quality == nil and type(item.info) == 'table' then
        metadata = TR.utils.merge(metadata, { quality = item.info.quality })
    end
    inv:SetItemMetadata(src, slot, metadata)
    return true
end

function bridge.getCurrentWeapon(src)
    local weapon = inv:GetCurrentWeapon(src)
    if not weapon or not weapon.name then return end
    local info = type(weapon.info) == 'table' and weapon.info or {}
    return { slot = weapon.slot, name = weapon.name, metadata = info, serial = type(info.serie) == 'string' and info.serie or nil }
end

bridge.registerStash, bridge.openStash = shared.stashes(function(src, inventoryId, stash)
    inv:RegisterStash(src, inventoryId, stash.slots, stash.weight, stash.label)
end)

-- qs-inventory answers qb-inventory's exports itself, and this one is in both of Quasar's inventories.
function bridge.openPlayer(src, target)
    return exports['qb-inventory']:OpenInventoryById(src, target) ~= false
end

-- Its server tells no one what a player has open, so their game is asked.
function bridge.isViewing(src)
    return TR.callback.await('tr_core:inventory:isOpen', src) == true
end

function bridge.closePlayer(src)
    TriggerClientEvent('tr_core:inventory:close', src)
end

bridge.usedSlot = shared.usedSlot

local function byName(items)
    local names = {}
    for name in pairs(items) do names[name:lower()] = name end
    return names
end

-- Only Inventory calls this hook. Advanced Inventory takes it and stays silent.
local onSwap = {} ---@type fun(payload: table)[]

local function hook()
    if GetResourceState('qs-inventory') ~= 'started' then return end
    local ok = pcall(function()
        inv:registerHook('swapItems', function(payload)
            -- An error in here would stop the player's move.
            for _, fn in ipairs(onSwap) do
                local ran, err = pcall(fn, payload)
                if not ran then TR.log.error('swapItems: %s', err) end
            end
        end)
    end)
    if not ok then TR.log.warn('this qs-inventory has no item hooks, so items that leave a player are not seen') end
end

-- It keeps one function per hook and resource, and every move fails while that one belongs to a stopped resource.
local function watchSwaps(fn)
    onSwap[#onSwap + 1] = fn
    if #onSwap > 1 then return end

    hook()
    AddEventHandler('onResourceStart', function(name)
        if name == 'qs-inventory' then hook() end
    end)
    AddEventHandler('onResourceStop', function(name)
        if name == TR.resource and GetResourceState('qs-inventory') == 'started' then
            pcall(function() inv:unregisterHook('swapItems') end)
        end
    end)
end

local USE_WINDOW_MS = 20000
local SAME_USE_MS = 100

function bridge.watchUse(items, handler)
    local names = byName(items)
    local used, removed = {}, {} ---@type table<string, integer>, table<string, integer> 'src:item' -> when

    -- An item's script may take it before or after this event.
    AddEventHandler('inventory:usedItem', function(name, src)
        if not names[name] then return end
        local key, now = src .. ':' .. name, GetGameTimer()
        local at = removed[key]
        removed[key] = nil
        if at and now - at <= SAME_USE_MS then return handler(tonumber(src), names[name], 1) end
        used[key] = now
    end)

    AddEventHandler('qb-inventory:server:itemRemoved', function(src, name)
        if not names[name] then return end
        local key, now = src .. ':' .. name, GetGameTimer()
        local at = used[key]
        used[key] = nil
        if at and now - at <= USE_WINDOW_MS then return handler(tonumber(src), names[name], 1) end
        removed[key] = now
    end)

    -- A bar cancelled and the item then moved isn't a use.
    watchSwaps(function(payload)
        if payload.fromType == payload.toType then return end
        for name in pairs(names) do used[payload.source .. ':' .. name] = nil end
    end)
end

---The event only names the item, so `fn` gets every copy the player now carries.
---@param fn fun(src: integer, slot: TRSlot)
local function onAdded(wanted, fn)
    AddEventHandler('qb-inventory:server:itemAdded', function(src, name)
        if not wanted(name) then return end
        src = tonumber(src)
        CreateThread(function()
            Wait(0)
            for _, slot in ipairs(bridge.getSlots(src, name)) do fn(src, slot) end
        end)
    end)
end

-- Knives and bats are numbered too; only guns and the stun gun count, as with ox_inventory.
function bridge.watchWeapons(handler)
    onAdded(function(name)
        local def = shared.qsItems()[name]
        return def and def.type == 'weapon' and (def.ammotype or name == 'weapon_stungun')
    end, function(src, slot)
        if type(slot.metadata.serie) == 'string' then handler(src, slot.name, slot.metadata.serie, slot.metadata) end
    end)
end

local function same(a, b)
    if type(a) ~= 'table' or type(b) ~= 'table' then return a == b end
    for key, value in pairs(a) do
        if not same(value, b[key]) then return false end
    end
    for key in pairs(b) do
        if a[key] == nil then return false end
    end
    return true
end

local MOVE_MS = 250

function bridge.watchMoves(items, handler)
    local names = byName(items)

    local function carried(src)
        local slots = {}
        for _, slot in ipairs(bridge.getSlots(src)) do
            if names[slot.name] then slots[#slots + 1] = slot end
        end
        return slots
    end

    local function stillThere(slot, now)
        for i, other in ipairs(now) do
            if other.name == slot.name and other.count >= slot.count and same(other.metadata, slot.metadata) then
                return table.remove(now, i)
            end
        end
    end

    onAdded(function(name) return names[name] end, function(src, slot)
        handler(names[slot.name], slot.metadata, 'player', src)
    end)

    -- The hook comes before the move and doesn't say which item, so what the player carries is compared after it.
    watchSwaps(function(payload)
        local kind, id = payload.toType, payload.toInventory
        if kind == 'player' then kind, id = payload.fromType, payload.fromInventory end
        if kind == 'player' or kind == 'otherplayer' then return end

        local before = carried(payload.source)
        if #before == 0 then return end

        CreateThread(function()
            Wait(MOVE_MS)
            local now = carried(payload.source)
            for _, slot in ipairs(before) do
                if not stillThere(slot, now) then handler(names[slot.name], slot.metadata, kind, id) end
            end
        end)
    end)
end

return bridge
