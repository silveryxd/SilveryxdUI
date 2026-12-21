-- Addon Name: SilveryxdUI
-- File: RunSummary.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.

local f = SilveryxdUI:CreatePanel("run", "This Run", 235, 264, {
    shown = true, scale = 1.0, snapTo = nil, point = "CENTER", relPoint = "CENTER", x = -300, y = 140
})

local ROW_DEFS = {
    { key = "survived",  label = "Survived",        r = 1.00, g = 0.82, b = 0.00, vr = 1.00, vg = 0.82, vb = 0.00 },
    { key = "level",     label = "Level",           r = 0.25, g = 0.90, b = 0.35, vr = 0.25, vg = 0.90, vb = 0.35 },
    { key = "kills",     label = "Kills",           r = 0.95, g = 0.95, b = 0.95, vr = 0.95, vg = 0.95, vb = 0.95 },
    { key = "kpm",       label = "Kills / min",     r = 0.95, g = 0.95, b = 0.95, vr = 0.95, vg = 0.95, vb = 0.95 },
    { key = "elites",    label = "Elites slain",    r = 0.25, g = 0.90, b = 0.35, vr = 0.25, vg = 0.90, vb = 0.35 },
    { key = "guardians", label = "Guardians slain", r = 0.30, g = 0.65, b = 1.00, vr = 0.30, vg = 0.65, vb = 1.00 },
    { key = "bosses",    label = "Bosses slain",    r = 0.72, g = 0.35, b = 0.95, vr = 0.72, vg = 0.35, vb = 0.95 },
    { key = "dealt",     label = "Damage dealt",    r = 1.00, g = 0.82, b = 0.00, vr = 1.00, vg = 0.82, vb = 0.00 },
    { key = "dps",       label = "Damage / sec",    r = 1.00, g = 0.82, b = 0.00, vr = 1.00, vg = 0.82, vb = 0.00 },
    { key = "taken",     label = "Damage taken",    r = 0.90, g = 0.20, b = 0.20, vr = 0.90, vg = 0.20, vb = 0.20 },
    { key = "gold",      label = "Gold earned",     r = 1.00, g = 0.82, b = 0.00, vr = 1.00, vg = 0.82, vb = 0.00 },
    { key = "caches",    label = "Caches opened",   r = 1.00, g = 0.82, b = 0.00, vr = 1.00, vg = 0.82, vb = 0.00 },
    { key = "jumps",     label = "Jumps",           r = 1.00, g = 0.82, b = 0.00, vr = 1.00, vg = 0.82, vb = 0.00 },
}

local rows = {}
-- Crisp TrueType font + dark drop shadow for all stat text (Segoe UI Semibold).
-- No "OUTLINE" flag (3.3.5a's outline bakes small text jagged); the shadow is applied at runtime instead.
local RUN_FONT = "Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf"
local function ApplyRunFont(fs, size)
    if not fs then return end
    fs:SetFont(RUN_FONT, size or 11, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
end
for i = 1, table.getn(ROW_DEFS) do
    local def = ROW_DEFS[i]
    local row = CreateFrame("Frame", nil, f)
    row:SetHeight(17)
    row:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -24 - (i - 1) * 18)
    row:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -24 - (i - 1) * 18)

    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(row)
    bg:SetTexture(1, 1, 1, math.mod(i, 2) == 1 and 0.04 or 0.01)

    local lbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lbl:SetPoint("LEFT", row, "LEFT", 2, 0); lbl:SetText(def.label); lbl:SetTextColor(def.r, def.g, def.b)
    ApplyRunFont(lbl)

    local val = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    val:SetPoint("RIGHT", row, "RIGHT", -2, 0); val:SetJustifyH("RIGHT"); val:SetTextColor(def.vr, def.vg, def.vb); val:SetText("0")
    ApplyRunFont(val)

    rows[def.key] = val
end
f:SetHeight(30 + table.getn(ROW_DEFS) * 18)

local jumpCount, lastRunTime = 0, 0
if type(JumpOrAscendStart) == "function" then
    local origJump = JumpOrAscendStart
    JumpOrAscendStart = function()
        jumpCount = jumpCount + 1
        origJump()
    end
end

local killHistory = {}
local elapsedSince = 0
f:SetScript("OnUpdate", function(self, elapsed)
    elapsedSince = elapsedSince + (elapsed or 0.03)
    if elapsedSince < 0.25 then return end
    elapsedSince = 0

    local run = type(AZS_RUN) == "table" and AZS_RUN or nil
    if not run then return end

    local t = tonumber(run.t) or 0
    if t < lastRunTime then jumpCount = 0; killHistory = {} end
    lastRunTime = t

    rows.survived:SetText(string.format("%d:%02d", math.floor(t / 60), math.mod(math.floor(t), 60)))
    rows.level:SetText(tostring(run.lvl or 1))

    local kills = tonumber(run.kills) or 0
    rows.kills:SetText(SilveryxdUI:FormatSpacedInt(kills))

    table.insert(killHistory, { t = t, k = kills })
    while table.getn(killHistory) > 1 and (t - killHistory[1].t) > 20 do table.remove(killHistory, 1) end
    local kpm20 = 0
    if table.getn(killHistory) >= 2 then
        local dt, dk = t - killHistory[1].t, kills - killHistory[1].k
        if dt > 0.5 then kpm20 = math.floor(((dk / dt) * 60) + 0.5) end
    end
    local kpmRun = (t > 1) and math.floor(((kills / t) * 60) + 0.5) or 0
    rows.kpm:SetText(kpm20 .. " |cffaaaaaa last 20s  run |r" .. kpmRun)

    rows.elites:SetText(tostring(run.ek or 0))
    rows.guardians:SetText(tostring(run.gk or 0))
    rows.bosses:SetText(tostring(run.bk or 0))

    local dealt = tonumber(run.dealt) or 0
    rows.dealt:SetText(SilveryxdUI:FormatSpacedInt(dealt))
    rows.dps:SetText(SilveryxdUI:FormatSpacedInt((t > 0.5) and (dealt / t) or 0))
    rows.taken:SetText(SilveryxdUI:FormatSpacedInt(run.taken or 0))
    rows.gold:SetText(SilveryxdUI:FormatSpacedInt(run.ge or 0))
    rows.caches:SetText(tostring(run.ck or 0))
    rows.jumps:SetText(tostring(jumpCount))
end)
