local f = SilveryxdUI:CreatePanel("storelevels", "Store Level-Ups", 155, 46, {
    shown = true, scale = 1.0, snapTo = nil, point = "CENTER", relPoint = "CENTER", x = 0, y = 215
})
f.title:Hide()

local btn = SilveryxdUI:CreateButton(f, nil, nil, "|cffff4444Store Lvls: OFF|r")
btn:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -8)
btn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 8)
btn:RegisterForDrag("LeftButton")
btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")

local function IsStoreLevelsEnabled()
    if type(AZS_IsStoringLevels) == "function" then
        return AZS_IsStoringLevels() and true or false
    end
    local cb = getglobal("AZSOption_storeLevels")
    if cb and cb.GetChecked then
        return cb:GetChecked() and true or false
    end
    return false
end

local function SetStoreLevelsEnabled(enable)
    local val = enable and true or false
    if SilveryxdUIDB then
        SilveryxdUIDB.storeLevels = val
    end
    if type(AZS_SetStoringLevels) == "function" then
        AZS_SetStoringLevels(val)
    end
    local cb = getglobal("AZSOption_storeLevels")
    if cb and cb.SetChecked then
        cb:SetChecked(val)
    end
    if type(AZS_ApplyStoreLevels) == "function" then
        AZS_ApplyStoreLevels()
    end
end

local function UpdateButtonVisuals()
    local enabled = IsStoreLevelsEnabled()
    local stored = 0
    if type(AZS_GetStoredLevels) == "function" then
        stored = tonumber(AZS_GetStoredLevels()) or 0
    end
    local countTag = (stored > 0) and string.format(" |cffffd100(%d)|r", stored) or ""
    if enabled then
        btn:SetText("|cff00ff00Store Lvls: ON|r" .. countTag)
    else
        btn:SetText("|cffff4444Store Lvls: OFF|r" .. countTag)
    end
end

btn:SetScript("OnDragStart", function()
    local onDrag = f:GetScript("OnDragStart")
    if onDrag then onDrag(f) end
end)

btn:SetScript("OnDragStop", function()
    local onStop = f:GetScript("OnDragStop")
    if onStop then onStop(f) end
end)

btn:SetScript("OnClick", function(self, button)
    if button == "RightButton" then
        if type(AZS_OpenStoredLevels) == "function" then
            AZS_OpenStoredLevels()
        end
    else
        local nextState = not IsStoreLevelsEnabled()
        SetStoreLevelsEnabled(nextState)
        UpdateButtonVisuals()
        SilveryxdUI:Print("Store Level-Ups " .. (nextState and "|cff00ff00Enabled|r" or "|cffff4444Disabled|r"))
    end
end)

btn:HookScript("OnEnter", function(self)
    UpdateButtonVisuals()
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("|cff66ccffSilveryxdUI Store Level-Ups|r")
    GameTooltip:AddLine("Left-Click: Toggle Store Level-Ups ON / OFF", 1, 1, 1)
    if type(AZS_OpenStoredLevels) == "function" then
        GameTooltip:AddLine("Right-Click: Open Stored Level-Ups", 1, 1, 1)
    end
    GameTooltip:AddLine("Drag: Move (when unlocked in /sui)", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end)
btn:HookScript("OnLeave", function() GameTooltip:Hide() end)

local hookedHooks = false
local function AttachAZSHooks()
    if hookedHooks then return end
    local cb = getglobal("AZSOption_storeLevels")
    if cb and cb.HookScript then
        cb:HookScript("OnClick", function(self)
            local checked = self:GetChecked() and true or false
            if type(AZS_SetStoringLevels) == "function" then
                AZS_SetStoringLevels(checked)
            end
            if SilveryxdUIDB then SilveryxdUIDB.storeLevels = checked end
            UpdateButtonVisuals()
        end)
        cb:HookScript("OnShow", function(self)
            if SilveryxdUIDB and SilveryxdUIDB.storeLevels ~= nil then
                self:SetChecked(SilveryxdUIDB.storeLevels)
            end
            UpdateButtonVisuals()
        end)
        local panel = cb:GetParent()
        if panel and panel.HookScript then
            panel:HookScript("OnHide", function()
                if SilveryxdUIDB and SilveryxdUIDB.storeLevels ~= nil then
                    SetStoreLevelsEnabled(SilveryxdUIDB.storeLevels)
                end
                UpdateButtonVisuals()
            end)
        end
        hookedHooks = true
    end
    if type(hooksecurefunc) == "function" then
        if type(AZS_SetStoringLevels) == "function" then
            hooksecurefunc("AZS_SetStoringLevels", UpdateButtonVisuals)
        end
        if type(AZS_ApplyStoreLevels) == "function" then
            hooksecurefunc("AZS_ApplyStoreLevels", UpdateButtonVisuals)
        end
    end
end

local function SyncAtStartup()
    local waited = 0
    f:SetScript("OnUpdate", function(self, elapsed)
        waited = waited + (elapsed or 0.05)
        AttachAZSHooks()
        if waited >= 1.5 then
            if SilveryxdUIDB and SilveryxdUIDB.storeLevels ~= nil then
                SetStoreLevelsEnabled(SilveryxdUIDB.storeLevels)
            end
            UpdateButtonVisuals()
            self:SetScript("OnUpdate", nil)
        end
    end)
end

f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function()
    UpdateButtonVisuals()
    SyncAtStartup()
end)
