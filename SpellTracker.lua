-- Addon Name: SilveryxdUI
-- File: SpellTracker.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.

local f = SilveryxdUI:CreatePanel("spells", "Current Run Spells", 405, 260, {
    shown = true, scale = 1.0, snapTo = nil, point = "CENTER", relPoint = "CENTER", x = -300, y = 0
})

local COL_DEFS = {
    { key = "cd",  label = "|cffffd100CD|r",      width = 34 },
    { key = "dur", label = "|cff66e08cDur|r",     width = 54 },
    { key = "aoe", label = "|cffb88ce8AoE|r",     width = 36 },
    { key = "rng", label = "|cff66ccffRange|r",   width = 40 },
    { key = "tgt", label = "|cffff8c66Targets|r", width = 44 },
}

-- Crisp TrueType font + dark drop shadow for all spell-tracker text (Segoe UI Semibold).
-- No "OUTLINE" flag (3.3.5a's outline bakes small text jagged); the shadow is applied at runtime instead.
local SPELL_FONT = "Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf"
local function ApplySpellFont(fs, size)
    if not fs then return end
    fs:SetFont(SPELL_FONT, size or 11, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
end

local headers = {}
for i = 1, table.getn(COL_DEFS) do
    local def = COL_DEFS[i]
    local h = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    h:SetWidth(def.width)
    h:SetJustifyH("RIGHT")
    h:SetText(def.label)
    ApplySpellFont(h)
    headers[def.key] = h
end

local hdrLine = f:CreateTexture(nil, "ARTWORK")
hdrLine:SetHeight(1); hdrLine:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -22); hdrLine:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -22); hdrLine:SetTexture(1, 1, 1, 0.15)

-- Shaded Ground AoE / Range Disc + Glowing Rim locked to player position
local ringHolder = CreateFrame("Frame", "SilveryxdUISpellRangeRing", UIParent)
ringHolder:SetFrameStrata("BACKGROUND")
ringHolder:SetAllPoints(UIParent)
ringHolder:Hide()

local aoeFill = ringHolder:CreateTexture(nil, "BACKGROUND")
aoeFill:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
aoeFill:SetBlendMode("ADD")
aoeFill:SetVertexColor(0.72, 0.42, 1.0, 0.22)
aoeFill:Hide()

local rngFill = ringHolder:CreateTexture(nil, "BACKGROUND")
rngFill:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
rngFill:SetBlendMode("ADD")
rngFill:SetVertexColor(0.28, 0.78, 1.0, 0.18)
rngFill:Hide()

local NUM_SEGS = 72
local aoeRim, rngRim = {}, {}
for i = 1, NUM_SEGS do
    local ad = ringHolder:CreateTexture(nil, "ARTWORK")
    ad:SetTexture("Interface\\Buttons\\WHITE8X8")
    ad:SetBlendMode("ADD")
    ad:SetWidth(5); ad:SetHeight(4)
    ad:SetVertexColor(0.88, 0.65, 1.0, 0.85)
    aoeRim[i] = ad

    local rd = ringHolder:CreateTexture(nil, "ARTWORK")
    rd:SetTexture("Interface\\Buttons\\WHITE8X8")
    rd:SetBlendMode("ADD")
    rd:SetWidth(5); rd:SetHeight(4)
    rd:SetVertexColor(0.45, 0.88, 1.0, 0.80)
    rngRim[i] = rd
end

local ringBadge = CreateFrame("Frame", nil, ringHolder)
ringBadge:SetHeight(18)
ringBadge:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false, edgeSize = 8,
    insets = { left = 2, right = 2, top = 2, bottom = 2 }
})
ringBadge:SetBackdropColor(0.05, 0.06, 0.10, 0.88)
ringBadge:SetBackdropBorderColor(0.65, 0.55, 0.95, 0.90)

local ringLabel = ringBadge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
ringLabel:SetPoint("CENTER", ringBadge, "CENTER", 0, 0)
ApplySpellFont(ringLabel)

-- True 3D range ring (2026-12-20): each dot is placed on the REAL ground around the
-- player via the client's own camera projection (AZS_WorldToScreen), so the ring reads
-- correctly from ANY camera angle and follows the character — the same technique the game
-- uses for its chest tags / pings / portal arrows. World units are yards (game convention,
-- see Chests.lua ground-distance math), so the spell's "yd" radius is used directly as the
-- world offset. Re-projected while shown (OnUpdate throttled) so it tracks player + camera.
local ringActive = false
local ringUpdateAcc = 0
local RING_DT = 0.04
local ringRadiusAoe = 0
local ringRadiusRng = 0

local function GetPlayerWorldPos()
    -- Match the game's own HeroAt() (Passage.lua/Chests.lua): the client's own place is the
    -- authoritative x, y AND z; only fall back to the server's px/py (no height) if unavailable.
    if type(AZS_UnitWorldPosition) == "function" then
        local x, y, z = AZS_UnitWorldPosition("player")
        if tonumber(x) and tonumber(y) then
            return tonumber(x), tonumber(y), (tonumber(z) or 0)
        end
    end
    return (tonumber(AZS_RUN and AZS_RUN.px) or nil), (tonumber(AZS_RUN and AZS_RUN.py) or nil), 0
end

local function ProjectRing(rimDots, radiusYd, px, py, pz)
    local w2s = AZS_WorldToScreen
    if type(w2s) ~= "function" then return end
    local n = table.getn(rimDots)
    if n == 0 then return end
    local step = (2 * math.pi) / n
    for i = 1, n do
        local ang = (i - 1) * step
        local wx = px + math.cos(ang) * radiusYd
        local wy = py + math.sin(ang) * radiusYd
        local sx, sy = w2s(wx, wy, pz)
        local d = rimDots[i]
        if sx and sy then
            d:ClearAllPoints()
            d:SetPoint("CENTER", ringHolder, "BOTTOMLEFT", sx, sy)
            d:Show()
        elseif d:IsShown() then
            d:Hide()
        end
    end
end

local function PlaceBadge(px, py, pz)
    local w2s = AZS_WorldToScreen
    if type(w2s) ~= "function" then return end
    local bx, by = w2s(px, py, pz)
    if bx and by then
        ringBadge:ClearAllPoints()
        ringBadge:SetPoint("TOP", ringHolder, "BOTTOMLEFT", bx, by - 6)
    end
end

local function HideRangeRing()
    ringActive = false
    ringHolder:SetScript("OnUpdate", nil)
    ringHolder:Hide()
    for i = 1, table.getn(aoeRim) do aoeRim[i]:Hide() end
    for i = 1, table.getn(rngRim) do rngRim[i]:Hide() end
    aoeFill:Hide()
    rngFill:Hide()
end

function SilveryxdUI:HideSpellRangeRing()
    HideRangeRing()
end

local function RingOnUpdate(self, elapsed)
    ringUpdateAcc = ringUpdateAcc + (elapsed or 0.03)
    if ringUpdateAcc < RING_DT then return end
    ringUpdateAcc = 0
    -- Same guard the game's own projection users (Chests.lua) apply: only project while
    -- the world is actually live, or the transition camera returns garbage screen points.
    if not (AZS_RUN and AZS_RUN.ph == "playing") then return end
    local px, py, pz = GetPlayerWorldPos()
    if not px or not py then
        HideRangeRing()
        return
    end
    if ringRadiusAoe > 0 then ProjectRing(aoeRim, ringRadiusAoe, px, py, pz) end
    if ringRadiusRng > 0 then ProjectRing(rngRim, ringRadiusRng, px, py, pz) end
    PlaceBadge(px, py, pz)
end

local function ShowRangeRing(spellName, aoeYd, rngYd)
    local cfg = SilveryxdUIDB and SilveryxdUIDB.spellCols
    if cfg and cfg.ring == false then
        HideRangeRing()
        return
    end

    local aoe = tonumber(aoeYd)
    local rng = tonumber(rngYd)
    if (not aoe or aoe <= 0) and (not rng or rng <= 0) then
        HideRangeRing()
        return
    end

    local scaleMult = (cfg and tonumber(cfg.ringScale)) or 1.0
    ringRadiusAoe = (aoe and aoe > 0) and (aoe * scaleMult) or 0
    ringRadiusRng = (rng and rng > 0) and (rng * scaleMult) or 0

    local parts = {}
    if ringRadiusAoe > 0 then
        table.insert(parts, string.format("|cffc88cff%syd AoE|r", tostring(aoe)))
    end
    if ringRadiusRng > 0 then
        table.insert(parts, string.format("|cff66ccff%syd Range|r", tostring(rng)))
    end
    ringLabel:SetText(string.format("%s  •  %s", spellName or "Spell", table.concat(parts, "  |  ")))
    ringBadge:SetWidth(math.max(120, ringLabel:GetStringWidth() + 18))

    aoeFill:Hide()
    rngFill:Hide()
    ringActive = true
    ringUpdateAcc = 999
    ringHolder:Show()
    ringHolder:SetScript("OnUpdate", RingOnUpdate)
end

local function GetCleanSpellName(entry, slot)
    if type(AZS_SpellName) == "function" and entry.spell then
        local n = AZS_SpellName(entry.spell); if n and n ~= "" then return n end
    end
    if type(AZS_SPELL_NAMES) == "table" and entry.key and AZS_SPELL_NAMES[entry.key] then return AZS_SPELL_NAMES[entry.key] end
    if entry.key then
        return string.gsub(string.gsub(entry.key, "_", " "), "(%a)([%w']*)", function(a, b) return string.upper(a) .. b end)
    end
    return "Spell " .. tostring(slot)
end

local function GetSpellMetrics(key)
    local tip = (type(AZS_SPELLTIPS) == "table" and key) and AZS_SPELLTIPS[key] or nil
    if not tip or tip == "" then
        return "|cff888888--|r", "|cff888888--|r", "|cff888888--|r", "|cff888888--|r", nil, nil
    end

    local low = string.lower(tip)
    local _, _, tgtNum = string.find(low, "up to (%d+) enem")
    if not tgtNum then _, _, tgtNum = string.find(low, "(%d+)%s+missiles?") end
    if not tgtNum then _, _, tgtNum = string.find(low, "(%d+)%s+bolts?") end
    if not tgtNum then _, _, tgtNum = string.find(low, "(%d+)%s+chains?") end
    if not tgtNum then _, _, tgtNum = string.find(low, "(%d+)%s+bounces?") end
    if not tgtNum then _, _, tgtNum = string.find(low, "calls%s+(%d+)%s+") end
    if not tgtNum then _, _, tgtNum = string.find(low, "summons%s+(%d+)%s+") end

    local _, _, firstYd = string.find(tip, "(%d+%.?%d*)%s*yd")
    local aoeYd = nil
    local colonPos = string.find(tip, ":")
    if colonPos then
        _, _, aoeYd = string.find(string.sub(tip, colonPos + 1), "(%d+%.?%d*)%s*yd")
    end
    if not aoeYd then _, _, aoeYd = string.find(low, "every enemy within%s+(%d+%.?%d*)%s*yd") end
    if not aoeYd then _, _, aoeYd = string.find(low, "all enemies within%s+(%d+%.?%d*)%s*yd") end
    if not aoeYd then _, _, aoeYd = string.find(low, "(%d+%.?%d*)%s*yd%s*radius") end
    if not aoeYd then _, _, aoeYd = string.find(low, "around[^%.]+within%s+(%d+%.?%d*)%s*yd") end
    if not aoeYd and not tgtNum then
        _, _, aoeYd = string.find(low, "enemies within%s+(%d+%.?%d*)%s*yd")
    end

    local isAoEText = (not tgtNum) and (
        string.find(low, "all enemies", 1, true)
        or string.find(low, "every enemy", 1, true)
        or string.find(low, "enemies within", 1, true)
        or string.find(low, "nearby enemies", 1, true)
        or string.find(low, "radius", 1, true)
        or string.find(low, "cone", 1, true)
        or string.find(low, "splash", 1, true)
    )

    if not aoeYd and firstYd and isAoEText then
        aoeYd = firstYd
        firstYd = nil
    end

    local clean = string.gsub(tip, "[Ee]very%s+%d+%.?%d*%s*sec%.?", "")
    local durs = {}
    for num in string.gfind(clean, "(%d+%.?%d*)%s*sec") do
        if table.getn(durs) < 2 then table.insert(durs, num) end
    end

    local tgtStr
    if tgtNum then
        tgtStr = "|cffff8c66" .. tgtNum .. "|r"
    elseif aoeYd or isAoEText then
        tgtStr = "|cffff8c66All|r"
    elseif firstYd then
        tgtStr = "|cffff8c661|r"
    else
        tgtStr = "|cff888888--|r"
    end

    local rngStr = firstYd and ("|cff66ccff" .. firstYd .. "yd|r") or "|cff888888--|r"
    local aoeStr = aoeYd and ("|cffb88ce8" .. aoeYd .. "yd|r") or "|cff888888--|r"
    local durStr = (table.getn(durs) > 0) and ("|cff66e08c" .. table.concat(durs, "/") .. "s|r") or "|cff888888--|r"
    return tgtStr, rngStr, aoeStr, durStr, tonumber(aoeYd), tonumber(firstYd)
end

local function FormatCD(cdmax)
    return (cdmax and cdmax > 0) and string.format("|cffffd100%.1fs|r", cdmax) or "|cff888888--|r"
end

local function ShowRowTooltip(row)
    local entry = row.spellEntry; if not entry then return end
    local sName = GetCleanSpellName(entry, row.slotIndex)
    GameTooltip:SetOwner(row, "ANCHOR_LEFT"); GameTooltip:ClearLines()
    GameTooltip:AddDoubleLine(sName, "Rank " .. tostring(entry.rank or 1), 1, 1, 1, 0, 1, 0)
    if entry.cdmax and entry.cdmax > 0 then GameTooltip:AddLine(string.format("%.1f sec cooldown", entry.cdmax), 1, 0.82, 0) end
    local tipText = (type(AZS_SPELLTIPS) == "table" and entry.key) and AZS_SPELLTIPS[entry.key] or nil
    if tipText and tipText ~= "" then GameTooltip:AddLine(tipText, 1, 0.82, 0, 1)
    elseif row.slotIndex then GameTooltip:SetAction(row.slotIndex) end
    GameTooltip:Show()

    ShowRangeRing(sName, row.aoeVal, row.rngVal)
end

local rows = {}
for i = 1, 12 do
    local row = CreateFrame("Frame", nil, f)
    row:SetHeight(18)
    row:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -26 - (i - 1) * 19)
    row:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -26 - (i - 1) * 19)
    row:EnableMouse(true)

    row.highlight = row:CreateTexture(nil, "HIGHLIGHT")
    row.highlight:SetAllPoints(row)
    row.highlight:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    row.highlight:SetBlendMode("ADD")

    row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetWidth(16); row.icon:SetHeight(16); row.icon:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0); row.name:SetWidth(135); row.name:SetJustifyH("LEFT"); ApplySpellFont(row.name)

    row.cols = {}
    for j = 1, table.getn(COL_DEFS) do
        local def = COL_DEFS[j]
        local fs = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetWidth(def.width)
        fs:SetJustifyH("RIGHT")
        ApplySpellFont(fs)
        row.cols[def.key] = fs
    end

    row:SetScript("OnEnter", function(self) ShowRowTooltip(self) end)
    row:SetScript("OnLeave", function()
        GameTooltip:Hide()
        HideRangeRing()
    end)
    row:RegisterForDrag("LeftButton")
    row:SetScript("OnDragStart", function()
        local onDrag = f:GetScript("OnDragStart")
        if onDrag then onDrag(f) end
    end)
    row:SetScript("OnDragStop", function()
        local onStop = f:GetScript("OnDragStop")
        if onStop then onStop(f) end
    end)
    rows[i] = row
end

function SilveryxdUI:UpdateSpellColumns()
    local cfg = (SilveryxdUIDB and SilveryxdUIDB.spellCols) or { tgt = true, rng = true, aoe = true, dur = true, cd = true, ring = true }
    if cfg.ring == false then
        HideRangeRing()
    end
    local colsWidth = 0
    local prevHdr = nil

    for i = 1, table.getn(COL_DEFS) do
        local def = COL_DEFS[i]
        local h = headers[def.key]
        if cfg[def.key] ~= false then
            h:ClearAllPoints()
            if not prevHdr then
                h:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -8)
                colsWidth = colsWidth + def.width
            else
                h:SetPoint("RIGHT", prevHdr, "LEFT", -6, 0)
                colsWidth = colsWidth + def.width + 6
            end
            h:Show()
            prevHdr = h
        else
            h:Hide()
        end
    end

    for r = 1, 12 do
        local row = rows[r]
        local prevFS = nil
        for i = 1, table.getn(COL_DEFS) do
            local def = COL_DEFS[i]
            local fs = row.cols[def.key]
            if cfg[def.key] ~= false then
                fs:ClearAllPoints()
                if not prevFS then
                    fs:SetPoint("RIGHT", row, "RIGHT", 0, 0)
                else
                    fs:SetPoint("RIGHT", prevFS, "LEFT", -6, 0)
                end
                fs:Show()
                prevFS = fs
            else
                fs:Hide()
            end
        end
    end

    f.baseWidth = math.max(185, 167 + colsWidth)
    f:SetWidth(f.baseWidth)
end

local elapsedSince = 0
f:SetScript("OnUpdate", function(self, elapsed)
    elapsedSince = elapsedSince + (elapsed or 0.03)
    if elapsedSince < 0.2 then return end
    elapsedSince = 0

    if not f.colsInitialized and SilveryxdUIDB and SilveryxdUIDB.spellCols then
        f.colsInitialized = true
        SilveryxdUI:UpdateSpellColumns()
    end

    local activeCount = 0
    local anyHovered = false
    if type(AZS_SPELLS) == "table" then
        for i = 1, 12 do
            local entry = AZS_SPELLS[i]
            if type(entry) == "table" and (entry.spell or entry.key) then
                activeCount = activeCount + 1
                local row = rows[activeCount]; row.spellEntry = entry; row.slotIndex = i
                row.icon:SetTexture(GetActionTexture(i) or "Interface\\Icons\\INV_Misc_QuestionMark")
                row.name:SetText(GetCleanSpellName(entry, i) .. " |cff00ff00(R" .. tostring(entry.rank or 1) .. ")|r")
                local tgtStr, rngStr, aoeStr, durStr, aoeNum, rngNum = GetSpellMetrics(entry.key)
                row.aoeVal = aoeNum
                row.rngVal = rngNum
                row.cols.tgt:SetText(tgtStr)
                row.cols.rng:SetText(rngStr)
                row.cols.aoe:SetText(aoeStr)
                row.cols.dur:SetText(durStr)
                row.cols.cd:SetText(FormatCD(entry.cdmax))
                row:Show()
                if MouseIsOver(row) and GameTooltip:IsOwned(row) then
                    anyHovered = true
                    ShowRowTooltip(row)
                end
            end
        end
    end
    if not anyHovered and ringHolder:IsShown() then
        HideRangeRing()
    end
    for i = activeCount + 1, 12 do
        rows[i].spellEntry = nil
        rows[i].aoeVal = nil
        rows[i].rngVal = nil
        rows[i]:Hide()
    end
    f:SetHeight(math.max(48, 32 + activeCount * 19))
    SilveryxdUI:RefreshAllLayouts()
end)



