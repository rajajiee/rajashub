-- AutoReel.luau
-- Executes single-shot reel upon bite confirmation, handles optional SecretFight UI.

local AutoReel = {}
AutoReel.__index = AutoReel

function AutoReel.new(adapter, config, logger, errorHandler)
    local self = setmetatable({}, AutoReel)
    self.adapter = adapter
    self.config = config
    self.logger = logger
    self.errorHandler = errorHandler

    self._reeledCycle = -1
    self._lastCatchMsg = nil
    self._lastCatchKind = nil
    self._unsubCatch = nil
    return self
end

function AutoReel:bindEvents()
    self:unbindEvents()
    self._unsubCatch = self.adapter:on("CatchMessage", function(channel, msg)
        if msg == "" then return end
        local lower = string.lower(msg)
        if string.find(lower, "fishing", 1, true)
            or string.find(lower, "caught", 1, true)
            or string.find(lower, "broke free", 1, true)
            or string.find(lower, "nothing", 1, true)
            or string.find(lower, "got away", 1, true)
            or string.find(lower, "missed", 1, true)
            or string.find(lower, "lost", 1, true)
            or string.find(lower, "secret", 1, true) then
            self._lastCatchMsg = msg
            self._lastCatchKind = channel
        end
    end)
end

function AutoReel:unbindEvents()
    if self._unsubCatch then
        pcall(self._unsubCatch)
        self._unsubCatch = nil
    end
end

function AutoReel:_releaseInput()
    if type(mouse1release) == "function" then
        pcall(mouse1release)
    end
    pcall(function()
        local vim = game:GetService("VirtualInputManager")
        vim:SendMouseButtonEvent(0, 0, 0, false, game, 0)
    end)
end

function AutoReel:_holdInput(holding)
    if type(mouse1press) == "function" and type(mouse1release) == "function" then
        if holding then
            pcall(mouse1press)
        else
            pcall(mouse1release)
        end
        return true
    end
    local ok = pcall(function()
        local vim = game:GetService("VirtualInputManager")
        vim:SendMouseButtonEvent(0, 0, 0, holding, game, 0)
    end)
    return ok
end

function AutoReel:_handleSecretFight(fightGui, shouldContinue)
    self.logger:log("REEL", "Secret Fish Fight detected; tracking minigame")
    local holding = false
    local deadline = os.clock() + 40

    while os.clock() < deadline do
        if shouldContinue and not shouldContinue() then
            break
        end
        if not fightGui or not fightGui.Parent then
            break
        end

        if self.config:get("autoSecretFight") == true then
            local track = fightGui:FindFirstChild("Track", true)
            local zone = track and track:FindFirstChild("Zone")
            local monster = track and track:FindFirstChild("Monster")
            if zone and monster then
                local zoneCenter = zone.Position.X.Offset + (zone.Size.X.Offset * 0.5)
                local monsterX = monster.Position.X.Offset
                local wantHold = monsterX > (zoneCenter - 10)
                if wantHold ~= holding then
                    holding = wantHold
                    self:_holdInput(holding)
                end
            end
        end

        task.wait(0.03)
    end

    if holding then
        self:_releaseInput()
    end
end

function AutoReel:execute(cycleId, castAt, shouldContinue)
    if self._reeledCycle == cycleId then
        return false, false, "Duplicate reel prevented"
    end
    self._reeledCycle = cycleId
    self._lastCatchMsg = nil
    self._lastCatchKind = nil

    local sinceCast = os.clock() - (castAt or 0)
    if sinceCast < 0.36 then
        task.wait(0.36 - sinceCast)
    end

    local reelDelayMs = tonumber(self.config:get("reelDelayMs")) or 0
    if reelDelayMs > 0 then
        task.wait(reelDelayMs / 1000)
    end

    if shouldContinue and not shouldContinue() then
        return false, false, "Cancelled"
    end

    self.logger:log("REEL", "Reeling Started")
    local okReel, errReel = self.adapter:reel()
    if not okReel then
        return false, false, errReel or "Reel call failed"
    end

    local deadline = os.clock() + 10.0
    while os.clock() < deadline do
        if shouldContinue and not shouldContinue() then
            return false, false, "Cancelled"
        end
        local fightGui = self.adapter:getSecretFightGui()
        if fightGui then
            self:_handleSecretFight(fightGui, shouldContinue)
            task.wait(0.3)
        end
        if not self.adapter:isActivelyFishing() and not self.adapter:getSecretFightGui() then
            break
        end
        task.wait(0.05)
    end

    if not self._lastCatchMsg then
        task.wait(0.15)
    end

    if self.adapter:isActivelyFishing() then
        return false, false, "Reel timed out while cast remained active"
    end

    local msg = self._lastCatchMsg or "Fishing cycle finished"
    local cleanMsg = msg:gsub("``", ""):gsub("`.", "")
    local lower = string.lower(cleanMsg)

    local failed = (self._lastCatchKind == "bubble" and not string.find(lower, "caught", 1, true))
        or string.find(lower, "broke free", 1, true) ~= nil
        or string.find(lower, "nothing", 1, true) ~= nil
        or string.find(lower, "got away", 1, true) ~= nil
        or string.find(lower, "missed", 1, true) ~= nil
        or string.find(lower, "couldn't reach", 1, true) ~= nil
        or string.find(lower, "lost your bait", 1, true) ~= nil

    return true, not failed, cleanMsg
end

return AutoReel
