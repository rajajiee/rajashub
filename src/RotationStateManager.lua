-- RotationStateManager.luau
-- Validated Rotation State Machine (HARVEST, PNB, PLANT + lifecycle states).

local RotationStateManager = {}
RotationStateManager.__index = RotationStateManager

RotationStateManager.STATES = {
    IDLE = "IDLE",
    INITIALIZING = "INITIALIZING",
    HARVEST = "HARVEST",
    PNB = "PNB",
    PLANT = "PLANT",
    WAITING = "WAITING",
    PAUSED = "PAUSED",
    ERROR = "ERROR",
    STOPPED = "STOPPED",
}

local S = RotationStateManager.STATES

RotationStateManager.VALID_TRANSITIONS = {
    [S.IDLE] = {
        [S.INITIALIZING] = true,
        [S.HARVEST] = true,
        [S.PNB] = true,
        [S.PLANT] = true,
        [S.WAITING] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.INITIALIZING] = {
        [S.HARVEST] = true,
        [S.PNB] = true,
        [S.PLANT] = true,
        [S.WAITING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
        [S.IDLE] = true,
    },
    [S.HARVEST] = {
        [S.PNB] = true,
        [S.PLANT] = true,
        [S.WAITING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.PNB] = {
        [S.PLANT] = true,
        [S.HARVEST] = true,
        [S.WAITING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.PLANT] = {
        [S.HARVEST] = true,
        [S.PNB] = true,
        [S.WAITING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.WAITING] = {
        [S.HARVEST] = true,
        [S.PNB] = true,
        [S.PLANT] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.PAUSED] = {
        [S.INITIALIZING] = true,
        [S.HARVEST] = true,
        [S.PNB] = true,
        [S.PLANT] = true,
        [S.WAITING] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
        [S.IDLE] = true,
    },
    [S.ERROR] = {
        [S.INITIALIZING] = true,
        [S.HARVEST] = true,
        [S.PNB] = true,
        [S.PLANT] = true,
        [S.WAITING] = true,
        [S.PAUSED] = true,
        [S.STOPPED] = true,
        [S.IDLE] = true,
    },
    [S.STOPPED] = {
        [S.IDLE] = true,
        [S.INITIALIZING] = true,
        [S.HARVEST] = true,
        [S.PNB] = true,
        [S.PLANT] = true,
        [S.WAITING] = true,
    },
}

function RotationStateManager.new(logger, errorHandler)
    local self = setmetatable({}, RotationStateManager)
    self.logger = logger
    self.errorHandler = errorHandler
    self.current = S.IDLE
    self.previous = nil
    self.lastOperationalState = nil
    self.activity = "Idle"
    self.enteredAt = os.clock()
    self._listeners = {}
    return self
end

function RotationStateManager:getState()
    return self.current
end

function RotationStateManager:getActivity()
    return self.activity
end

function RotationStateManager:setActivity(text)
    self.activity = tostring(text or "")
    self:_emit()
end

function RotationStateManager:canTransition(nextState)
    if nextState == self.current then
        return true
    end
    local allowed = RotationStateManager.VALID_TRANSITIONS[self.current]
    return allowed ~= nil and allowed[nextState] == true
end

function RotationStateManager:transition(nextState, activityText, force)
    if not RotationStateManager.STATES[nextState] then
        if self.errorHandler then
            self.errorHandler:report(
                self.errorHandler.CODES.UNEXPECTED_STATE_TRANSITION,
                "Unknown rotation state: " .. tostring(nextState),
                { suppressLog = true }
            )
        end
        return false
    end

    if nextState == self.current then
        if activityText ~= nil then
            self.activity = tostring(activityText)
            self:_emit()
        end
        return true
    end

    if not force and not self:canTransition(nextState) then
        if self.errorHandler then
            self.errorHandler:report(
                self.errorHandler.CODES.UNEXPECTED_STATE_TRANSITION,
                "Rotation " .. tostring(self.current) .. " -> " .. tostring(nextState),
                { suppressLog = true }
            )
        end
        return false
    end

    self.previous = self.current
    self.current = nextState
    self.enteredAt = os.clock()
    if nextState == S.HARVEST or nextState == S.PNB or nextState == S.PLANT then
        self.lastOperationalState = nextState
    end
    self.activity = activityText ~= nil and tostring(activityText) or nextState

    if self.logger then
        self.logger:log("STATE", string.format("STATE CHANGED: %s -> %s (%s)", tostring(self.previous), tostring(self.current), self.activity))
    end
    self:_emit()
    return true
end

function RotationStateManager:subscribe(cb)
    if type(cb) == "function" then
        table.insert(self._listeners, cb)
    end
    return function()
        for i, fn in ipairs(self._listeners) do
            if fn == cb then
                table.remove(self._listeners, i)
                break
            end
        end
    end
end

function RotationStateManager:_emit()
    for _, cb in ipairs(self._listeners) do
        pcall(cb, self.current, self.activity, self.previous)
    end
end

return RotationStateManager
