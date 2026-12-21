-- Addon Name: SilveryxdUI
-- File: SkipJewel.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.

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
offRunTxt:SetText("Off on new run")
-- Crisp TrueType font for the "Off on new run" label (Segoe UI Semibold). FONT-ONLY, top-level:
-- no new locals are captured by the sync functions below, so no upvalues are added to them.
offRunTxt:SetFont("Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf", 11, "")

local isApplying = false
local userToggledThisZone = false
local pulseStage = 0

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

local function SyncOptionCheckbox(cb, val)
    if not cb then return end
    local v = val and true or false
    if cb.SetChecked then
        cb:SetChecked(v)
    end
    cb.value = v and "1" or "0"
    cb.oldValue = cb.value
    cb.currValue = cb.value
end

local function ClickOptionBox(cb)
    if not cb then return end
    if cb.Click then
        cb:Click()
    else
        local oc = cb:GetScript("OnClick")
        if oc then
            cb:SetChecked(not cb:GetChecked())
            oc(cb, "LeftButton")
        end
    end
end

local function SendServerSkipState(val, keepDBFalse)
    if isApplying then return end
    isApplying = true
    local v = val and true or false
    if SilveryxdUIDB and not keepDBFalse then
        SilveryxdUIDB.skipJewel = v
    end
    local cb = getglobal("AZSOption_autoSkipJewels")
    if cb then
        local cur = cb.GetChecked and (cb:GetChecked() and true or false) or (not v)
        if cur ~= v then
            ClickOptionBox(cb)
        end
        SyncOptionCheckbox(cb, keepDBFalse and false or v)
    end
    if type(AZS_SendCommand) == "function" then
        AZS_SendCommand("autoskipjewels " .. (v and "on" or "off"))
    end
    isApplying = false
end

local function SetSkipJewelEnabled(enable)
    SendServerSkipState(enable, false)
end

local function SetOffEachRunEnabled(enable)
    if isApplying then return end
    isApplying = true
    local val = enable and true or false
    if SilveryxdUIDB then
        SilveryxdUIDB.skipJewelOffEachRun = val
    end
    local offCb = getglobal("AZSOption_autoSkipJewelsOffEachRun")
    if offCb then
        local cur = offCb.GetChecked and (offCb:GetChecked() and true or false) or (not val)
        if cur ~= val then
            ClickOptionBox(offCb)
        end
        SyncOptionCheckbox(offCb, val)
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
    SetOffEachRunEnabled(val)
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
    userToggledThisZone = true
    pulseStage = 0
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

local hookedCb, hookedOffCb, hookedCmd = false, false, false
local function AttachAZSHooks()
    if not hookedCb then
        local cb = getglobal("AZSOption_autoSkipJewels")
        if cb and cb.HookScript then
            isApplying = true
            SyncOptionCheckbox(cb, IsSkipJewelEnabled())
            isApplying = false
            cb:HookScript("OnClick", function(self)
                if isApplying then return end
                userToggledThisZone = true
                pulseStage = 0
                local checked = self:GetChecked() and true or false
                if SilveryxdUIDB then SilveryxdUIDB.skipJewel = checked end
                SyncOptionCheckbox(self, checked)
                UpdateButtonVisuals()
            end)
            if type(hooksecurefunc) == "function" then
                hooksecurefunc(cb, "SetChecked", function(self, checked)
                    if isApplying then return end
                    local want = IsSkipJewelEnabled()
                    local got = checked and true or false
                    if got ~= want then
                        isApplying = true
                        SyncOptionCheckbox(self, want)
                        isApplying = false
                    else
                        SyncOptionCheckbox(self, want)
                    end
                    UpdateButtonVisuals()
                end)
            end
            hookedCb = true
        end
    end
    if not hookedOffCb then
        local offCb = getglobal("AZSOption_autoSkipJewelsOffEachRun")
        if offCb and offCb.HookScript then
            isApplying = true
            SyncOptionCheckbox(offCb, IsOffEachRunEnabled())
            isApplying = false
            offCb:HookScript("OnClick", function(self)
                if isApplying then return end
                local checked = self:GetChecked() and true or false
                if SilveryxdUIDB then SilveryxdUIDB.skipJewelOffEachRun = checked end
                SyncOptionCheckbox(self, checked)
                UpdateButtonVisuals()
            end)
            offCb:HookScript("OnShow", function(self)
                if isApplying then return end
                SetOffEachRunEnabled(IsOffEachRunEnabled())
                UpdateButtonVisuals()
            end)
            if type(hooksecurefunc) == "function" then
                hooksecurefunc(offCb, "SetChecked", function(self, checked)
                    if isApplying then return end
                    local want = IsOffEachRunEnabled()
                    local got = checked and true or false
                    if got ~= want then
                        isApplying = true
                        SyncOptionCheckbox(self, want)
                        isApplying = false
                    else
                        SyncOptionCheckbox(self, want)
                    end
                    UpdateButtonVisuals()
                end)
            end
            hookedOffCb = true
        end
    end
    if not hookedCmd and type(hooksecurefunc) == "function" and type(AZS_SendCommand) == "function" then
        hookedCmd = true
        hooksecurefunc("AZS_SendCommand", function(cmd, arg)
            if isApplying then return end
            -- 0.8.24: AZS_SendCommand takes one full command string ("autoskipjewels on"),
            -- older builds sent (cmd, arg); accept both so the checkbox sync keeps working.
            local checked
            if cmd == "autoskipjewels" then
                checked = (arg == "on" or arg == true or arg == 1 or arg == "1")
            elseif cmd == "autoskipjewels on" then
                checked = true
            elseif cmd == "autoskipjewels off" then
                checked = false
            else
                return
            end
            if SilveryxdUIDB then SilveryxdUIDB.skipJewel = checked end
            local opt = getglobal("AZSOption_autoSkipJewels")
            if opt then
                isApplying = true
                SyncOptionCheckbox(opt, checked)
                isApplying = false
            end
            UpdateButtonVisuals()
        end)
    end
end

local lastSeenRunT = 0
local worldWait = 0
local elapsedSince = 0

local watcher = CreateFrame("Frame")
watcher:SetScript("OnUpdate", function(self, elapsed)
    local dt = elapsed or 0.05
    elapsedSince = elapsedSince + dt
    if elapsedSince < 0.50 then return end
    worldWait = worldWait + elapsedSince
    elapsedSince = 0

    AttachAZSHooks()

    local curRunT = (type(AZS_RUN) == "table" and tonumber(AZS_RUN.t)) or 0
    local runPhase = (type(AZS_RUN) == "table" and tostring(AZS_RUN.ph or "")) or ""

    if not userToggledThisZone then
        if pulseStage == 1 and worldWait >= 1.5 then
            pulseStage = 2
            SetOffEachRunEnabled(IsOffEachRunEnabled())
            SendServerSkipState(true, true)
            UpdateButtonVisuals()
        elseif pulseStage == 2 and worldWait >= 2.2 then
            pulseStage = 0
            SetSkipJewelEnabled(false)
            UpdateButtonVisuals()
        end
    end

    if lastSeenRunT > 5.0 and curRunT < lastSeenRunT - 2.0 then
        userToggledThisZone = false
        if IsOffEachRunEnabled() then
            if SilveryxdUIDB then SilveryxdUIDB.skipJewel = false end
            pulseStage = 1
            worldWait = 1.0
            UpdateButtonVisuals()
        end
    end
    if curRunT > 0 and runPhase ~= "paused" then
        lastSeenRunT = curRunT
    end
end)

watcher:RegisterEvent("ADDON_LOADED")
watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
watcher:SetScript("OnEvent", function(self, ev, name)
    if ev == "ADDON_LOADED" and name ~= "SilveryxdUI" then return end
    if SilveryxdUIDB and SilveryxdUIDB.skipJewelOffEachRun == nil then
        SilveryxdUIDB.skipJewelOffEachRun = true
    end
    lastSeenRunT = 0
    userToggledThisZone = false
    worldWait = 0
    if ev == "PLAYER_ENTERING_WORLD" then
        if IsOffEachRunEnabled() or (SilveryxdUIDB and SilveryxdUIDB.skipJewel == false) then
            if SilveryxdUIDB then SilveryxdUIDB.skipJewel = false end
            pulseStage = 1
        elseif SilveryxdUIDB and SilveryxdUIDB.skipJewel == true then
            pulseStage = 0
            SetSkipJewelEnabled(true)
        end
    end
    AttachAZSHooks()
    UpdateButtonVisuals()
end)





