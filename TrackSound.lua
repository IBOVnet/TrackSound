-- TrackSound.lua
-- Distance-aware track camera audio with a resizable, fully fading knob, switch and dB meter.
local audio = require('trackaudio').new()
local settings = ac.storage({strength = 100, enabled = true})
local distances = {}
local now = 0
-- Matches manifest.ini; also replaces fixed constraints left by earlier versions until AC restarts.
ac.setWindowSizeConstraints('main', vec2(169, 96), vec2(1347, 600))
-- When the window was last drawn: the meter needle only moves while someone can see it.
local drawnAt = -math.huge
-- The meter needle is a lightly damped spring, like a moving-coil movement, resting against stop pins.
local needle = {db = 0, speed = 0}
local STIFFNESS, DAMPING, STOP_LOW, STOP_HIGH = 90, 10, -0.4, 18.6

local function moveNeedle(dt, target)
    local steps = math.ceil(dt / 0.01)
    for _ = 1, steps do
        local step = dt / steps
        needle.speed = needle.speed + (STIFFNESS * (target - needle.db) - DAMPING * needle.speed) * step
        needle.db = needle.db + needle.speed * step
        if needle.db < STOP_LOW or needle.db > STOP_HIGH then
            needle.db = math.min(STOP_HIGH, math.max(STOP_LOW, needle.db))
            needle.speed = 0
        end
    end
end

function script.update(dt)
    now = now + dt
    local sim = ac.getSim()
    local strength = settings.enabled and settings.strength / 100 or 0
    table.clear(distances)
    if sim.cameraMode == ac.CameraMode.Track and strength > 0 then
        for i = 0, sim.carsCount - 1 do
            local car = ac.getCar(i)
            if car and car.isConnected then
                distances[#distances + 1] = car.distanceToCamera
            end
        end
    end
    audio:update(now, sim.cameraMode, distances, strength)
    if now - drawnAt < 0.5 then
        moveNeedle(math.min(math.max(dt, 0), 0.1), 20 * math.log(audio.gain) / math.log(10))
    end
end

-- Layout in pixels at a scale of 1; everything scales with the window.
-- The knob reads 0 to 11 (100% strength) over a 300 degree sweep, 0 at seven o'clock.
local KNOB, KNOB_FACE, TOP, SWEEP = 128, 88, 11, 300
local SWITCH = vec2(47.75, 128)
local METER = vec2(125, 128)
local GAP, MARGIN = 10, 8
local LAYOUT = vec2(KNOB + GAP + SWITCH.x + GAP + METER.x, 128) + vec2(MARGIN, MARGIN) * 2
-- Seamless leather tile, drawn this size at a scale of 1.
local LEATHER = 512
-- Measured from images/meter-hd.png: the needle pivot and the radius of the housing around it.
-- The scale reads 0 to +18 dB (Track Sound's cap) over 70 degrees.
local PIVOT, HUB, METER_SWEEP, MOST_DB = vec2(61.8, 96.7), 15.5, 70, 18
local CENTRE = ui.Alignment.Center
local cream, shadow, white = rgbm(1, 0.94, 0.78, 1), rgbm(0, 0, 0, 1), rgbm(1, 1, 1, 1)
local ink, red, faint = rgbm(0.12, 0.1, 0.08, 1), rgbm(0.7, 0.08, 0.05, 1), rgbm(0, 0, 0, 0.3)

local function direction(degrees)
    local a = math.rad(degrees)
    return vec2(math.sin(a), -math.cos(a))
end

local function knob(origin, s, alpha)
    ui.setCursor(origin)
    ui.invisibleButton('##boost', vec2(KNOB, KNOB) * s)
    local level = settings.strength / 100 * TOP
    local turned = level
    if ui.itemActive() then
        local delta = ui.mouseDelta()
        turned = turned + (delta.x - delta.y) * 0.05 / s
    end
    if ui.itemHovered() then
        turned = turned + ui.mouseWheel() * 0.5
        if ui.mouseDoubleClicked(ui.MouseButton.Left) then turned = TOP end
        ui.setTooltip(string.format('Track camera audio boost: %.1f (%.0f%%)\n', level, settings.strength)
            .. 'Drag or scroll to turn; double-click for 11.\n'
            .. '0: original audio. 11: compensate for distance towards chase-camera loudness.\n'
            .. 'Accounts for the whole pack; capped at 18 dB. Track cameras only.\n'
            .. 'Raises master volume, including other sounds. Use only one camera audio boost app.')
    end
    if turned ~= level then settings.strength = math.min(100, math.max(0, turned / TOP * 100)) end

    local centre = origin + vec2(KNOB / 2, KNOB / 2) * s
    local box, nudge = vec2(12, 9) * s, vec2(1, 1) * s
    shadow.mult, cream.mult = alpha, alpha
    for i = 0, TOP do
        local dir = direction(-SWEEP / 2 + i / TOP * SWEEP)
        ui.drawLine(centre + dir * ((KNOB_FACE / 2 + 1) * s), centre + dir * ((KNOB_FACE / 2 + 5) * s), cream, 1.5 * s)
        local at = centre + dir * (56 * s)
        ui.dwriteDrawTextClipped(tostring(i), 11 * s, at - box + nudge, at + box + nudge, CENTRE, CENTRE, false, shadow)
        ui.dwriteDrawTextClipped(tostring(i), 11 * s, at - box, at + box, CENTRE, CENTRE, false, cream)
    end
    white.mult = alpha
    local face = vec2(KNOB_FACE / 2, KNOB_FACE / 2) * s
    local turn = 90 - (-SWEEP / 2 + settings.strength / 100 * SWEEP)
    ui.beginRotation()
    ui.drawImage('images/knob-dial.png', centre - face, centre + face, white)
    -- endRotation turns anticlockwise and is offset by 90 degrees.
    ui.endRotation(turn)
    -- The knob's highlights and shading stay put while it turns beneath them.
    ui.drawImage('images/knob-light.png', centre - face, centre + face, white)
    -- The matte black pointer turns above the light, which would otherwise wash it out.
    ui.beginRotation()
    ui.drawImage('images/knob-pointer.png', centre - face, centre + face, white)
    ui.endRotation(turn)
end

local function switch(origin, s, alpha)
    ui.setCursor(origin)
    if ui.invisibleButton('##enabled', SWITCH * s) then settings.enabled = not settings.enabled end
    if ui.itemHovered() then
        ui.setMouseCursor(ui.MouseCursor.Hand)
        ui.setTooltip('Switch off to bypass Track Sound entirely and hear the original audio, e.g. for A/B testing.')
    end
    white.mult = alpha
    ui.drawImage(settings.enabled and 'images/lucas-toggle-up.png' or 'images/lucas-toggle-down.png', origin,
        origin + SWITCH * s, white)
end

local function meter(origin, s, alpha)
    ui.setCursor(origin)
    ui.dummy(METER * s)
    if ui.itemHovered() then
        ui.setTooltip(string.format('Track camera audio boost now: +%.1f dB', 20 * math.log(audio.gain) / math.log(10)))
    end
    white.mult = alpha
    ui.drawImage('images/meter-hd.png', origin, origin + METER * s, white)

    local pivot = origin + PIVOT * s
    local box = vec2(8, 6) * s
    ink.mult = alpha
    local previous
    for half = 0, MOST_DB * 2 do
        local db = half / 2
        local dir = direction(-METER_SWEEP / 2 + db / MOST_DB * METER_SWEEP)
        local arc = pivot + dir * (50 * s)
        if previous then ui.drawLine(previous, arc, ink, 0.8 * s) end
        previous = arc
        if db % 1 == 0 then
            local major = db % 3 == 0
            ui.drawLine(arc, pivot + dir * ((major and 56 or 53) * s), ink, (major and 1.2 or 0.8) * s)
            if db % 6 == 0 then
                local at = pivot + dir * (62 * s)
                ui.dwriteDrawTextClipped(tostring(db), 8 * s, at - box, at + box, CENTRE, CENTRE, false, ink)
            end
        end
    end
    ui.dwriteDrawTextClipped('dB', 10 * s, pivot + vec2(-12, -38) * s, pivot + vec2(12, -26) * s, CENTRE, CENTRE,
        false, ink)

    local dir = direction(-METER_SWEEP / 2 + needle.db / MOST_DB * METER_SWEEP)
    local from, to = pivot + dir * (HUB * s), pivot + dir * (57 * s)
    local drop = vec2(1, 1.5) * s
    faint.mult = 0.3 * alpha
    ui.drawLine(from + drop, to + drop, faint, 1.4 * s)
    red.mult = alpha
    ui.drawLine(from, to, red, 1.4 * s)
end

local function leather(p1, p2, s, alpha)
    local tile = LEATHER * s
    white.mult = alpha
    local y = p1.y
    while y < p2.y do
        local h = math.min(tile, p2.y - y)
        local x = p1.x
        while x < p2.x do
            local w = math.min(tile, p2.x - x)
            ui.drawImage('images/leather.jpg', vec2(x, y), vec2(x + w, y + h), white, vec2(0, 0),
                vec2(w / tile, h / tile))
            x = x + w
        end
        y = y + h
    end
end

function windowMain()
    local fading = ac.windowFading()
    -- Fully faded: draw nothing at all. Hovering the window brings it back regardless.
    if fading >= 0.999 then return end
    drawnAt = now
    local alpha = 1 - fading
    ui.pushStyleVarAlpha(alpha)
    local origin = ui.getCursor()
    local space = ui.availableSpace()
    local s = math.max(0.25, math.min(space.x / LAYOUT.x, space.y / LAYOUT.y))
    leather(origin, origin + space, s, alpha)
    local inner = origin + vec2(MARGIN, MARGIN) * s
    knob(inner, s, alpha)
    switch(inner + vec2(KNOB + GAP, 0) * s, s, alpha)
    meter(inner + vec2(KNOB + GAP + SWITCH.x + GAP, 0) * s, s, alpha)
    ui.popStyleVar()
end
