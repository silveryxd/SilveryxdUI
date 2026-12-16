local f = SilveryxdUI:CreatePanel("skipjewel", "Skip Jewel Toggle", 145, 64, {
    shown = true, scale = 1.0, snapTo = nil, point = "CENTER", relPoint = "CENTER", x = 0, y = 115
})
f.title:Hide()

local btn = SilveryxdUI:CreateButton(f, nil, nil, "|cffff4444Skip Jewel: OFF|r")
btn:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -8)
btn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -8)
btn:SetHeight(28)
btn:RegisterForDrag("LeftButton")

local offRunCB = CreateFrame("CheckButton", "SilveryxdUISkipJewelOffRunCB", f, "UICheckButtonTemplate")
offRunCB:SetWidth(18)
offRunCB:SetHeight(18)
offRunCB:SetPoint("TOPLEFT", btn, "BOTTOMLEFT", 0, -2)
local offRunTxt = getglobal(offRunCB:GetName() .. "Text")
offRunTxt:SetFontObject("GameFontHighlightSmall")
offRunTxt:SetText("Off Each Run")

local isApplying = false

local function IsOffEachRunEnabled()
    if SilveryxdUIDB and SilveryxdUIDB.skipJewelOffEachRun ~= nil then
        return SilveryxdUIDB.skipJewelOffEachRun and true or false
    end
    local offCb = getglobal("AZSOption_autoSkipJewelsOffEachRun")
    if offCb and offCb.GetChecked then
        return offCb:GetChecked() and true or false
    end
    return true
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
        if cb.SetChecked then
            cb:SetChecked(val)
        end
        local origOnClick = cb:GetScript("OnClick")
        if origOnClick then
            origOnClick(cb)
        end
    end
    if type(AZS_SendCommand) == "function" then
        AZS_SendCommand("autoskipjewels", val and "on" or "off")
    end
    isApplying = false
end

local function UpdateButtonVisuals()
    offRunCB:SetChecked(IsOffEachRunEnabled())
    if IsSkipJewelEnabled() then
        btn:SetText("|cff00ff00Skip Jewel: ON|r")
    else
        btn:SetText("|cffff4444Skip Jewel: OFF|r")
    end
end

offRunCB:SetScript("OnClick", function(self)
    local val = self:GetChecked() and true or false
    if SilveryxdUIDB then
        SilveryxdUIDB.skipJewelOffEachRun = val
    end
    local offCb = getglobal("AZSOption_autoSkipJewelsOffEachRun")
    if offCb then
        if offCb.SetChecked then offCb:SetChecked(val) end
        local oc = offCb:GetScript("OnClick")
        if oc then oc(offCb) end
    end
    UpdateButtonVisuals()
end)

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
    local offCb = getglobal("AZSOption_autoSkipJewelsOffEachRun")
    if offCb and offCb.HookScript then
        offCb:HookScript("OnClick", function(self)
            local checked = self:GetChecked() and true or false
            if SilveryxdUIDB then SilveryxdUIDB.skipJewelOffEachRun = checked end
            UpdateButtonVisuals()
        end)
        offCb:HookScript("OnShow", function(self)
            if SilveryxdUIDB and SilveryxdUIDB.skipJewelOffEachRun ~= nil then
                self:SetChecked(SilveryxdUIDB.skipJewelOffEachRun)
            end
            UpdateButtonVisuals()
        end)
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
local worldWait = 0
local elapsedSince = 0

f:SetScript("OnUpdate", function(self, elapsed)
    local dt = elapsed or 0.05
    elapsedSince = elapsedSince + dt
    if elapsedSince < 0.50 then return end
    worldWait = worldWait + elapsedSince
    elapsedSince = 0

    AttachAZSHooks()

    local curRunT = (type(AZS_RUN) == "table" and tonumber(AZS_RUN.t)) or 0
    local runPhase = (type(AZS_RUN) == "table" and tostring(AZS_RUN.ph or "")) or ""

    if not startupSynced and worldWait >= 2.0 then
        startupSynced = true
        if SilveryxdUIDB and SilveryxdUIDB.skipJewelOffEachRun == nil then
            SilveryxdUIDB.skipJewelOffEachRun = true
        end
        if IsOffEachRunEnabled() then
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

f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function(self, ev, name)
    if ev == "ADDON_LOADED" and name ~= "SilveryxdUI" then return end
    startupSynced = false
    wasInRun = false
    worldWait = 0
    AttachAZSHooks()
    UpdateButtonVisuals()
end)

