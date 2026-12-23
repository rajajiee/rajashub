-- AccountManager.luau
-- Identifies the active Roblox account username using verified Players.LocalPlayer API.

local Players = game:GetService("Players")

local AccountManager = {}
AccountManager.__index = AccountManager

function AccountManager.new()
    local self = setmetatable({}, AccountManager)
    self.username = "Unknown"
    self.displayName = "Unknown"
    self.userId = 0
    self:refresh()
    return self
end

function AccountManager:refresh()
    local lp = Players.LocalPlayer
    if lp then
        local name = tostring(lp.Name or "")
        if name ~= "" then
            self.username = name
        end
        self.displayName = tostring(lp.DisplayName or self.username)
        self.userId = tonumber(lp.UserId) or 0
        return true, self.username
    end
    return false, "LocalPlayer unavailable"
end

function AccountManager:getUsername()
    self:refresh()
    return self.username
end

function AccountManager:getSafeKey()
    local raw = self:getUsername()
    local sanitized = raw:gsub("[^%w_%-]", "_")
    if sanitized == "" then
        sanitized = "Unknown"
    end
    return sanitized
end

function AccountManager:getUserId()
    self:refresh()
    return self.userId
end

return AccountManager
