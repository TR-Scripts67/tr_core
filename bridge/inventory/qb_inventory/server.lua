local _, shared = ...
local QBCore = exports['qb-core']:GetCoreObject()
local inv = exports['qb-inventory']

local bridge = {}

local function itemDef(name)
    return QBCore.Shared.Items[name:lower()]
end

local function playerItems(src)
    local player = QBCore.Functions.GetPlayer(src)
    return player and player.PlayerData.items or {}
end

function bridge.getCount(src, item, metadata)
    if not metadata then return inv:GetItemCount(src, item) or 0 end

    local count = 0

    for _, data in pairs(playerItems(src)) do
        if data.name == item and shared.matches(data.info, metadata) then count = count + data.amount end
    end

    return count
end

function bridge.canCarry(src, item, count)
    return inv:CanAddItem(src, item, count) == true
end

function bridge.addItem(src, item, count, metadata)
    local def = itemDef(item)
    if not def then return false, 'invalid_item' end

    if not inv:CanAddItem(src, item, count) then return false, 'inventory_full' end
    if not inv:AddItem(src, item, count, nil, metadata, TR.resource) then return false, 'failed' end

    TriggerClientEvent('qb-inventory:client:ItemBox', src, def, 'add', count)
    return true
end

function bridge.removeItem(src, item, count, metadata, slot)
    local removed

    if not metadata or slot then
        removed = inv:RemoveItem(src, item, count, slot, TR.resource) == true
    else
        local items = {}
        for _, data in pairs(playerItems(src)) do
            if data.name == item and shared.matches(data.info, metadata) then items[#items + 1] = data end
        end

        removed = shared.takeFrom(items, count, function(from, amount)
            return inv:RemoveItem(src, item, amount, from, TR.resource)
        end, function(to, amount, info)
            inv:AddItem(src, item, amount, to, info, TR.resource)
        end)
    end

    if removed then
        TriggerClientEvent('qb-inventory:client:ItemBox', src, itemDef(item), 'remove', count)
    end

    return removed
end

function bridge.getItem(name)
    local def = itemDef(name)
    return def and shared.itemOf(def)
end

function bridge.getItems()
    local items = {}
    for name, def in pairs(QBCore.Shared.Items) do items[name] = shared.itemOf(def) end
    return items
end

function bridge.getSlots(src, item)
    return shared.slotsOf(playerItems(src), item and item:lower())
end

-- qb-inventory has no metadata setter by slot: change the item's info and save the item list.
function bridge.setMetadata(src, slot, metadata)
    local player = QBCore.Functions.GetPlayer(src)
    local items = player and player.PlayerData.items
    if not items or not items[slot] then return false end

    items[slot].info = metadata
    player.Functions.SetPlayerData('items', items)
    return true
end

local drawnSlots = {} ---@type table<integer, integer> the slot each player last used an item from

RegisterNetEvent('qb-inventory:server:useItem', function(item)
    drawnSlots[source] = type(item) == 'table' and math.tointeger(tonumber(item.slot)) or nil
end)

AddEventHandler('playerDropped', function() drawnSlots[source] = nil end)

-- Natives give a hash signed and joaat unsigned.
local function isWeapon(data, hash)
    return data ~= nil and joaat(data.name) & 0xFFFFFFFF == hash & 0xFFFFFFFF
end

function bridge.getCurrentWeapon(src)
    local hash, items = GetSelectedPedWeapon(GetPlayerPed(src)), playerItems(src)
    local found = items[drawnSlots[src]]
    if not isWeapon(found, hash) then
        found = nil
        for _, data in pairs(items) do
            if isWeapon(data, hash) and (not found or data.slot < found.slot) then found = data end
        end
    end
    if not found then return end
    local info = type(found.info) == 'table' and found.info or {}
    return { slot = found.slot, name = found.name, metadata = info, serial = type(info.serie) == 'string' and info.serie or nil }
end

bridge.registerStash, bridge.openStash = shared.stashes(function(src, inventoryId, stash)
    inv:OpenInventory(src, inventoryId, { label = stash.label, maxweight = stash.weight, slots = stash.slots })
end)

-- It shows 1.5 s later, and keeps the target's inv_busy set while it is open.
function bridge.openPlayer(src, target)
    inv:OpenInventoryById(src, target)
    return true
end

function bridge.isViewing(_, target)
    return Player(target).state.inv_busy == true
end

function bridge.closePlayer(src)
    inv:CloseInventory(src)
end

TR.net.on(('%s:tr_closeInventory'):format(TR.resource), function(src)
    inv:CloseInventory(src)
end, { schema = {}, rateLimit = 2 })

bridge.usedSlot = shared.usedSlot

local USE_WINDOW_MS = 20000

local NOT_USED = {
    ['dropped item'] = true,
    ['qb-drugs:server:sellCornerDrugs'] = true,
    ['qb-drugs:server:robCornerDrugs'] = true,
    ['qb-drugs:server:updateDealerItems'] = true,
    ['qb-drugs:server:successDelivery'] = true,
}

local AFTER_THE_BAR = {
    ['consumables:server:useCokeBaggy'] = 'cokebaggy',
    ['consumables:server:useCrackBaggy'] = 'crack_baggy',
    ['consumables:server:useXTCBaggy'] = 'xtcbaggy',
    ['consumables:server:useOxy'] = 'oxy',
    ['consumables:server:useMeth'] = 'meth',
}

function bridge.watchUse(items, handler)
    local used = {} ---@type table<string, integer> 'src:item' -> when it was used
    local listeningOld = false

    -- A hook, as a listener runs after the item's callback, which may have taken the item already. Returning nothing never blocks the use.
    local function listen()
        inv:AddHook('ItemUsed', function(_, payload)
            if items[payload.item.name] then used[payload.source .. ':' .. payload.item.name] = GetGameTimer() end
        end)

        inv:AddListener('ItemRemoved', function(_, payload)
            local reason = payload.reason or ''
            if payload.fromType ~= 'player' or NOT_USED[reason] or reason:find('Item given to ID #', 1, true) == 1 then return end

            local key = payload.fromId .. ':' .. payload.item.name
            local at = used[key]
            if not at then return end

            used[key] = nil
            if GetGameTimer() - at <= USE_WINDOW_MS then handler(tonumber(payload.fromId), payload.item.name, 1) end
        end)
    end

    -- qb-inventory before 2.1.0 has no hooks, so qb-smallresources' own events are all there is.
    local function listenOld()
        if listeningOld then return end
        listeningOld = true

        local function seen(src, item)
            if items[item] and TR.guard.ratelimit(src, 'tr_watchUse', { max = 3, window = 10000 }) then handler(src, item, 1) end
        end

        RegisterNetEvent('consumables:server:drinkAlcohol', function(item)
            if type(item) == 'string' then seen(source, item) end
        end)

        for event, item in pairs(AFTER_THE_BAR) do
            RegisterNetEvent(event, function() seen(source, item) end)
        end

        -- 2.0.0 logs the reason, and the joint sends nothing else. Names are free text, so the last id in the line is the player's.
        AddEventHandler('qb-log:server:CreateLog', function(_, title, _, message)
            if title ~= 'Item Removed' or not items.joint or type(message) ~= 'string' then return end
            if not message:find('**Reason:** qb-smallresources:joint', 1, true) then return end

            local src
            for id in message:gmatch('%((%d+)%) %(Slot:') do src = tonumber(id) end
            if src then handler(src, 'joint', 1) end
        end)
    end

    local function start()
        if GetResourceState('qb-inventory') ~= 'started' then return end
        if not pcall(listen) then listenOld() end
    end

    start()
    AddEventHandler('onResourceStart', function(name)
        if name == 'qb-inventory' then start() end
    end)
end

-- qb-inventory numbers every weapon, knives and bats too; only guns and the stun gun count, as with ox_inventory.
function bridge.watchWeapons(handler)
    local function listen()
        inv:AddListener('ItemAdded', function(_, payload)
            local item = payload.item
            local info, def = type(item) == 'table' and item.info, type(item) == 'table' and itemDef(item.name)
            if payload.toType ~= 'player' or type(info) ~= 'table' or type(info.serie) ~= 'string' then return end
            if not def or def.type ~= 'weapon' or not (def.ammotype or item.name:lower() == 'weapon_stungun') then return end
            handler(tonumber(payload.toId), item.name, info.serie, info)
        end)
    end

    local function start()
        if GetResourceState('qb-inventory') ~= 'started' then return end
        if not pcall(listen) then TR.log.warn('watchWeapons: qb-inventory before 2.1.0 tells no script about new weapons') end
    end

    start()
    AddEventHandler('onResourceStart', function(name)
        if name == 'qb-inventory' then start() end
    end)
end

-- Every add, a new item too: the handler only sees where it is now.
function bridge.watchMoves(items, handler)
    local function listen()
        inv:AddListener('ItemAdded', function(_, payload)
            local item = payload.item
            if type(item) ~= 'table' or not items[item.name] then return end
            local to = payload.toType == 'player' and tonumber(payload.toId) or payload.toId
            handler(item.name, type(item.info) == 'table' and item.info or {}, payload.toType, to)
        end)
    end

    local function start()
        if GetResourceState('qb-inventory') ~= 'started' then return end
        if not pcall(listen) then TR.log.warn('watchMoves: qb-inventory before 2.1.0 tells no script where items go') end
    end

    start()
    AddEventHandler('onResourceStart', function(name)
        if name == 'qb-inventory' then start() end
    end)
end

return bridge
