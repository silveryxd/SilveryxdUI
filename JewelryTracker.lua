-- Addon Name: SilveryxdUI
-- File: JewelryTracker.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.

local f = SilveryxdUI:CreatePanel("jewelry", "Jewelry Tracker", 250, 110, {
    shown = true, scale = 1.0, snapTo = "spells", point = "CENTER", relPoint = "CENTER", x = 300, y = 40
})

-- Azeroth Survivors AZS_GEAR rarity: 0=Common, 1=Uncommon(Green), 2=Rare(Blue), 3=Epic(Purple), 4=Legendary(Orange)
local RARITY_COLORS = {
    [0] = { 0.90, 0.90, 0.90 },
    [1] = { 0.12, 1.00, 0.00 },
    [2] = { 0.00, 0.44, 0.87 },
    [3] = { 0.64, 0.21, 0.93 },
    [4] = { 1.00, 0.50, 0.00 },
    [5] = { 1.00, 0.50, 0.00 },
}

local MAX_SLOTS = 6
local rows = {}
-- Crisp TrueType font + dark drop shadow for all jewelry text (Segoe UI Semibold).
-- No "OUTLINE" flag (3.3.5a's outline bakes small text jagged); the shadow is applied at runtime instead.
local JEWEL_FONT = "Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf"
local function ApplyJewelFont(fs, size)
    if not fs then return end
    fs:SetFont(JEWEL_FONT, size or 11, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
end
for i = 1, MAX_SLOTS do
    local row = CreateFrame("Frame", nil, f)
    row:SetHeight(19)
    row:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -24 - (i - 1) * 20)
    row:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -24 - (i - 1) * 20)
    row:EnableMouse(true)

    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(row)
    bg:SetTexture(1, 1, 1, math.mod(i, 2) == 1 and 0.04 or 0.01)

    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(row)
    hl:SetTexture(1, 1, 1, 0.08)

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetWidth(16); row.icon:SetHeight(16); row.icon:SetPoint("LEFT", row, "LEFT", 1, 0)

    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.name:SetPoint("RIGHT", row, "RIGHT", -56, 0)
    row.name:SetJustifyH("LEFT")
    ApplyJewelFont(row.name)

    row.bonus = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.bonus:SetPoint("RIGHT", row, "RIGHT", -2, 0)
    row.bonus:SetJustifyH("RIGHT")
    ApplyJewelFont(row.bonus)

    row:SetScript("OnEnter", function(self)
        if not self.itemName then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        local col = self.itemColor or { 1, 0.82, 0 }
        GameTooltip:SetText(self.itemName, col[1], col[2], col[3])
        if self.itemSlot then
            GameTooltip:AddLine("Slot: " .. tostring(self.itemSlot), 0.7, 0.7, 0.7)
        end
        if self.itemBonusText and self.itemBonusText ~= "" then
            GameTooltip:AddLine(self.itemBonusText, 0.25, 0.95, 0.35, true)
        end
        if self.itemDesc and self.itemDesc ~= "" then
            GameTooltip:AddLine(self.itemDesc, 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)

    row:Hide()
    rows[i] = row
end

local function GetGearColor(g)
    local rar = tonumber(g.rarity) or tonumber(g.quality) or tonumber(g.tier) or 1
    local bonusStr = string.lower(tostring(g.bonus or ""))
    if g.legendary or g.isLegendary or string.find(bonusStr, "^legendary") or rar >= 4 then
        return RARITY_COLORS[4]
    end
    return RARITY_COLORS[rar] or RARITY_COLORS[1]
end

local elapsedSince = 0
f:SetScript("OnUpdate", function(self, elapsed)
    elapsedSince = elapsedSince + (elapsed or 0.03)
    if elapsedSince < 0.35 then return end
    elapsedSince = 0

    local gear = type(AZS_GEAR) == "table" and AZS_GEAR or nil
    if not gear then
        for i = 1, MAX_SLOTS do rows[i]:Hide() end
        f:SetHeight(48)
        return
    end

    local shown = 0
    for i = 1, MAX_SLOTS do
        local g = gear[i]
        if type(g) == "table" and g.name then
            shown = shown + 1
            local row = rows[shown]
            local tex = tostring(g.icon or "")
            if tex ~= "" and not string.find(tex, "\\", 1, true) then
                tex = "Interface\\Icons\\" .. tex
            elseif tex == "" then
                tex = "Interface\\Icons\\INV_Jewelry_Ring_03"
            end
            local col = GetGearColor(g)
            local amt = g.amount and ("+" .. tostring(g.amount)) or ""
            local bonusLabel = g.bonus and (amt .. " " .. tostring(g.bonus)) or amt

            row.itemName = tostring(g.name)
            row.itemColor = col
            row.itemSlot = g.slot
            row.itemBonusText = bonusLabel
            row.itemDesc = g.desc or g.tip or g.text or nil

            row.icon:SetTexture(tex)
            row.name:SetText(row.itemName)
            row.name:SetTextColor(col[1], col[2], col[3])
            row.bonus:SetText(amt)
            row:Show()
        end
    end
    for i = shown + 1, MAX_SLOTS do rows[i]:Hide() end
    f:SetHeight(math.max(48, 30 + shown * 20))
    SilveryxdUI:RefreshAllLayouts()
end)
