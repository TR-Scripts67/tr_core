-- A camera a script flies, e.g. to build in the world, while the player's ped stands still where it is.

---@class TRCamera
local camera = {}

---@class TRCameraView
---@field x number
---@field y number
---@field z number
---@field pitch number
---@field heading number

local Mat, Vec = TR.math.Mat, TR.math.Vec
local STEEPEST = 89.0
local KEPT = 0.3 -- m from a wall
local MAP = 1

local live = {} ---@type table<TRCameraFlight, true>

local function probe(from, to, flags, ignore)
    local _, hit, at, normal, entity = GetShapeTestResult(StartExpensiveSynchronousShapeTestLosProbe(
        from.x, from.y, from.z, to.x, to.y, to.z, flags, ignore, 7))
    if hit == 1 or hit == true then return at, normal, entity end
end

---@class TRCameraFlight
---@field cam integer
---@field at vector3
---@field pitch number
---@field heading number
local flight = {}
flight.__index = flight

---Where the player is looking from now.
---@return TRCameraView
function camera.here()
    local at, rot = GetFinalRenderedCamCoord(), GetFinalRenderedCamRot(2)
    return { x = at.x, y = at.y, z = at.z, pitch = rot.x, heading = rot.z }
end

---@param from TRCameraView
---@return TRCameraFlight
function camera.fly(from)
    local self = setmetatable({ cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true), ped = PlayerPedId() }, flight)
    live[self] = true
    FreezeEntityPosition(self.ped, true)
    self:go(from)
    RenderScriptCams(true, false, 0, true, true)
    return self
end

---@param to TRCameraView
function flight:go(to)
    self.at, self.pitch, self.heading = vector3(to.x, to.y, to.z), to.pitch + 0.0, to.heading + 0.0
    self:update()
end

---Call it every frame: it moves the camera, and the game loads the map round it instead of round the player.
function flight:update()
    local at = self.at
    SetCamCoord(self.cam, at.x, at.y, at.z)
    SetCamRot(self.cam, self.pitch, 0.0, self.heading, 2)
    SetFocusPosAndVel(at.x, at.y, at.z, 0.0, 0.0, 0.0)
    RequestCollisionAtCoord(at.x, at.y, at.z)
end

---@param heading number degrees, to the left
---@param pitch number degrees, up
function flight:turn(heading, pitch)
    self.heading = (self.heading + heading) % 360.0
    self.pitch = TR.math.clamp(self.pitch + pitch, -STEEPEST, STEEPEST)
end

---Metres the way it looks, to its right and straight up. Walls stop it: it slides along them.
---@param ahead number
---@param side number
---@param rise number
function flight:move(ahead, side, rise)
    local h = math.rad(self.heading)
    local way = Vec.fromRotation(vector3(self.pitch, 0.0, self.heading)) * ahead
        + vector3(math.cos(h), math.sin(h), 0.0) * side + vector3(0.0, 0.0, rise)
    for _ = 1, 3 do
        local length = Vec.length(way)
        if length < 0.0001 then return end
        local hit, normal = probe(self.at, self.at + way * ((length + KEPT) / length), MAP, self.ped)
        if not hit then
            self.at = self.at + way
            return
        end
        way = way - normal * Vec.dot(way, normal)
    end
end

---What a point on the screen (0 to 1, from the top left) is over.
---@param x number
---@param y number
---@param reach number m
---@param flags integer what the ray meets: 1 the map, 16 objects
---@return vector3? at
---@return vector3? normal
---@return integer? entity
function flight:aim(x, y, reach, flags)
    local turned = Mat.fromEuler(vector3(self.pitch, 0.0, self.heading))
    local up = math.tan(math.rad(GetFinalRenderedCamFov()) / 2)
    local across = up * GetAspectRatio(false)
    local way = Vec.normalize(turned.y + turned.x * ((x - 0.5) * 2 * across) + turned.z * ((0.5 - y) * 2 * up))
    return probe(self.at, self.at + way * reach, flags, self.ped)
end

---Back to the player.
function flight:stop()
    if not live[self] then return end
    live[self] = nil
    RenderScriptCams(false, false, 0, true, true)
    DestroyCam(self.cam, false)
    ClearFocus()
    FreezeEntityPosition(self.ped, false)
end

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    for self in pairs(live) do self:stop() end
end)

return camera
