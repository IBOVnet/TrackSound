-- trackaudio.lua
-- Standalone version of Broadcasting's pack-aware track camera audio gain.
local M = {}
local CHASE, EXPONENT, MOST = 7, 0.6, 8
local FOLLOW = 12

function M.gain(distances, strength)
    if type(distances) == 'number' then distances = {distances} end
    if not distances or #distances == 0 or not strength or strength <= 0 then return 1 end
    local power = 0
    -- Add sound powers, not distances: a nearby pack needs less boost than a lone distant car.
    for _, d in ipairs(distances) do
        power = power + (math.max(d, CHASE) / CHASE) ^ (-2 * EXPONENT)
    end
    if power >= 1 then return 1 end
    return math.min(MOST, power ^ (-0.5 * math.min(strength, 1)))
end

function M.new()
    local self = {gain = 1}
    local applied, last, hooked = 1, nil, false

    function self:update(now, mode, distances, strength)
        local want = mode == 3 and M.gain(distances, strength) or 1
        local dt = math.max(0, now - (last or now))
        last = now
        local cut = (want == 1) ~= (self.gain == 1)
        self.gain = cut and want or self.gain + (want - self.gain) * math.min(1, dt * FOLLOW)
        if math.abs(self.gain - 1) < 0.005 then self.gain = 1 end
        if math.abs(self.gain - applied) > 0.002 or self.gain == 1 and applied ~= 1 then
            applied = self.gain
            ac.setAudioVolumeMultiplier(applied)
            if not hooked then
                hooked = true
                ac.onRelease(function() ac.setAudioVolumeMultiplier(1) end)
            end
        end
    end

    return self
end

return M
