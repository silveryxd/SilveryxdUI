-- Addon Name: SilveryxdUI
-- File: PlayerBar.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.

local f = SilveryxdUI:CreatePanel("playerbar", "Player Health Bar", 165, 74, {
    shown = true, scale = 1.0, snapTo = nil, point = "CENTER", relPoint = "CENTER", x = 0, y = -95
})

f:SetBackdrop(nil)
f.title:Hide()
local origApply = SilveryxdUI.ApplyPanelLayout
SilveryxdUI.ApplyPanelLayout = function(self, id)
    origApply(self, id)
    if id == "playerbar" then
        f:SetBackdrop(nil)
    end
end

-- Crisp TrueType font + dark drop shadow for all player-bar text (Segoe UI Semibold).
-- No "OUTLINE" flag (3.3.5a's outline bakes small text jagged); the shadow is applied at runtime instead.
local PB_FONT = "Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf"
local function ApplyPBFont(fs, size)
    if not fs then return end
    fs:SetFont(PB_FONT, size or 11, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
end

local hpText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
hpText:SetPoint("TOP", f, "TOP", 0, -2)
ApplyPBFont(hpText)
hpText:SetText("0 / 0 (100%)")

local barWrap = CreateFrame("Frame", nil, f)
barWrap:SetHeight(15)
barWrap:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -17)
barWrap:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -17)
barWrap:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 8,
    insets = { left = 2, right = 2, top = 2, bottom = 2 }
})
barWrap:SetBackdropColor(0.04, 0.04, 0.04, 0.90)
barWrap:SetBackdropBorderColor(0.15, 0.15, 0.15, 1.0)

local sprintBox = CreateFrame("Frame", nil, f)
sprintBox:SetWidth(20); sprintBox:SetHeight(20)
sprintBox:SetPoint("RIGHT", barWrap, "LEFT", -4, 0)
sprintBox:EnableMouse(true)

local sprintBorder = sprintBox:CreateTexture(nil, "BACKGROUND")
sprintBorder:SetAllPoints(sprintBox)
sprintBorder:SetTexture(0.05, 0.05, 0.05, 0.95)

local sprintIcon = sprintBox:CreateTexture(nil, "ARTWORK")
sprintIcon:SetPoint("TOPLEFT", sprintBox, "TOPLEFT", 1, -1)
sprintIcon:SetPoint("BOTTOMRIGHT", sprintBox, "BOTTOMRIGHT", -1, 1)
sprintIcon:SetTexture("Interface\\Icons\\Ability_Mount_Charger")
sprintIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

local sprintCDText = sprintBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
sprintCDText:SetPoint("CENTER", sprintBox, "CENTER", 0, 0)
ApplyPBFont(sprintCDText)

local sprintChargesText = sprintBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
sprintChargesText:SetPoint("BOTTOMRIGHT", sprintBox, "BOTTOMRIGHT", 1, -1)
ApplyPBFont(sprintChargesText)

sprintBox:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("|cff66ccffMount Sprint / Dash|r")
    if type(AZS_DASH) == "table" then
        local cur = tonumber(AZS_DASH.n) or 0
        local maxC = tonumber(AZS_DASH.m) or 1
        GameTooltip:AddLine(string.format("Charges: %d / %d", cur, maxC), 1, 1, 1)
    end
    GameTooltip:Show()
end)
sprintBox:SetScript("OnLeave", function() GameTooltip:Hide() end)

local hpBar = CreateFrame("StatusBar", nil, barWrap)
hpBar:SetPoint("TOPLEFT", barWrap, "TOPLEFT", 2, -2)
hpBar:SetPoint("BOTTOMRIGHT", barWrap, "BOTTOMRIGHT", -2, 2)
hpBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
hpBar:SetStatusBarColor(0.12, 0.78, 0.18)
hpBar:SetMinMaxValues(0, 100)
hpBar:SetValue(100)

local shieldBar = CreateFrame("StatusBar", nil, hpBar)
shieldBar:SetAllPoints(hpBar)
shieldBar:SetFrameLevel(hpBar:GetFrameLevel() + 1)
shieldBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
shieldBar:SetStatusBarColor(0.45, 0.85, 0.95, 0.92)
shieldBar:SetMinMaxValues(0, 100)
shieldBar:SetValue(0)
shieldBar:Hide()

local shieldText = shieldBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
shieldText:SetPoint("CENTER", barWrap, "CENTER", 0, 0)
ApplyPBFont(shieldText)
shieldText:SetText("")

local MAX_BUFFS = 8
local buffIcons = {}
for i = 1, MAX_BUFFS do
    local b = CreateFrame("Frame", nil, f)
    b:SetWidth(20); b:SetHeight(20)
    b:EnableMouse(true)

    local border = b:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints(b)
    border:SetTexture(0.05, 0.05, 0.05, 0.95)

    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    b.timer = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.timer:SetPoint("TOP", b, "BOTTOM", 0, -1)
    ApplyPBFont(b.timer)

    b:SetScript("OnEnter", function(self)
        if not self.buffIdx then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetUnitBuff("player", self.buffIdx)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)

    b:Hide()
    buffIcons[i] = b
end

function SilveryxdUI:UpdatePlayerBarStyle()
    local pb = (SilveryxdUIDB and SilveryxdUIDB.playerBar) or { width = 165, hpMode = "both", showShieldText = true, showBuffs = true, showSprint = true }
    f.baseWidth = tonumber(pb.width) or 165
    f:SetWidth(f.baseWidth)
    if pb.hpMode == "off" then
        hpText:Hide()
    else
        hpText:Show()
    end
    if pb.showSprint == false then
        sprintBox:Hide()
    else
        sprintBox:Show()
    end
    if pb.showBuffs == false then
        for i = 1, MAX_BUFFS do
            buffIcons[i].buffIdx = nil
            buffIcons[i]:Hide()
        end
    end
end

local elapsedSince = 0
f:SetScript("OnUpdate", function(self, elapsed)
    elapsedSince = elapsedSince + (elapsed or 0.03)
    if elapsedSince < 0.08 then return end
    elapsedSince = 0

    if not f.styleInitialized and SilveryxdUIDB and SilveryxdUIDB.playerBar then
        f.styleInitialized = true
        SilveryxdUI:UpdatePlayerBarStyle()
        SilveryxdUI:RefreshAllLayouts()
    end

    local pb = (SilveryxdUIDB and SilveryxdUIDB.playerBar) or { width = 165, hpMode = "both", showShieldText = true, showBuffs = true, showSprint = true }
    local hp = UnitHealth("player") or 0
    local maxHp = UnitHealthMax("player") or 1
    if maxHp <= 0 then maxHp = 1 end
    local pct = math.floor(((hp / maxHp) * 100) + 0.5)

    local mode = pb.hpMode or "both"
    if mode == "off" then
        hpText:Hide()
    else
        hpText:Show()
        if mode == "num" then
            hpText:SetText(string.format("%d / %d", hp, maxHp))
        elseif mode == "pct" then
            hpText:SetText(string.format("%d%%", pct))
        else
            hpText:SetText(string.format("%d / %d (%d%%)", hp, maxHp, pct))
        end
    end

    hpBar:SetMinMaxValues(0, maxHp)
    hpBar:SetValue(hp)

    local shield = (type(AZS_RUN) == "table" and tonumber(AZS_RUN.sh)) or 0
    if shield > 0 and pb.showShieldText ~= false then
        shieldBar:SetMinMaxValues(0, maxHp)
        shieldBar:SetValue(math.min(shield, maxHp))
        shieldText:SetText(SilveryxdUI:FormatSpacedInt(shield))
        shieldBar:Show()
    else
        shieldText:SetText("")
        shieldBar:Hide()
    end

    local now = GetTime()
    if pb.showSprint ~= false and type(AZS_DASH) == "table" and AZS_DASH.seen then
        sprintBox:Show()
        local curCharges = tonumber(AZS_DASH.n) or 0
        local maxCharges = tonumber(AZS_DASH.m) or 1
        local at = tonumber(AZS_DASH.at) or 0
        local cd = tonumber(AZS_DASH.cd) or 0
        local rc = tonumber(AZS_DASH.rc) or cd

        sprintChargesText:SetText(maxCharges > 1 and tostring(curCharges) or "")

        local rem = 0
        if curCharges <= 0 and at > 0 and cd > 0 then
            rem = (at + cd) - now
        elseif curCharges < maxCharges and at > 0 and rc > 0 then
            rem = (at + rc) - now
        end

        if rem > 0.05 then
            if curCharges <= 0 then
                sprintIcon:SetVertexColor(0.35, 0.35, 0.35, 1)
                sprintCDText:SetTextColor(1.0, 0.35, 0.35)
            else
                sprintIcon:SetVertexColor(0.85, 0.85, 0.85, 1)
                sprintCDText:SetTextColor(1.0, 0.90, 0.30)
            end
            sprintCDText:SetText(string.format("%.1f", rem))
        else
            sprintIcon:SetVertexColor(1, 1, 1, 1)
            sprintCDText:SetText("")
        end
    else
        sprintBox:Hide()
    end

    if pb.showBuffs == false then
        for i = 1, MAX_BUFFS do
            buffIcons[i].buffIdx = nil
            buffIcons[i]:Hide()
        end
        return
    end

    local shown = 0
    for i = 1, 24 do
        local name, _, icon, _, _, duration, expirationTime = UnitBuff("player", i)
        if not name then break end
        if shown < MAX_BUFFS then
            shown = shown + 1
            local b = buffIcons[shown]
            b.buffIdx = i
            b.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            if expirationTime and expirationTime > 0 then
                local rem = expirationTime - now
                if rem >= 60 then
                    b.timer:SetText(math.floor(rem / 60) .. "m")
                elseif rem > 0 then
                    b.timer:SetText(tostring(math.ceil(rem)))
                else
                    b.timer:SetText("")
                end
            else
                b.timer:SetText("")
            end
            b:Show()
        end
    end
    for i = shown + 1, MAX_BUFFS do
        buffIcons[i].buffIdx = nil
        buffIcons[i]:Hide()
    end

    if shown > 0 then
        local totalW = shown * 20 + (shown - 1) * 3
        local startX = -totalW / 2
        for i = 1, shown do
            buffIcons[i]:ClearAllPoints()
            buffIcons[i]:SetPoint("TOPLEFT", barWrap, "BOTTOM", startX + (i - 1) * 23, -4)
        end
    end
end)
