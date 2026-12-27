local check = T.check

T.resource = 'tr_core'
T.boot('client', {})

-- A wall across y 5, seen from the south. The player looks north, a little down.
local cams, shown, focus, frozen = {}, false, nil, false
local WALL = 5.0
function GetFinalRenderedCamCoord() return vector3(1.0, 2.0, 3.0) end
function GetFinalRenderedCamRot() return vector3(-10.0, 0.0, 0.0) end
function GetFinalRenderedCamFov() return 90.0 end
function GetAspectRatio() return 2.0 end
function CreateCam()
    cams[#cams + 1] = {}
    return #cams
end
function SetCamCoord(cam, x, y, z) cams[cam].at = vector3(x, y, z) end
function SetCamRot(cam, x, _, z) cams[cam].rot = { x, z } end
function RenderScriptCams(on) shown = on end
function DestroyCam(cam) cams[cam] = nil end
function SetFocusPosAndVel(x, y, z) focus = vector3(x, y, z) end
function ClearFocus() focus = nil end
function RequestCollisionAtCoord() end
function FreezeEntityPosition(_, on) frozen = on end

local ray
function StartExpensiveSynchronousShapeTestLosProbe(fx, fy, fz, tx, ty, tz, flags)
    ray = { from = vector3(fx, fy, fz), to = vector3(tx, ty, tz), flags = flags }
    return 1
end
function GetShapeTestResult()
    if ray.from.y < WALL and ray.to.y > WALL then
        local t = (WALL - ray.from.y) / (ray.to.y - ray.from.y)
        return 2, true, ray.from + (ray.to - ray.from) * t, vector3(0.0, -1.0, 0.0), 42
    end
    return 2, false, vector3(0.0, 0.0, 0.0), vector3(0.0, 0.0, 0.0), 0
end
local function near(a, b) return #(a - b) < 0.001 end

local flight = TR.camera.fly(TR.camera.here())
check('starts where the player looks from', near(cams[1].at, vector3(1.0, 2.0, 3.0)) and cams[1].rot[1] == -10.0 and shown)
check('the player stands still, the map loads round the camera', frozen and near(focus, vector3(1.0, 2.0, 3.0)))

flight:go({ x = 0, y = 0, z = 1, pitch = 0, heading = 0 })
flight:move(2.0, 0.0, 0.0)
flight:update()
check('ahead is the way it looks', near(cams[1].at, vector3(0.0, 2.0, 1.0)) and near(focus, vector3(0.0, 2.0, 1.0)))
flight:move(0.0, 1.0, 0.5)
check('to its right and up', near(flight.at, vector3(1.0, 2.0, 1.5)))
flight:turn(90.0, 200.0)
check('turns left, and no further up than straight', flight.heading == 90.0 and flight.pitch == 89.0)
flight:turn(0.0, -89.0)
flight:move(1.0, 0.0, 0.0)
check('ahead turns with it', near(flight.at, vector3(0.0, 2.0, 1.5)))

flight:go({ x = 0.0, y = 4.0, z = 1.0, pitch = 0.0, heading = 0.0 })
flight:move(0.8, 0.0, 0.0)
check('a wall stops it', near(flight.at, vector3(0.0, 4.0, 1.0)))
flight:move(0.8, 0.3, 0.0)
check('and it slides along it', near(flight.at, vector3(0.3, 4.0, 1.0)))

flight:go({ x = 0.0, y = 0.0, z = 1.0, pitch = 0.0, heading = 0.0 })
local at, normal, entity = flight:aim(0.5, 0.5, 50.0, 17)
check('the middle of the screen is straight ahead', near(at, vector3(0.0, 5.0, 1.0)) and normal.y == -1.0 and entity == 42 and ray.flags == 17)
at = flight:aim(1.0, 0.0, 50.0, 17)
check('its top right corner is up and to the right', near(at, vector3(10.0, 5.0, 6.0)))
check('nothing there', flight:aim(0.5, 0.5, 2.0, 17) == nil)

local second = TR.camera.fly(TR.camera.here())
TriggerEvent('onResourceStop', 'tr_core')
check('gone with the resource', cams[1] == nil and cams[2] == nil and not shown and not frozen and focus == nil)
focus = 'someone else\'s'
second:stop()
check('stopping it twice does nothing', focus == 'someone else\'s')

T.done('tr_core/camera')
