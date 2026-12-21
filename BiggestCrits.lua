-- Addon Name: SilveryxdUI
-- File: BiggestCrits.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.

local f = SilveryxdUI:CreatePanel("crits", "Biggest Crits", 235, 180, {
    shown = true, scale = 1.0, snapTo = "run", point = "CENTER", relPoint = "CENTER", x = -300, y = -145
})

-- Crisp TrueType font + dark drop shadow for all crit/proc text (Segoe UI Semibold).
-- No "OUTLINE" flag (3.3.5a's outline bakes small text jagged); the shadow is applied at runtime instead.
local CRIT_FONT = "Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf"
local function ApplyCritFont(fs, size)
    if not fs then return end
    fs:SetFont(CRIT_FONT, size or 11, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
end

local clearBtn = SilveryxdUI:CreateButton(f, 36, 15, "Reset")
clearBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -5)
clearBtn:SetScript("OnClick", function()
    SilveryxdUI:ClearCrits()
    SilveryxdUI:Print("Biggest Crits & Procs reset.")
end)

local statStrip = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
statStrip:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -23)
statStrip:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -23)
statStrip:SetJustifyH("LEFT")
ApplyCritFont(statStrip)
statStrip:SetText("|cffffd100DMG +0%|r  |cffccccccCRIT 0%|r  |cffccccccCDMG +0%|r")

local hdrLine = f:CreateTexture(nil, "ARTWORK")
hdrLine:SetHeight(1); hdrLine:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -37); hdrLine:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -37)
hdrLine:SetTexture(1, 1, 1, 0.15)

local MAX_CRIT_ROWS = 6
local MAX_PROC_ROWS = 5

local function AttachRowTooltip(row, isProc)
    row:EnableMouse(true)
    row:SetScript("OnEnter", function(self)
        local d = self.entryData
        if not d then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(d.name, isProc and 0.40 or 1.0, isProc and 0.80 or 0.85, isProc and 1.0 or 0.25)
        if isProc then
            GameTooltip:AddLine("Max Burst / Tick: " .. SilveryxdUI:FormatSpacedInt(d.maxVal), 0.70, 0.92, 1.0)
            GameTooltip:AddLine("Source: Server-side Talent / Jewel Proc", 0.75, 0.75, 0.80)
        else
            GameTooltip:AddLine("Biggest Crit: " .. SilveryxdUI:FormatSpacedInt(d.maxVal), 1, 1, 1)
            if d.target and d.target ~= "" then
                GameTooltip:AddLine("Target Hit: |cffffd100" .. d.target .. "|r", 0.85, 0.95, 0.85)
            end
        end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local critRows = {}
for i = 1, MAX_CRIT_ROWS do
    local row = CreateFrame("Frame", nil, f)
    row:SetHeight(18)
    row:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -41 - (i - 1) * 19)
    row:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -41 - (i - 1) * 19)

    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(row)
    bg:SetTexture(0.18, 0.35, 0.22, 0.45)

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetWidth(16); row.icon:SetHeight(16); row.icon:SetPoint("LEFT", row, "LEFT", 1, 0)

    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 5, 0)
    row.name:SetPoint("RIGHT", row, "RIGHT", -68, 0)
    row.name:SetJustifyH("LEFT")
    ApplyCritFont(row.name)

    row.val = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.val:SetPoint("RIGHT", row, "RIGHT", -3, 0)
    row.val:SetJustifyH("RIGHT")
    ApplyCritFont(row.val)

    AttachRowTooltip(row, false)
    row:Hide()
    critRows[i] = row
end

local procDivider = f:CreateTexture(nil, "ARTWORK")
procDivider:SetHeight(1)
procDivider:SetTexture(0.35, 0.70, 1.0, 0.28)
procDivider:Hide()

local procHeader = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
procHeader:SetJustifyH("LEFT")
ApplyCritFont(procHeader)
procHeader:SetText("|cff66ccffTalent / Jewel Procs|r |cff888888(Max Ticks/AoE Ticks)|r")
procHeader:Hide()

local procRows = {}
for i = 1, MAX_PROC_ROWS do
    local row = CreateFrame("Frame", nil, f)
    row:SetHeight(18)

    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(row)
    bg:SetTexture(0.14, 0.24, 0.38, 0.48)

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetWidth(16); row.icon:SetHeight(16); row.icon:SetPoint("LEFT", row, "LEFT", 1, 0)

    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 5, 0)
    row.name:SetPoint("RIGHT", row, "RIGHT", -68, 0)
    row.name:SetJustifyH("LEFT")
    ApplyCritFont(row.name)

    row.val = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.val:SetPoint("RIGHT", row, "RIGHT", -3, 0)
    row.val:SetJustifyH("RIGHT")
    row.val:SetTextColor(0.55, 0.88, 1.0)
    ApplyCritFont(row.val)

    AttachRowTooltip(row, true)
    row:Hide()
    procRows[i] = row
end

local iconByName = {}
local function ResolveIconBySpellID(spellID)
    if not spellID or spellID == 0 then return nil end
    local _, _, tex = GetSpellInfo(spellID)
    if tex and tex ~= "" then return tex end
    return nil
end

local function RefreshSpellIcons()
    for i = 1, 24 do
        local tex = GetActionTexture(i)
        if tex and type(AZS_SPELLS) == "table" and type(AZS_SPELLS[i]) == "table" then
            local e = AZS_SPELLS[i]
            local nm = (type(AZS_SpellName) == "function" and e.spell and AZS_SpellName(e.spell)) or (e.key and AZS_SPELL_NAMES and AZS_SPELL_NAMES[e.key])
            if nm then iconByName[nm] = tex end
        end
    end
    if type(AZS_SPELLS) == "table" then
        for _, e in pairs(AZS_SPELLS) do
            if type(e) == "table" and e.spell then
                local nm = (type(AZS_SpellName) == "function" and e.spell and AZS_SpellName(e.spell)) or (e.key and AZS_SPELL_NAMES and AZS_SPELL_NAMES[e.key])
                local tex = e.icon or ResolveIconBySpellID(e.spell)
                if nm and tex then iconByName[nm] = tex end
            end
        end
    end
    if type(AZS_METER) == "table" then
        for i = 1, table.getn(AZS_METER) do
            local m = AZS_METER[i]
            if type(m) == "table" and m.name then
                local tex = m.icon or ResolveIconBySpellID(m.spell)
                if tex then iconByName[m.name] = tex end
            end
        end
    end
end

local critMap, procMap, combatLogSpells, prevMeterDmg = {}, {}, {}, {}
local lastRunTime = 0

function SilveryxdUI:ClearCrits()
    critMap, procMap, combatLogSpells, prevMeterDmg = {}, {}, {}, {}
    for i = 1, MAX_CRIT_ROWS do critRows[i].entryData = nil; critRows[i]:Hide() end
    procDivider:Hide()
    procHeader:Hide()
    for i = 1, MAX_PROC_ROWS do procRows[i].entryData = nil; procRows[i]:Hide() end
    f:SetHeight(58)
    SilveryxdUI:RefreshAllLayouts()
end

local function RecordCrit(spellName, amount, spellId, targetName)
    if not spellName or spellName == "" or not amount or amount <= 0 then return end
    combatLogSpells[spellName] = true
    procMap[spellName] = nil
    if spellId and not iconByName[spellName] then
        local tex = ResolveIconBySpellID(spellId)
        if tex then iconByName[spellName] = tex end
    end
    local cur = critMap[spellName]
    if not cur then
        critMap[spellName] = { name = spellName, maxVal = amount, target = targetName or "" }
    elseif amount > cur.maxVal then
        cur.maxVal = amount
        cur.target = targetName or cur.target
    end
end

local function RecordProc(procName, delta, spellId)
    if not procName or procName == "" or not delta or delta <= 0 then return end
    if combatLogSpells[procName] or critMap[procName] then return end
    if spellId and not iconByName[procName] then
        local tex = ResolveIconBySpellID(spellId)
        if tex then iconByName[procName] = tex end
    end
    local cur = procMap[procName]
    if not cur then
        procMap[procName] = { name = procName, maxVal = delta }
    elseif delta > cur.maxVal then
        cur.maxVal = delta
    end
end

-- ─── Talent / milestone detection (auto from the game's table — no hardcoding)
-- The game defines EVERY talent and milestone as a global:
--   AZS_TALENT_TREES  (AzerothSurvivors\Talents\SurvivorsTalents.lua)
-- class -> { trees }; each tree is an array where [1] is the tree header
-- (name/icon/background) and [2..n] are talents with key + name.
-- Build a name set from it lazily at first use, so new or renamed talents
-- (Blood Frenzy and any future milestones) are caught automatically and a
-- missing global (load-order edge case) just falls back to the old behavior.
local talentNameSet  -- nil until built
local function IsTalentName(name)
    if talentNameSet == nil then
        if type(AZS_TALENT_TREES) ~= "table" then return false end
        local set = {}
        for classKey, classTrees in pairs(AZS_TALENT_TREES) do
            if type(classTrees) == "table" then
                for t = 1, table.getn(classTrees) do
                    local tree = classTrees[t]
                    if type(tree) == "table" then
                        for i = 2, table.getn(tree) do
                            local talent = tree[i]
                            if type(talent) == "table" and talent.key and talent.name then
                                set[talent.name] = true
                            end
                        end
                    end
                end
            end
        end
        talentNameSet = set
    end
    return talentNameSet[name] == true
end

-- Talent / milestone procs seen in the combat log (e.g. Blood Frenzy's bleed)
-- are routed into the "Talent / Jewel Procs" section instead of the top
-- direct-spell list. Same metric as before (biggest single critical hit);
-- the handler still marks combatLogSpells, so the AZS_METER diff cannot
-- double-record the same name.
local function RecordTalentProc(spellName, amount, spellId)
    if not spellName or spellName == "" or not amount or amount <= 0 then return end
    critMap[spellName] = nil
    if spellId and not iconByName[spellName] then
        local tex = ResolveIconBySpellID(tonumber(spellId))
        if tex then iconByName[spellName] = tex end
    end
    local cur = procMap[spellName]
    if not cur then
        procMap[spellName] = { name = spellName, maxVal = amount }
    elseif amount > cur.maxVal then
        cur.maxVal = amount
    end
end

local function SyncProcMeter()
    if type(AZS_METER) ~= "table" then return end
    for i = 1, table.getn(AZS_METER) do
        local m = AZS_METER[i]
        if type(m) == "table" and m.name and m.dmg then
            local nm = m.name
            local dmg = tonumber(m.dmg) or 0
            local sid = tonumber(m.spell)
            if sid and sid > 0 and not iconByName[nm] then
                local tex = ResolveIconBySpellID(sid)
                if tex then iconByName[nm] = tex end
            end
            local prev = prevMeterDmg[nm]
            if prev == nil then
                prevMeterDmg[nm] = dmg
            elseif dmg > prev then
                local delta = dmg - prev
                prevMeterDmg[nm] = dmg
                if not combatLogSpells[nm] and not critMap[nm] and delta > 0 then
                    RecordProc(nm, delta, sid)
                end
            elseif dmg < prev then
                prevMeterDmg[nm] = dmg
            end
        end
    end
end

f:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
f:SetScript("OnEvent", function(self, ev, ...)
    if ev ~= "COMBAT_LOG_EVENT_UNFILTERED" then return end
    local _, subEvent, srcGUID, _, srcFlags, dstGUID, dstName = select(1, ...)
    if not subEvent or not dstGUID or dstGUID == UnitGUID("player") then return end
    local isMine = (srcGUID ~= nil and srcGUID == UnitGUID("player")) or (type(srcFlags) == "number" and bit.band(srcFlags, 0x1) ~= 0)
    if not isMine then return end

    if subEvent == "SWING_DAMAGE" then
        local amount, _, _, _, _, _, critical = select(9, ...)
        if amount and amount > 0 then
            combatLogSpells["Attack"] = true
            procMap["Attack"] = nil
            if critical then
                RecordCrit("Attack", tonumber(amount), 6603, dstName)
            end
        end
    elseif subEvent == "SPELL_DAMAGE" or subEvent == "SPELL_PERIODIC_DAMAGE" or subEvent == "RANGE_DAMAGE" or subEvent == "DAMAGE_SHIELD" or subEvent == "DAMAGE_SPLIT" then
        local spellId, spellName, _, amount, _, _, _, _, _, critical = select(9, ...)
        if spellName and amount and amount > 0 then
            combatLogSpells[spellName] = true
            if IsTalentName(spellName) then
                -- Talent / milestone proc (e.g. Blood Frenzy): goes into the
                -- "Talent / Jewel Procs" section, never the top spell list.
                -- No procMap erase here — the combat log IS its source.
                if critical then
                    RecordTalentProc(spellName, tonumber(amount), tonumber(spellId))
                end
            else
                procMap[spellName] = nil
                if critical then
                    RecordCrit(spellName, tonumber(amount), tonumber(spellId), dstName)
                end
            end
        end
    end
end)

local elapsedSince = 0
f:SetScript("OnUpdate", function(self, elapsed)
    elapsedSince = elapsedSince + (elapsed or 0.03)
    if elapsedSince < 0.25 then return end
    elapsedSince = 0

    local run = type(AZS_RUN) == "table" and AZS_RUN or nil
    if run then
        local t = tonumber(run.t) or 0
        if t < lastRunTime then SilveryxdUI:ClearCrits() end
        lastRunTime = t
    end

    SyncProcMeter()

    if type(AZS_STATS) == "table" then
        local dmg = math.floor(((tonumber(AZS_STATS.dmg) or 1) - 1) * 100 + 0.5)
        local crit = math.floor((tonumber(AZS_STATS.crit) or 0) * 100 + 0.5)
        local cdmg = math.floor(((tonumber(AZS_STATS.cm) or 1) - 1) * 100 + 0.5)
        statStrip:SetText(string.format("|cffffd100DMG %+d%%|r  |cffddddddCRIT %d%%|r  |cffddddddCDMG %+d%%|r", dmg, crit, cdmg))
    end

    RefreshSpellIcons()

    local cList = {}
    for _, entry in pairs(critMap) do table.insert(cList, entry) end
    table.sort(cList, function(a, b) return a.maxVal > b.maxVal end)

    local shownCrits = math.min(MAX_CRIT_ROWS, table.getn(cList))
    for i = 1, shownCrits do
        local item = cList[i]
        local row = critRows[i]
        row.entryData = item
        row.icon:SetTexture(iconByName[item.name] or "Interface\\Icons\\Ability_CriticalStrike")
        row.name:SetText(item.name)
        row.val:SetText(SilveryxdUI:FormatSpacedInt(item.maxVal))
        row:Show()
    end
    for i = shownCrits + 1, MAX_CRIT_ROWS do critRows[i].entryData = nil; critRows[i]:Hide() end

    local pList = {}
    for _, entry in pairs(procMap) do table.insert(pList, entry) end
    table.sort(pList, function(a, b) return a.maxVal > b.maxVal end)

    local shownProcs = math.min(MAX_PROC_ROWS, table.getn(pList))
    local yCursor = 41 + shownCrits * 19

    if shownProcs > 0 then
        yCursor = yCursor + 4
        procDivider:ClearAllPoints()
        procDivider:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -yCursor)
        procDivider:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -yCursor)
        procDivider:Show()

        yCursor = yCursor + 4
        procHeader:ClearAllPoints()
        procHeader:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -yCursor)
        procHeader:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -yCursor)
        procHeader:Show()

        yCursor = yCursor + 15
        for i = 1, shownProcs do
            local item = pList[i]
            local row = procRows[i]
            row.entryData = item
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -yCursor - (i - 1) * 19)
            row:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -yCursor - (i - 1) * 19)
            row.icon:SetTexture(iconByName[item.name] or "Interface\\Icons\\Spell_Holy_GreaterBlessingofKings")
            row.name:SetText(item.name)
            row.val:SetText(SilveryxdUI:FormatSpacedInt(item.maxVal))
            row:Show()
        end
        for i = shownProcs + 1, MAX_PROC_ROWS do procRows[i].entryData = nil; procRows[i]:Hide() end
        yCursor = yCursor + shownProcs * 19
    else
        procDivider:Hide()
        procHeader:Hide()
        for i = 1, MAX_PROC_ROWS do procRows[i].entryData = nil; procRows[i]:Hide() end
    end

    f:SetHeight(math.max(58, yCursor + 6))
    SilveryxdUI:RefreshAllLayouts()
end)

