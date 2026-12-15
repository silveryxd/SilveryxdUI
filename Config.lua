local ADDON_VERSION = (GetAddOnMetadata and GetAddOnMetadata("SilveryxdUI", "Version")) or "1.0"
local CUSTOM_MINIMAP_ICON = "Interface\\AddOns\\SilveryxdUI\\SilveryxdIcon"

local cfgFrame = CreateFrame("Frame", "SilveryxdUIConfigFrame", UIParent)
cfgFrame:SetWidth(485); cfgFrame:SetHeight(695); cfgFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
cfgFrame:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false, edgeSize = 14, insets = { left = 4, right = 4, top = 4, bottom = 4 }
})
cfgFrame:SetBackdropColor(0.05, 0.05, 0.08, 1.0)
cfgFrame:SetFrameStrata("FULLSCREEN_DIALOG")
cfgFrame:SetFrameLevel(100)
cfgFrame:SetMovable(true); cfgFrame:EnableMouse(true); cfgFrame:RegisterForDrag("LeftButton")
cfgFrame:SetScript("OnDragStart", function(self) self:StartMoving() end)
cfgFrame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
cfgFrame:Hide()

local function ApplyConfigFrameAlpha()
    local a = (SilveryxdUIDB and tonumber(SilveryxdUIDB.cfgAlpha)) or 1.0
    a = math.max(0.20, math.min(1.00, a))
    cfgFrame:SetBackdropColor(0.05, 0.05, 0.08, a)
end

local hdr = cfgFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
hdr:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 16, -14)
hdr:SetText("|cff66ccffSilveryxdUI|r |cff88ddffv" .. ADDON_VERSION .. "|r  |cffaaaaaaControl Panel|r")

local closeBtn = CreateFrame("Button", nil, cfgFrame, "UIPanelCloseButton")
closeBtn:SetPoint("TOPRIGHT", cfgFrame, "TOPRIGHT", -4, -4)

local cfgAlphaSlider = CreateFrame("Slider", "SilveryxdUICfgAlphaSlider", cfgFrame, "OptionsSliderTemplate")
cfgAlphaSlider:SetWidth(105)
cfgAlphaSlider:SetHeight(14)
cfgAlphaSlider:SetPoint("RIGHT", closeBtn, "LEFT", -10, -6)
cfgAlphaSlider:SetMinMaxValues(0.25, 1.00)
cfgAlphaSlider:SetValueStep(0.05)
getglobal(cfgAlphaSlider:GetName() .. "Low"):SetText("")
getglobal(cfgAlphaSlider:GetName() .. "High"):SetText("")
local cfgAlphaSliderText = getglobal(cfgAlphaSlider:GetName() .. "Text")
cfgAlphaSliderText:SetFontObject("GameFontHighlightSmall")
cfgAlphaSlider:SetScript("OnValueChanged", function(self)
    local val = math.floor((self:GetValue() or 1.0) * 100 + 0.5) / 100
    if SilveryxdUIDB then
        SilveryxdUIDB.cfgAlpha = val
    end
    cfgAlphaSliderText:SetText(string.format("Opacity: %d%%", math.floor(val * 100 + 0.5)))
    ApplyConfigFrameAlpha()
end)

local lockCB = CreateFrame("CheckButton", "SilveryxdUILockCB", cfgFrame, "UICheckButtonTemplate")
lockCB:SetWidth(22); lockCB:SetHeight(22)
lockCB:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 14, -44)
local lockCBTxt = getglobal(lockCB:GetName() .. "Text")
lockCBTxt:SetFontObject("GameFontHighlightSmall"); lockCBTxt:SetText("Lock Windows")
lockCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.locked = self:GetChecked() and true or false
    SilveryxdUI:RefreshAllLayouts()
end)

local gridCB = CreateFrame("CheckButton", "SilveryxdUIGridCB", cfgFrame, "UICheckButtonTemplate")
gridCB:SetWidth(22); gridCB:SetHeight(22)
gridCB:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 122, -44)
local gridCBTxt = getglobal(gridCB:GetName() .. "Text")
gridCBTxt:SetFontObject("GameFontHighlightSmall"); gridCBTxt:SetText("Grid")
gridCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.grid.enabled = self:GetChecked() and true or false
    SilveryxdUI:UpdateAlignmentGrid()
end)

local gridSzLbl = cfgFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
gridSzLbl:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 176, -49)

local gridSzDown = SilveryxdUI:CreateButton(cfgFrame, 18, 18, "-")
gridSzDown:SetPoint("LEFT", gridSzLbl, "RIGHT", 3, 0)
gridSzDown:SetScript("OnClick", function()
    SilveryxdUIDB.grid.size = math.max(16, (tonumber(SilveryxdUIDB.grid.size) or 32) - 8)
    SilveryxdUI:UpdateAlignmentGrid()
    SilveryxdUI:UpdateConfigWindow()
end)

local gridSzUp = SilveryxdUI:CreateButton(cfgFrame, 18, 18, "+")
gridSzUp:SetPoint("LEFT", gridSzDown, "RIGHT", 2, 0)
gridSzUp:SetScript("OnClick", function()
    SilveryxdUIDB.grid.size = math.min(128, (tonumber(SilveryxdUIDB.grid.size) or 32) + 8)
    SilveryxdUI:UpdateAlignmentGrid()
    SilveryxdUI:UpdateConfigWindow()
end)

local alphaValText = cfgFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
alphaValText:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 268, -49)

local alphaDown = SilveryxdUI:CreateButton(cfgFrame, 18, 18, "-")
alphaDown:SetPoint("LEFT", alphaValText, "RIGHT", 3, 0)
alphaDown:SetScript("OnClick", function()
    SilveryxdUIDB.bgAlpha = math.max(0.00, math.floor(((SilveryxdUIDB.bgAlpha or 0.85) - 0.01) * 100 + 0.5) / 100)
    SilveryxdUI:RefreshAllLayouts()
    SilveryxdUI:UpdateConfigWindow()
end)

local alphaUp = SilveryxdUI:CreateButton(cfgFrame, 18, 18, "+")
alphaUp:SetPoint("LEFT", alphaDown, "RIGHT", 2, 0)
alphaUp:SetScript("OnClick", function()
    SilveryxdUIDB.bgAlpha = math.min(1.00, math.floor(((SilveryxdUIDB.bgAlpha or 0.85) + 0.01) * 100 + 0.5) / 100)
    SilveryxdUI:RefreshAllLayouts()
    SilveryxdUI:UpdateConfigWindow()
end)

local partyTipText = cfgFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
partyTipText:SetPoint("LEFT", alphaUp, "RIGHT", 6, 0)

local partyTipDown = SilveryxdUI:CreateButton(cfgFrame, 18, 18, "-")
partyTipDown:SetPoint("LEFT", partyTipText, "RIGHT", 3, 0)
partyTipDown:SetScript("OnClick", function()
    SilveryxdUIDB.party = SilveryxdUIDB.party or {}
    local cur = tonumber(SilveryxdUIDB.party.tooltipScale) or 1.0
    SilveryxdUIDB.party.tooltipScale = math.max(0.70, math.floor((cur - 0.05) * 100 + 0.5) / 100)
    SilveryxdUI:UpdateConfigWindow()
end)

local partyTipUp = SilveryxdUI:CreateButton(cfgFrame, 18, 18, "+")
partyTipUp:SetPoint("LEFT", partyTipDown, "RIGHT", 2, 0)
partyTipUp:SetScript("OnClick", function()
    SilveryxdUIDB.party = SilveryxdUIDB.party or {}
    local cur = tonumber(SilveryxdUIDB.party.tooltipScale) or 1.0
    SilveryxdUIDB.party.tooltipScale = math.min(2.00, math.floor((cur + 0.05) * 100 + 0.5) / 100)
    SilveryxdUI:UpdateConfigWindow()
end)

local plateHdr = cfgFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
plateHdr:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 16, -78)
plateHdr:SetText("Nameplates & Theme Colors")

local plateEnableCB = CreateFrame("CheckButton", "SilveryxdUIPlateEnableCB", cfgFrame, "UICheckButtonTemplate")
plateEnableCB:SetWidth(22); plateEnableCB:SetHeight(22)
plateEnableCB:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 14, -98)
local plateEnableTxt = getglobal(plateEnableCB:GetName() .. "Text")
plateEnableTxt:SetFontObject("GameFontHighlightSmall"); plateEnableTxt:SetText("Hide Trash")
plateEnableCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.plates.enabled = self:GetChecked() and true or false
end)

local plateClickCB = CreateFrame("CheckButton", "SilveryxdUIPlateClickCB", cfgFrame, "UICheckButtonTemplate")
plateClickCB:SetWidth(22); plateClickCB:SetHeight(22)
plateClickCB:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 104, -98)
local plateClickTxt = getglobal(plateClickCB:GetName() .. "Text")
plateClickTxt:SetFontObject("GameFontHighlightSmall"); plateClickTxt:SetText("Click-Through")
plateClickCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.plates.clickThrough = self:GetChecked() and true or false
end)

local plateDebuffsCB = CreateFrame("CheckButton", "SilveryxdUIPlateDebuffsCB", cfgFrame, "UICheckButtonTemplate")
plateDebuffsCB:SetWidth(22); plateDebuffsCB:SetHeight(22)
plateDebuffsCB:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 206, -98)
local plateDebuffsTxt = getglobal(plateDebuffsCB:GetName() .. "Text")
plateDebuffsTxt:SetFontObject("GameFontHighlightSmall"); plateDebuffsTxt:SetText("Debuffs")
plateDebuffsCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.plates.showDebuffs = self:GetChecked() and true or false
end)

local plateDebuffSzLbl = cfgFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
plateDebuffSzLbl:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 284, -103)

local plateDebuffSzDown = SilveryxdUI:CreateButton(cfgFrame, 18, 18, "-")
plateDebuffSzDown:SetPoint("LEFT", plateDebuffSzLbl, "RIGHT", 4, 0)
plateDebuffSzDown:SetScript("OnClick", function()
    SilveryxdUIDB.plates.debuffSize = math.max(12, (tonumber(SilveryxdUIDB.plates.debuffSize) or 16) - 2)
    SilveryxdUI:UpdateConfigWindow()
end)

local plateDebuffSzUp = SilveryxdUI:CreateButton(cfgFrame, 18, 18, "+")
plateDebuffSzUp:SetPoint("LEFT", plateDebuffSzDown, "RIGHT", 2, 0)
plateDebuffSzUp:SetScript("OnClick", function()
    SilveryxdUIDB.plates.debuffSize = math.min(36, (tonumber(SilveryxdUIDB.plates.debuffSize) or 16) + 2)
    SilveryxdUI:UpdateConfigWindow()
end)

local swatches = {}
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

local SWATCH_DEFS = {
    { group = "plates",     key = "elite",     label = "Elite",      x = 18,  y = -134 },
    { group = "plates",     key = "guardian",  label = "Guardian",   x = 128, y = -134 },
    { group = "plates",     key = "boss",      label = "Boss",       x = 248, y = -134 },
    { group = "levelUpBtn", key = "color",     label = "Level-Up",   x = 358, y = -134 },
    { group = "theme",      key = "btnBg",     label = "Btn Fill",   x = 18,  y = -160 },
    { group = "theme",      key = "btnBorder", label = "Btn Border", x = 158, y = -160 },
    { group = "theme",      key = "btnHover",  label = "Btn Hover",  x = 298, y = -160 },
}
for i = 1, table.getn(SWATCH_DEFS) do
    local sd = SWATCH_DEFS[i]
    local btn = CreateFrame("Button", nil, cfgFrame)
    btn:SetWidth(20); btn:SetHeight(20); btn:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", sd.x, sd.y)
    btn:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 8 })
    local tex = btn:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -2); tex:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
    tex:SetTexture(1, 1, 1, 1)
    btn.tex = tex
    btn:SetScript("OnClick", function()
        OpenSwatchColorPicker(SilveryxdUIDB[sd.group], sd.key)
    end)

    local lbl = cfgFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lbl:SetPoint("LEFT", btn, "RIGHT", 6, 0); lbl:SetText(sd.label)
    swatches[sd.group .. "_" .. sd.key] = tex
end

local pbHdr = cfgFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
pbHdr:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 16, -194)
pbHdr:SetText("Player Health Bar")

local pbWidthLbl = cfgFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
pbWidthLbl:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 16, -218)

local pbWDown = SilveryxdUI:CreateButton(cfgFrame, 20, 20, "-")
pbWDown:SetPoint("LEFT", pbWidthLbl, "RIGHT", 4, 0)
pbWDown:SetScript("OnClick", function()
    SilveryxdUIDB.playerBar.width = math.max(90, (tonumber(SilveryxdUIDB.playerBar.width) or 165) - 5)
    if SilveryxdUI.UpdatePlayerBarStyle then SilveryxdUI:UpdatePlayerBarStyle() end
    SilveryxdUI:RefreshAllLayouts(); SilveryxdUI:UpdateConfigWindow()
end)

local pbWUp = SilveryxdUI:CreateButton(cfgFrame, 20, 20, "+")
pbWUp:SetPoint("LEFT", pbWDown, "RIGHT", 2, 0)
pbWUp:SetScript("OnClick", function()
    SilveryxdUIDB.playerBar.width = math.min(350, (tonumber(SilveryxdUIDB.playerBar.width) or 165) + 5)
    if SilveryxdUI.UpdatePlayerBarStyle then SilveryxdUI:UpdatePlayerBarStyle() end
    SilveryxdUI:RefreshAllLayouts(); SilveryxdUI:UpdateConfigWindow()
end)

local pbModeBtn = SilveryxdUI:CreateButton(cfgFrame, 98, 20, "HP: Num + %")
pbModeBtn:SetPoint("LEFT", pbWUp, "RIGHT", 4, 0)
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

local pbShieldCB = CreateFrame("CheckButton", "SilveryxdUIPBShieldCB", cfgFrame, "UICheckButtonTemplate")
pbShieldCB:SetWidth(20); pbShieldCB:SetHeight(20); pbShieldCB:SetPoint("LEFT", pbModeBtn, "RIGHT", 2, 0)
local pbShieldTxt = getglobal(pbShieldCB:GetName() .. "Text")
pbShieldTxt:SetFontObject("GameFontHighlightSmall"); pbShieldTxt:SetText("Shield")
pbShieldCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.playerBar.showShieldText = self:GetChecked() and true or false
end)

local pbBuffsCB = CreateFrame("CheckButton", "SilveryxdUIPBBuffsCB", cfgFrame, "UICheckButtonTemplate")
pbBuffsCB:SetWidth(20); pbBuffsCB:SetHeight(20); pbBuffsCB:SetPoint("LEFT", pbShieldCB, "RIGHT", 38, 0)
local pbBuffsTxt = getglobal(pbBuffsCB:GetName() .. "Text")
pbBuffsTxt:SetFontObject("GameFontHighlightSmall"); pbBuffsTxt:SetText("Buffs")
pbBuffsCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.playerBar.showBuffs = self:GetChecked() and true or false
    if SilveryxdUI.UpdatePlayerBarStyle then SilveryxdUI:UpdatePlayerBarStyle() end
end)

local pbSprintCB = CreateFrame("CheckButton", "SilveryxdUIPBSprintCB", cfgFrame, "UICheckButtonTemplate")
pbSprintCB:SetWidth(20); pbSprintCB:SetHeight(20); pbSprintCB:SetPoint("LEFT", pbBuffsCB, "RIGHT", 34, 0)
local pbSprintTxt = getglobal(pbSprintCB:GetName() .. "Text")
pbSprintTxt:SetFontObject("GameFontHighlightSmall"); pbSprintTxt:SetText("Sprint")
pbSprintCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.playerBar.showSprint = self:GetChecked() and true or false
    if SilveryxdUI.UpdatePlayerBarStyle then SilveryxdUI:UpdatePlayerBarStyle() end
end)

local chatHdr = cfgFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
chatHdr:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 16, -246)
chatHdr:SetText("Chat Box")

local chatAlwaysCB = CreateFrame("CheckButton", "SilveryxdUIChatAlwaysCB", cfgFrame, "UICheckButtonTemplate")
chatAlwaysCB:SetWidth(20); chatAlwaysCB:SetHeight(20); chatAlwaysCB:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 14, -264)
local chatAlwaysTxt = getglobal(chatAlwaysCB:GetName() .. "Text")
chatAlwaysTxt:SetFontObject("GameFontHighlightSmall"); chatAlwaysTxt:SetText("Always Show Chat Chrome")
chatAlwaysCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.chat.alwaysShow = self:GetChecked() and true or false
end)

local chatFontLbl = cfgFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
chatFontLbl:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 220, -268)

local chatFDown = SilveryxdUI:CreateButton(cfgFrame, 20, 20, "-")
chatFDown:SetPoint("LEFT", chatFontLbl, "RIGHT", 6, 0)
chatFDown:SetScript("OnClick", function()
    SilveryxdUIDB.chat.fontSize = math.max(9, (tonumber(SilveryxdUIDB.chat.fontSize) or 12) - 1)
    if SilveryxdUI.RefreshChatBox then SilveryxdUI:RefreshChatBox() end
    SilveryxdUI:UpdateConfigWindow()
end)

local chatFUp = SilveryxdUI:CreateButton(cfgFrame, 20, 20, "+")
chatFUp:SetPoint("LEFT", chatFDown, "RIGHT", 3, 0)
chatFUp:SetScript("OnClick", function()
    SilveryxdUIDB.chat.fontSize = math.min(22, (tonumber(SilveryxdUIDB.chat.fontSize) or 12) + 1)
    if SilveryxdUI.RefreshChatBox then SilveryxdUI:RefreshChatBox() end
    SilveryxdUI:UpdateConfigWindow()
end)

local pmHdr = cfgFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
pmHdr:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 16, -296)
pmHdr:SetText("Party Class Marks")

local pmEnableCB = CreateFrame("CheckButton", "SilveryxdUIPMEnableCB", cfgFrame, "UICheckButtonTemplate")
pmEnableCB:SetWidth(20); pmEnableCB:SetHeight(20); pmEnableCB:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 14, -314)
local pmEnableTxt = getglobal(pmEnableCB:GetName() .. "Text")
pmEnableTxt:SetFontObject("GameFontHighlightSmall"); pmEnableTxt:SetText("Enable")
pmEnableCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.partyMarks.enabled = self:GetChecked() and true or false
    if SilveryxdUI.RefreshPartyMarks then SilveryxdUI:RefreshPartyMarks() end
end)

local pmNameCB = CreateFrame("CheckButton", "SilveryxdUIPMNameCB", cfgFrame, "UICheckButtonTemplate")
pmNameCB:SetWidth(20); pmNameCB:SetHeight(20); pmNameCB:SetPoint("LEFT", pmEnableCB, "RIGHT", 42, 0)
local pmNameTxt = getglobal(pmNameCB:GetName() .. "Text")
pmNameTxt:SetFontObject("GameFontHighlightSmall"); pmNameTxt:SetText("Names")
pmNameCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.partyMarks.showName = self:GetChecked() and true or false
    if SilveryxdUI.RefreshPartyMarks then SilveryxdUI:RefreshPartyMarks() end
end)

local pmSelfCB = CreateFrame("CheckButton", "SilveryxdUIPMSelfCB", cfgFrame, "UICheckButtonTemplate")
pmSelfCB:SetWidth(20); pmSelfCB:SetHeight(20); pmSelfCB:SetPoint("LEFT", pmNameCB, "RIGHT", 42, 0)
local pmSelfTxt = getglobal(pmSelfCB:GetName() .. "Text")
pmSelfTxt:SetFontObject("GameFontHighlightSmall"); pmSelfTxt:SetText("Self")
pmSelfCB:SetScript("OnClick", function(self)
    SilveryxdUIDB.partyMarks.showSelf = self:GetChecked() and true or false
    if SilveryxdUI.RefreshPartyMarks then SilveryxdUI:RefreshPartyMarks() end
end)

local pmSizeLbl = cfgFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
pmSizeLbl:SetPoint("LEFT", pmSelfCB, "RIGHT", 32, 0)

local pmSzDown = SilveryxdUI:CreateButton(cfgFrame, 18, 18, "-")
pmSzDown:SetPoint("LEFT", pmSizeLbl, "RIGHT", 4, 0)
pmSzDown:SetScript("OnClick", function()
    SilveryxdUIDB.partyMarks.size = math.max(18, (tonumber(SilveryxdUIDB.partyMarks.size) or 34) - 2)
    SilveryxdUI:UpdateConfigWindow()
end)

local pmSzUp = SilveryxdUI:CreateButton(cfgFrame, 18, 18, "+")
pmSzUp:SetPoint("LEFT", pmSzDown, "RIGHT", 2, 0)
pmSzUp:SetScript("OnClick", function()
    SilveryxdUIDB.partyMarks.size = math.min(64, (tonumber(SilveryxdUIDB.partyMarks.size) or 34) + 2)
    SilveryxdUI:UpdateConfigWindow()
end)

local pmYLbl = cfgFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
pmYLbl:SetPoint("LEFT", pmSzUp, "RIGHT", 8, 0)

local pmYDown = SilveryxdUI:CreateButton(cfgFrame, 18, 18, "-")
pmYDown:SetPoint("LEFT", pmYLbl, "RIGHT", 4, 0)
pmYDown:SetScript("OnClick", function()
    SilveryxdUIDB.partyMarks.yOffset = math.max(-40, (tonumber(SilveryxdUIDB.partyMarks.yOffset) or 22) - 4)
    SilveryxdUI:UpdateConfigWindow()
end)

local pmYUp = SilveryxdUI:CreateButton(cfgFrame, 18, 18, "+")
pmYUp:SetPoint("LEFT", pmYDown, "RIGHT", 2, 0)
pmYUp:SetScript("OnClick", function()
    SilveryxdUIDB.partyMarks.yOffset = math.min(100, (tonumber(SilveryxdUIDB.partyMarks.yOffset) or 22) + 4)
    SilveryxdUI:UpdateConfigWindow()
end)

local colHdr = cfgFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
colHdr:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 16, -346)
colHdr:SetText("Spell Tracker Columns & Range Ring")

local colCBs = {}
local COL_OPTS = {
    { key = "tgt",  label = "Targets", x = 14 },
    { key = "rng",  label = "Range",   x = 80 },
    { key = "aoe",  label = "AoE",     x = 142 },
    { key = "dur",  label = "Dur",     x = 192 },
    { key = "cd",   label = "CD",      x = 238 },
    { key = "ring", label = "Ring",    x = 282 },
}
for i = 1, table.getn(COL_OPTS) do
    local opt = COL_OPTS[i]
    local cb = CreateFrame("CheckButton", "SilveryxdUIColCB" .. opt.key, cfgFrame, "UICheckButtonTemplate")
    cb:SetWidth(22); cb:SetHeight(22)
    cb:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", opt.x, -364)
    local txt = getglobal(cb:GetName() .. "Text")
    txt:SetFontObject("GameFontHighlightSmall"); txt:SetText(opt.label)
    cb:SetScript("OnClick", function(self)
        SilveryxdUIDB.spellCols[opt.key] = self:GetChecked() and true or false
        if SilveryxdUI.UpdateSpellColumns then SilveryxdUI:UpdateSpellColumns() end
        SilveryxdUI:RefreshAllLayouts()
    end)
    colCBs[opt.key] = cb
end

local ringScaleLbl = cfgFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
ringScaleLbl:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 336, -369)

local ringScaleDown = SilveryxdUI:CreateButton(cfgFrame, 18, 18, "-")
ringScaleDown:SetPoint("LEFT", ringScaleLbl, "RIGHT", 4, 0)
ringScaleDown:SetScript("OnClick", function()
    local cur = tonumber(SilveryxdUIDB.spellCols.ringScale) or 1.0
    SilveryxdUIDB.spellCols.ringScale = math.max(0.50, math.floor((cur - 0.05) * 100 + 0.5) / 100)
    SilveryxdUI:UpdateConfigWindow()
end)

local ringScaleUp = SilveryxdUI:CreateButton(cfgFrame, 18, 18, "+")
ringScaleUp:SetPoint("LEFT", ringScaleDown, "RIGHT", 2, 0)
ringScaleUp:SetScript("OnClick", function()
    local cur = tonumber(SilveryxdUIDB.spellCols.ringScale) or 1.0
    SilveryxdUIDB.spellCols.ringScale = math.min(2.00, math.floor((cur + 0.05) * 100 + 0.5) / 100)
    SilveryxdUI:UpdateConfigWindow()
end)

local modHdr = cfgFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
modHdr:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 16, -396)
modHdr:SetText("Modules  (Show / Snap Target / Scale)")

local moduleRows = {}
local function BuildModuleRows()
    local order = SilveryxdUI.moduleOrder
    for i = 1, table.getn(order) do
        local id = order[i]
        local mod = SilveryxdUI.modules[id]
        if not moduleRows[i] then
            local row = CreateFrame("Frame", nil, cfgFrame)
            row:SetHeight(25)
            row:SetPoint("TOPLEFT", cfgFrame, "TOPLEFT", 14, -416 - (i - 1) * 28)
            row:SetPoint("TOPRIGHT", cfgFrame, "TOPRIGHT", -14, -416 - (i - 1) * 28)

            local cb = CreateFrame("CheckButton", "SilveryxdUIModCB" .. i, row, "UICheckButtonTemplate")
            cb:SetPoint("LEFT", row, "LEFT", 0, 0)
            local cbTxt = getglobal(cb:GetName() .. "Text")
            cbTxt:SetText(mod.title)
            cb:SetScript("OnClick", function(self)
                SilveryxdUIDB.panels[id].shown = self:GetChecked() and true or false
                SilveryxdUI:RefreshAllLayouts()
            end)

            local snapBtn = SilveryxdUI:CreateButton(row, 115, 20, "Snap: Free")
            snapBtn:SetPoint("LEFT", row, "LEFT", 160, 0)
            snapBtn:SetScript("OnClick", function()
                local choices = { "none" }
                for j = 1, table.getn(order) do
                    if order[j] ~= id then table.insert(choices, order[j]) end
                end
                local cur = SilveryxdUIDB.panels[id].snapTo or "none"
                local nextIdx = 1
                for j = 1, table.getn(choices) do
                    if choices[j] == cur then nextIdx = j + 1; break end
                end
                if nextIdx > table.getn(choices) then nextIdx = 1 end
                local picked = choices[nextIdx]
                SilveryxdUIDB.panels[id].snapTo = (picked == "none") and nil or picked
                SilveryxdUI:RefreshAllLayouts()
                SilveryxdUI:UpdateConfigWindow()
            end)

            local sDown = SilveryxdUI:CreateButton(row, 20, 20, "-")
            sDown:SetPoint("LEFT", snapBtn, "RIGHT", 8, 0)
            sDown:SetScript("OnClick", function()
                local c = SilveryxdUIDB.panels[id]
                c.scale = math.max(0.60, math.floor(((c.scale or 1.0) - 0.01) * 100 + 0.5) / 100)
                SilveryxdUI:RefreshAllLayouts(); SilveryxdUI:UpdateConfigWindow()
            end)

            local sLbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            sLbl:SetWidth(42); sLbl:SetPoint("LEFT", sDown, "RIGHT", 2, 0); sLbl:SetJustifyH("CENTER")

            local sUp = SilveryxdUI:CreateButton(row, 20, 20, "+")
            sUp:SetPoint("LEFT", sLbl, "RIGHT", 2, 0)
            sUp:SetScript("OnClick", function()
                local c = SilveryxdUIDB.panels[id]
                c.scale = math.min(2.00, math.floor(((c.scale or 1.0) + 0.01) * 100 + 0.5) / 100)
                SilveryxdUI:RefreshAllLayouts(); SilveryxdUI:UpdateConfigWindow()
            end)

            moduleRows[i] = { id = id, cb = cb, snapBtn = snapBtn, sLbl = sLbl }
        end
    end
    cfgFrame:SetHeight(474 + table.getn(order) * 28)
end

local clearCritsBtn = SilveryxdUI:CreateButton(cfgFrame, 120, 22, "Clear Crits")
clearCritsBtn:SetPoint("BOTTOMLEFT", cfgFrame, "BOTTOMLEFT", 16, 14)
clearCritsBtn:SetScript("OnClick", function()
    if SilveryxdUI.ClearCrits then SilveryxdUI:ClearCrits() end
    SilveryxdUI:Print("Biggest Crits cleared.")
end)

local resetAllBtn = SilveryxdUI:CreateButton(cfgFrame, 145, 22, "Reset Default Layout")
resetAllBtn:SetPoint("BOTTOMRIGHT", cfgFrame, "BOTTOMRIGHT", -16, 14)
resetAllBtn:SetScript("OnClick", function()
    SilveryxdUI:ResetAllDefaults()
    SilveryxdUI:UpdateConfigWindow()
    SilveryxdUI:Print("All panels and colors reset to defaults.")
end)

local MODE_NAMES = {
    both = "HP: Num + %",
    num  = "HP: Num Only",
    pct  = "HP: % Only",
    off  = "HP Text: Off",
}

function SilveryxdUI:UpdateConfigWindow()
    if not SilveryxdUIDB then return end
    local cAlpha = tonumber(SilveryxdUIDB.cfgAlpha) or 1.0
    cfgAlphaSlider:SetValue(cAlpha)
    cfgAlphaSliderText:SetText(string.format("Opacity: %d%%", math.floor(cAlpha * 100 + 0.5)))
    ApplyConfigFrameAlpha()

    lockCB:SetChecked(SilveryxdUIDB.locked)
    SilveryxdUIDB.grid = SilveryxdUIDB.grid or { enabled = false, size = 32 }
    gridCB:SetChecked(SilveryxdUIDB.grid.enabled == true)
    gridSzLbl:SetText("Sz: " .. tostring(SilveryxdUIDB.grid.size or 32))

    alphaValText:SetText(string.format("Bg: %d%%", math.floor((SilveryxdUIDB.bgAlpha or 0.85) * 100 + 0.5)))
    local pTipScale = (SilveryxdUIDB.party and tonumber(SilveryxdUIDB.party.tooltipScale)) or 1.0
    partyTipText:SetText(string.format("Tip: %d%%", math.floor(pTipScale * 100 + 0.5)))
    plateEnableCB:SetChecked(SilveryxdUIDB.plates.enabled)
    plateClickCB:SetChecked(SilveryxdUIDB.plates.clickThrough)
    plateDebuffsCB:SetChecked(SilveryxdUIDB.plates.showDebuffs ~= false)
    plateDebuffSzLbl:SetText("Sz: " .. tostring(SilveryxdUIDB.plates.debuffSize or 16))

    for key, tex in pairs(swatches) do
        local _, _, grp, k = string.find(key, "^(%a+)_(.+)$")
        local c = grp and SilveryxdUIDB[grp] and SilveryxdUIDB[grp][k]
        if c then tex:SetVertexColor(c[1], c[2], c[3], 1) end
    end

    if SilveryxdUIDB.playerBar then
        pbWidthLbl:SetText("W: " .. tostring(SilveryxdUIDB.playerBar.width or 165))
        pbModeBtn:SetText(MODE_NAMES[SilveryxdUIDB.playerBar.hpMode or "both"] or "HP: Num + %")
        pbShieldCB:SetChecked(SilveryxdUIDB.playerBar.showShieldText ~= false)
        pbBuffsCB:SetChecked(SilveryxdUIDB.playerBar.showBuffs ~= false)
        pbSprintCB:SetChecked(SilveryxdUIDB.playerBar.showSprint ~= false)
    end

    if SilveryxdUIDB.chat then
        chatAlwaysCB:SetChecked(SilveryxdUIDB.chat.alwaysShow == true)
        chatFontLbl:SetText("Font Size: " .. tostring(SilveryxdUIDB.chat.fontSize or 12))
    end

    if SilveryxdUIDB.partyMarks then
        pmEnableCB:SetChecked(SilveryxdUIDB.partyMarks.enabled ~= false)
        pmNameCB:SetChecked(SilveryxdUIDB.partyMarks.showName ~= false)
        pmSelfCB:SetChecked(SilveryxdUIDB.partyMarks.showSelf == true)
        pmSizeLbl:SetText("Sz: " .. tostring(SilveryxdUIDB.partyMarks.size or 34))
        pmYLbl:SetText("Y: " .. tostring(SilveryxdUIDB.partyMarks.yOffset or 22))
    end

    if SilveryxdUIDB.spellCols then
        for key, cb in pairs(colCBs) do
            cb:SetChecked(SilveryxdUIDB.spellCols[key] ~= false)
        end
        local rSc = tonumber(SilveryxdUIDB.spellCols.ringScale) or 1.0
        ringScaleLbl:SetText(string.format("Size: %d%%", math.floor(rSc * 100 + 0.5)))
    end

    BuildModuleRows()
    for i = 1, table.getn(moduleRows) do
        local r = moduleRows[i]
        local pCfg = SilveryxdUIDB.panels[r.id]
        if pCfg then
            r.cb:SetChecked(pCfg.shown ~= false)
            local snapLabel = "Snap: Free"
            if pCfg.snapTo and SilveryxdUI.modules[pCfg.snapTo] then
                snapLabel = "-> " .. SilveryxdUI.modules[pCfg.snapTo].title
            end
            r.snapBtn:SetText(snapLabel)
            r.sLbl:SetText(string.format("%d%%", math.floor((pCfg.scale or 1.0) * 100 + 0.5)))
        end
    end
end

local mmBtn = CreateFrame("Button", "SilveryxdUIMinimapButton", Minimap)
mmBtn:SetWidth(33); mmBtn:SetHeight(33); mmBtn:SetFrameStrata("MEDIUM"); mmBtn:SetPoint("TOPLEFT", Minimap, "TOPLEFT", 2, -2)
mmBtn:SetMovable(true); mmBtn:RegisterForDrag("LeftButton")
mmBtn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local mmIcon = mmBtn:CreateTexture(nil, "BACKGROUND")
mmIcon:SetWidth(21); mmIcon:SetHeight(21); mmIcon:SetPoint("CENTER", mmBtn, "CENTER", 0, 1)
mmIcon:SetTexture(CUSTOM_MINIMAP_ICON)

local mmBorder = mmBtn:CreateTexture(nil, "OVERLAY")
mmBorder:SetWidth(56); mmBorder:SetHeight(56); mmBorder:SetPoint("TOPLEFT", mmBtn, "TOPLEFT", -2, 2)
mmBorder:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

function SilveryxdUI:RefreshMinimapButton()
    if not SilveryxdUIDB then return end
    mmIcon:SetTexture(CUSTOM_MINIMAP_ICON)
    local pos = SilveryxdUIDB.minimapPos
    if type(pos) == "table" and pos.point then
        mmBtn:ClearAllPoints()
        mmBtn:SetPoint(pos.point, Minimap, pos.relPoint or pos.point, pos.x or 2, pos.y or -2)
    end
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
    if cfgFrame:IsShown() then cfgFrame:Hide() else SilveryxdUI:UpdateConfigWindow(); cfgFrame:Show() end
end)
mmBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("|cff66ccffSilveryxdUI|r |cff88ddffv" .. ADDON_VERSION .. "|r")
    GameTooltip:AddLine("Click to open Control Panel (/sui)", 1, 1, 1)
    GameTooltip:AddLine("Drag to move button (when unlocked)", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end)
mmBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("ADDON_LOADED")
initFrame:SetScript("OnEvent", function(self, ev, addonName)
    if ev == "ADDON_LOADED" and addonName == "SilveryxdUI" then
        SilveryxdUI:InitDB()
        ApplyConfigFrameAlpha()
        SilveryxdUI:UpdateAlignmentGrid()
        SilveryxdUI:RefreshMinimapButton()
        if SilveryxdUI.RefreshButtonTheme then SilveryxdUI:RefreshButtonTheme() end
        if SilveryxdUI.RefreshLevelUpButton then SilveryxdUI:RefreshLevelUpButton() end
        if SilveryxdUI.UpdateSpellColumns then SilveryxdUI:UpdateSpellColumns() end
        if SilveryxdUI.UpdatePlayerBarStyle then SilveryxdUI:UpdatePlayerBarStyle() end
        if SilveryxdUI.RefreshChatBox then SilveryxdUI:RefreshChatBox() end
        if SilveryxdUI.RefreshPartyMarks then SilveryxdUI:RefreshPartyMarks() end
        BuildModuleRows()
        SilveryxdUI:RefreshAllLayouts()
        SilveryxdUI:Print("|cff88ddffv" .. ADDON_VERSION .. "|r loaded! Type |cffffd100/sui|r or click the minimap button to configure.")
    end
end)

SLASH_SILVERYXDUI1 = "/sui"
SLASH_SILVERYXDUI2 = "/silveryxdui"
SlashCmdList["SILVERYXDUI"] = function(msg)
    local c = string.lower(msg or "")
    if c == "lock" then
        SilveryxdUIDB.locked = not SilveryxdUIDB.locked
        SilveryxdUI:RefreshAllLayouts(); SilveryxdUI:UpdateConfigWindow()
        SilveryxdUI:Print(SilveryxdUIDB.locked and "All windows locked." or "All windows unlocked.")
    elseif c == "reset" then
        SilveryxdUI:ResetAllDefaults(); SilveryxdUI:UpdateConfigWindow()
        SilveryxdUI:Print("Reset to default layout.")
    else
        if cfgFrame:IsShown() then
            cfgFrame:Hide()
        else
            SilveryxdUI:UpdateConfigWindow()
            cfgFrame:Show()
        end
    end
end






