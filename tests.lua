-- tests.lua
-- Run with Lua 5.1 from the TrackSound folder; CSP APIs are mocked.
package.path = '.\\?.lua;' .. package.path
local TrackAudio = require('trackaudio')

local function near(actual, expected, within, message)
    assert(math.abs(actual - expected) <= within,
        message .. ': ' .. tostring(actual) .. ' instead of ' .. tostring(expected))
end

local function db(gain)
    return 20 * math.log(gain) / math.log(10)
end

near(TrackAudio.gain(70, 0), 1, 0, 'disabled')
near(TrackAudio.gain(nil, 1), 1, 0, 'unknown distance')
near(TrackAudio.gain({}, 1), 1, 0, 'empty track')
near(TrackAudio.gain(5, 1), 1, 0, 'close car')
near(db(TrackAudio.gain(70, 1)), 12, 0.01, '70 m compensation')
near(db(TrackAudio.gain(70, 0.5)), 6, 0.01, 'half strength')
near(TrackAudio.gain(5000, 1), 8, 0, 'distant car capped')
near(db(TrackAudio.gain({70, 70}, 1)), 12 - 10 * math.log(2) / math.log(10),
    0.01, 'two-car power sum')
near(TrackAudio.gain({140, 5}, 1), 1, 0, 'nearby car prevents overload')
assert(TrackAudio.gain({140, 60, 60, 60, 60, 60, 60, 60, 60}, 1) < 2, 'pack reduces gain')

local calls, releases = {}, {}
local stored = {strength = 100, enabled = true}
local sim = {cameraMode = 3, carsCount = 3}
local cars = {
    [0] = {isConnected = true, distanceToCamera = 70},
    [1] = {isConnected = true, distanceToCamera = 70},
    [2] = {isConnected = false, distanceToCamera = 1}
}
local carReads = 0
ac = {
    CameraMode = {Track = 3},
    setAudioVolumeMultiplier = function(value) calls[#calls + 1] = value end,
    onRelease = function(callback) releases[#releases + 1] = callback end,
    storage = function(defaults)
        assert(defaults.strength == 100 and defaults.enabled == true)
        return stored
    end,
    setWindowSizeConstraints = function() end,
    getSim = function() return sim end,
    getCar = function(i)
        carReads = carReads + 1
        return cars[i]
    end,
    windowFading = function() return 1 end
}
local V = {}
V.__index = V
vec2 = function(x, y) return setmetatable({x = x, y = y}, V) end
V.__add = function(a, b) return vec2(a.x + b.x, a.y + b.y) end
V.__sub = function(a, b) return vec2(a.x - b.x, a.y - b.y) end
V.__mul = function(a, k) return vec2(a.x * k, a.y * k) end
rgbm = function(r, g, b, m) return {r = r, g = g, b = b, mult = m} end
table.clear = function(t) for key in pairs(t) do t[key] = nil end end

local alpha, popped, clickToggle, active, delta, wheel, doubleClick, rotation, images, lines = nil, false, false,
    false, nil, 0, false, nil, {}, {}
local space = vec2(352, 144)
ui = {
    MouseButton = {Left = 0},
    MouseCursor = {Hand = 7},
    Alignment = {Center = 0},
    pushStyleVarAlpha = function(value) alpha = value end,
    popStyleVar = function() popped = true end,
    getCursor = function() return vec2(6, 6) end,
    setCursor = function() end,
    availableSpace = function() return space end,
    invisibleButton = function(id)
        ui.current = id
        return id == '##enabled' and clickToggle
    end,
    dummy = function() ui.current = '##meter' end,
    itemActive = function() return ui.current == '##boost' and active end,
    itemHovered = function() return ui.current == '##boost' and (wheel ~= 0 or doubleClick) end,
    mouseDelta = function() return delta end,
    mouseWheel = function() return wheel end,
    mouseDoubleClicked = function() return doubleClick end,
    setTooltip = function() end,
    setMouseCursor = function() end,
    drawLine = function(p1, p2) lines[#lines + 1] = {p1, p2} end,
    dwriteDrawTextClipped = function() end,
    drawImage = function(path, p1, p2, color)
        images[#images + 1] = {path = path, alpha = color.mult, size = p2 - p1, rotating = ui.rotating}
    end,
    beginRotation = function() ui.rotating = true end,
    endRotation = function(deg)
        rotation = deg
        ui.rotating = false
    end
}
script = {}
dofile('TrackSound.lua')

script.update(1 / 60)
near(calls[#calls], TrackAudio.gain({70, 70}, 1), 0.00001, 'all connected cars included')
assert(#releases == 1, 'release callback registered')
cars[1].distanceToCamera = 1
script.update(1 / 60)
near(calls[#calls], 1, 0, 'passing close car immediately restores normal volume')
cars[1].distanceToCamera = 70
script.update(1 / 60)
assert(calls[#calls] > 1, 'boost returns when pack moves away')

for _, mode in ipairs({0, 1, 2, 4, 5, 6}) do
    sim.cameraMode = mode
    local before = carReads
    script.update(1 / 60)
    near(calls[#calls], 1, 0, 'non-track camera reset')
    assert(carReads == before, 'no car scan outside track cameras')
    sim.cameraMode = 3
    script.update(1 / 60)
end
sim.carsCount = 0
script.update(1 / 60)
near(calls[#calls], 1, 0, 'empty track resets gain')
sim.carsCount = 3
script.update(1 / 60)
stored.strength = 0
script.update(1 / 60)
near(calls[#calls], 1, 0, 'zero slider resets gain')
stored.strength = 100
script.update(1 / 60)
assert(calls[#calls] > 1, 'boost before bypass')
stored.enabled = false
local before, beforeCalls = carReads, #calls
script.update(1 / 60)
near(calls[#calls], 1, 0, 'bypass immediately restores original volume')
script.update(1 / 60)
assert(#calls == beforeCalls + 1 and carReads == before, 'bypass leaves audio alone thereafter')
stored.enabled = true
script.update(1 / 60)
assert(calls[#calls] > 1, 'boost returns when re-enabled')
releases[1]()
near(calls[#calls], 1, 0, 'unload restores gain')
assert(#releases == 1, 'only one cleanup hook')

local function frame()
    images, lines = {}, {}
    windowMain()
end
local function shown(path)
    for _, image in ipairs(images) do if image.path == path then return image end end
end
-- The needle is the last line drawn; its angle from vertical, in degrees clockwise.
local function needleAngle()
    local p1, p2 = lines[#lines][1], lines[#lines][2]
    return math.deg(math.atan2(p2.x - p1.x, p1.y - p2.y))
end
local function settle()
    for _ = 1, 180 do
        script.update(1 / 60)
        frame()
    end
end

frame()
assert(#images == 0 and #lines == 0 and alpha == nil, 'fully faded window draws nothing')
ac.windowFading = function() return 0.5 end
frame()
near(alpha, 0.5, 0, 'partly faded contents')
assert(shown('images/leather.jpg').alpha == 0.5 and shown('images/knob-dial.png').alpha == 0.5
    and shown('images/lucas-toggle-up.png').alpha == 0.5 and shown('images/meter-hd.png').alpha == 0.5, 'images fade too')
assert(popped and stored.strength == 100, 'style balanced; idle knob leaves setting alone')
near(rotation, 90 - 150, 0, 'full strength points the knob at 11')
ac.windowFading = function() return 0 end
active, delta = true, vec2(0, 110)
frame()
active = false
near(alpha, 1, 0, 'contents visible when focused')
near(stored.strength, 50, 1e-9, 'dragging down turns the knob down')
assert(shown('images/knob-dial.png').alpha == 1 and shown('images/knob-light.png').alpha == 1, 'knob and its fixed lighting visible when focused')
assert(shown('images/knob-dial.png').rotating and not shown('images/knob-light.png').rotating,
    'knob body turns beneath its fixed lighting')
local function order(path)
    for i, image in ipairs(images) do if image.path == path then return i end end
end
assert(shown('images/knob-pointer.png').rotating and order('images/knob-pointer.png') > order('images/knob-light.png'),
    'pointer turns above the fixed lighting')
frame()
near(rotation, 90, 1e-9, 'half strength points the knob straight up')
wheel = 100
frame()
wheel = 0
near(stored.strength, 100, 0, 'knob stops at 11')
active, delta = true, vec2(-1000, 0)
frame()
active = false
near(stored.strength, 0, 0, 'knob stops at 0')
doubleClick = true
frame()
doubleClick = false
near(stored.strength, 100, 0, 'double-click turns it up to 11')
active, delta = true, vec2(0, 110)
frame()
active = false

settle()
frame()
local db = 20 * math.log(TrackAudio.gain({70, 70}, 0.5)) / math.log(10)
near(needleAngle(), -35 + db / 18 * 70, 0.2, 'meter needle settles on the live boost')
space = vec2(704, 288)
frame()
near(shown('images/knob-dial.png').size.x, 176, 1e-9, 'window resize scales the controls')
near(shown('images/meter-hd.png').size.y, 256, 1e-9, 'window resize scales the meter')
local function pngSize(path)
    local file = assert(io.open(path, 'rb'))
    local header = file:read(24)
    file:close()
    local function int(at)
        local a, b, c, d = header:byte(at, at + 3)
        return ((a * 256 + b) * 256 + c) * 256 + d
    end
    return int(17), int(21)
end
for _, path in ipairs({'images/knob-dial.png', 'images/knob-light.png', 'images/lucas-toggle-up.png',
    'images/meter-hd.png'}) do
    local w, h = pngSize(path)
    local size = shown(path).size
    near(size.x / size.y, w / h, 0.01, path .. ' drawn without stretching')
end
local tiles, covered = 0, 0
for _, image in ipairs(images) do
    if image.path == 'images/leather.jpg' then
        tiles = tiles + 1
        covered = covered + image.size.x * image.size.y
    end
end
assert(tiles == 1 and covered == 704 * 288, 'leather covers the window at its own scale')
space = vec2(176, 600)
frame()
tiles = 0
for _, image in ipairs(images) do if image.path == 'images/leather.jpg' then tiles = tiles + 1 end end
assert(tiles == 3, 'leather tiles when shrunk')
space = vec2(352, 144)

clickToggle = true
frame()
assert(stored.enabled == false and shown('images/lucas-toggle-down.png'), 'switch disables and shows off position')
clickToggle = false
stored.enabled = true
settle()
ac.windowFading = function() return 1 end
for _ = 1, 60 do script.update(1 / 60) end
stored.enabled = false
for _ = 1, 180 do script.update(1 / 60) end
ac.windowFading = function() return 0 end
frame()
near(needleAngle(), -35 + db / 18 * 70, 0.2, 'needle rests while hidden')
settle()
near(needleAngle(), -35, 0.2, 'bypassed meter returns to 0 dB once visible')
clickToggle = true
frame()
clickToggle = false
assert(stored.enabled == true and shown('images/lucas-toggle-up.png'), 'switch re-enables')

dofile('TrackSound.lua')
script.update(1 / 60)
near(calls[#calls], TrackAudio.gain({70, 70}, 0.5), 0.00001, 'reload preserves saved strength')
releases[#releases]()
near(calls[#calls], 1, 0, 'reloaded app also restores volume')

local controller = TrackAudio.new()
controller:update(0, 3, {70}, 1)
local initial = controller.gain
controller:update(0.01, 3, {140}, 1)
assert(controller.gain > initial and controller.gain < TrackAudio.gain(140, 1), 'moving-camera smoothing')
local beforeRewind = controller.gain
controller:update(-1, 3, {140}, 1)
near(controller.gain, beforeRewind, 0, 'backwards time does not extrapolate')
controller:update(1, 3, {140}, 1)
near(controller.gain, TrackAudio.gain(140, 1), 0.00001, 'smoothing settles')
controller:update(2, 3, {140, 1}, 1)
near(controller.gain, 1, 0, 'nearby pack removes boost')

print('TrackSound tests passed')
