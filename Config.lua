-- Addon Name: SilveryxdUI
-- File: Config.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.

-- Config.lua — SilveryxdUI Control Panel (sidebar + categorized pages)
local ADDON_VERSION = (GetAddOnMetadata and GetAddOnMetadata("SilveryxdUI", "Version")) or "1.0"
local CUSTOM_MINIMAP_ICON = "Interface\\AddOns\\SilveryxdUI\\Assets\\SilveryxdIcon"

-- ── Dimensions ─────────────────────────────────────────────────────
local PANEL_W   = 825   -- widened from 640: the Modules rows gained Border + BG controls
local PANEL_H   = 560
local SIDEBAR_W = 140
local CONTENT_X = SIDEBAR_W + 12
local ROW_H     = 28
local PAD       = 16

-- ── Main frame ─────────────────────────────────────────────────────
local cfgFrame = CreateFrame("Frame", "SilveryxdUIConfigFrame", UIParent)
cfgFrame:SetWidth(PANEL_W); cfgFrame:SetHeight(PANEL_H)
cfgFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 15)
cfgFrame:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false, edgeSize = 14,
    insets = { left = 4, right = 4, top = 4, bottom = 4 }
})
cfgFrame:SetFrameStrata("FULLSCREEN_DIALOG")
cfgFrame:SetFrameLevel(100)
cfgFrame:SetClampedToScreen(true)
cfgFrame:SetMovable(true); cfgFrame:EnableMouse(true); cfgFrame:RegisterForDrag("LeftButton")
cfgFrame:SetScript("OnDragStart", function(self) self:StartMoving() end)
cfgFrame:SetScript("OnDragStop",  function(self) self:StopMovingOrSizing() end)
cfgFrame:Hide()

local cfgGrip = CreateFrame("Button", nil, cfgFrame)
cfgGrip:SetWidth(16); cfgGrip:SetHeight(16)
cfgGrip:SetPoint("BOTTOMRIGHT", cfgFrame, "BOTTOMRIGHT", -3, 3)

-- ── Close button ───────────────────────────────────────────────────
local closeBtn = CreateFrame("Button", nil, cfgFrame, "UIPanelCloseButton")
closeBtn:SetPoint("TOPRIGHT", cfgFrame, "TOPRIGHT", -4, -4)

-- Crisp TrueType font + dark drop shadow for all config-window text (Segoe UI Semibold).
-- No "OUTLINE" flag (3.3.5a's outline bakes small text jagged); the shadow is applied at runtime instead.
local CFG_FONT = "Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf"
local function ApplyCfgFont(fs, size)
    if not fs then return end
    fs:SetFont(CFG_FONT, size or 11, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
end

-- ── Title ──────────────────────────────────────────────────────────
local hdr = cfgFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
hdr:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 14, -10)
hdr:SetText("|cff66ccffSilveryxdUI|r")
ApplyCfgFont(hdr, 15)

local hdrIcon = cfgFrame:CreateTexture(nil, "OVERLAY")
hdrIcon:SetWidth(22); hdrIcon:SetHeight(22)
hdrIcon:SetPoint("LEFT", hdr, "RIGHT", 6, 1)
hdrIcon:SetTexture("Interface\\AddOns\\SilveryxdUI\\Assets\\SilveryxdIcon.tga")

local hdrVer = cfgFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
hdrVer:SetPoint("BOTTOMLEFT", cfgFrame, "BOTTOMLEFT", 14, 6)
hdrVer:SetText("|cff88ddffv" .. ADDON_VERSION .. "|r")
ApplyCfgFont(hdrVer)

-- ── Opacity slider (top-right) ─────────────────────────────────────
local cfgAlphaSlider = CreateFrame("Slider", "SilveryxdUICfgAlphaSlider", cfgFrame, "OptionsSliderTemplate")
cfgAlphaSlider:SetWidth(90); cfgAlphaSlider:SetHeight(14)
cfgAlphaSlider:SetPoint("RIGHT", closeBtn, "LEFT", -8, -4)
cfgAlphaSlider:SetMinMaxValues(0.25, 1.00)
cfgAlphaSlider:SetValueStep(0.05)
getglobal(cfgAlphaSlider:GetName() .. "Low"):SetText("")
getglobal(cfgAlphaSlider:GetName() .. "High"):SetText("")
local cfgAlphaSliderText = getglobal(cfgAlphaSlider:GetName() .. "Text")
cfgAlphaSliderText:SetFontObject("GameFontHighlightSmall")

-- ── Sidebar (created early so ApplyConfigFrameStyle can reference it) ──
local sidebarBg = cfgFrame:CreateTexture(nil, "BACKGROUND")
sidebarBg:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 0, 0)
sidebarBg:SetPoint("BOTTOMLEFT", cfgFrame, "BOTTOMLEFT", 0, 0)
sidebarBg:SetWidth(SIDEBAR_W)
sidebarBg:SetTexture("Interface\\Buttons\\WHITE8X8")

-- Divider line between sidebar and content
local divider = cfgFrame:CreateTexture(nil, "BACKGROUND")
divider:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", SIDEBAR_W, 0)
divider:SetPoint("BOTTOMLEFT", cfgFrame, "BOTTOMLEFT", SIDEBAR_W, 0)
divider:SetWidth(1)
divider:SetTexture("Interface\\Buttons\\WHITE8X8")
divider:SetColorTexture(0.18, 0.20, 0.28, 0.8)

local function ApplyConfigFrameStyle()
    local a = (SilveryxdUIDB and tonumber(SilveryxdUIDB.cfgAlpha)) or 1.0
    a = math.max(0.20, math.min(1.00, a))
    cfgFrame:SetBackdropColor(0.04, 0.04, 0.07, a)
    sidebarBg:SetColorTexture(0.06, 0.06, 0.10, a)
    if SilveryxdUIDB and SilveryxdUIDB.locked then
        cfgGrip:Hide()
    else
        cfgGrip:Show()
    end
end

cfgAlphaSlider:SetScript("OnValueChanged", function(self)
    local val = math.floor((self:GetValue() or 1.0) * 100 + 0.5) / 100
    if SilveryxdUIDB then SilveryxdUIDB.cfgAlpha = val end
    cfgAlphaSliderText:SetText(string.format("Op: %d%%", math.floor(val * 100 + 0.5)))
    ApplyConfigFrameStyle()
end)

-- ── Category definitions ───────────────────────────────────────────
local CATEGORIES = {
    { id = "general",    label = "General" },
    { id = "nameplates", label = "Nameplates" },
    { id = "hud",        label = "Player HUD" },
    { id = "party",      label = "Party HUD" },
    { id = "spells",     label = "Spell Tracker" },
    { id = "meter",      label = "Damage Meter" },
    { id = "chat",       label = "Chat" },
    { id = "modules",    label = "Modules" },
}

local catButtons = {}
local contentPages = {}
local currentCat = "general"

-- Create content pages
for i = 1, table.getn(CATEGORIES) do
    local cat = CATEGORIES[i]
    local page = CreateFrame("Frame", "SilveryxdUICfgPage_" .. cat.id, cfgFrame)
    page:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", CONTENT_X, -36)
    page:SetPoint("BOTTOMRIGHT", cfgFrame, "BOTTOMRIGHT", -12, 42)
    page:Hide()
    contentPages[cat.id] = page
end

-- ── Helpers ────────────────────────────────────────────────────────
local function PageHeader(parent, text, y)
    local f = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, y)
    f:SetText(text)
    ApplyCfgFont(f, 12)
    return f
end

local function MakeCheck(parent, name, label, x, y)
    local cb = CreateFrame("CheckButton", name, parent, "UICheckButtonTemplate")
    cb:SetWidth(20); cb:SetHeight(20)
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    local txt = getglobal(cb:GetName() .. "Text")
    txt:SetFontObject("GameFontHighlightSmall")
    txt:SetText(label)
    ApplyCfgFont(txt)
    return cb
end

local function MakeLabel(parent, text, x, y)
    local f = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    f:SetText(text)
    ApplyCfgFont(f)
    return f
end

local function MakeStep(parent, lbl)
    local down = SilveryxdUI:CreateButton(parent, 18, 18, "-")
    down:SetPoint("LEFT", lbl, "RIGHT", 3, 0)
    local up = SilveryxdUI:CreateButton(parent, 18, 18, "+")
    up:SetPoint("LEFT", down, "RIGHT", 2, 0)
    return down, up
end

-- ── Select category ────────────────────────────────────────────────
local function SelectCategory(catId)
    currentCat = catId
    for id, page in pairs(contentPages) do
        if id == catId then page:Show() else page:Hide() end
    end
    for id, btn in pairs(catButtons) do
        if id == catId then
            btn._accent:SetColorTexture(0.35, 0.50, 0.90, 1)
            btn._bg:SetColorTexture(0.10, 0.12, 0.18, 0.60)
        else
            btn._accent:SetColorTexture(0.35, 0.50, 0.90, 0)
            btn._bg:SetColorTexture(0, 0, 0, 0)
        end
    end
    SilveryxdUI:UpdateConfigWindow()
end

-- ── Sidebar buttons ────────────────────────────────────────────────
local sidebarTitle = cfgFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
sidebarTitle:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 12, -38)
sidebarTitle:SetText("|cff888888SETTINGS|r")
ApplyCfgFont(sidebarTitle)

for i = 1, table.getn(CATEGORIES) do
    local cat = CATEGORIES[i]
    local btn = CreateFrame("Button", "SilveryxdUICatBtn_" .. cat.id, cfgFrame)
    btn:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 0, -52 - (i - 1) * 30)
    btn:SetWidth(SIDEBAR_W)
    btn:SetHeight(28)

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(btn)
    bg:SetTexture("Interface\\Buttons\\WHITE8X8")
    bg:SetColorTexture(0, 0, 0, 0)

    local accent = btn:CreateTexture(nil, "BACKGROUND")
    accent:SetPoint("TOP", btn, "TOP", 0, 3)
    accent:SetPoint("BOTTOM", btn, "BOTTOM", 0, -3)
    accent:SetWidth(2)
    accent:SetTexture("Interface\\Buttons\\WHITE8X8")
    accent:SetColorTexture(0.35, 0.50, 0.90, 0)

    local txt = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    txt:SetPoint("LEFT", btn, "LEFT", 14, 0)
    txt:SetText(cat.label)
    ApplyCfgFont(txt)

    btn._bg = bg
    btn._accent = accent

    btn:SetScript("OnEnter", function(self)
        if currentCat ~= cat.id then self._bg:SetColorTexture(0.08, 0.08, 0.12, 0.40) end
    end)
    btn:SetScript("OnLeave", function(self)
        if currentCat ~= cat.id then self._bg:SetColorTexture(0, 0, 0, 0) end
    end)
    btn:SetScript("OnClick", function() SelectCategory(cat.id) end)

    catButtons[cat.id] = btn
end

-- ═══════════════════════════════════════════════════════════════════
--  PAGE: GENERAL
-- ═══════════════════════════════════════════════════════════════════
local pgGeneral = contentPages["general"]

PageHeader(pgGeneral, "Window Controls", -14)

local lockCB = MakeCheck(pgGeneral, "SilveryxdUILockCB", "Lock Windows (hides tooltips while unchecked)", PAD, -44)
lockCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.locked = self:GetChecked() and true or false
    ApplyConfigFrameStyle()
    SilveryxdUI:RefreshAllLayouts()
end)

local gridCB = MakeCheck(pgGeneral, "SilveryxdUIGridCB", "Grid", PAD, -74)
gridCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.grid.enabled = self:GetChecked() and true or false
    SilveryxdUI:UpdateAlignmentGrid()
end)

local gridSzLbl = MakeLabel(pgGeneral, "Sz: 32", 110, -79)
local gridSzDown = SilveryxdUI:CreateButton(pgGeneral, 18, 18, "-")
gridSzDown:SetPoint("TOPLEFT", pgGeneral, "TOPLEFT", 148, -76)
local gridSzUp = SilveryxdUI:CreateButton(pgGeneral, 18, 18, "+")
gridSzUp:SetPoint("LEFT", gridSzDown, "RIGHT", 2, 0)
gridSzDown:SetScript("OnClick", function()
    SilveryxdUIDB.grid.size = math.max(16, (tonumber(SilveryxdUIDB.grid.size) or 32) - 8)
    SilveryxdUI:UpdateAlignmentGrid()
    SilveryxdUI:UpdateConfigWindow()
end)
gridSzUp:SetScript("OnClick", function()
    SilveryxdUIDB.grid.size = math.min(128, (tonumber(SilveryxdUIDB.grid.size) or 32) + 8)
    SilveryxdUI:UpdateAlignmentGrid()
    SilveryxdUI:UpdateConfigWindow()
end)

local racialPickCB = MakeCheck(pgGeneral, "SilveryxdUIRacialPickCB", "Racial Pick on New Run", PAD, -206)
racialPickCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.racialPickOnRun = self:GetChecked() and true or false
end)

PageHeader(pgGeneral, "Appearance", -110)

local alphaValText = MakeLabel(pgGeneral, "Panel Opacity: 85%", PAD, -140)

local panelAlphaSlider = CreateFrame("Slider", "SilveryxdUIPanelAlphaSlider", pgGeneral, "OptionsSliderTemplate")
panelAlphaSlider:SetWidth(120); panelAlphaSlider:SetHeight(14)
panelAlphaSlider:SetPoint("LEFT", alphaValText, "RIGHT", 8, 0)
panelAlphaSlider:SetMinMaxValues(0.00, 1.00)
panelAlphaSlider:SetValueStep(0.01)
getglobal(panelAlphaSlider:GetName() .. "Low"):SetText("")
getglobal(panelAlphaSlider:GetName() .. "High"):SetText("")
getglobal(panelAlphaSlider:GetName() .. "Text"):SetText("")
panelAlphaSlider:SetScript("OnValueChanged", function(self)
    local val = math.floor((self:GetValue() or 0.85) * 100 + 0.5) / 100
    if SilveryxdUIDB then SilveryxdUIDB.bgAlpha = val end
    alphaValText:SetText(string.format("Panel Opacity: %d%%", math.floor(val * 100 + 0.5)))
    SilveryxdUI:RefreshAllLayouts()
end)

PageHeader(pgGeneral, "Other", -176)

-- ═══════════════════════════════════════════════════════════════════
--  PAGE: NAMEPLATES & COLORS
-- ═══════════════════════════════════════════════════════════════════
local pgName = contentPages["nameplates"]

PageHeader(pgName, "Nameplates", -14)

local plateEnableCB = MakeCheck(pgName, "SilveryxdUIPlateEnableCB", "Hide Trash", PAD, -44)
plateEnableCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.plates.enabled = self:GetChecked() and true or false
end)

local plateClickCB = MakeCheck(pgName, "SilveryxdUIPlateClickCB", "Click-Through", 120, -44)
plateClickCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.plates.clickThrough = self:GetChecked() and true or false
end)

local plateDebuffsCB = MakeCheck(pgName, "SilveryxdUIPlateDebuffsCB", "Debuffs", 230, -44)
plateDebuffsCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.plates.showDebuffs = self:GetChecked() and true or false
end)

local plateDebuffSzLbl = MakeLabel(pgName, "Sz: 16", 310, -49)
local plateDebuffSzDown = SilveryxdUI:CreateButton(pgName, 18, 18, "-")
plateDebuffSzDown:SetPoint("TOPLEFT", pgName, "TOPLEFT", 348, -46)
local plateDebuffSzUp = SilveryxdUI:CreateButton(pgName, 18, 18, "+")
plateDebuffSzUp:SetPoint("LEFT", plateDebuffSzDown, "RIGHT", 2, 0)
plateDebuffSzDown:SetScript("OnClick", function()
    SilveryxdUIDB.plates.debuffSize = math.max(12, (tonumber(SilveryxdUIDB.plates.debuffSize) or 16) - 2)
    SilveryxdUI:UpdateConfigWindow()
end)
plateDebuffSzUp:SetScript("OnClick", function()
    SilveryxdUIDB.plates.debuffSize = math.min(36, (tonumber(SilveryxdUIDB.plates.debuffSize) or 16) + 2)
    SilveryxdUI:UpdateConfigWindow()
end)

PageHeader(pgName, "Nameplate Colors", -80)

local function OpenSwatchColorPicker(tbl, key)
    local col = tbl[key]
    local prevR, prevG, prevB = col[1], col[2], col[3]
    ColorPickerFrame.func = function()
        local r, g, b = ColorPickerFrame:GetColorRGB()
        tbl[key] = { r, g, b }
        if SilveryxdUI.RefreshButtonTheme then SilveryxdUI:RefreshButtonTheme() end
        SilveryxdUI:UpdateConfigWindow()
    end
    ColorPickerFrame.cancelFunc = function()
        tbl[key] = { prevR, prevG, prevB }
        if SilveryxdUI.RefreshButtonTheme then SilveryxdUI:RefreshButtonTheme() end
        SilveryxdUI:UpdateConfigWindow()
    end
    ColorPickerFrame.hasOpacity = false
    ColorPickerFrame:SetColorRGB(prevR, prevG, prevB)
    ColorPickerFrame:Show()
end

local swatches = {}
local SWATCH_DEFS = {
    { group = "plates",     key = "elite",     label = "Elite",      x = PAD,   y = -110 },
    { group = "plates",     key = "guardian",  label = "Guardian",   x = 120,  y = -110 },
    { group = "plates",     key = "boss",      label = "Boss",       x = 230,  y = -110 },
    { group = "levelUpBtn", key = "color",     label = "Level-Up",   x = 330,  y = -110 },
    { group = "theme",      key = "btnBg",     label = "Btn Fill",   x = PAD,   y = -140 },
    { group = "theme",      key = "btnBorder", label = "Btn Border", x = 120,  y = -140 },
    { group = "theme",      key = "btnHover",  label = "Btn Hover",  x = 230,  y = -140 },
}
for i = 1, table.getn(SWATCH_DEFS) do
    local sd = SWATCH_DEFS[i]
    local btn = CreateFrame("Button", nil, pgName)
    btn:SetWidth(20); btn:SetHeight(20)
    btn:SetPoint("TOPLEFT", pgName, "TOPLEFT", sd.x, sd.y)
    btn:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 8 })
    local tex = btn:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -2)
    tex:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
    tex:SetTexture(1, 1, 1, 1)
    btn.tex = tex
    btn:SetScript("OnClick", function()
        OpenSwatchColorPicker(SilveryxdUIDB[sd.group], sd.key)
    end)

    local lbl = pgName:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lbl:SetPoint("LEFT", btn, "RIGHT", 6, 0)
    lbl:SetText(sd.label)
    ApplyCfgFont(lbl)
    swatches[sd.group .. "_" .. sd.key] = tex
end

-- ═══════════════════════════════════════════════════════════════════
--  PAGE: PLAYER HUD
-- ═══════════════════════════════════════════════════════════════════
local pgHud = contentPages["hud"]

PageHeader(pgHud, "Player Health Bar", -14)

local pbShowCB = MakeCheck(pgHud, "SilveryxdUIPBShowCB", "Show", PAD, -44)
pbShowCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.panels.playerbar.shown = self:GetChecked() and true or false
    SilveryxdUI:RefreshAllLayouts()
end)

local pbScaleLbl = MakeLabel(pgHud, "80%", 80, -49)

local pbScaleDown = SilveryxdUI:CreateButton(pgHud, 18, 18, "-")
pbScaleDown:SetPoint("TOPLEFT", pgHud, "TOPLEFT", 118, -44)
local pbScaleUp = SilveryxdUI:CreateButton(pgHud, 18, 18, "+")
pbScaleUp:SetPoint("LEFT", pbScaleDown, "RIGHT", 2, 0)
pbScaleDown:SetScript("OnClick", function()
    local c = SilveryxdUIDB.panels.playerbar
    c.scale = math.max(0.60, math.floor(((c.scale or 1.0) - 0.05) * 100 + 0.5) / 100)
    SilveryxdUI:RefreshAllLayouts(); SilveryxdUI:UpdateConfigWindow()
end)
pbScaleUp:SetScript("OnClick", function()
    local c = SilveryxdUIDB.panels.playerbar
    c.scale = math.min(2.00, math.floor(((c.scale or 1.0) + 0.05) * 100 + 0.5) / 100)
    SilveryxdUI:RefreshAllLayouts(); SilveryxdUI:UpdateConfigWindow()
end)

local pbWidthLbl = MakeLabel(pgHud, "W: 165", PAD, -77)
local pbWDown = SilveryxdUI:CreateButton(pgHud, 18, 18, "-")
pbWDown:SetPoint("TOPLEFT", pgHud, "TOPLEFT", 66, -74)
local pbWUp = SilveryxdUI:CreateButton(pgHud, 18, 18, "+")
pbWUp:SetPoint("LEFT", pbWDown, "RIGHT", 2, 0)
pbWDown:SetScript("OnClick", function()
    SilveryxdUIDB.playerBar.width = math.max(90, (tonumber(SilveryxdUIDB.playerBar.width) or 165) - 5)
    if SilveryxdUI.UpdatePlayerBarStyle then SilveryxdUI:UpdatePlayerBarStyle() end
    SilveryxdUI:RefreshAllLayouts(); SilveryxdUI:UpdateConfigWindow()
end)
pbWUp:SetScript("OnClick", function()
    SilveryxdUIDB.playerBar.width = math.min(350, (tonumber(SilveryxdUIDB.playerBar.width) or 165) + 5)
    if SilveryxdUI.UpdatePlayerBarStyle then SilveryxdUI:UpdatePlayerBarStyle() end
    SilveryxdUI:RefreshAllLayouts(); SilveryxdUI:UpdateConfigWindow()
end)

local pbModeBtn = SilveryxdUI:CreateButton(pgHud, 90, 20, "HP: Num + %")
pbModeBtn:SetPoint("LEFT", pbWUp, "RIGHT", 6, 0)
pbModeBtn:SetScript("OnClick", function()
    local order = { "both", "num", "pct", "off" }
    local cur = SilveryxdUIDB.playerBar.hpMode or "both"
    local nxt = "both"
    for i = 1, 4 do
        if order[i] == cur then nxt = order[i < 4 and (i + 1) or 1]; break end
    end
    SilveryxdUIDB.playerBar.hpMode = nxt
    if SilveryxdUI.UpdatePlayerBarStyle then SilveryxdUI:UpdatePlayerBarStyle() end
    SilveryxdUI:UpdateConfigWindow()
end)

local pbShieldCB = MakeCheck(pgHud, "SilveryxdUIPBShieldCB", "Shield", PAD, -108)
pbShieldCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.playerBar.showShieldText = self:GetChecked() and true or false
end)

local pbBuffsCB = MakeCheck(pgHud, "SilveryxdUIPBBuffsCB", "Buffs", 110, -108)
pbBuffsCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.playerBar.showBuffs = self:GetChecked() and true or false
    if SilveryxdUI.UpdatePlayerBarStyle then SilveryxdUI:UpdatePlayerBarStyle() end
end)

local pbSprintCB = MakeCheck(pgHud, "SilveryxdUIPBSprintCB", "Sprint", 190, -108)
pbSprintCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.playerBar.showSprint = self:GetChecked() and true or false
    if SilveryxdUI.UpdatePlayerBarStyle then SilveryxdUI:UpdatePlayerBarStyle() end
end)

local shOpLbl = MakeLabel(pgHud, "Shield Op: 42%", PAD, -143)
local shOpDown = SilveryxdUI:CreateButton(pgHud, 18, 18, "-")
shOpDown:SetPoint("TOPLEFT", pgHud, "TOPLEFT", 100, -140)
local shOpUp = SilveryxdUI:CreateButton(pgHud, 18, 18, "+")
shOpUp:SetPoint("LEFT", shOpDown, "RIGHT", 2, 0)
shOpDown:SetScript("OnClick", function()
    local cur = tonumber(SilveryxdUIDB.playerBar.shieldBgAlpha) or 0.42
    SilveryxdUIDB.playerBar.shieldBgAlpha = math.max(0.05, math.floor((cur - 0.05) * 100 + 0.5) / 100)
    SilveryxdUI:UpdateConfigWindow()
end)
shOpUp:SetScript("OnClick", function()
    local cur = tonumber(SilveryxdUIDB.playerBar.shieldBgAlpha) or 0.42
    SilveryxdUIDB.playerBar.shieldBgAlpha = math.min(1.00, math.floor((cur + 0.05) * 100 + 0.5) / 100)
    SilveryxdUI:UpdateConfigWindow()
end)

local shMeshLbl = MakeLabel(pgHud, "Mesh Bright: 88%", 200, -143)
local shMeshDown = SilveryxdUI:CreateButton(pgHud, 18, 18, "-")
shMeshDown:SetPoint("TOPLEFT", pgHud, "TOPLEFT", 304, -140)
local shMeshUp = SilveryxdUI:CreateButton(pgHud, 18, 18, "+")
shMeshUp:SetPoint("LEFT", shMeshDown, "RIGHT", 2, 0)
shMeshDown:SetScript("OnClick", function()
    local cur = tonumber(SilveryxdUIDB.playerBar.shieldMeshBright) or 0.88
    SilveryxdUIDB.playerBar.shieldMeshBright = math.max(0.10, math.floor((cur - 0.05) * 100 + 0.5) / 100)
    SilveryxdUI:UpdateConfigWindow()
end)
shMeshUp:SetScript("OnClick", function()
    local cur = tonumber(SilveryxdUIDB.playerBar.shieldMeshBright) or 0.88
    SilveryxdUIDB.playerBar.shieldMeshBright = math.min(1.00, math.floor((cur + 0.05) * 100 + 0.5) / 100)
    SilveryxdUI:UpdateConfigWindow()
end)

PageHeader(pgHud, "HUD Frames", -200)

local hideHudCB = MakeCheck(pgHud, "SilveryxdUIHideHudCB", "Hide Default HUD", PAD, -230)
hideHudCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.hideDefaultHUD = self:GetChecked() and true or false
    if SilveryxdUI.ApplyDefaultHUDVisibility then SilveryxdUI:ApplyDefaultHUDVisibility() end
end)

local hudFrameIds = { "dashhud", "playerhud", "skillbarhud", "targethud" }
local hudFrameRows = {}
for hIdx = 1, 4 do
    local hId = hudFrameIds[hIdx]
    local hMod = SilveryxdUI.modules[hId]
    if hMod then
        local hY = -256 + (hIdx - 1) * (-26)
        local hCB = MakeCheck(pgHud, "SilveryxdUIHudCB" .. hIdx, hMod.title, PAD, hY)
        hCB:SetScript("OnClick", function(self)
            SilveryxdUIDB.panels[hId].shown = self:GetChecked() and true or false
            SilveryxdUI:RefreshAllLayouts()
        end)

        local hSnapBtn = SilveryxdUI:CreateButton(pgHud, 108, 20, "Snap: Free")
        hSnapBtn:SetPoint("TOPLEFT", pgHud, "TOPLEFT", 200, hY)
        hSnapBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        hSnapBtn:SetScript("OnClick", function(self, mouseBtn)
            local choices = { "none" }
            local mOrder = SilveryxdUI.moduleOrder
            for j = 1, table.getn(mOrder) do
                if mOrder[j] ~= hId then table.insert(choices, mOrder[j]) end
            end
            local total = table.getn(choices)
            local cur = SilveryxdUIDB.panels[hId].snapTo or "none"
            local curIdx = 1
            for j = 1, total do
                if choices[j] == cur then curIdx = j; break end
            end
            local nextIdx
            if mouseBtn == "RightButton" then
                nextIdx = (curIdx > 1) and (curIdx - 1) or total
            else
                nextIdx = (curIdx < total) and (curIdx + 1) or 1
            end
            local picked = choices[nextIdx]
            SilveryxdUIDB.panels[hId].snapTo = (picked == "none") and nil or picked
            SilveryxdUI:RefreshAllLayouts()
            SilveryxdUI:UpdateConfigWindow()
        end)

        local hSideBtn = SilveryxdUI:CreateButton(pgHud, 42, 20, "Bot")
        hSideBtn:SetPoint("LEFT", hSnapBtn, "RIGHT", 4, 0)
        hSideBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        hSideBtn:SetScript("OnClick", function(self, mouseBtn)
            local sides = { "TOP", "BOTTOM", "LEFT", "RIGHT" }
            local cur = SilveryxdUIDB.panels[hId].snapSide or "BOTTOM"
            local curIdx = 1
            for j = 1, 4 do
                if sides[j] == cur then curIdx = j; break end
            end
            local nextIdx
            if mouseBtn == "RightButton" then
                nextIdx = (curIdx > 1) and (curIdx - 1) or 4
            else
                nextIdx = (curIdx < 4) and (curIdx + 1) or 1
            end
            SilveryxdUIDB.panels[hId].snapSide = sides[nextIdx]
            SilveryxdUI:RefreshAllLayouts()
            SilveryxdUI:UpdateConfigWindow()
        end)

        local hSDown = SilveryxdUI:CreateButton(pgHud, 18, 20, "-")
        hSDown:SetPoint("LEFT", hSideBtn, "RIGHT", 5, 0)
        hSDown:SetScript("OnClick", function()
            local c = SilveryxdUIDB.panels[hId]
            c.scale = math.max(0.60, math.floor(((c.scale or 1.0) - 0.05) * 100 + 0.5) / 100)
            SilveryxdUI:RefreshAllLayouts(); SilveryxdUI:UpdateConfigWindow()
        end)

        local hSLbl = pgHud:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        hSLbl:SetWidth(36); hSLbl:SetPoint("TOPLEFT", hSDown, "TOPRIGHT", 2, -4); hSLbl:SetJustifyH("CENTER")
        hSLbl:SetText("100%")
        ApplyCfgFont(hSLbl)

        local hSUp = SilveryxdUI:CreateButton(pgHud, 18, 20, "+")
        hSUp:SetPoint("TOPLEFT", hSDown, "TOPRIGHT", 40, 0)
        hSUp:SetScript("OnClick", function()
            local c = SilveryxdUIDB.panels[hId]
            c.scale = math.min(2.00, math.floor(((c.scale or 1.0) + 0.05) * 100 + 0.5) / 100)
            SilveryxdUI:RefreshAllLayouts(); SilveryxdUI:UpdateConfigWindow()
        end)

        table.insert(hudFrameRows, { id = hId, cb = hCB, snapBtn = hSnapBtn, sideBtn = hSideBtn, sLbl = hSLbl })
    end
end

PageHeader(pgHud, "Auras & HUD Elements", -368)

local AURA_SIDES = { "TOP", "BOTTOM", "LEFT", "RIGHT" }
local AURA_SIDE_LABELS = { TOP = "Pos: Top", BOTTOM = "Pos: Bot", LEFT = "Pos: Left", RIGHT = "Pos: Right" }

local tgtDebuffCB = MakeCheck(pgHud, "SilveryxdUITgtDebuffCB", "Target Debuffs", PAD, -398)
tgtDebuffCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.targetDebuffs = SilveryxdUIDB.targetDebuffs or { enabled = true, side = "TOP" }
    SilveryxdUIDB.targetDebuffs.enabled = self:GetChecked() and true or false
end)

local tgtDebuffSideBtn = SilveryxdUI:CreateButton(pgHud, 72, 20, "Pos: Top")
tgtDebuffSideBtn:SetPoint("TOPLEFT", pgHud, "TOPLEFT", 180, -398)
tgtDebuffSideBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
tgtDebuffSideBtn:SetScript("OnClick", function(self, mouseBtn)
    SilveryxdUIDB.targetDebuffs = SilveryxdUIDB.targetDebuffs or { enabled = true, side = "TOP" }
    local cur = SilveryxdUIDB.targetDebuffs.side or "TOP"
    local curIdx = 1
    for j = 1, 4 do
        if AURA_SIDES[j] == cur then curIdx = j; break end
    end
    local nextIdx
    if mouseBtn == "RightButton" then
        nextIdx = (curIdx > 1) and (curIdx - 1) or 4
    else
        nextIdx = (curIdx < 4) and (curIdx + 1) or 1
    end
    SilveryxdUIDB.targetDebuffs.side = AURA_SIDES[nextIdx]
    if SilveryxdUI.LayoutTargetDebuffs then SilveryxdUI:LayoutTargetDebuffs() end
    SilveryxdUI:UpdateConfigWindow()
end)

local plyBuffCB = MakeCheck(pgHud, "SilveryxdUIPlyBuffCB", "Player Buffs", PAD, -428)
plyBuffCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.playerBuffs = SilveryxdUIDB.playerBuffs or { enabled = true, side = "TOP" }
    SilveryxdUIDB.playerBuffs.enabled = self:GetChecked() and true or false
end)

local plyBuffSideBtn = SilveryxdUI:CreateButton(pgHud, 72, 20, "Pos: Top")
plyBuffSideBtn:SetPoint("TOPLEFT", pgHud, "TOPLEFT", 180, -428)
plyBuffSideBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
plyBuffSideBtn:SetScript("OnClick", function(self, mouseBtn)
    SilveryxdUIDB.playerBuffs = SilveryxdUIDB.playerBuffs or { enabled = true, side = "TOP" }
    local cur = SilveryxdUIDB.playerBuffs.side or "TOP"
    local curIdx = 1
    for j = 1, 4 do
        if AURA_SIDES[j] == cur then curIdx = j; break end
    end
    local nextIdx
    if mouseBtn == "RightButton" then
        nextIdx = (curIdx > 1) and (curIdx - 1) or 4
    else
        nextIdx = (curIdx < 4) and (curIdx + 1) or 1
    end
    SilveryxdUIDB.playerBuffs.side = AURA_SIDES[nextIdx]
    if SilveryxdUI.LayoutPlayerBuffs then SilveryxdUI:LayoutPlayerBuffs() end
    SilveryxdUI:UpdateConfigWindow()
end)

local plyXPCB = MakeCheck(pgHud, "SilveryxdUIPlyXPCB", "Player XP", PAD, -458)
plyXPCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.playerXP = SilveryxdUIDB.playerXP or { enabled = true, side = "BOTTOM" }
    SilveryxdUIDB.playerXP.enabled = self:GetChecked() and true or false
    if SilveryxdUI.LayoutPlayerXPBar then SilveryxdUI:LayoutPlayerXPBar() end
    if SilveryxdUI.LayoutPlayerBuffs then SilveryxdUI:LayoutPlayerBuffs() end
end)

local plyXPSideBtn = SilveryxdUI:CreateButton(pgHud, 72, 20, "Pos: Bot")
plyXPSideBtn:SetPoint("TOPLEFT", pgHud, "TOPLEFT", 180, -458)
plyXPSideBtn:SetScript("OnClick", function()
    SilveryxdUIDB.playerXP = SilveryxdUIDB.playerXP or { enabled = true, side = "BOTTOM" }
    local cur = SilveryxdUIDB.playerXP.side or "BOTTOM"
    SilveryxdUIDB.playerXP.side = (cur == "BOTTOM") and "TOP" or "BOTTOM"
    if SilveryxdUI.LayoutPlayerXPBar then SilveryxdUI:LayoutPlayerXPBar() end
    if SilveryxdUI.LayoutPlayerBuffs then SilveryxdUI:LayoutPlayerBuffs() end
    SilveryxdUI:UpdateConfigWindow()
end)

-- ═══════════════════════════════════════════════════════════════════
--  PAGE: CHAT
-- ═══════════════════════════════════════════════════════════════════
local pgChat = contentPages["chat"]

PageHeader(pgChat, "Chat Box", -14)

local chatShowCB = MakeCheck(pgChat, "SilveryxdUIChatShowCB", "Chat Box", PAD, -44)
chatShowCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.panels.chat.shown = self:GetChecked() and true or false
    SilveryxdUI:RefreshAllLayouts()
end)

local chatScaleLbl = MakeLabel(pgChat, "90%", 110, -49)
local chatScaleDown = SilveryxdUI:CreateButton(pgChat, 18, 18, "-")
chatScaleDown:SetPoint("TOPLEFT", pgChat, "TOPLEFT", 140, -45)
local chatScaleUp = SilveryxdUI:CreateButton(pgChat, 18, 18, "+")
chatScaleUp:SetPoint("TOPLEFT", chatScaleDown, "TOPRIGHT", 2, 0)
chatScaleDown:SetScript("OnClick", function()
    local c = SilveryxdUIDB.panels.chat
    c.scale = math.max(0.60, math.floor(((c.scale or 1.0) - 0.05) * 100 + 0.5) / 100)
    SilveryxdUI:RefreshAllLayouts(); SilveryxdUI:UpdateConfigWindow()
end)
chatScaleUp:SetScript("OnClick", function()
    local c = SilveryxdUIDB.panels.chat
    c.scale = math.min(2.00, math.floor(((c.scale or 1.0) + 0.05) * 100 + 0.5) / 100)
    SilveryxdUI:RefreshAllLayouts(); SilveryxdUI:UpdateConfigWindow()
end)

local chatAlwaysCB = MakeCheck(pgChat, "SilveryxdUIChatAlwaysCB", "Always Show Chat Chrome", PAD, -78)
chatAlwaysCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.chat.alwaysShow = self:GetChecked() and true or false
end)

local chatFontLbl = MakeLabel(pgChat, "Font Size: 12", PAD, -112)
local chatFDown = SilveryxdUI:CreateButton(pgChat, 18, 18, "-")
chatFDown:SetPoint("TOPLEFT", pgChat, "TOPLEFT", 90, -109)
local chatFUp = SilveryxdUI:CreateButton(pgChat, 18, 18, "+")
chatFUp:SetPoint("TOPLEFT", chatFDown, "TOPRIGHT", 2, 0)
chatFDown:SetScript("OnClick", function()
    SilveryxdUIDB.chat.fontSize = math.max(9, (tonumber(SilveryxdUIDB.chat.fontSize) or 12) - 1)
    if SilveryxdUI.RefreshChatBox then SilveryxdUI:RefreshChatBox() end
    SilveryxdUI:UpdateConfigWindow()
end)
chatFUp:SetScript("OnClick", function()
    SilveryxdUIDB.chat.fontSize = math.min(22, (tonumber(SilveryxdUIDB.chat.fontSize) or 12) + 1)
    if SilveryxdUI.RefreshChatBox then SilveryxdUI:RefreshChatBox() end
    SilveryxdUI:UpdateConfigWindow()
end)

-- ═══════════════════════════════════════════════════════════════════
--  PAGE: PARTY HUD
-- ═══════════════════════════════════════════════════════════════════
local pgParty = contentPages["party"]

PageHeader(pgParty, "Party Frames", -14)

local partyShowCB = MakeCheck(pgParty, "SilveryxdUIPartyShowCB", "Party Frames", PAD, -44)
partyShowCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.panels.party.shown = self:GetChecked() and true or false
    SilveryxdUI:RefreshAllLayouts()
end)

local partyScaleLbl = MakeLabel(pgParty, "100%", 130, -49)
local partyScaleDown = SilveryxdUI:CreateButton(pgParty, 18, 18, "-")
partyScaleDown:SetPoint("TOPLEFT", pgParty, "TOPLEFT", 170, -45)
local partyScaleUp = SilveryxdUI:CreateButton(pgParty, 18, 18, "+")
partyScaleUp:SetPoint("TOPLEFT", partyScaleDown, "TOPRIGHT", 2, 0)
partyScaleDown:SetScript("OnClick", function()
    local c = SilveryxdUIDB.panels.party
    c.scale = math.max(0.60, math.floor(((c.scale or 1.0) - 0.05) * 100 + 0.5) / 100)
    SilveryxdUI:RefreshAllLayouts(); SilveryxdUI:UpdateConfigWindow()
end)
partyScaleUp:SetScript("OnClick", function()
    local c = SilveryxdUIDB.panels.party
    c.scale = math.min(2.00, math.floor(((c.scale or 1.0) + 0.05) * 100 + 0.5) / 100)
    SilveryxdUI:RefreshAllLayouts(); SilveryxdUI:UpdateConfigWindow()
end)

local partyTipText = MakeLabel(pgParty, "Party Tooltip: 100%", PAD, -79)
local partyTipDown = SilveryxdUI:CreateButton(pgParty, 18, 18, "-")
partyTipDown:SetPoint("TOPLEFT", pgParty, "TOPLEFT", 124, -76)
local partyTipUp = SilveryxdUI:CreateButton(pgParty, 18, 18, "+")
partyTipUp:SetPoint("TOPLEFT", partyTipDown, "TOPRIGHT", 2, 0)
partyTipDown:SetScript("OnClick", function()
    SilveryxdUIDB.party = SilveryxdUIDB.party or {}
    local cur = tonumber(SilveryxdUIDB.party.tooltipScale) or 1.0
    SilveryxdUIDB.party.tooltipScale = math.max(0.70, math.floor((cur - 0.05) * 100 + 0.5) / 100)
    SilveryxdUI:UpdateConfigWindow()
end)
partyTipUp:SetScript("OnClick", function()
    SilveryxdUIDB.party = SilveryxdUIDB.party or {}
    local cur = tonumber(SilveryxdUIDB.party.tooltipScale) or 1.0
    SilveryxdUIDB.party.tooltipScale = math.min(2.00, math.floor((cur + 0.05) * 100 + 0.5) / 100)
    SilveryxdUI:UpdateConfigWindow()
end)

-- Border + BG (background-ONLY) style row — the same saved keys every panel
-- uses (panels.party.border / .opacity), applied to the container AND each
-- member card by PartyFrames' ApplyPartyStyle (backdrop colors only, no
-- SetAlpha). Built at file scope, like every other party-page control, so
-- UpdateConfigWindow's upvalue budget stays untouched.
local partyBorderCB = MakeCheck(pgParty, "SilveryxdUIPartyBorderCB", "Border", PAD, -103)
partyBorderCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.panels.party.border = self:GetChecked() and true or false
    if SilveryxdUI.ApplyPartyStyle then SilveryxdUI:ApplyPartyStyle() end
end)

local partyBgLbl = MakeLabel(pgParty, "BG:", 100, -107)
local partyBgDown = SilveryxdUI:CreateButton(pgParty, 18, 18, "-")
partyBgDown:SetPoint("TOPLEFT", pgParty, "TOPLEFT", 132, -103)
local partyBgVal = MakeLabel(pgParty, "85%", 154, -107)
local partyBgUp = SilveryxdUI:CreateButton(pgParty, 18, 18, "+")
partyBgUp:SetPoint("TOPLEFT", pgParty, "TOPLEFT", 188, -103)
partyBgDown:SetScript("OnClick", function()
    local c = SilveryxdUIDB.panels.party
    local op = tonumber(c.opacity) or (SilveryxdUIDB.bgAlpha or 0.85)
    c.opacity = math.max(0.0, math.floor((op - 0.05) * 20 + 0.5) / 20)
    if SilveryxdUI.ApplyPartyStyle then SilveryxdUI:ApplyPartyStyle() end
    SilveryxdUI:UpdateConfigWindow()
end)
partyBgUp:SetScript("OnClick", function()
    local c = SilveryxdUIDB.panels.party
    local op = tonumber(c.opacity) or (SilveryxdUIDB.bgAlpha or 0.85)
    c.opacity = math.min(1.0, math.floor((op + 0.05) * 20 + 0.5) / 20)
    if SilveryxdUI.ApplyPartyStyle then SilveryxdUI:ApplyPartyStyle() end
    SilveryxdUI:UpdateConfigWindow()
end)

PageHeader(pgParty, "Party Class Marks", -144)

local pmEnableCB = MakeCheck(pgParty, "SilveryxdUIPMEnableCB", "Enable", PAD, -174)
pmEnableCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.partyMarks.enabled = self:GetChecked() and true or false
    if SilveryxdUI.RefreshPartyMarks then SilveryxdUI:RefreshPartyMarks() end
end)

local pmNameCB = MakeCheck(pgParty, "SilveryxdUIPMNameCB", "Names", 110, -174)
pmNameCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.partyMarks.showName = self:GetChecked() and true or false
    if SilveryxdUI.RefreshPartyMarks then SilveryxdUI:RefreshPartyMarks() end
end)

local pmSelfCB = MakeCheck(pgParty, "SilveryxdUIPMSelfCB", "Self", 190, -174)
pmSelfCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.partyMarks.showSelf = self:GetChecked() and true or false
    if SilveryxdUI.RefreshPartyMarks then SilveryxdUI:RefreshPartyMarks() end
end)

local pmSizeLbl = MakeLabel(pgParty, "Sz: 40", PAD, -204)
local pmSzDown = SilveryxdUI:CreateButton(pgParty, 18, 18, "-")
pmSzDown:SetPoint("TOPLEFT", pgParty, "TOPLEFT", 66, -201)
local pmSzUp = SilveryxdUI:CreateButton(pgParty, 18, 18, "+")
pmSzUp:SetPoint("TOPLEFT", pmSzDown, "TOPRIGHT", 2, 0)
pmSzDown:SetScript("OnClick", function()
    SilveryxdUIDB.partyMarks.size = math.max(18, (tonumber(SilveryxdUIDB.partyMarks.size) or 34) - 2)
    SilveryxdUI:UpdateConfigWindow()
end)
pmSzUp:SetScript("OnClick", function()
    SilveryxdUIDB.partyMarks.size = math.min(64, (tonumber(SilveryxdUIDB.partyMarks.size) or 34) + 2)
    SilveryxdUI:UpdateConfigWindow()
end)

local pmYLbl = MakeLabel(pgParty, "Y: 42", 150, -204)
local pmYDown = SilveryxdUI:CreateButton(pgParty, 18, 18, "-")
pmYDown:SetPoint("TOPLEFT", pgParty, "TOPLEFT", 192, -201)
local pmYUp = SilveryxdUI:CreateButton(pgParty, 18, 18, "+")
pmYUp:SetPoint("TOPLEFT", pmYDown, "TOPRIGHT", 2, 0)
pmYDown:SetScript("OnClick", function()
    SilveryxdUIDB.partyMarks.yOffset = math.max(-40, (tonumber(SilveryxdUIDB.partyMarks.yOffset) or 22) - 4)
    SilveryxdUI:UpdateConfigWindow()
end)
pmYUp:SetScript("OnClick", function()
    SilveryxdUIDB.partyMarks.yOffset = math.min(100, (tonumber(SilveryxdUIDB.partyMarks.yOffset) or 22) + 4)
    SilveryxdUI:UpdateConfigWindow()
end)

PageHeader(pgParty, "Chest Marks", -234)

local cmEnableCB = MakeCheck(pgParty, "SilveryxdUICMEnableCB", "Enable", PAD, -264)
cmEnableCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.chestMarks.enabled = self:GetChecked() and true or false
    if SilveryxdUI.RefreshChestMarks then SilveryxdUI:RefreshChestMarks() end
end)

local cmSizeLbl = MakeLabel(pgParty, "Sz: 34", PAD, -294)
local cmSzDown = SilveryxdUI:CreateButton(pgParty, 18, 18, "-")
cmSzDown:SetPoint("TOPLEFT", pgParty, "TOPLEFT", 66, -291)
local cmSzUp = SilveryxdUI:CreateButton(pgParty, 18, 18, "+")
cmSzUp:SetPoint("TOPLEFT", cmSzDown, "TOPRIGHT", 2, 0)
cmSzDown:SetScript("OnClick", function()
    SilveryxdUIDB.chestMarks.size = math.max(18, (tonumber(SilveryxdUIDB.chestMarks.size) or 34) - 2)
    SilveryxdUI:UpdateConfigWindow()
end)
cmSzUp:SetScript("OnClick", function()
    SilveryxdUIDB.chestMarks.size = math.min(64, (tonumber(SilveryxdUIDB.chestMarks.size) or 34) + 2)
    SilveryxdUI:UpdateConfigWindow()
end)

local cmYLbl = MakeLabel(pgParty, "Y: 50", 150, -294)
local cmYDown = SilveryxdUI:CreateButton(pgParty, 18, 18, "-")
cmYDown:SetPoint("TOPLEFT", pgParty, "TOPLEFT", 192, -291)
local cmYUp = SilveryxdUI:CreateButton(pgParty, 18, 18, "+")
cmYUp:SetPoint("TOPLEFT", cmYDown, "TOPRIGHT", 2, 0)
cmYDown:SetScript("OnClick", function()
    SilveryxdUIDB.chestMarks.yOffset = math.max(-40, (tonumber(SilveryxdUIDB.chestMarks.yOffset) or 50) - 4)
    SilveryxdUI:UpdateConfigWindow()
end)
cmYUp:SetScript("OnClick", function()
    SilveryxdUIDB.chestMarks.yOffset = math.min(100, (tonumber(SilveryxdUIDB.chestMarks.yOffset) or 50) + 4)
    SilveryxdUI:UpdateConfigWindow()
end)

-- ═══════════════════════════════════════════════════════════════════
--  PAGE: SPELL TRACKER
-- ═══════════════════════════════════════════════════════════════════
local pgSpells = contentPages["spells"]

PageHeader(pgSpells, "Spell Tracker Columns", -14)

local colCBs = {}
local COL_OPTS = {
    { key = "tgt",  label = "Targets", x = PAD },
    { key = "rng",  label = "Range",   x = 90 },
    { key = "aoe",  label = "AoE",     x = 155 },
    { key = "dur",  label = "Dur",     x = 210 },
    { key = "cd",   label = "CD",      x = 260 },
    { key = "ring", label = "Ring",    x = 310 },
}
for i = 1, table.getn(COL_OPTS) do
    local opt = COL_OPTS[i]
    local cb = MakeCheck(pgSpells, "SilveryxdUIColCB" .. opt.key, opt.label, opt.x, -44)
    cb:SetScript("OnClick", function(self)
        SilveryxdUIDB.spellCols[opt.key] = self:GetChecked() and true or false
        if SilveryxdUI.UpdateSpellColumns then SilveryxdUI:UpdateSpellColumns() end
        SilveryxdUI:RefreshAllLayouts()
    end)
    colCBs[opt.key] = cb
end

local ringScaleLbl = MakeLabel(pgSpells, "Size: 100%", PAD, -78)
local ringScaleDown = SilveryxdUI:CreateButton(pgSpells, 18, 18, "-")
ringScaleDown:SetPoint("TOPLEFT", pgSpells, "TOPLEFT", 82, -75)
local ringScaleUp = SilveryxdUI:CreateButton(pgSpells, 18, 18, "+")
ringScaleUp:SetPoint("TOPLEFT", ringScaleDown, "TOPRIGHT", 2, 0)
ringScaleDown:SetScript("OnClick", function()
    local cur = tonumber(SilveryxdUIDB.spellCols.ringScale) or 1.0
    SilveryxdUIDB.spellCols.ringScale = math.max(0.50, math.floor((cur - 0.05) * 100 + 0.5) / 100)
    SilveryxdUI:UpdateConfigWindow()
end)
ringScaleUp:SetScript("OnClick", function()
    local cur = tonumber(SilveryxdUIDB.spellCols.ringScale) or 1.0
    SilveryxdUIDB.spellCols.ringScale = math.min(2.00, math.floor((cur + 0.05) * 100 + 0.5) / 100)
    SilveryxdUI:UpdateConfigWindow()
end)

-- ═══════════════════════════════════════════════════════════════════
--  PAGE: MODULES
-- ═══════════════════════════════════════════════════════════════════
local pgMods = contentPages["modules"]

PageHeader(pgMods, "Modules  (L/R-Click Snap & Side)", -14)

local modBox = CreateFrame("Frame", nil, pgMods)
modBox:SetPoint("TOPLEFT", pgMods, "TOPLEFT", PAD - 4, -36)
modBox:SetPoint("BOTTOMRIGHT", pgMods, "BOTTOMRIGHT", 4, 44)
modBox:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false, edgeSize = 10,
    insets = { left = 3, right = 3, top = 3, bottom = 3 }
})
modBox:SetBackdropColor(0.03, 0.03, 0.05, 0.70)
modBox:SetBackdropBorderColor(0.22, 0.25, 0.35, 0.80)

local modScroll = CreateFrame("ScrollFrame", "SilveryxdUIModScrollFrame", modBox, "UIPanelScrollFrameTemplate")
modScroll:SetPoint("TOPLEFT", modBox, "TOPLEFT", 4, -5)
modScroll:SetPoint("BOTTOMRIGHT", modBox, "BOTTOMRIGHT", -26, 5)
modScroll:EnableMouseWheel(true)

local modContent = CreateFrame("Frame", "SilveryxdUIModScrollChild", modScroll)
modContent:SetWidth(585)   -- widened from 420: the Run Tracker row carries the extra controls
modContent:SetHeight(100)
modScroll:SetScrollChild(modContent)

local SNAP_SIDES = { "BOTTOM", "TOP", "LEFT", "RIGHT" }
local SIDE_LABELS = { BOTTOM = "Bot", TOP = "Top", LEFT = "Left", RIGHT = "Right" }

local moduleRows = {}
local HIDDEN_MODULES = { playerbar = true, dashhud = true, playerhud = true, skillbarhud = true, targethud = true, chat = true, party = true, meter = true, meter2 = true, meter3 = true, meter4 = true, faq = true, talents = true }

-- Shared row builder used by both the Modules page and the Damage Meter page.
local function CreateModRow(id, visIdx, content, rows, onToggle, cbPrefix)
    local mod = SilveryxdUI.modules[id]
    if not mod or rows[visIdx] then return end
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(25)
    row:SetWidth(416)
    row:SetPoint("TOPLEFT", content, "TOPLEFT", 2, -2 - (visIdx - 1) * 26)

    local cb = CreateFrame("CheckButton", cbPrefix .. visIdx, row, "UICheckButtonTemplate")
    cb:SetWidth(20); cb:SetHeight(20)
    cb:SetPoint("LEFT", row, "LEFT", 0, 0)
    local cbTxt = getglobal(cb:GetName() .. "Text")
    cbTxt:SetFontObject("GameFontHighlightSmall")
    cbTxt:SetText(mod.title)
    cb:SetScript("OnClick", function(self)
        local shown = self:GetChecked() and true or false
        SilveryxdUIDB.panels[id].shown = shown
        if onToggle then onToggle(id, shown) end
        SilveryxdUI:RefreshAllLayouts()
    end)

    local snapBtn = SilveryxdUI:CreateButton(row, 108, 20, "Snap: Free")
    snapBtn:SetPoint("LEFT", row, "LEFT", 148, 0)
    snapBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local order = SilveryxdUI.moduleOrder
    snapBtn:SetScript("OnClick", function(self, mouseBtn)
        local choices = { "none" }
        for j = 1, table.getn(order) do
            if order[j] ~= id then table.insert(choices, order[j]) end
        end
        local total = table.getn(choices)
        local cur = SilveryxdUIDB.panels[id].snapTo or "none"
        local curIdx = 1
        for j = 1, total do
            if choices[j] == cur then curIdx = j; break end
        end
        local nextIdx
        if mouseBtn == "RightButton" then
            nextIdx = (curIdx > 1) and (curIdx - 1) or total
        else
            nextIdx = (curIdx < total) and (curIdx + 1) or 1
        end
        local picked = choices[nextIdx]
        SilveryxdUIDB.panels[id].snapTo = (picked == "none") and nil or picked
        SilveryxdUI:RefreshAllLayouts()
        SilveryxdUI:UpdateConfigWindow()
    end)

    local sideBtn = SilveryxdUI:CreateButton(row, 42, 20, "Bot")
    sideBtn:SetPoint("LEFT", snapBtn, "RIGHT", 4, 0)
    sideBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    sideBtn:SetScript("OnClick", function(self, mouseBtn)
        local cur = SilveryxdUIDB.panels[id].snapSide or "BOTTOM"
        local curIdx = 1
        for j = 1, 4 do
            if SNAP_SIDES[j] == cur then curIdx = j; break end
        end
        local nextIdx
        if mouseBtn == "RightButton" then
            nextIdx = (curIdx > 1) and (curIdx - 1) or 4
        else
            nextIdx = (curIdx < 4) and (curIdx + 1) or 1
        end
        SilveryxdUIDB.panels[id].snapSide = SNAP_SIDES[nextIdx]
        SilveryxdUI:RefreshAllLayouts()
        SilveryxdUI:UpdateConfigWindow()
    end)

    local sDown = SilveryxdUI:CreateButton(row, 18, 20, "-")
    sDown:SetPoint("LEFT", sideBtn, "RIGHT", 5, 0)
    sDown:SetScript("OnClick", function()
        local c = SilveryxdUIDB.panels[id]
        c.scale = math.max(0.60, math.floor(((c.scale or 1.0) - 0.01) * 100 + 0.5) / 100)
        SilveryxdUI:RefreshAllLayouts(); SilveryxdUI:UpdateConfigWindow()
    end)

    local sLbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sLbl:SetWidth(36); sLbl:SetPoint("LEFT", sDown, "RIGHT", 2, 0); sLbl:SetJustifyH("CENTER")
    ApplyCfgFont(sLbl)

    local sUp = SilveryxdUI:CreateButton(row, 18, 20, "+")
    sUp:SetPoint("LEFT", sLbl, "RIGHT", 2, 0)
    sUp:SetScript("OnClick", function()
        local c = SilveryxdUIDB.panels[id]
        c.scale = math.min(2.00, math.floor(((c.scale or 1.0) + 0.01) * 100 + 0.5) / 100)
        SilveryxdUI:RefreshAllLayouts(); SilveryxdUI:UpdateConfigWindow()
    end)

    rows[visIdx] = { id = id, cb = cb, snapBtn = snapBtn, sideBtn = sideBtn, sLbl = sLbl }

    -- Modules-page rows get the full width so every column lines up
    -- vertically (meter rows keep the base 416px — their own page + settings).
    local isModsPage = (cbPrefix == "SilveryxdUIModCB")
    if isModsPage then
        row:SetWidth(580)
    end

    -- Border toggle + BG (background-ONLY) opacity stepper — on EVERY
    -- Modules-page row EXCEPT minimap, which owns its look (Core.lua
    -- OWN_STYLE skips it, Minimap.lua applies it) and keeps ONLY the
    -- Border checkbox. (Level-Up's BG stepper is real too, unlike
    -- minimap's would-be one: it drives the dark container ring behind
    -- the gold button — LevelUpButton.lua, NOT the gold fill.) Built
    -- HERE (file-local row builder, NOT in UpdateConfigWindow) so the
    -- big function's upvalue budget stays untouched.
    if isModsPage then
        local bLbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        bLbl:SetWidth(36); bLbl:SetPoint("LEFT", sUp, "RIGHT", 16, 0)
        bLbl:SetText("Border")
        ApplyCfgFont(bLbl)

        local borderCB = CreateFrame("CheckButton", cbPrefix .. visIdx .. "Border", row, "UICheckButtonTemplate")
        borderCB:SetWidth(20); borderCB:SetHeight(20)
        borderCB:SetPoint("LEFT", bLbl, "RIGHT", 4, 0)
        local borderTxt = getglobal(borderCB:GetName() .. "Text")
        if borderTxt then borderTxt:SetText("") end
        borderCB:SetScript("OnClick", function(self)
            SilveryxdUIDB.panels[id].border = self:GetChecked() and true or false
            if SilveryxdUI.ApplyPanelStyle then SilveryxdUI:ApplyPanelStyle(id) end
            -- Minimap's Border drives the square border in
            -- Minimap.lua — apply immediately, don't wait for the
            -- 0.5s watch pass.
            if id == "minimap" and SilveryxdUI.ApplyMinimap then
                SilveryxdUI:ApplyMinimap()
            end
            -- levelupbtn owns its gold look (Core.lua OWN_STYLE skips it),
            -- so route the apply through its own refresh.
            if id == "levelupbtn" and SilveryxdUI.RefreshLevelUpButton then
                SilveryxdUI:RefreshLevelUpButton()
            end
        end)

        -- Minimap owns its look (Core.lua OWN_STYLE deliberately skips
        -- it, Minimap.lua applies it), so its BG opacity stepper would
        -- be dead — leave the row with ONLY the Border checkbox (it
        -- drives the minimap border in Minimap.lua via
        -- panels.minimap.border).
        if id ~= "minimap" then
            local gLbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            gLbl:SetWidth(26); gLbl:SetPoint("LEFT", borderCB, "RIGHT", 14, 0)
            gLbl:SetText("BG:")
            ApplyCfgFont(gLbl)

            local gDown = SilveryxdUI:CreateButton(row, 18, 20, "-")
            gDown:SetPoint("LEFT", gLbl, "RIGHT", 2, 0)
            gDown:SetScript("OnClick", function()
                local c = SilveryxdUIDB.panels[id]
                local op = tonumber(c.opacity) or (SilveryxdUIDB.bgAlpha or 0.85)
                c.opacity = math.max(0.0, math.floor((op - 0.05) * 20 + 0.5) / 20)
                if SilveryxdUI.ApplyPanelStyle then SilveryxdUI:ApplyPanelStyle(id) end
                if id == "levelupbtn" and SilveryxdUI.RefreshLevelUpButton then
                    SilveryxdUI:RefreshLevelUpButton()
                end
                SilveryxdUI:UpdateConfigWindow()
            end)

            local gVal = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            gVal:SetWidth(36); gVal:SetPoint("LEFT", gDown, "RIGHT", 2, 0); gVal:SetJustifyH("CENTER")
            gVal:SetText("85%")
            ApplyCfgFont(gVal)

            local gUp = SilveryxdUI:CreateButton(row, 18, 20, "+")
            gUp:SetPoint("LEFT", gVal, "RIGHT", 2, 0)
            gUp:SetScript("OnClick", function()
                local c = SilveryxdUIDB.panels[id]
                local op = tonumber(c.opacity) or (SilveryxdUIDB.bgAlpha or 0.85)
                c.opacity = math.min(1.0, math.floor((op + 0.05) * 20 + 0.5) / 20)
                if SilveryxdUI.ApplyPanelStyle then SilveryxdUI:ApplyPanelStyle(id) end
                if id == "levelupbtn" and SilveryxdUI.RefreshLevelUpButton then
                    SilveryxdUI:RefreshLevelUpButton()
                end
                SilveryxdUI:UpdateConfigWindow()
            end)

            local r = rows[visIdx]
            r.borderCB = borderCB
            r.gVal = gVal
        else
            local r = rows[visIdx]
            r.borderCB = borderCB
        end
    end
end

local function BuildRowsIn(ids, content, rows, onToggle, cbPrefix)
    local count = table.getn(ids)
    for visIdx = 1, count do
        CreateModRow(ids[visIdx], visIdx, content, rows, onToggle, cbPrefix)
    end
    content:SetHeight(math.max(120, count * 26 + 6))
end

local function BuildModuleRows()
    local order = SilveryxdUI.moduleOrder
    local filtered = {}
    local count = table.getn(order)
    for i = 1, count do
        local id = order[i]
        if not HIDDEN_MODULES[id] then
            table.insert(filtered, id)
        end
    end
    BuildRowsIn(filtered, modContent, moduleRows, nil, "SilveryxdUIModCB")
end

local function UpdateModRows(rows)
    for i = 1, table.getn(rows) do
        local r = rows[i]
        local pCfg = SilveryxdUIDB.panels[r.id]
        if pCfg then
            r.cb:SetChecked(pCfg.shown ~= false)
            local snapLabel = "Snap: Free"
            if pCfg.snapTo and SilveryxdUI.modules[pCfg.snapTo] then
                snapLabel = "-> " .. SilveryxdUI.modules[pCfg.snapTo].title
            end
            r.snapBtn:SetText(snapLabel)
            r.sideBtn:SetText(SIDE_LABELS[pCfg.snapSide or "BOTTOM"] or "Bot")
            r.sLbl:SetText(string.format("%d%%", math.floor((pCfg.scale or 1.0) * 100 + 0.5)))
            if r.borderCB then
                r.borderCB:SetChecked(pCfg.border ~= false)
                if r.gVal then
                    local opNow = tonumber(pCfg.opacity) or (SilveryxdUIDB.bgAlpha or 0.85)
                    r.gVal:SetText(string.format("%d%%", math.floor(opNow * 100 + 0.5)))
                end
            end
        end
    end
end

-- ═══════════════════════════════════════════════════════════════════
--  PAGE: DAMAGE METER
-- ═══════════════════════════════════════════════════════════════════
local pgMeter = contentPages["meter"]

PageHeader(pgMeter, "Damage Meter Windows  (L/R-Click Snap & Side)", -14)

local meterBorderCB = MakeCheck(pgMeter, "SilveryxdUIMeterBorderCB", "Window Border", PAD, -42)
meterBorderCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.meterBorder = self:GetChecked() and true or false
    if SilveryxdUI.ApplyMeterBorder then SilveryxdUI:ApplyMeterBorder() end
end)

local function MakeMeterOpSlider(name, label, dbKey, defVal, x, y)
    MakeLabel(pgMeter, label, x, y)
    local sl = CreateFrame("Slider", name, pgMeter, "OptionsSliderTemplate")
    sl:SetWidth(120); sl:SetHeight(14)
    sl:SetPoint("TOPLEFT", pgMeter, "TOPLEFT", x + 84, y - 2)
    sl:SetMinMaxValues(0.00, 1.00)
    sl:SetValueStep(0.05)
    getglobal(sl:GetName() .. "Low"):SetText("")
    getglobal(sl:GetName() .. "High"):SetText("")
    local txt = getglobal(sl:GetName() .. "Text")
    txt:SetFontObject("GameFontHighlightSmall")
    -- Identical logic to the working top-right "Op" slider
    -- (cfgAlphaSlider: read self:GetValue(), save, set text, apply).
    local function ApplyOp(v)
        if SilveryxdUIDB then SilveryxdUIDB[dbKey] = v end
        txt:SetText(string.format("%d%%", math.floor(v * 100 + 0.5)))
        -- pcall: if the apply chain errors, say so in chat instead of
        -- silently doing nothing (diagnostic for the 2026-12-17 failure).
        local ok, err = pcall(function() SilveryxdUI:ApplyMeterOpacities() end)
        if not ok and SilveryxdUI.Print then SilveryxdUI:Print("Opacity error: " .. tostring(err)) end
    end

    sl:SetScript("OnValueChanged", function(self)
        local val = math.floor((self:GetValue() or defVal) * 100 + 0.5) / 100
        ApplyOp(val)
    end)
    -- Same pattern as the working row +/- steppers: write the value
    -- directly; a broken slider API call must never break the chain.
    local function Bump(delta)
        local cur = (SilveryxdUIDB and tonumber(SilveryxdUIDB[dbKey])) or defVal
        local nv = cur + delta
        if nv < 0 then nv = 0 end
        if nv > 1 then nv = 1 end
        nv = math.floor(nv * 100 + 0.5) / 100
        pcall(function() sl:SetValue(nv) end)
        ApplyOp(nv)
    end
    local minus = SilveryxdUI:CreateButton(pgMeter, 18, 18, "-")
    minus:SetPoint("LEFT", sl, "RIGHT", 6, 0)
    minus:SetScript("OnClick", function() Bump(-0.05) end)
    local plus = SilveryxdUI:CreateButton(pgMeter, 18, 18, "+")
    plus:SetPoint("LEFT", minus, "RIGHT", 2, 0)
    plus:SetScript("OnClick", function() Bump(0.05) end)
    return sl, txt
end

-- ARGUMENT ORDER MUST MATCH THE SIGNATURE EXACTLY: (name, label, dbKey, defVal, x, y).
-- A prior call passed (name, label, x, dbKey, defVal, y), which made dbKey the
-- number 16 and defVal the key string: values saved under DB[16], and Bump
-- crashed on "meterHeaderOp" + delta (string arithmetic) before ever applying
-- or printing — the real reason every opacity control "did nothing".
local meterHeaderSl, meterHeaderTxt = MakeMeterOpSlider("SilveryxdUIMeterHeaderOpSl", "Header Op:", "meterHeaderOp", 0.40, 16, -66)
local meterPanelSl,  meterPanelTxt  = MakeMeterOpSlider("SilveryxdUIMeterPanelOpSl",  "Panel Op:",  "meterPanelOp", 0.85, 16, -90)

local function SetMeterOpSlider(sl, txt, dbKey, defVal)
    local v = (SilveryxdUIDB and tonumber(SilveryxdUIDB[dbKey])) or defVal
    pcall(function() sl:SetValue(v) end)
    if SilveryxdUIDB then SilveryxdUIDB[dbKey] = v end
    txt:SetText(string.format("%d%%", math.floor(v * 100 + 0.5)))
end

local meterBox = CreateFrame("Frame", nil, pgMeter)
meterBox:SetPoint("TOPLEFT", pgMeter, "TOPLEFT", PAD - 4, -118)
meterBox:SetPoint("BOTTOMRIGHT", pgMeter, "BOTTOMRIGHT", 4, 44)
meterBox:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false, edgeSize = 10,
    insets = { left = 3, right = 3, top = 3, bottom = 3 }
})
meterBox:SetBackdropColor(0.03, 0.03, 0.05, 0.70)
meterBox:SetBackdropBorderColor(0.22, 0.25, 0.35, 0.80)

-- Only 4 fixed rows, so no scroll rail — anchor the row container directly.
local meterContent = CreateFrame("Frame", nil, meterBox)
meterContent:SetPoint("TOPLEFT", meterBox, "TOPLEFT", 6, -8)
meterContent:SetPoint("BOTTOMRIGHT", meterBox, "BOTTOMRIGHT", -8, 8)
meterContent:SetWidth(420)
meterContent:SetHeight(120)

local meterRows = {}
local METER_MODULE_IDS = { "meter", "meter2", "meter3", "meter4" }

-- Windows 2-4 visibility is driven by meters[i].active, so keep it in sync.
local function MeterOnToggle(id, shown)
    local idx = tonumber(string.sub(id, 6)) or 1
    SilveryxdUIDB.meters = SilveryxdUIDB.meters or {}
    SilveryxdUIDB.meters[idx] = SilveryxdUIDB.meters[idx] or { active = true, metric = "damage", scope = "solo", window = 0 }
    SilveryxdUIDB.meters[idx].active = shown
    if SilveryxdUI.RefreshDamageMeter then SilveryxdUI:RefreshDamageMeter() end
end

local function BuildMeterRows()
    BuildRowsIn(METER_MODULE_IDS, meterContent, meterRows, MeterOnToggle, "SilveryxdUIMeterCB")
end

local resetAllBtn = SilveryxdUI:CreateButton(pgMods, 140, 22, "Reset Default Layout")
resetAllBtn:SetPoint("BOTTOMRIGHT", pgMods, "BOTTOMRIGHT", 0, 0)
resetAllBtn:SetScript("OnClick", function()
    SilveryxdUI:ResetAllDefaults()
    SilveryxdUI:UpdateConfigWindow()
    SilveryxdUI:Print("All panels and colors reset to defaults.")
end)

-- ═══════════════════════════════════════════════════════════════════
--  UPDATE CONFIG WINDOW
-- ═══════════════════════════════════════════════════════════════════
local MODE_NAMES = {
    both = "HP: Num + %",
    num  = "HP: Num Only",
    pct  = "HP: % Only",
    off  = "HP Text: Off",
}

-- ── Per-page sync helpers (2026-12-17) ──────────────────────────────
-- UpdateConfigWindow sat AT Lua 5.0's hard limit of 60 upvalues per
-- function; 61 is a COMPILE error that kills the WHOLE file (/sui + the
-- minimap button vanished this way). Each helper below holds a subset of
-- its page's locals as upvalues, so UpdateConfigWindow drops from 60 to
-- 31 with margin to spare. The bodies are byte-for-byte the old inline
-- blocks — DO NOT inline them back, that re-adds the upvalues and
-- re-breaks the load.
local function SyncNameplatesPage()
    plateEnableCB:SetChecked(SilveryxdUIDB.plates.enabled)
    plateClickCB:SetChecked(SilveryxdUIDB.plates.clickThrough)
    plateDebuffsCB:SetChecked(SilveryxdUIDB.plates.showDebuffs ~= false)
    plateDebuffSzLbl:SetText("Sz: " .. tostring(SilveryxdUIDB.plates.debuffSize or 16))
    for key, tex in pairs(swatches) do
        local _, _, grp, k = string.find(key, "^(%a+)_(.+)$")
        local c = grp and SilveryxdUIDB[grp] and SilveryxdUIDB[grp][k]
        if c then tex:SetVertexColor(c[1], c[2], c[3], 1) end
    end
end

local function SyncHudPlayerBar()
    if SilveryxdUIDB.playerBar then
        pbShowCB:SetChecked(SilveryxdUIDB.panels.playerbar.shown ~= false)
        local pbScale = tonumber(SilveryxdUIDB.panels.playerbar.scale) or 1.0
        pbScaleLbl:SetText(string.format("%d%%", math.floor(pbScale * 100 + 0.5)))
        pbWidthLbl:SetText("W: " .. tostring(SilveryxdUIDB.playerBar.width or 165))
        pbModeBtn:SetText(MODE_NAMES[SilveryxdUIDB.playerBar.hpMode or "both"] or "HP: Num + %")
        pbShieldCB:SetChecked(SilveryxdUIDB.playerBar.showShieldText ~= false)
        pbBuffsCB:SetChecked(SilveryxdUIDB.playerBar.showBuffs ~= false)
        pbSprintCB:SetChecked(SilveryxdUIDB.playerBar.showSprint ~= false)
        local shOp = tonumber(SilveryxdUIDB.playerBar.shieldBgAlpha) or 0.42
        local shMb = tonumber(SilveryxdUIDB.playerBar.shieldMeshBright) or 0.88
        shOpLbl:SetText(string.format("Shield Op: %d%%", math.floor(shOp * 100 + 0.5)))
        shMeshLbl:SetText(string.format("Mesh Bright: %d%%", math.floor(shMb * 100 + 0.5)))
    end
end

local function SyncHudAuras()
    hideHudCB:SetChecked(SilveryxdUIDB.hideDefaultHUD ~= false)
    SilveryxdUIDB.targetDebuffs = SilveryxdUIDB.targetDebuffs or { enabled = true, side = "TOP" }
    tgtDebuffCB:SetChecked(SilveryxdUIDB.targetDebuffs.enabled ~= false)
    tgtDebuffSideBtn:SetText(AURA_SIDE_LABELS[SilveryxdUIDB.targetDebuffs.side or "TOP"] or "Pos: Top")
    SilveryxdUIDB.playerBuffs = SilveryxdUIDB.playerBuffs or { enabled = true, side = "TOP" }
    plyBuffCB:SetChecked(SilveryxdUIDB.playerBuffs.enabled ~= false)
    plyBuffSideBtn:SetText(AURA_SIDE_LABELS[SilveryxdUIDB.playerBuffs.side or "TOP"] or "Pos: Top")
    SilveryxdUIDB.playerXP = SilveryxdUIDB.playerXP or { enabled = true, side = "BOTTOM" }
    plyXPCB:SetChecked(SilveryxdUIDB.playerXP.enabled ~= false)
    plyXPSideBtn:SetText(AURA_SIDE_LABELS[SilveryxdUIDB.playerXP.side or "BOTTOM"] or "Pos: Bot")
end

local function SyncChatPage()
    if SilveryxdUIDB.chat then
        chatShowCB:SetChecked(SilveryxdUIDB.panels.chat.shown ~= false)
        local chatSc = tonumber(SilveryxdUIDB.panels.chat.scale) or 1.0
        chatScaleLbl:SetText(string.format("%d%%", math.floor(chatSc * 100 + 0.5)))
        chatAlwaysCB:SetChecked(SilveryxdUIDB.chat.alwaysShow == true)
        chatFontLbl:SetText("Font Size: " .. tostring(SilveryxdUIDB.chat.fontSize or 12))
    end
end

local function SyncPartyPage()
    if SilveryxdUIDB.partyMarks then
        partyShowCB:SetChecked(SilveryxdUIDB.panels.party.shown ~= false)
        local partySc = tonumber(SilveryxdUIDB.panels.party.scale) or 1.0
        partyScaleLbl:SetText(string.format("%d%%", math.floor(partySc * 100 + 0.5)))
        partyBorderCB:SetChecked(SilveryxdUIDB.panels.party.border ~= false)
        local pPartyOp = tonumber(SilveryxdUIDB.panels.party.opacity) or (SilveryxdUIDB.bgAlpha or 0.85)
        partyBgVal:SetText(string.format("%d%%", math.floor(pPartyOp * 100 + 0.5)))
        pmEnableCB:SetChecked(SilveryxdUIDB.partyMarks.enabled ~= false)
        pmNameCB:SetChecked(SilveryxdUIDB.partyMarks.showName ~= false)
        pmSelfCB:SetChecked(SilveryxdUIDB.partyMarks.showSelf == true)
        pmSizeLbl:SetText("Sz: " .. tostring(SilveryxdUIDB.partyMarks.size or 34))
        pmYLbl:SetText("Y: " .. tostring(SilveryxdUIDB.partyMarks.yOffset or 22))
    end
    if SilveryxdUIDB.chestMarks then
        cmEnableCB:SetChecked(SilveryxdUIDB.chestMarks.enabled ~= false)
        cmSizeLbl:SetText("Sz: " .. tostring(SilveryxdUIDB.chestMarks.size or 34))
        cmYLbl:SetText("Y: " .. tostring(SilveryxdUIDB.chestMarks.yOffset or 50))
    end
end

function SilveryxdUI:UpdateConfigWindow()
    if not SilveryxdUIDB then return end

    local cAlpha = tonumber(SilveryxdUIDB.cfgAlpha) or 1.0
    cfgAlphaSlider:SetValue(cAlpha)
    cfgAlphaSliderText:SetText(string.format("Op: %d%%", math.floor(cAlpha * 100 + 0.5)))
    ApplyConfigFrameStyle()

    -- General
    lockCB:SetChecked(SilveryxdUIDB.locked)
    racialPickCB:SetChecked(SilveryxdUIDB.racialPickOnRun ~= false)
    SilveryxdUIDB.grid = SilveryxdUIDB.grid or { enabled = false, size = 32 }
    gridCB:SetChecked(SilveryxdUIDB.grid.enabled == true)
    gridSzLbl:SetText("Sz: " .. tostring(SilveryxdUIDB.grid.size or 32))
    local bgA = (SilveryxdUIDB.bgAlpha or 0.85)
    alphaValText:SetText(string.format("Panel Opacity: %d%%", math.floor(bgA * 100 + 0.5)))
    panelAlphaSlider:SetValue(bgA)
    local pTipScale = (SilveryxdUIDB.party and tonumber(SilveryxdUIDB.party.tooltipScale)) or 1.0
    partyTipText:SetText(string.format("Party Tooltip: %d%%", math.floor(pTipScale * 100 + 0.5)))

    -- Nameplates
    SyncNameplatesPage()

    -- Player HUD
    SyncHudPlayerBar()

    -- HUD Frames
    for hRIdx = 1, table.getn(hudFrameRows) do
        local hR = hudFrameRows[hRIdx]
        local hCfg = SilveryxdUIDB.panels[hR.id]
        if hCfg then
            hR.cb:SetChecked(hCfg.shown ~= false)
            local hSnapLabel = "Snap: Free"
            if hCfg.snapTo and SilveryxdUI.modules[hCfg.snapTo] then
                hSnapLabel = "-> " .. SilveryxdUI.modules[hCfg.snapTo].title
            end
            hR.snapBtn:SetText(hSnapLabel)
            local hSideLabels = { TOP = "Top", BOTTOM = "Bot", LEFT = "Left", RIGHT = "Right" }
            hR.sideBtn:SetText(hSideLabels[hCfg.snapSide or "BOTTOM"] or "Bot")
            local hScale = tonumber(hCfg.scale) or 1.0
            hR.sLbl:SetText(string.format("%d%%", math.floor(hScale * 100 + 0.5)))
        end
    end

    SyncHudAuras()

    -- Chat
    SyncChatPage()

    -- Party Marks
    SyncPartyPage()

    -- Spell Tracker
    if SilveryxdUIDB.spellCols then
        for key, cb in pairs(colCBs) do
            cb:SetChecked(SilveryxdUIDB.spellCols[key] ~= false)
        end
        local rSc = tonumber(SilveryxdUIDB.spellCols.ringScale) or 1.0
        ringScaleLbl:SetText(string.format("Size: %d%%", math.floor(rSc * 100 + 0.5)))
    end

    -- Modules
    BuildModuleRows()
    UpdateModRows(moduleRows)

    -- Damage Meter
    meterBorderCB:SetChecked(SilveryxdUIDB.meterBorder ~= false)
    SetMeterOpSlider(meterHeaderSl, meterHeaderTxt, "meterHeaderOp", 0.40)
    SetMeterOpSlider(meterPanelSl, meterPanelTxt, "meterPanelOp", 0.85)
    BuildMeterRows()
    UpdateModRows(meterRows)
end

-- ═══════════════════════════════════════════════════════════════════
--  MINIMAP BUTTON
-- ═══════════════════════════════════════════════════════════════════
-- Parented to UIParent (NOT Minimap): a child of a hidden frame can
-- never show, and a frame anchored to a hidden frame is not drawn —
-- so if the Minimap module is toggled OFF the button has to live on
-- UIParent and follow the map's LIVE position (see RefreshMinimapButton
-- below), which holds while the map is hidden too.
local mmBtn = CreateFrame("Button", "SilveryxdUIMinimapButton", UIParent)
mmBtn:SetWidth(33); mmBtn:SetHeight(33)
mmBtn:SetFrameStrata("MEDIUM")
mmBtn:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 400, 300)
mmBtn:SetMovable(true); mmBtn:RegisterForDrag("LeftButton")
mmBtn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local mmIcon = mmBtn:CreateTexture(nil, "BACKGROUND")
mmIcon:SetWidth(21); mmIcon:SetHeight(21)
mmIcon:SetPoint("CENTER", mmBtn, "CENTER", 0, 1)
mmIcon:SetTexture(CUSTOM_MINIMAP_ICON)

local mmBorder = mmBtn:CreateTexture(nil, "OVERLAY")
mmBorder:SetWidth(56); mmBorder:SetHeight(56)
mmBorder:SetPoint("TOPLEFT", mmBtn, "TOPLEFT", -2, 2)
mmBorder:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

function SilveryxdUI:RefreshMinimapButton()
    if not SilveryxdUIDB then return end
    mmIcon:SetTexture(CUSTOM_MINIMAP_ICON)
    -- Survive the Minimap being hidden (module OFF): re-parent to
    -- UIParent if anything put us back on the map, then anchor at the
    -- map's live ABSOLUTE position (a hidden frame keeps its layout, so
    -- GetCenter still resolves) — never relative to the map itself.
    if mmBtn:GetParent() ~= UIParent then
        pcall(mmBtn.SetParent, mmBtn, UIParent)
    end
    local mm = getglobal("Minimap")
    if type(mm) == "table" and type(mm.GetFrameStratum) == "function" then
        local okS, st = pcall(mm.GetFrameStratum, mm)
        if okS and type(st) == "string" then
            mmBtn:SetFrameStrata(st)
        end
        local okL, ml = pcall(mm.GetFrameLevel, mm)
        if okL and type(ml) == "number" then
            mmBtn:SetFrameLevel(ml + 5)
        end
    end
    local anchored = false
    if type(mm) == "table" and type(mm.GetCenter) == "function" then
        local ok, cx, cy = pcall(mm.GetCenter, mm)
        if ok and type(cx) == "number" and type(cy) == "number" then
            local hw = (mm:GetWidth() or 100) / 2
            local hh = (mm:GetHeight() or 100) / 2
            mmBtn:ClearAllPoints()
            mmBtn:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", cx - hw + 2, cy + hh - 2)
            anchored = true
        end
    end
    if not anchored then
        local pos = SilveryxdUIDB.minimapPos
        if type(pos) == "table" and type(pos.x) == "number" and type(pos.y) == "number" then
            mmBtn:ClearAllPoints()
            mmBtn:SetPoint(pos.point or "TOPLEFT", UIParent, "BOTTOMLEFT", pos.x, pos.y)
        end
    end
    if not mmBtn:IsShown() then mmBtn:Show() end
end

mmBtn:SetScript("OnDragStart", function(self)
    if SilveryxdUIDB and SilveryxdUIDB.locked then return end
    self:StartMoving()
end)
mmBtn:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    if SilveryxdUIDB then
        local p, _, rp, x, y = self:GetPoint()
        SilveryxdUIDB.minimapPos = { point = p, relPoint = rp, x = x, y = y }
    end
end)
mmBtn:SetScript("OnClick", function()
    if cfgFrame:IsShown() then
        cfgFrame:Hide()
    else
        SilveryxdUI:UpdateConfigWindow()
        cfgFrame:Show()
    end
end)
mmBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("|cff66ccffSilveryxdUI|r |cff88ddffv" .. ADDON_VERSION .. "|r")
    GameTooltip:AddLine("Click to open Control Panel (/sui)", 1, 1, 1)
    GameTooltip:AddLine("Drag to move button (when unlocked)", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end)
mmBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- ═══════════════════════════════════════════════════════════════════
--  INIT
-- ═══════════════════════════════════════════════════════════════════
local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("ADDON_LOADED")
initFrame:SetScript("OnEvent", function(self, ev, addonName)
    if ev == "ADDON_LOADED" and addonName == "SilveryxdUI" then
        SilveryxdUI:InitDB()
        ApplyConfigFrameStyle()
        SilveryxdUI:UpdateAlignmentGrid()
        SilveryxdUI:RefreshMinimapButton()
        if SilveryxdUI.LayoutTargetDebuffs then SilveryxdUI:LayoutTargetDebuffs() end
        if SilveryxdUI.LayoutPlayerXPBar then SilveryxdUI:LayoutPlayerXPBar() end
        if SilveryxdUI.LayoutPlayerBuffs then SilveryxdUI:LayoutPlayerBuffs() end
        if SilveryxdUI.ApplyDefaultHUDVisibility then SilveryxdUI:ApplyDefaultHUDVisibility() end
        if SilveryxdUI.RefreshButtonTheme then SilveryxdUI:RefreshButtonTheme() end
        if SilveryxdUI.RefreshLevelUpButton then SilveryxdUI:RefreshLevelUpButton() end
        if SilveryxdUI.UpdateSpellColumns then SilveryxdUI:UpdateSpellColumns() end
        if SilveryxdUI.UpdatePlayerBarStyle then SilveryxdUI:UpdatePlayerBarStyle() end
        if SilveryxdUI.RefreshChatBox then SilveryxdUI:RefreshChatBox() end
        if SilveryxdUI.RefreshPartyMarks then SilveryxdUI:RefreshPartyMarks() end
        BuildModuleRows()
        BuildMeterRows()
        SilveryxdUI:RefreshAllLayouts()
        SelectCategory("general")
        SilveryxdUI:Print("|cff88ddffv" .. ADDON_VERSION .. "|r loaded! Type |cffffd100/sui|r or click the minimap button to configure.")
    end
end)

-- ═══════════════════════════════════════════════════════════════════
--  SLASH COMMAND
-- ═══════════════════════════════════════════════════════════════════
SLASH_SILVERYXDUI1 = "/sui"
SLASH_SILVERYXDUI2 = "/silveryxdui"
SlashCmdList["SILVERYXDUI"] = function(msg)
    local c = string.lower(msg or "")
    if c == "help" then
        SilveryxdUI:Print("|cff88ddff/sui|r — help | lock | reset | bandcal [L T R] [off]")
        return
    end
    if c == "lock" then
        SilveryxdUIDB.locked = not SilveryxdUIDB.locked
        ApplyConfigFrameStyle()
        SilveryxdUI:RefreshAllLayouts(); SilveryxdUI:UpdateConfigWindow()
        SilveryxdUI:Print(SilveryxdUIDB.locked and "All windows locked." or "All windows unlocked.")
    elseif c == "reset" then
        SilveryxdUI:ResetAllDefaults(); SilveryxdUI:UpdateConfigWindow()
        SilveryxdUI:Print("Reset to default layout.")
    elseif string.find(c, "^bandcal off") then
        SilveryxdUI:SetBandCalib(false)
    elseif string.find(c, "^bandcal") then
        -- Optional: /sui bandcal <left> <top> <right> (px inward from the
        -- window edge; negative = OUTWARD, e.g. "3 -2 3"). %-? keeps the
        -- minus sign — a bare %d+ pattern would silently read -2 as 2.
        local nums = {}
        for v in string.gfind(c, "%-?%d+") do
            if table.getn(nums) < 3 then
                table.insert(nums, tonumber(v))
            end
        end
        SilveryxdUI:SetBandCalib(true, nums[1] or 0, nums[2] or 0, nums[3] or 0)
    else
        if cfgFrame:IsShown() then
            cfgFrame:Hide()
        else
            SilveryxdUI:UpdateConfigWindow()
            cfgFrame:Show()
        end
    end
end
