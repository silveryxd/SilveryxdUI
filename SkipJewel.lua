local f = SilveryxdUI:CreatePanel("skipjewel", "Skip Jewel Toggle", 145, 46, {
    shown = true, scale = 1.0, snapTo = nil, point = "CENTER", relPoint = "CENTER", x = 0, y = 115
})
f.title:Hide()

local btn = SilveryxdUI:CreateButton(f, nil, nil, "|cffff4444Skip Jewel: OFF|r")
btn:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -8)
btn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 8)
btn:RegisterForDrag("LeftButton")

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
    local val = enable and true or false
    if SilveryxdUIDB then
        SilveryxdUIDB.skipJewel = val
    end
    local cb = getglobal("AZSOption_autoSkipJewels")
    if cb then
        if cb.SetChecked then cb:SetChecked(val) end
        if cb.SetValue then cb:SetValue(val and "1" or "0") end
        cb.value = val and "1" or "0"
        cb.oldValue = cb.value
    end
    if type(AZS_SendCommand) == "function" then
        AZS_SendCommand("autoskipjewels", val and "on" or "off")
    end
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
            local checked = self:GetChecked() and true or false
            if SilveryxdUIDB then SilveryxdUIDB.skipJewel = checked end
            UpdateButtonVisuals()
        end)
        if InterfaceOptionsFrame and InterfaceOptionsFrame.HookScript then
            InterfaceOptionsFrame:HookScript("OnShow", function()
                if SilveryxdUIDB and SilveryxdUIDB.skipJewel ~= nil then
                    local opt = getglobal("AZSOption_autoSkipJewels")
                    if opt and opt.SetChecked then opt:SetChecked(SilveryxdUIDB.skipJewel) end
                end
                UpdateButtonVisuals()
            end)
            InterfaceOptionsFrame:HookScript("OnHide", function()
                if SilveryxdUIDB and SilveryxdUIDB.skipJewel ~= nil then
                    SetSkipJewelEnabled(SilveryxdUIDB.skipJewel)
                end
                UpdateButtonVisuals()
            end)
        end
        hookedHooks = true
    end
    if type(hooksecurefunc) == "function" and type(AZS_SendCommand) == "function" then
        hooksecurefunc("AZS_SendCommand", function(cmd, arg)
            if cmd == "autoskipjewels" then
                local checked = (arg == "on" or arg == true or arg == 1)
                if SilveryxdUIDB then SilveryxdUIDB.skipJewel = checked end
                local opt = getglobal("AZSOption_autoSkipJewels")
                if opt and opt.SetChecked then opt:SetChecked(checked) end
                UpdateButtonVisuals()
            end
        end)
    end
end

local function SyncAtStartup()
    local waited = 0
    f:SetScript("OnUpdate", function(self, elapsed)
        waited = waited + (elapsed or 0.05)
        AttachAZSHooks()
        if waited >= 1.5 then
            if SilveryxdUIDB and SilveryxdUIDB.skipJewel ~= nil then
                SetSkipJewelEnabled(SilveryxdUIDB.skipJewel)
            end
            UpdateButtonVisuals()
            self:SetScript("OnUpdate", nil)
        end
    end)
end

f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function()
    AttachAZSHooks()
    UpdateButtonVisuals()
    SyncAtStartup()
end)
