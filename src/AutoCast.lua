-- AutoCast.luau
-- Validates rod, bait, and water target, then performs a single non-overlapping cast.

local AutoCast = {}
AutoCast.__index = AutoCast

function AutoCast.new(adapter, stateManager, logger, errorHandler)
    local self = setmetatable({}, AutoCast)
    self.adapter = adapter
    self.state = stateManager
    self.logger = logger
    self.errorHandler = errorHandler

    self.activeCast = nil
    self.lastCastTime = 0
    return self
end

function AutoCast:isCastingActive()
    return self.adapter:isActivelyFishing()
end

function AutoCast:execute(tx, ty, baitId, rodId, shouldContinue)
    if self:isCastingActive() then
        return false, "Previous cast still active"
    end

    if not rodId then
        return false, "Fishing rod not equipped"
    end
    if not baitId or self.adapter:getInventoryCount(baitId) <= 0 then
        return false, "Bait unavailable"
    end
    if not self.adapter:waterAt(tx, ty) then
        return false, string.format("Target tile (%d,%d) is not water", tx, ty)
    end

    self.logger:log("CAST", string.format("Casting Started at (%d, %d) with %s", tx, ty, self.adapter:getItemName(baitId)))
    self.state:setActivity(string.format("Casting to (%d, %d)...", tx, ty))

    local okCast, errCast = self.adapter:cast(tx, ty, baitId)
    if not okCast then
        return false, errCast or "Cast call failed"
    end

    local deadline = os.clock() + 3.0
    local confirmed = false
    while os.clock() < deadline do
        if shouldContinue and not shouldContinue() then
            return false, "Cancelled"
        end
        if self.adapter:isActivelyFishing() then
            confirmed = true
            break
        end
        task.wait(0.05)
    end

    if not confirmed then
        return false, "Server did not confirm cast"
    end

    self.lastCastTime = os.clock()
    self.activeCast = {
        x = tx,
        y = ty,
        baitId = baitId,
        rodId = rodId,
        castAt = self.lastCastTime,
    }
    return true, self.activeCast
end

function AutoCast:clear()
    self.activeCast = nil
end

return AutoCast
