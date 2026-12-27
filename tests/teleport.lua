local check = T.check

T.resource = 'tr_core'
T.exports.es_extended = { getSharedObject = function() return { PlayerData = {}, IsPlayerLoaded = function() return false end } end }
T.boot('client', { es_extended = 'started' })

local ped = {} ---@type { at: vector3, heading: number, frozen: boolean }
local dark, loaded, map, ready, pinned = false, false, false, false, 0
function DoScreenFadeOut() dark = true end
function DoScreenFadeIn() dark = false end
function IsScreenFadedOut() return dark end
function FreezeEntityPosition(_, on) ped.frozen = on end
function SetEntityCoordsNoOffset(_, x, y, z) ped.at, ped.movedInDark = vector3(x, y, z), dark end
function SetEntityHeading(_, heading) ped.heading = heading end
function SetGameplayCamRelativeHeading() end
function RequestCollisionAtCoord() end
function HasCollisionLoadedAroundEntity() return loaded end
function GetInteriorAtCoords() return map and 7 or 0 end
function PinInteriorInMemory() pinned = pinned + 1 end
function UnpinInterior() pinned = pinned - 1 end
function IsInteriorReady() return ready end
function Wait(ms) T.timer = T.timer + math.max(ms, 16) coroutine.yield() end

local co
local function step() assert(coroutine.resume(co)) end
local function start(...)
    dark, loaded, map, ready = false, false, false, false
    local args = table.pack(...)
    co = coroutine.create(function() TR.player.teleport(table.unpack(args, 1, args.n)) end)
    step()
end
local function done() return coroutine.status(co) == 'dead' end

local to = vector4(10.0, 20.0, 30.0, 90.0)
start(to)
check('moved behind the fade, held still', ped.at == vector3(10.0, 20.0, 30.0) and ped.heading == 90.0 and ped.movedInDark and ped.frozen and dark)
step()
check('waits for the ground', not done() and dark)
loaded = true
step()
check('the ground is there: let go, light again', done() and not ped.frozen and not dark)

start(to, true)
loaded = true
step()
check('indoors: waits until the game has the interior', not done() and ped.frozen)
map = true
step()
check('indoors: and until it is ready', not done() and pinned == 1)
ready = true
step()
check('indoors: done, the interior let go of', done() and not ped.frozen and pinned == 0)

start(to, true)
for _ = 1, 600 do if not done() then step() end end
check('a place that never loads: given back after a while', done() and not ped.frozen and not dark)

T.done('tr_core/teleport')
