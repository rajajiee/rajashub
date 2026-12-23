-- AutoHook.luau
-- Event-driven bite detector using Growblox's real FishState / FishCast events.

local AutoHook = {}
AutoHook.__index = AutoHook

function AutoHook.new(adapter, logger, errorHandler)
    local self = setmetatable({}, AutoHook)
    self.adapter = adapter
    self.logger = logger
    self.errorHandler = errorHandler

    self.statusText = "Idle"
    self._cycleId = 0
    self._listening = false
    self._targetX = nil
    self._targetY = nil
    self._biteDetected = false
    self._biteProcessed = false
    self._castEnded = false
    self._biteAt = 0
    self._unsubs = {}
    return self
end

function AutoHook:bindEvents()
    self:unbindEvents()
    local localUserId = self.adapter:getLocalUserId()

    table.insert(self._unsubs, self.adapter:on("FishState", function(x, y, state)
        if not self._listening then return end
        if x ~= self._targetX or y ~= self._targetY then return end

        if state == 1 then
            if not self._biteDetected and not self._biteProcessed then
                self._biteDetected = true
                self._biteAt = os.clock()
                self.statusText = "BITE DETECTED"
                self.logger:log("BITE", string.format("Bite Detected at (%d, %d) [FishState=1]", x, y))
            end
        else
            self._castEnded = true
        end
    end))

    table.insert(self._unsubs, self.adapter:on("FishCast", function(userId, x, y, state)
        if not self._listening then return end
        if userId ~= localUserId then return end
        if x ~= self._targetX or y ~= self._targetY then return end

        if state == 1 then
            if not self._biteDetected and not self._biteProcessed then
                self._biteDetected = true
                self._biteAt = os.clock()
                self.statusText = "BITE DETECTED"
                self.logger:log("BITE", string.format("Bite Detected at (%d, %d) [FishCast=1]", x, y))
            end
        elseif state == 2 then
            self._castEnded = true
        end
    end))
end

function AutoHook:unbindEvents()
    for _, unsub in ipairs(self._unsubs) do
        pcall(unsub)
    end
    table.clear(self._unsubs)
    self._listening = false
end

function AutoHook:waitForBite(cycleId, tx, ty, timeoutSec, shouldContinue)
    self._cycleId = cycleId
    self._targetX = tx
    self._targetY = ty
    self._biteDetected = false
    self._biteProcessed = false
    self._castEnded = false
    self._biteAt = 0
    self._listening = true
    self.statusText = "Listening (FishState)"

    local deadline = os.clock() + (timeoutSec or 20)
    while os.clock() < deadline do
        if shouldContinue and not shouldContinue() then
            self._listening = false
            self.statusText = "Cancelled"
            return false, "Cancelled"
        end

        if self._biteDetected then
            self._listening = false
            return true, "BITE_DETECTED"
        end

        if self._castEnded or not self.adapter:isActivelyFishing() then
            self._listening = false
            self.statusText = "Cast Ended"
            return false, "Cast ended before bite"
        end

        task.wait(0.03)
    end

    self._listening = false
    self.statusText = "Timeout"
    return false, "Timeout"
end

function AutoHook:consumeBite(cycleId)
    if self._cycleId ~= cycleId or not self._biteDetected or self._biteProcessed then
        return false
    end
    self._biteProcessed = true
    self.statusText = "Hooked"
    return true
end

function AutoHook:resetStatus(text)
    self._listening = false
    self._biteDetected = false
    self._biteProcessed = false
    self._castEnded = false
    self.statusText = text or "Idle"
end

return AutoHook
