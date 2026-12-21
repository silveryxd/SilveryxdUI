-- Addon Name: SilveryxdUI
-- File: CharacterStats.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.

local f = SilveryxdUI:CreatePanel("stats", "Character Stats", 235, 318, {
    shown = true, scale = 1.0, snapTo = nil, point = "CENTER", relPoint = "CENTER", x = 300, y = -150
})

local STAT_DEFS = {
    { key = "hp",      label = "Health",         r = 0.30, g = 0.90, b = 0.40 },
    { key = "regen",   label = "Health / sec",   r = 0.30, g = 0.90, b = 0.40 },
    { key = "dmg",     label = "Damage",         r = 1.00, g = 0.82, b = 0.00 },
    { key = "cdr",     label = "Cooldown Red.",  r = 1.00, g = 0.82, b = 0.00 },
    { key = "crit",    label = "Crit",           r = 1.00, g = 0.82, b = 0.00 },
    { key = "cdmg",    label = "Crit Dmg",       r = 1.00, g = 0.82, b = 0.00 },
    { key = "armor",   label = "Dmg Reduction",  r = 0.40, g = 0.75, b = 1.00 },
    { key = "area",    label = "Area",           r = 0.72, g = 0.45, b = 1.00 },
    { key = "targets", label = "Targets",        r = 1.00, g = 0.55, b = 0.35 },
    { key = "echo",    label = "Echo",           r = 0.40, g = 0.90, b = 0.90 },
    { key = "speed",   label = "Movement Speed", r = 0.55, g = 0.95, b = 0.55 },
    { key = "pickup",  label = "Pickup Range",   r = 0.55, g = 0.95, b = 0.55 },
    { key = "luck",    label = "Luck",           r = 0.35, g = 0.95, b = 0.45 },
    { key = "gold",    label = "Gold Gain",      r = 1.00, g = 0.82, b = 0.00 },
    { key = "xp",      label = "XP Gain",        r = 0.65, g = 0.55, b = 1.00 },
    { key = "leech",   label = "Leech",          r = 0.90, g = 0.30, b = 0.35 },
}

local rows = {}
-- Crisp TrueType font + dark drop shadow for all stat text (Segoe UI Semibold).
-- No "OUTLINE" flag (3.3.5a's outline bakes small text jagged); the shadow is applied at runtime instead.
local STATS_FONT = "Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf"
local function ApplyStatFont(fs, size)
    if not fs then return end
    fs:SetFont(STATS_FONT, size or 11, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
end
for i = 1, table.getn(STAT_DEFS) do
    local def = STAT_DEFS[i]
    local row = CreateFrame("Frame", nil, f)
    row:SetHeight(17)
    row:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -24 - (i - 1) * 18)
    row:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -24 - (i - 1) * 18)

    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(row)
    bg:SetTexture(1, 1, 1, math.mod(i, 2) == 1 and 0.04 or 0.01)

    local lbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lbl:SetPoint("LEFT", row, "LEFT", 2, 0); lbl:SetText(def.label); lbl:SetTextColor(def.r, def.g, def.b)
    ApplyStatFont(lbl)

    local val = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    val:SetPoint("RIGHT", row, "RIGHT", -2, 0); val:SetJustifyH("RIGHT"); val:SetTextColor(0.95, 0.95, 0.95); val:SetText("0")
    ApplyStatFont(val)

    rows[def.key] = val
end
f:SetHeight(30 + table.getn(STAT_DEFS) * 18)

local elapsedSince = 0
f:SetScript("OnUpdate", function(self, elapsed)
    elapsedSince = elapsedSince + (elapsed or 0.03)
    if elapsedSince < 0.3 then return end
    elapsedSince = 0

    local st = type(AZS_STATS) == "table" and AZS_STATS or nil
    if not st then return end

    local hp = tonumber(st.hp) or UnitHealthMax("player") or 0
    local reg = tonumber(st.reg) or 0
    local dmg = ((tonumber(st.dmg) or 1) - 1) * 100
    local cd = tonumber(st.cd) or 1
    local cdr = (1 - cd) * 100
    local crit = (tonumber(st.crit) or 0) * 100
    local cdmg = ((tonumber(st.cm) or 1) - 1) * 100
    local arm = (tonumber(st.arm) or 0) * 100
    local area = ((tonumber(st.area) or 1) - 1) * 100
    local targets = tonumber(st.cnt) or 0
    local echo = (tonumber(st.echo) or 0) * 100
    local spd = ((tonumber(st.spd) or 1) - 1) * 100
    local pick = tonumber(st.pick) or 0
    local luck = (tonumber(st.luck) or 0) * 100
    local gold = ((tonumber(st.gold) or 1) - 1) * 100
    local xp = ((tonumber(st.xp) or 1) - 1) * 100
    local leech = (tonumber(st.lch) or 0) * 100

    rows.hp:SetText(tostring(math.floor(hp + 0.5)))
    rows.regen:SetText(string.format("%.1f", reg))
    rows.dmg:SetText(string.format("%+d%%", math.floor(dmg + 0.5)))
    rows.cdr:SetText(string.format("%d%%", math.floor(cdr + 0.5)))
    rows.crit:SetText(string.format("%.1f%%", crit))
    rows.cdmg:SetText(string.format("%+d%%", math.floor(cdmg + 0.5)))
    rows.armor:SetText(string.format("%.1f%%", arm))
    rows.area:SetText(string.format("%+d%%", math.floor(area + 0.5)))
    rows.targets:SetText(string.format("%+d", math.floor(targets + 0.5)))
    rows.echo:SetText(string.format("%+d%%", math.floor(echo + 0.5)))
    rows.speed:SetText(string.format("%+d%%", math.floor(spd + 0.5)))
    rows.pickup:SetText(string.format("%.1f yd", pick))
    rows.luck:SetText(string.format("%+d%%", math.floor(luck + 0.5)))
    rows.gold:SetText(string.format("%+d%%", math.floor(gold + 0.5)))
    rows.xp:SetText(string.format("%+d%%", math.floor(xp + 0.5)))
    rows.leech:SetText(string.format("%.1f%%", leech))
end)
