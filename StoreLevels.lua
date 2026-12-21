-- Addon Name: SilveryxdUI
-- File: StoreLevels.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.

local f = SilveryxdUI:CreatePanel("storelevels", "Store Level-Ups", 155, 46, {
    shown = true, scale = 1.0, snapTo = nil, point = "CENTER", relPoint = "CENTER", x = 0, y = 215
})
f.title:Hide()

local btn = SilveryxdUI:CreateButton(f, nil, nil, "|cffff4444Store Lvls: OFF|r")
btn:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -8)
btn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 8)
btn:RegisterForDrag("LeftButton")
btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")

local isApplying = false

local function IsStoreLevelsEnabled()
    if SilveryxdUIDB and SilveryxdUIDB.storeLevels ~= nil then
        return SilveryxdUIDB.storeLevels and true or false
    end
    if type(AZS_IsStoringLevels) == "function" then
        return AZS_IsStoringLevels() and true or false
    end
    local cb = getglobal("AZSOption_storeLevels")
    if cb and cb.GetChecked then
        return cb:GetChecked() and true or false
    end
    return false
end

local function SyncStoreCheckbox(cb, val)
    if not cb then return end
    local v = val and true or false
    if cb.SetChecked then
        cb:SetChecked(v)
    end
    cb.value = v and "1" or "0"
    cb.oldValue = cb.value
    cb.currValue = cb.value
end

local function SetStoreLevelsEnabled(enable)
    if isApplying then return end
    isApplying = true
    local val = enable and true or false
    if SilveryxdUIDB then
        SilveryxdUIDB.storeLevels = val
    end
    local cb = getglobal("AZSOption_storeLevels")
    if cb then
        SyncStoreCheckbox(cb, val)
        if type(cb.setFunc) == "function" then
            cb.setFunc(cb.value)
        end
    end
    if type(AZS_SetStoringLevels) == "function" then
        AZS_SetStoringLevels(val)
    end
    if type(AZS_ApplyStoreLevels) == "function" then
        AZS_ApplyStoreLevels()
    end
    isApplying = false
end

local function UpdateButtonVisuals()
    if IsStoreLevelsEnabled() then
        btn:SetText("|cff00ff00Store Lvls: ON|r")
    else
        btn:SetText("|cffff4444Store Lvls: OFF|r")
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

local hookedCb, hookedSetFunc, hookedApplyFunc = false, false, false
local function AttachAZSHooks()
    if not hookedCb then
        local cb = getglobal("AZSOption_storeLevels")
        if cb and cb.HookScript then
            isApplying = true
            SyncStoreCheckbox(cb, IsStoreLevelsEnabled())
            isApplying = false
            cb:HookScript("OnClick", function(self)
                if isApplying then return end
                local checked = self:GetChecked() and true or false
                if SilveryxdUIDB then SilveryxdUIDB.storeLevels = checked end
                SyncStoreCheckbox(self, checked)
                if type(AZS_SetStoringLevels) == "function" then
                    isApplying = true
                    AZS_SetStoringLevels(checked)
                    isApplying = false
                end
                UpdateButtonVisuals()
            end)
            cb:HookScript("OnShow", function(self)
                isApplying = true
                SyncStoreCheckbox(self, IsStoreLevelsEnabled())
                isApplying = false
                UpdateButtonVisuals()
            end)
            if type(hooksecurefunc) == "function" then
                hooksecurefunc(cb, "SetChecked", function(self, checked)
                    if isApplying then return end
                    local want = IsStoreLevelsEnabled()
                    local got = checked and true or false
                    if got ~= want then
                        isApplying = true
                        SyncStoreCheckbox(self, want)
                        isApplying = false
                    else
                        SyncStoreCheckbox(self, want)
                    end
                    UpdateButtonVisuals()
                end)
            end
            hookedCb = true
        end
    end
    if not hookedSetFunc and type(hooksecurefunc) == "function" and type(AZS_SetStoringLevels) == "function" then
        hookedSetFunc = true
        hooksecurefunc("AZS_SetStoringLevels", function(val)
            if isApplying then return end
            local v = val and true or false
            if SilveryxdUIDB then SilveryxdUIDB.storeLevels = v end
            local cb = getglobal("AZSOption_storeLevels")
            if cb then
                isApplying = true
                SyncStoreCheckbox(cb, v)
                isApplying = false
            end
            UpdateButtonVisuals()
        end)
    end
    if not hookedApplyFunc and type(hooksecurefunc) == "function" and type(AZS_ApplyStoreLevels) == "function" then
        hookedApplyFunc = true
        hooksecurefunc("AZS_ApplyStoreLevels", UpdateButtonVisuals)
    end
end

local function SyncAtStartup()
    local waited = 0
    local watcher = CreateFrame("Frame")
    watcher:SetScript("OnUpdate", function(self, elapsed)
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

