local f = SilveryxdUI:CreatePanel("skipjewel", "Skip Jewel Toggle", 145, 46, {
    shown = true, scale = 1.0, snapTo = nil, point = "CENTER", relPoint = "CENTER", x = 0, y = 115
})
f.title:Hide()

local btn = SilveryxdUI:CreateButton(f, nil, nil, "|cffff4444Skip Jewel: OFF|r")
btn:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -8)
btn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 8)
btn:RegisterForDrag("LeftButton")

local isApplying = false

local function IsOffEachRunEnabled()
    local offCb = getglobal("AZSOption_autoSkipJewelsOffEachRun")
    if offCb and offCb.GetChecked then
        return offCb:GetChecked() and true or false
    end
    return false
end

local function IsSkipJewelEnabled()
    if SilveryxdUIDB and SilveryxdUIDB.skipJewel ~= nil then
        return SilveryxdUIDB.skipJewel and true or false
    end
    local cb = getglobal("AZSOption_autoSkipJewels")
    if cb and cb.GetChecked then
        return cb:GetChecked() and true or false
    end
    return false
end

local function SetSkipJewelEnabled(enable)
    if isApplying then return end
    isApplying = true
    local val = enable and true or false
    if SilveryxdUIDB then
        SilveryxdUIDB.skipJewel = val
    end
    local cb = getglobal("AZSOption_autoSkipJewels")
    if cb then
        if cb.SetChecked then cb:SetChecked(val) end
        local origOnClick = cb:GetScript("OnClick")
        if origOnClick then
            origOnClick(cb)
        elseif type(AZS_SendCommand) == "function" then
            AZS_SendCommand("autoskipjewels", val and "on" or "off")
        end
    elseif type(AZS_SendCommand) == "function" then
        AZS_SendCommand("autoskipjewels", val and "on" or "off")
    end
    isApplying = false
end

local function UpdateButtonVisuals()
    if IsSkipJewelEnabled() then
        btn:SetText("|cff00ff00Skip Jewel: ON|r")
    else
        btn:SetText("|cffff4444Skip Jewel: OFF|r")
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

btn:SetScript("OnClick", function()
    local nextState = not IsSkipJewelEnabled()
    SetSkipJewelEnabled(nextState)
    UpdateButtonVisuals()
    SilveryxdUI:Print("Auto-Skip Jewels " .. (nextState and "|cff00ff00Enabled|r" or "|cffff4444Disabled|r"))
end)

btn:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("|cff66ccffSilveryxdUI Auto-Skip Jewels|r")
    GameTooltip:AddLine("Click: Toggle Auto-Skip Jewels ON / OFF", 1, 1, 1)
    if IsOffEachRunEnabled() then
        GameTooltip:AddLine("|cffffd100Note: 'Turn Auto-Skip Off Each Run' is active|r", 1, 0.82, 0)
    end
    GameTooltip:AddLine("Drag: Move (when unlocked in /sui)", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end)
btn:HookScript("OnLeave", function() GameTooltip:Hide() end)

local hookedHooks = false
local function AttachAZSHooks()
    if hookedHooks then return end
    local cb = getglobal("AZSOption_autoSkipJewels")
    if cb and cb.HookScript then
        cb:HookScript("OnClick", function(self)
            if isApplying then return end
            local checked = self:GetChecked() and true or false
            if SilveryxdUIDB then SilveryxdUIDB.skipJewel = checked end
            UpdateButtonVisuals()
        end)
        if type(hooksecurefunc) == "function" then
            hooksecurefunc(cb, "SetChecked", function(self, checked)
                if isApplying then return end
                local want = (SilveryxdUIDB and SilveryxdUIDB.skipJewel ~= nil) and (SilveryxdUIDB.skipJewel and true or false) or false
                local got = checked and true or false
                if got ~= want then
                    isApplying = true
                    self:SetChecked(want)
                    isApplying = false
                end
                UpdateButtonVisuals()
            end)
        end
        hookedHooks = true
    end
    if type(hooksecurefunc) == "function" and type(AZS_SendCommand) == "function" then
        hooksecurefunc("AZS_SendCommand", function(cmd, arg)
            if isApplying then return end
            if cmd == "autoskipjewels" then
                local checked = (arg == "on" or arg == true or arg == 1)
                if SilveryxdUIDB then SilveryxdUIDB.skipJewel = checked end
                local opt = getglobal("AZSOption_autoSkipJewels")
                if opt and opt.SetChecked then
                    isApplying = true
                    opt:SetChecked(checked)
                    isApplying = false
                end
                UpdateButtonVisuals()
            end
        end)
    end
end

local wasInRun = false
local startupSynced = false
local elapsedSince = 0

f:SetScript("OnUpdate", function(self, elapsed)
    elapsedSince = elapsedSince + (elapsed or 0.05)
    if elapsedSince < 0.50 then return end
    elapsedSince = 0

    AttachAZSHooks()

    local cb = getglobal("AZSOption_autoSkipJewels")
    if not cb then return end

    local curRunT = (type(AZS_RUN) == "table" and tonumber(AZS_RUN.t)) or 0
    local runPhase = (type(AZS_RUN) == "table" and tostring(AZS_RUN.ph or "")) or ""

    if not startupSynced then
        startupSynced = true
        if IsOffEachRunEnabled() and curRunT <= 3.0 then
            SetSkipJewelEnabled(false)
        elseif SilveryxdUIDB and SilveryxdUIDB.skipJewel ~= nil then
            SetSkipJewelEnabled(SilveryxdUIDB.skipJewel)
        end
        UpdateButtonVisuals()
    end

    if curRunT > 5.0 and runPhase == "playing" then
        wasInRun = true
    elseif wasInRun and (curRunT <= 2.0 or runPhase ~= "playing") then
        wasInRun = false
        if IsOffEachRunEnabled() then
            SetSkipJewelEnabled(false)
            UpdateButtonVisuals()
        end
    end
end)

f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function()
    startupSynced = false
    AttachAZSHooks()
    UpdateButtonVisuals()
end)

