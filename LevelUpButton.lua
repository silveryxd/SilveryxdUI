-- Addon Name: SilveryxdUI
-- File: LevelUpButton.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.

local f = SilveryxdUI:CreatePanel("levelupbtn", "Level-Up Button", 165, 46, {
    shown = true, scale = 1.0, snapTo = nil, point = "CENTER", relPoint = "CENTER", x = 0, y = 115
})
f.title:Hide()

local btn = CreateFrame("Button", "SilveryxdUI_LevelUpActionBtn", f)
btn:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -8)
btn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 8)
btn:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false, edgeSize = 8,
    insets = { left = 2, right = 2, top = 2, bottom = 2 }
})
btn:RegisterForDrag("LeftButton")
btn:RegisterForClicks("LeftButtonUp")

-- Crisp TrueType font for the Level-Up label (Segoe UI Semibold).
-- NOTE: only the FONT is set here. The label's shadow is dynamic (ApplyButtonColor below
-- picks (0,0) on light bg / (1,-1) on dark bg based on luminance), so we do NOT override it.
local LVL_FONT = "Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf"
local function ApplyLvlFont(fs, size)
    if not fs then return end
    fs:SetFont(LVL_FONT, size or 12, "")
end

local lbl = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
lbl:SetPoint("CENTER", btn, "CENTER", 0, 0)
lbl:SetText("Level-Up (0)")
ApplyLvlFont(lbl, 12)
btn.label = lbl

local function GetOpenLevelsKeybind()
    if type(GetBindingKey) == "function" then
        local k1, k2 = GetBindingKey("AZS_OPENLEVELS")
        local key = k1 or k2
        if key and key ~= "" then
            return key
        end
    end
    return nil
end

local function ApplyButtonColor(isHover)
    local c = (SilveryxdUIDB and SilveryxdUIDB.levelUpBtn and SilveryxdUIDB.levelUpBtn.color) or { 0.95, 0.72, 0.10 }
    local r, g, b = c[1] or 0.95, c[2] or 0.72, c[3] or 0.10
    -- /sui row controls for this panel (independent, like every other
    -- panel row):
    --  * Border checkbox = the edge LINES only: the container's outer
    --    line + the button's own line. The dark background stays.
    --  * BG opacity = the dark background (the ring behind the button)
    --    alpha, whether or not the border lines are on.
    --  * The gold fill itself is ALWAYS solid 100% (2026-12-20: an
    --    opacity tied to the gold tinted it over the zone background —
    --    user rejected).
    local pCfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.levelupbtn
    local borderOn = true
    if pCfg then borderOn = (pCfg.border ~= false) end
    local bgA = (pCfg and tonumber(pCfg.opacity)) or (SilveryxdUIDB and SilveryxdUIDB.bgAlpha) or 0.85
    if isHover then
        btn:SetBackdropColor(math.min(1, r * 1.15 + 0.08), math.min(1, g * 1.15 + 0.08), math.min(1, b * 1.15 + 0.08), 1.0)
    else
        btn:SetBackdropColor(r, g, b, 1.0)
    end
    f:SetBackdropColor(0.05, 0.05, 0.08, bgA)
    if borderOn then
        if isHover then
            btn:SetBackdropBorderColor(1.0, 0.95, 0.65, 1.0)
        else
            btn:SetBackdropBorderColor(math.min(1, r * 1.2 + 0.15), math.min(1, g * 1.2 + 0.15), math.min(1, b * 1.2 + 0.15), 1.0)
        end
        f:SetBackdropBorderColor(1, 1, 1, 1)
    else
        btn:SetBackdropBorderColor(0, 0, 0, 0)
        f:SetBackdropBorderColor(0, 0, 0, 0)
    end
    local lum = (0.299 * r) + (0.587 * g) + (0.114 * b)
    if lum > 0.62 then
        lbl:SetTextColor(0.06, 0.06, 0.08)
        lbl:SetShadowOffset(0, 0)
    else
        lbl:SetTextColor(1.0, 1.0, 1.0)
        lbl:SetShadowOffset(1, -1)
    end
end

function SilveryxdUI:RefreshLevelUpButton()
    ApplyButtonColor(btn.isHover)
end

-- Core.lua:PaintPanelStyle (run via ApplyPanelLayout on EVERY layout pass)
-- re-sets this panel's backdrop FILL unconditionally — levelupbtn is
-- OWN_STYLE-exempt from the border/opacity resolution, but that final
-- SetBackdropColor line still runs, stomping our ring alpha (and
-- resurrecting it after a Border-OFF) within a frame. That is the
-- "blinks but stays the same" report (2026-12-20). Re-assert in the same
-- pass, same wrap pattern as DamageMeter's ApplyPanelLayout hook.
local origLvlApplyLayout = SilveryxdUI.ApplyPanelLayout
SilveryxdUI.ApplyPanelLayout = function(self, id)
    origLvlApplyLayout(self, id)
    if tostring(id or "") == "levelupbtn" then
        ApplyButtonColor(btn.isHover)
    end
end

btn:SetScript("OnEnter", function(self)
    if f:GetAlpha() == 0 then return end
    self.isHover = true
    ApplyButtonColor(true)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("|cffffd100Level-Up Ready|r")
    local key = GetOpenLevelsKeybind()
    if key then
        GameTooltip:AddLine("Click or press [" .. key .. "] to assign skills", 1, 1, 1)
    else
        GameTooltip:AddLine("Click to assign your pending level-up skills", 1, 1, 1)
    end
    GameTooltip:AddLine("Drag to move (when unlocked in /sui)", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end)

btn:SetScript("OnLeave", function(self)
    self.isHover = false
    ApplyButtonColor(false)
    GameTooltip:Hide()
end)

btn:SetScript("OnDragStart", function()
    if f:GetAlpha() == 0 then return end
    local onDrag = f:GetScript("OnDragStart")
    if onDrag then onDrag(f) end
end)

btn:SetScript("OnDragStop", function()
    local onStop = f:GetScript("OnDragStop")
    if onStop then onStop(f) end
end)

btn:SetScript("OnClick", function()
    if f:GetAlpha() == 0 then return end
    if type(AZS_OpenStoredLevels) == "function" then
        AZS_OpenStoredLevels()
    elseif type(AZS_OpenLevels) == "function" then
        AZS_OpenLevels()
    end
end)

local lastText = ""
local isVisible = nil

local function SetButtonVisible(show)
    if isVisible == show then return end
    isVisible = show
    if show then
        f:SetAlpha(1)
        f:EnableMouse(true)
        btn:EnableMouse(true)
        ApplyButtonColor(btn.isHover)
    else
        f:SetAlpha(0)
        f:EnableMouse(false)
        btn:EnableMouse(false)
        if GameTooltip:IsOwned(btn) then
            GameTooltip:Hide()
        end
    end
end

local function UpdateLevelUpState()
    if not SilveryxdUIDB then return end
    local cfg = SilveryxdUIDB.panels and SilveryxdUIDB.panels.levelupbtn
    if cfg and cfg.shown == false then
        SetButtonVisible(false)
        return
    end

    local stored = 0
    if type(AZS_GetStoredLevels) == "function" then
        stored = tonumber(AZS_GetStoredLevels()) or 0
    end

    local previewInConfig = SilveryxdUIConfigFrame and SilveryxdUIConfigFrame:IsShown() and not SilveryxdUIDB.locked
    if stored > 0 or previewInConfig then
        local key = GetOpenLevelsKeybind()
        local txt = key and ("Level-Up (" .. tostring(stored) .. ") [" .. key .. "]") or ("Level-Up (" .. tostring(stored) .. ")")
        if lastText ~= txt then
            lastText = txt
            lbl:SetText(txt)
            local strW = lbl:GetStringWidth() or 110
            local newW = math.max(155, math.floor(strW + 28))
            if f.baseWidth ~= newW then
                f.baseWidth = newW
                f:SetWidth(newW)
            end
        end
        SetButtonVisible(true)
    else
        SetButtonVisible(false)
    end
end

local watcher = CreateFrame("Frame", nil, UIParent)
local elapsedSince = 0
watcher:SetScript("OnUpdate", function(self, elapsed)
    elapsedSince = elapsedSince + (elapsed or 0.03)
    if elapsedSince < 0.15 then return end
    elapsedSince = 0
    UpdateLevelUpState()
end)
