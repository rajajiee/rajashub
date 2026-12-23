-- StateManager.luau
-- Validated 15-state Smart Fishing State Machine with transition logging and timeouts.

local StateManager = {}
StateManager.__index = StateManager

StateManager.STATES = {
    IDLE = "IDLE",
    INITIALIZING = "INITIALIZING",
    CHECK_EQUIPMENT = "CHECK_EQUIPMENT",
    CHECK_BAIT = "CHECK_BAIT",
    CASTING = "CASTING",
    WAITING_FOR_BITE = "WAITING_FOR_BITE",
    BITE_DETECTED = "BITE_DETECTED",
    HOOKING = "HOOKING",
    REELING = "REELING",
    CHECK_RESULT = "CHECK_RESULT",
    RESETTING = "RESETTING",
    PAUSED = "PAUSED",
    RECONNECTING = "RECONNECTING",
    ERROR = "ERROR",
    STOPPED = "STOPPED",
}

local S = StateManager.STATES

StateManager.VALID_TRANSITIONS = {
    [S.IDLE] = {
        [S.INITIALIZING] = true,
        [S.STOPPED] = true,
        [S.ERROR] = true,
    },
    [S.INITIALIZING] = {
        [S.CHECK_EQUIPMENT] = true,
        [S.RECONNECTING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
        [S.IDLE] = true,
    },
    [S.CHECK_EQUIPMENT] = {
        [S.CHECK_BAIT] = true,
        [S.RECONNECTING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.CHECK_BAIT] = {
        [S.CASTING] = true,
        [S.RECONNECTING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.CASTING] = {
        [S.WAITING_FOR_BITE] = true,
        [S.RESETTING] = true,
        [S.RECONNECTING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.WAITING_FOR_BITE] = {
        [S.BITE_DETECTED] = true,
        [S.RESETTING] = true,
        [S.RECONNECTING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.BITE_DETECTED] = {
        [S.HOOKING] = true,
        [S.RESETTING] = true,
        [S.RECONNECTING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.HOOKING] = {
        [S.REELING] = true,
        [S.RESETTING] = true,
        [S.RECONNECTING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.REELING] = {
        [S.CHECK_RESULT] = true,
        [S.RESETTING] = true,
        [S.RECONNECTING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.CHECK_RESULT] = {
        [S.RESETTING] = true,
        [S.RECONNECTING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.RESETTING] = {
        [S.CHECK_EQUIPMENT] = true,
        [S.RECONNECTING] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
        [S.IDLE] = true,
    },
    [S.PAUSED] = {
        [S.CHECK_EQUIPMENT] = true,
        [S.INITIALIZING] = true,
        [S.RECONNECTING] = true,
        [S.STOPPED] = true,
        [S.IDLE] = true,
        [S.ERROR] = true,
    },
    [S.RECONNECTING] = {
        [S.INITIALIZING] = true,
        [S.CHECK_EQUIPMENT] = true,
        [S.PAUSED] = true,
        [S.ERROR] = true,
        [S.STOPPED] = true,
    },
    [S.ERROR] = {
        [S.RESETTING] = true,
        [S.INITIALIZING] = true,
        [S.RECONNECTING] = true,
        [S.PAUSED] = true,
        [S.STOPPED] = true,
        [S.IDLE] = true,
    },
    [S.STOPPED] = {
        [S.IDLE] = true,
        [S.INITIALIZING] = true,
    },
}

function StateManager.new(logger, errorHandler)
    local self = setmetatable({}, StateManager)
    self.logger = logger
    self.errorHandler = errorHandler
    self.current = S.IDLE
    self.previous = nil
    self.enteredAt = os.clock()
    self.activity = "Idle"
    self.history = {}
    self._listeners = {}
    return self
end

function StateManager:getState()
    return self.current
end

function StateManager:getActivity()
    return self.activity
end

function StateManager:setActivity(text)
    self.activity = tostring(text or "")
    self:_emit()
end

function StateManager:elapsedInState()
    return os.clock() - self.enteredAt
end

function StateManager:canTransition(nextState)
    if nextState == self.current then
        return true
    end
    local allowed = StateManager.VALID_TRANSITIONS[self.current]
    return allowed ~= nil and allowed[nextState] == true
end

function StateManager:transition(nextState, activityText, force)
    if not StateManager.STATES[nextState] then
        if self.errorHandler then
            self.errorHandler:report(
                self.errorHandler.CODES.UNEXPECTED_STATE_TRANSITION,
                "Unknown state: " .. tostring(nextState)
            )
        end
        return false
    end

    if nextState == self.current then
        if activityText then
            self.activity = tostring(activityText)
            self:_emit()
        end
        return true
    end

    if not force and not self:canTransition(nextState) then
        if self.errorHandler then
            self.errorHandler:report(
                self.errorHandler.CODES.UNEXPECTED_STATE_TRANSITION,
                tostring(self.current) .. " -> " .. tostring(nextState)
            )
        end
        return false
    end

    self.previous = self.current
    self.current = nextState
    self.enteredAt = os.clock()
    if activityText ~= nil then
        self.activity = tostring(activityText)
    else
        self.activity = nextState
    end

    table.insert(self.history, {
        from = self.previous,
        to = self.current,
        at = self.enteredAt,
        activity = self.activity,
    })
    if #self.history > 100 then
        table.remove(self.history, 1)
    end

    if self.logger then
        self.logger:log("STATE", string.format("%s -> %s (%s)", self.previous, self.current, self.activity))
    end
    self:_emit()
    return true
end

function StateManager:subscribe(cb)
    if type(cb) == "function" then
        table.insert(self._listeners, cb)
    end
end

function StateManager:_emit()
    for _, cb in ipairs(self._listeners) do
        pcall(cb, self.current, self.activity, self.previous)
    end
end

return StateManager
