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
    local cb = getglobal("AZSOption_storeLevels")
    if cb and cb.GetChecked then
        return cb:GetChecked() and true or false
    end
    return false
end

local function SetStoreLevelsEnabled(enable)
    local cb = getglobal("AZSOption_storeLevels")
    if cb then
        cb:SetChecked(enable and true or false)
        local onClick = cb:GetScript("OnClick")
        if onClick then onClick(cb) end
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

local elapsedSince = 0
f:SetScript("OnUpdate", function(self, elapsed)
    elapsedSince = elapsedSince + (elapsed or 0.03)
    if elapsedSince < 0.25 then return end
    elapsedSince = 0
    UpdateButtonVisuals()
end)
