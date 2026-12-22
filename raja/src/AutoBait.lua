-- AutoBait.luau
-- Manages bait selection, preference priority, inventory validation, and switching.

local AutoBait = {}
AutoBait.__index = AutoBait

function AutoBait.new(adapter, config, logger, errorHandler)
    local self = setmetatable({}, AutoBait)
    self.adapter = adapter
    self.config = config
    self.logger = logger
    self.errorHandler = errorHandler
    self.lastStatusText = "Unknown"
    self.lastBaitId = nil
    self.lastCount = nil
    self.lastNotification = nil
    return self
end

function AutoBait:getAvailableList()
    return self.adapter:getAllBaits()
end

function AutoBait:_tryCandidate(baitId, waterEnv)
    if type(baitId) ~= "number" or baitId <= 0 then
        return nil, 0, "Invalid bait ID"
    end
    if not self.adapter:isValidBaitId(baitId) then
        return nil, 0, "Unsupported bait ID: " .. tostring(baitId)
    end
    local okCnt, cnt = self.adapter:getInventoryCountSafe(baitId)
    if not okCnt then
        return nil, nil, "Inventory API unavailable"
    end
    local name = self.adapter:getItemName(baitId)
    if cnt <= 0 then
        return nil, 0, name .. " unavailable (0)"
    end
    if waterEnv ~= nil and not self.adapter:baitFits(baitId, waterEnv) then
        return nil, cnt, string.format("%s incompatible with %s water", name, tostring(waterEnv))
    end
    return baitId, cnt, nil
end

function AutoBait:resolveBait(waterEnv)
    if not self.adapter:isInventoryApiAvailable() then
        self.lastBaitId = nil
        self.lastCount = nil
        self.lastStatusText = "Unknown"
        self.lastNotification = "Inventory API unavailable: bait quantity Unknown."
        return nil, nil, "Inventory API unavailable (Bait status Unknown)"
    end

    local primaryId = tonumber(self.config:get("selectedBaitId")) or 0
    local secondaryId = tonumber(self.config:get("secondaryBaitId")) or 0
    local autoBaitEnabled = self.config:get("autoBait") == true
    local autoSelect = self.config:get("autoSelectBait") == true
    local autoSwitch = self.config:get("autoSwitchBait") == true
    local order = self.config:get("preferredBaitOrder") or {}

    if primaryId > 0 then
        local okId, cnt, err = self:_tryCandidate(primaryId, waterEnv)
        if okId then
            self.lastBaitId = okId
            self.lastCount = cnt
            self.lastStatusText = string.format("%s (%d)", self.adapter:getItemName(okId), cnt)
            self.lastNotification = nil
            if autoBaitEnabled then
                self.adapter:selectInventoryItem(okId)
            end
            return okId, cnt, nil
        end

        if not (autoSelect and autoSwitch) then
            self.lastBaitId = primaryId
            self.lastCount = cnt or 0
            self.lastStatusText = string.format("%s (Unavailable)", self.adapter:getItemName(primaryId))
            self.lastNotification = err
            return nil, cnt or 0, err
        end
    elseif not autoSelect then
        self.lastBaitId = nil
        self.lastCount = 0
        self.lastStatusText = "Unavailable (None Selected)"
        self.lastNotification = "No bait selected and Auto Select Bait is OFF."
        return nil, 0, "No bait selected and Auto Select Bait is OFF"
    end

    local candidates = {}
    local seen = {}
    if secondaryId > 0 then
        seen[secondaryId] = true
        table.insert(candidates, secondaryId)
    end
    for _, id in ipairs(order) do
        if type(id) == "number" and id > 0 and not seen[id] and id ~= primaryId then
            seen[id] = true
            table.insert(candidates, id)
        end
    end

    for _, cid in ipairs(candidates) do
        local okId, cnt = self:_tryCandidate(cid, waterEnv)
        if okId then
            local name = self.adapter:getItemName(okId)
            self.lastBaitId = okId
            self.lastCount = cnt
            self.lastStatusText = string.format("%s (%d)", name, cnt)
            if primaryId > 0 and primaryId ~= okId then
                local msg = string.format("Switched bait from %s to %s (%d)", self.adapter:getItemName(primaryId), name, cnt)
                self.lastNotification = msg
                if self.logger then
                    self.logger:log("BAIT", msg)
                end
            else
                self.lastNotification = nil
            end
            if autoBaitEnabled then
                self.adapter:selectInventoryItem(okId)
            end
            return okId, cnt, nil
        end
    end

    self.lastBaitId = primaryId > 0 and primaryId or nil
    self.lastCount = 0
    self.lastStatusText = "Unavailable (0)"
    self.lastNotification = "No configured preferred bait available in inventory."
    return nil, 0, "Configured primary/secondary/preferred baits unavailable"
end

function AutoBait:getSelectionInfo()
    local invOk = self.adapter:isInventoryApiAvailable()
    local selectedId = tonumber(self.config:get("selectedBaitId")) or 0
    local autoSelect = self.config:get("autoSelectBait") == true

    if not invOk then
        local selName = selectedId > 0
            and (self.adapter:isValidBaitId(selectedId) and self.adapter:getItemName(selectedId) or ("Invalid #" .. tostring(selectedId)))
            or (autoSelect and "Auto (Preference Order)" or "None")
        return {
            invAvailable = false,
            selectedId = selectedId,
            selectedName = selName,
            quantityText = "Unknown",
            statusText = "Unknown",
            available = false,
            notification = "Inventory API unavailable: quantity cannot be verified.",
        }
    end

    if selectedId > 0 then
        if not self.adapter:isValidBaitId(selectedId) then
            return {
                invAvailable = true,
                selectedId = selectedId,
                selectedName = "Unsupported #" .. tostring(selectedId),
                quantityText = "0",
                statusText = "Unavailable",
                available = false,
                notification = "Configured bait ID is not supported by Fishing.BAITS.",
            }
        end
        local name = self.adapter:getItemName(selectedId)
        local okCnt, cnt = self.adapter:getInventoryCountSafe(selectedId)
        if not okCnt then
            return {
                invAvailable = false,
                selectedId = selectedId,
                selectedName = name,
                quantityText = "Unknown",
                statusText = "Unknown",
                available = false,
                notification = "Failed to read inventory count.",
            }
        end
        local avail = cnt > 0
        return {
            invAvailable = true,
            selectedId = selectedId,
            selectedName = string.format("%s (#%d)", name, selectedId),
            quantityText = tostring(cnt),
            statusText = avail and "Available" or "Unavailable",
            available = avail,
            notification = (not avail) and (name .. " is out of stock (0).") or self.lastNotification,
        }
    end

    if not autoSelect then
        return {
            invAvailable = true,
            selectedId = 0,
            selectedName = "None Selected",
            quantityText = "0",
            statusText = "Unavailable",
            available = false,
            notification = "Select a bait or enable Auto Select Bait.",
        }
    end

    local secondaryId = tonumber(self.config:get("secondaryBaitId")) or 0
    local order = self.config:get("preferredBaitOrder") or {}
    local candidates = {}
    local seen = {}
    if secondaryId > 0 then
        seen[secondaryId] = true
        table.insert(candidates, secondaryId)
    end
    for _, id in ipairs(order) do
        if type(id) == "number" and id > 0 and not seen[id] then
            seen[id] = true
            table.insert(candidates, id)
        end
    end

    local totalPref = 0
    local firstAvailName, firstAvailId, firstAvailCnt = nil, nil, 0
    for _, id in ipairs(candidates) do
        if self.adapter:isValidBaitId(id) then
            local okCnt, cnt = self.adapter:getInventoryCountSafe(id)
            if okCnt and cnt > 0 then
                totalPref = totalPref + cnt
                if not firstAvailId then
                    firstAvailId = id
                    firstAvailName = self.adapter:getItemName(id)
                    firstAvailCnt = cnt
                end
            end
        end
    end

    if firstAvailId then
        return {
            invAvailable = true,
            selectedId = 0,
            selectedName = string.format("Auto -> %s (#%d)", firstAvailName, firstAvailId),
            quantityText = string.format("%d (Pref Total %d)", firstAvailCnt, totalPref),
            statusText = "Available",
            available = true,
            notification = self.lastNotification,
        }
    end

    return {
        invAvailable = true,
        selectedId = 0,
        selectedName = "Auto (No Pref Available)",
        quantityText = "0",
        statusText = "Unavailable",
        available = false,
        notification = "No bait from Secondary/Preferred Order available.",
    }
end

function AutoBait:getStatusSummary()
    local info = self:getSelectionInfo()
    if not info.invAvailable then
        return "Unknown (No Inventory API)", nil
    end
    if info.available then
        return string.format("%s (%s)", info.selectedName, info.quantityText), tonumber(info.quantityText) or 1
    end
    return string.format("%s (%s)", info.statusText, info.quantityText), 0
end

return AutoBait
