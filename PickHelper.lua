-- Addon Name: SilveryxdUI
-- File: PickHelper.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.

local DEFAULT_STATS = {
    { name = "Crit Damage",      enabled = true,  prio = 1 },
    { name = "Cooldown",         enabled = true,  prio = 1 },
    { name = "Damage",           enabled = true,  prio = 1 },
    { name = "Crit",             enabled = true,  prio = 1 },
    { name = "Echo",             enabled = true,  prio = 1 },
    { name = "Damage Reduction", enabled = false, prio = 2 },
    { name = "Targets",          enabled = false, prio = 2 },
    { name = "Area",             enabled = false, prio = 2 },
    { name = "Haste",            enabled = false, prio = 2 },
    { name = "Movement Speed",   enabled = false, prio = 3 },
    { name = "Pickup Range",     enabled = false, prio = 3 },
    { name = "Luck",             enabled = false, prio = 3 },
    { name = "Gold Gain",        enabled = false, prio = 3 },
    { name = "XP Gain",          enabled = false, prio = 3 },
    { name = "Leech",            enabled = false, prio = 3 },
    { name = "Max Health",       enabled = false, prio = 3 },
}

-- Crisp TrueType font + dark drop shadow for all Card Assist text (Segoe UI Semibold).
-- No "OUTLINE" flag (3.3.5a's outline bakes small text jagged); the shadow is applied at runtime instead.
local PH_FONT = "Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf"
local function ApplyPHFont(fs, size)
    if not fs then return end
    fs:SetFont(PH_FONT, size or 11, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
end

local RARITY_NAMES = {
    [1] = "Common",
    [2] = "Uncommon",
    [3] = "Rare",
    [4] = "Epic",
    [5] = "Legendary",
}

local BADGE_WORDS = {
    common = true,
    uncommon = true,
    rare = true,
    epic = true,
    legendary = true,
    build = true,
    alt = true,
    ["alt."] = true,
    stat = true,
    spell = true,
    ability = true,
    passive = true,
    new = true,
}

local function CollapseSpacedWord(s)
    local noSpace = string.gsub(string.lower(s or ""), "%s+", "")
    return noSpace
end

local function IsJunkBadge(s)
    local low = string.lower(s or "")
    local collapsed = CollapseSpacedWord(low)
    if BADGE_WORDS[low] or BADGE_WORDS[collapsed] then return true end
    if string.find(low, "^%a %a %a") then return true end
    if string.find(low, "^rank ") or string.find(low, "^improves") or string.find(low, "^banish") then return true end
    return false
end

local function PH_Print(msg, force)
    local ph = SilveryxdUIDB and SilveryxdUIDB.pickHelper
    if force or not ph or ph.chatPrint ~= false then
        SilveryxdUI:Print(msg)
    end
end

local function CleanJunkEntries(list)
    if type(list) ~= "table" then return end
    for i = table.getn(list), 1, -1 do
        if IsJunkBadge(list[i].name) then
            table.remove(list, i)
        end
    end
end

local function SortCheckedToTop(list)
    if type(list) ~= "table" then return end
    local checked, unchecked = {}, {}
    local n = table.getn(list)
    for i = 1, n do
        if list[i].enabled then
            table.insert(checked, list[i])
        else
            table.insert(unchecked, list[i])
        end
    end
    local pos = 0
    for i = 1, table.getn(checked) do
        pos = pos + 1
        list[pos] = checked[i]
    end
    for i = 1, table.getn(unchecked) do
        pos = pos + 1
        list[pos] = unchecked[i]
    end
end

local function CloneItemList(src)
    local out = {}
    if type(src) ~= "table" then return out end
    for i = 1, table.getn(src) do
        table.insert(out, {
            name = src[i].name,
            enabled = src[i].enabled and true or false,
            prio = tonumber(src[i].prio) or 1,
        })
    end
    return out
end

local function GetPlayerClassKey()
    local _, tok = UnitClass("player")
    return (tok and tok ~= "") and string.upper(tok) or "DEFAULT"
end

local function PH_EnsureDB()
    SilveryxdUIDB = SilveryxdUIDB or {}
    if type(SilveryxdUIDB.pickHelper) ~= "table" then
        if type(SilveryxdUIDB.autoPick) == "table" then
            SilveryxdUIDB.pickHelper = SilveryxdUIDB.autoPick
            SilveryxdUIDB.autoPick = nil
        else
            SilveryxdUIDB.pickHelper = {}
        end
    end
    local ph = SilveryxdUIDB.pickHelper
    if ph.enabled == nil then ph.enabled = false end
    if ph.glowBorder == nil then ph.glowBorder = false end
    if not tonumber(ph.borderThickness) then ph.borderThickness = 5 end
    if type(ph.borderColor) ~= "table" then ph.borderColor = { 0.15, 1.0, 0.35 } end
    if ph.chatPrint == nil then ph.chatPrint = true end
    if type(ph.manualTab) ~= "table" then ph.manualTab = {} end

    local cls = GetPlayerClassKey()

    if type(ph.skillsByClass) ~= "table" then ph.skillsByClass = {} end
    if type(ph.skillsByClass[cls]) ~= "table" then ph.skillsByClass[cls] = {} end
    local clsSkills = ph.skillsByClass[cls]
    CleanJunkEntries(clsSkills)
    for i = 1, table.getn(clsSkills) do
        if not tonumber(clsSkills[i].prio) then clsSkills[i].prio = 1 end
    end
    SortCheckedToTop(clsSkills)

    if type(ph.statsByClass) ~= "table" then ph.statsByClass = {} end
    if type(ph.statsByClass[cls]) ~= "table" or table.getn(ph.statsByClass[cls]) == 0 then
        if type(ph.stats) == "table" and table.getn(ph.stats) > 0 then
            ph.statsByClass[cls] = CloneItemList(ph.stats)
        else
            ph.statsByClass[cls] = CloneItemList(DEFAULT_STATS)
        end
    end
    local clsStats = ph.statsByClass[cls]
    CleanJunkEntries(clsStats)
    for i = 1, table.getn(clsStats) do
        if not tonumber(clsStats[i].prio) then clsStats[i].prio = 1 end
    end
    SortCheckedToTop(clsStats)

    if type(ph.fallbackByClass) ~= "table" then ph.fallbackByClass = {} end
    if ph.fallbackByClass[cls] == nil then
        ph.fallbackByClass[cls] = (ph.fallbackHighestRarity ~= nil) and ph.fallbackHighestRarity or false
    end

    if type(ph.pickModeByClass) ~= "table" then ph.pickModeByClass = {} end
    if ph.pickModeByClass[cls] ~= "both" and ph.pickModeByClass[cls] ~= "skills" and ph.pickModeByClass[cls] ~= "items" then
        ph.pickModeByClass[cls] = "both"
    end

    return clsSkills, clsStats, cls
end

local function FindInList(list, name)
    local low = string.lower(name or "")
    for i = 1, table.getn(list) do
        if string.lower(list[i].name or "") == low then
            return i
        end
    end
    return nil
end

local function IsKnownJewelName(name)
    local low = string.lower(name or "")
    if low == "mark of fordring" then return true end
    if type(AZS_JEWELRY) == "table" then
        for i = 1, table.getn(AZS_JEWELRY) do
            local jw = AZS_JEWELRY[i]
            local nm = type(jw) == "table" and jw.name or jw
            if type(nm) == "string" and string.lower(nm) == low then return true end
        end
    end
    return false
end

local function IsKnownSpellName(name)
    local low = string.lower(name or "")
    if IsKnownJewelName(name) then return false end
    if low == "auto shot" or low == "attack" then return true end
    if type(AZS_SPELLS) == "table" then
        for i = 1, table.getn(AZS_SPELLS) do
            local sp = AZS_SPELLS[i]
            local nm = type(sp) == "table" and sp.name or nil
            if type(nm) == "string" and string.lower(nm) == low then return true end
        end
    end
    if type(AZS_SPELL_NAMES) == "table" then
        for _, nm in pairs(AZS_SPELL_NAMES) do
            if type(nm) == "string" and string.lower(nm) == low then return true end
        end
    end
    if type(AZS_ABILITIES) == "table" then
        for _, ab in pairs(AZS_ABILITIES) do
            local nm = type(ab) == "table" and (ab.name or ab[1]) or ab
            if type(nm) == "string" and string.lower(nm) == low then return true end
        end
    end
    return false
end

local function LearnCardTitle(name, isSkillHint, insertTop)
    local clsSkills, clsStats = PH_EnsureDB()
    local ph = SilveryxdUIDB.pickHelper
    if not name or name == "" or string.len(name) < 2 then return end
    if IsJunkBadge(name) then return end

    local low = string.lower(name)
    local forcedTab = ph.manualTab[low]
    local isJewel = IsKnownJewelName(name)

    if FindInList(clsSkills, name) and not isJewel and forcedTab ~= "stats" then
        return
    end

    local isSkill
    if forcedTab == "skills" then
        isSkill = true
    elseif forcedTab == "stats" then
        isSkill = false
    else
        isSkill = (not isJewel) and (isSkillHint or IsKnownSpellName(name))
    end

    if isSkill then
        local movedEntry = nil
        for _, list in pairs(ph.statsByClass) do
            local badIdx = FindInList(list, name)
            if badIdx then
                if not movedEntry then movedEntry = list[badIdx] end
                table.remove(list, badIdx)
            end
        end
        if FindInList(clsSkills, name) then return end
        local entry = movedEntry or { name = name, enabled = false, prio = 1 }
        if insertTop then
            table.insert(clsSkills, 1, entry)
        else
            table.insert(clsSkills, entry)
        end
        SortCheckedToTop(clsSkills)
    else
        if isJewel or forcedTab == "stats" then
            for _, list in pairs(ph.skillsByClass) do
                local badIdx = FindInList(list, name)
                if badIdx then table.remove(list, badIdx) end
            end
        end
        if FindInList(clsStats, name) then return end
        for _, list in pairs(ph.statsByClass) do
            if type(list) == "table" and not FindInList(list, name) then
                if insertTop then
                    table.insert(list, 1, { name = name, enabled = false, prio = 1 })
                else
                    table.insert(list, { name = name, enabled = false, prio = 1 })
                end
                SortCheckedToTop(list)
            end
        end
    end
    if SilveryxdUI.RefreshPickHelperList then SilveryxdUI:RefreshPickHelperList() end
end

local function SyncKnownSpells(insertTop)
    PH_EnsureDB()
    if type(AZS_SPELLS) == "table" then
        for i = 1, table.getn(AZS_SPELLS) do
            local sp = AZS_SPELLS[i]
            if type(sp) == "table" and type(sp.name) == "string" and sp.name ~= "" then
                LearnCardTitle(sp.name, true, insertTop)
            end
        end
    end
    if type(AZS_JEWELRY) == "table" then
        for i = 1, table.getn(AZS_JEWELRY) do
            local jw = AZS_JEWELRY[i]
            local nm = type(jw) == "table" and jw.name or jw
            if type(nm) == "string" and nm ~= "" then
                LearnCardTitle(nm, false, insertTop)
            end
        end
    end
    LearnCardTitle("Mark of Fordring", false, insertTop)
    if type(AZS_SPELL_NAMES) == "table" then
        for _, nm in pairs(AZS_SPELL_NAMES) do
            if type(nm) == "string" and nm ~= "" then LearnCardTitle(nm, true, insertTop) end
        end
    end
    if type(AZS_ABILITIES) == "table" then
        for _, ab in pairs(AZS_ABILITIES) do
            local nm = type(ab) == "table" and (ab.name or ab[1]) or ab
            if type(nm) == "string" and nm ~= "" then LearnCardTitle(nm, true, insertTop) end
        end
    end
    if type(GetNumSpellTabs) == "function" and type(GetSpellTabInfo) == "function" and type(GetSpellName) == "function" then
        for t = 1, GetNumSpellTabs() do
            local _, _, offset, numSpells = GetSpellTabInfo(t)
            if offset and numSpells then
                for s = offset + 1, offset + numSpells do
                    local sName = GetSpellName(s, "spell")
                    if type(sName) == "string" and sName ~= "" and sName ~= "Attack" then
                        LearnCardTitle(sName, true, insertTop)
                    end
                end
            end
        end
    end
end

local function ScoreColor(r, g, b)
    if not r or not g or not b then return 0 end
    if r > 0.85 and g > 0.30 and g < 0.70 and b < 0.25 then return 5 end
    if r > 0.45 and g < 0.45 and b > 0.70 then return 4 end
    if r < 0.35 and g > 0.25 and b > 0.70 then return 3 end
    if r < 0.40 and g > 0.75 and b < 0.40 then return 2 end
    return 0
end

local function CleanText(txt)
    local s = string.gsub(txt or "", "|c%x%x%x%x%x%x%x%x", "")
    s = string.gsub(s, "|r", "")
    s = string.gsub(s, "[\r\n]+", " ")
    s = string.gsub(s, "^%s+", "")
    s = string.gsub(s, "%s+$", "")
    return s
end

local function CollectDirectTexts(frame, out)
    if not frame then return end
    local regs = { frame:GetRegions() }
    for i = 1, table.getn(regs) do
        local r = regs[i]
        if r and r:IsShown() and r:GetObjectType() == "FontString" then
            local clean = CleanText(r:GetText())
            if clean ~= "" then
                table.insert(out, string.lower(clean))
            end
        end
    end
end

local function IsReplacePopupOpen()
    local cf = getglobal("AZSCardsFrame")
    if not cf or not cf:IsShown() then return true end
    local kids = { cf:GetChildren() }
    for i = 1, table.getn(kids) do
        local k = kids[i]
        local kn = k and k:GetName() or ""
        if k and k:IsShown() and not string.find(kn, "^AZSCard") and not string.find(kn, "Reroll") and not string.find(kn, "Skip") and not string.find(kn, "Tray") then
            local popTexts = {}
            CollectDirectTexts(k, popTexts)
            local pJoined = table.concat(popTexts, " ")
            if string.find(pJoined, "replace", 1, true) or string.find(pJoined, "lost for good", 1, true) then
                return true
            end
        end
    end
    return false
end

local function IsDescriptionLine(low)
    if low == "new amulet" or low == "new ring" or low == "new trinket" or low == "upgrade" or low == "empower" then return true end
    if string.find(low, "^replaces ") or string.find(low, "^upgrades ") or string.find(low, "^empowers ") then return true end
    if string.find(low, "^improves") or string.find(low, "^increases") or string.find(low, "^reduces") then return true end
    if string.find(low, "^grants") or string.find(low, "^deals") or string.find(low, "^heals") then return true end
    if string.find(low, "^summons") or string.find(low, "^fires") or string.find(low, "^launches") then return true end
    if string.find(low, "^[%+%-]?%d") or string.find(low, "^equip") or string.find(low, "^slot") then return true end
    if string.len(low) > 55 then return true end
    return false
end

local function InspectCard(frame, state)
    if not frame then return end
    local fname = frame:GetName() or ""
    if string.find(fname, "Banish") then return end

    if not state.title then
        local direct = frame.spellName or frame.itemName or frame.cardTitle or (type(frame.data) == "table" and (frame.data.name or frame.data.title))
        if type(direct) == "string" and CleanText(direct) ~= "" then
            state.title = CleanText(direct)
        end
    end

    local regs = { frame:GetRegions() }
    for i = 1, table.getn(regs) do
        local r = regs[i]
        if r and r:GetObjectType() == "FontString" then
            local raw = r:GetText()
            local clean = CleanText(raw)
            if clean ~= "" and string.len(clean) > 1 then
                local low = string.lower(clean)
                local collapsed = CollapseSpacedWord(low)

                if collapsed == "legendary" then
                    state.exactRarity = 5
                    state.rarity = 5
                elseif collapsed == "epic" then
                    state.exactRarity = 4
                    state.rarity = 4
                elseif collapsed == "rare" then
                    state.exactRarity = 3
                    state.rarity = 3
                elseif collapsed == "uncommon" then
                    state.exactRarity = 2
                    state.rarity = 2
                elseif collapsed == "common" then
                    state.exactRarity = 1
                    state.rarity = 1
                else
                    if not state.exactRarity then
                        local _, _, hex = string.find(raw or "", "|cff(%x%x%x%x%x%x)")
                        if hex then
                            local hr = tonumber(string.sub(hex, 1, 2), 16) / 255
                            local hg = tonumber(string.sub(hex, 3, 4), 16) / 255
                            local hb = tonumber(string.sub(hex, 5, 6), 16) / 255
                            local sc = ScoreColor(hr, hg, hb)
                            if sc > state.rarity then state.rarity = sc end
                        end
                        local cr, cg, cb = r:GetTextColor()
                        local sc = ScoreColor(cr, cg, cb)
                        if sc > state.rarity then state.rarity = sc end
                    end

                    if string.find(low, "^rank ") or string.find(low, "new spell") or string.find(low, "new ability") or string.find(low, "spell slot") then
                        state.isSkill = true
                    end
                    if low == "new amulet" or low == "new ring" or low == "new trinket" or low == "empower"
                        or string.find(low, "amulet you wear", 1, true)
                        or string.find(low, "ring you wear", 1, true)
                        or string.find(low, "trinket you wear", 1, true) then
                        state.isJewel = true
                    end
                    if not IsJunkBadge(clean) then
                        table.insert(state.lines, low)
                        if not state.title and not IsDescriptionLine(low) then
                            state.title = clean
                        end
                    end
                end
            end
        end
    end
    local kids = { frame:GetChildren() }
    for i = 1, table.getn(kids) do
        local k = kids[i]
        local kn = k and k:GetName() or ""
        if k and not string.find(kn, "Banish") then
            InspectCard(k, state)
        end
    end
end

local highlightFrame = CreateFrame("Frame", "SilveryxdUI_PickHelperHighlight", UIParent)
highlightFrame:SetFrameStrata("FULLSCREEN_DIALOG")
highlightFrame:SetBackdrop({
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    tile = false, edgeSize = 5,
})
highlightFrame:SetBackdropBorderColor(0.15, 1.0, 0.35, 1.0)
highlightFrame:Hide()

local outerGlow = CreateFrame("Frame", nil, highlightFrame)
outerGlow:SetBackdrop({
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    tile = false, edgeSize = 7,
})
outerGlow:SetBackdropBorderColor(0.15, 1.0, 0.35, 0.55)
outerGlow:Hide()

local badgeBg = highlightFrame:CreateTexture(nil, "OVERLAY")
badgeBg:SetHeight(18)
badgeBg:SetPoint("BOTTOMLEFT", highlightFrame, "TOPLEFT", 0, 2)
badgeBg:SetPoint("BOTTOMRIGHT", highlightFrame, "TOPRIGHT", 0, 2)
badgeBg:SetTexture(0.05, 0.12, 0.10, 0.92)

local badgeTxt = highlightFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
badgeTxt:SetPoint("CENTER", badgeBg, "CENTER", 0, 0)
badgeTxt:SetText("|cff33ff66PRIO PICK [Press 1]|r")
ApplyPHFont(badgeTxt)

local pulseTime = 0
highlightFrame:SetScript("OnUpdate", function(self, elapsed)
    local ph = SilveryxdUIDB and SilveryxdUIDB.pickHelper
    local col = (ph and type(ph.borderColor) == "table") and ph.borderColor or { 0.15, 1.0, 0.35 }
    local r, g, b = col[1] or 0.15, col[2] or 1.0, col[3] or 0.35

    if ph and ph.glowBorder then
        pulseTime = pulseTime + (elapsed or 0.03)
        local wave = 0.5 + 0.5 * math.sin(pulseTime * 6.0)
        local br = math.min(1, r + (1 - r) * 0.45 * wave)
        local bg = math.min(1, g + (1 - g) * 0.45 * wave)
        local bb = math.min(1, b + (1 - b) * 0.45 * wave)
        self:SetBackdropBorderColor(br, bg, bb, 0.75 + 0.25 * wave)
        outerGlow:SetBackdropBorderColor(r, g, b, 0.20 + 0.55 * wave)
        if not outerGlow:IsShown() then outerGlow:Show() end
    else
        self:SetBackdropBorderColor(r, g, b, 1.0)
        if outerGlow:IsShown() then outerGlow:Hide() end
    end
end)

local function HideCardHighlight()
    outerGlow:Hide()
    highlightFrame:Hide()
end

local lastHighlightedCard = nil

local function ShowCardHighlight(card)
    if not card or not card.btn or not card.btn:IsShown() then
        lastHighlightedCard = nil
        HideCardHighlight()
        return
    end
    lastHighlightedCard = card
    PH_EnsureDB()
    local ph = SilveryxdUIDB.pickHelper
    local useGlow = (ph.glowBorder == true)
    local thick = math.max(2, math.min(12, tonumber(ph.borderThickness) or 5))
    local col = (type(ph.borderColor) == "table") and ph.borderColor or { 0.15, 1.0, 0.35 }
    local r, g, b = col[1] or 0.15, col[2] or 1.0, col[3] or 0.35

    highlightFrame:ClearAllPoints()
    highlightFrame:SetBackdrop({
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        tile = false, edgeSize = thick,
    })
    highlightFrame:SetPoint("TOPLEFT", card.btn, "TOPLEFT", -thick, thick)
    highlightFrame:SetPoint("BOTTOMRIGHT", card.btn, "BOTTOMRIGHT", thick, -thick)
    highlightFrame:SetBackdropBorderColor(r, g, b, 1.0)

    badgeBg:ClearAllPoints()
    if useGlow then
        local glowPad = thick + 2
        outerGlow:ClearAllPoints()
        outerGlow:SetBackdrop({
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            tile = false, edgeSize = glowPad,
        })
        outerGlow:SetPoint("TOPLEFT", highlightFrame, "TOPLEFT", -(glowPad - 1), glowPad - 1)
        outerGlow:SetPoint("BOTTOMRIGHT", highlightFrame, "BOTTOMRIGHT", glowPad - 1, -(glowPad - 1))
        outerGlow:SetBackdropBorderColor(r, g, b, 0.55)
        outerGlow:Show()

        badgeBg:SetPoint("BOTTOMLEFT", highlightFrame, "TOPLEFT", -(glowPad - 2), glowPad)
        badgeBg:SetPoint("BOTTOMRIGHT", highlightFrame, "TOPRIGHT", glowPad - 2, glowPad)
    else
        outerGlow:Hide()
        badgeBg:SetPoint("BOTTOMLEFT", highlightFrame, "TOPLEFT", 0, 2)
        badgeBg:SetPoint("BOTTOMRIGHT", highlightFrame, "TOPRIGHT", 0, 2)
    end

    badgeBg:SetTexture(r * 0.18, g * 0.18, b * 0.18, 0.94)
    local hex = string.format("%02x%02x%02x", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
    badgeTxt:SetText(string.format("|cff%sPRIO PICK [Press %d]|r", hex, card.index))
    highlightFrame:Show()
end

local function CardMatchesExactLine(card, targetLow)
    for i = 1, table.getn(card.lines) do
        if card.lines[i] == targetLow then
            return true
        end
    end
    return false
end

local function EvaluateListMatch(cards, itemList, tagPrefix)
    local bestCard, bestPrio, bestRarity, bestIdx, bestName = nil, nil, -1, 999999, nil
    for c = 1, table.getn(cards) do
        local card = cards[c]
        for idx = 1, table.getn(itemList) do
            local it = itemList[idx]
            local target = CleanText(it.name)
            if it.enabled and target ~= "" and CardMatchesExactLine(card, string.lower(target)) then
                local pNum = tonumber(it.prio) or 1
                local isBetter = (not bestPrio)
                    or (pNum < bestPrio)
                    or (pNum == bestPrio and card.rarity > bestRarity)
                    or (pNum == bestPrio and card.rarity == bestRarity and idx < bestIdx)
                if isBetter then
                    bestPrio = pNum
                    bestRarity = card.rarity
                    bestIdx = idx
                    bestCard = card
                    bestName = target
                end
                break
            end
        end
    end
    return bestCard, bestPrio, bestRarity, bestIdx, bestName, tagPrefix
end

local function IsCardKnownSkill(card, clsSkills)
    local ph = SilveryxdUIDB and SilveryxdUIDB.pickHelper
    local lowTitle = string.lower(card.title or "")
    if ph and ph.manualTab then
        if ph.manualTab[lowTitle] == "skills" then return true end
        if ph.manualTab[lowTitle] == "stats" then return false end
    end
    if card.isJewel then return false end
    if card.isSkill or IsKnownSpellName(card.title) then return true end
    if FindInList(clsSkills, card.title) then return true end
    for i = 1, table.getn(card.lines) do
        if FindInList(clsSkills, card.lines[i]) or IsKnownSpellName(card.lines[i]) then
            return true
        end
    end
    return false
end

local function IsSkillRoll(cards, clsSkills)
    for i = 1, table.getn(cards) do
        if IsCardKnownSkill(cards[i], clsSkills) then
            return true
        end
    end
    return false
end

local function ScanVisibleCards()
    local cards = {}
    local sigParts = {}
    for i = 1, 4 do
        local btn = getglobal("AZSCard" .. i)
        if btn and btn:IsShown() then
            local state = { rarity = 1, exactRarity = nil, title = nil, isSkill = false, isJewel = false, lines = {} }
            InspectCard(btn, state)
            if table.getn(state.lines) > 0 then
                if state.title then
                    local hintSkill = (not state.isJewel) and state.isSkill
                    LearnCardTitle(state.title, hintSkill, true)
                end
                table.insert(sigParts, table.concat(state.lines, ","))
                table.insert(cards, {
                    index = i,
                    btn = btn,
                    title = state.title or state.lines[1] or ("Card " .. i),
                    lines = state.lines,
                    rarity = state.rarity,
                    isSkill = state.isSkill,
                    isJewel = state.isJewel,
                })
            end
        end
    end
    return cards, table.concat(sigParts, "|")
end

local lastAnnouncedSig = ""

local function HighlightBestCard(cards, sig)
    local clsSkills, clsStats, cls = PH_EnsureDB()
    local ph = SilveryxdUIDB and SilveryxdUIDB.pickHelper
    if not ph or not ph.enabled or IsReplacePopupOpen() or not cards or table.getn(cards) == 0 then
        HideCardHighlight()
        return
    end

    local mode = ph.pickModeByClass[cls] or "both"
    local skillRoll = IsSkillRoll(cards, clsSkills)
    if (mode == "skills" and not skillRoll) or (mode == "items" and skillRoll) then
        HideCardHighlight()
        return
    end

    local fallbackHigh = ph.fallbackByClass[cls] == true
    local sc, sp, sr, sidx, sn
    local ic, ip, ir, iidx, iname

    if mode == "both" or mode == "skills" then
        sc, sp, sr, sidx, sn = EvaluateListMatch(cards, clsSkills, "Skill")
    end
    if mode == "both" or mode == "items" then
        ic, ip, ir, iidx, iname = EvaluateListMatch(cards, clsStats, "Item")
    end

    local bestCard, bestLabel, matchedName = nil, nil, nil
    if sc and ic then
        local pickSkill = (sp < ip) or (sp == ip and sr > ir) or (sp == ip and sr == ir and sidx <= iidx)
        if pickSkill then
            bestCard, bestLabel, matchedName = sc, "Skill P" .. sp, sn
        else
            bestCard, bestLabel, matchedName = ic, "Item P" .. ip, iname
        end
    elseif sc then
        bestCard, bestLabel, matchedName = sc, "Skill P" .. sp, sn
    elseif ic then
        bestCard, bestLabel, matchedName = ic, "Item P" .. ip, iname
    end

    if not bestCard and fallbackHigh then
        for c = 1, table.getn(cards) do
            local card = cards[c]
            if not bestCard or card.rarity > bestCard.rarity then
                bestCard = card
                bestLabel = "Fallback"
                matchedName = card.title
            end
        end
    end

    if bestCard then
        ShowCardHighlight(bestCard)
        if sig ~= lastAnnouncedSig then
            lastAnnouncedSig = sig
            local rName = RARITY_NAMES[bestCard.rarity] or "Common"
            PH_Print(string.format("Prio Pick [#%d]: |cffffd100%s|r (%s, %s)", bestCard.index, matchedName or bestCard.title, bestLabel or "", rName), false)
        end
    else
        HideCardHighlight()
    end
end

local runner = CreateFrame("Frame", "SilveryxdUI_PickHelperRunner", UIParent)
local currentSig, cardsHooked = "", false

local function InstantEvaluateCards()
    local ph = SilveryxdUIDB and SilveryxdUIDB.pickHelper
    if not ph then return end
    local c1 = getglobal("AZSCard1")
    if c1 and c1:IsShown() then
        local cards, sig = ScanVisibleCards()
        currentSig = sig
        HighlightBestCard(cards, sig)
    elseif currentSig ~= "" or highlightFrame:IsShown() then
        currentSig = ""
        lastAnnouncedSig = ""
        HideCardHighlight()
    end
end

local function EnsureCardFrameHooks()
    if cardsHooked then return end
    local cf = getglobal("AZSCardsFrame")
    local c1 = getglobal("AZSCard1")
    if cf or c1 then
        cardsHooked = true
        if cf then
            cf:HookScript("OnShow", InstantEvaluateCards)
            cf:HookScript("OnHide", HideCardHighlight)
        end
        for i = 1, 4 do
            local btn = getglobal("AZSCard" .. i)
            if btn then
                btn:HookScript("OnShow", InstantEvaluateCards)
            end
        end
    end
end

local runnerElapsed = 0
runner:SetScript("OnUpdate", function(self, elapsed)
    runnerElapsed = runnerElapsed + (elapsed or 0.05)
    if runnerElapsed < 0.12 then return end
    runnerElapsed = 0
    EnsureCardFrameHooks()
    InstantEvaluateCards()
end)

local panel = SilveryxdUI:CreatePanel("pickhelper", "Card Assist", 145, 46, {
    shown = true, scale = 1.0, snapTo = nil, point = "CENTER", relPoint = "CENTER", x = 0, y = 165
})
panel.title:Hide()

local toggleBtn = SilveryxdUI:CreateButton(panel, nil, nil, "|cffff4444Card Assist: OFF|r")
toggleBtn:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, -8)
toggleBtn:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 8)
toggleBtn:RegisterForDrag("LeftButton")
toggleBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")

local function UpdateToggleBtnVisuals()
    local _, _, cls = PH_EnsureDB()
    local ph = SilveryxdUIDB and SilveryxdUIDB.pickHelper
    if ph and ph.enabled then
        local mode = ph.pickModeByClass[cls] or "both"
        if mode == "skills" then
            toggleBtn:SetText("|cff00ff00Helper: Skills|r")
        elseif mode == "items" then
            toggleBtn:SetText("|cff00ff00Helper: Items|r")
        else
            toggleBtn:SetText("|cff00ff00Card Assist: ON|r")
        end
    else
        toggleBtn:SetText("|cffff4444Card Assist: OFF|r")
    end
end

toggleBtn:SetScript("OnDragStart", function()
    local onDrag = panel:GetScript("OnDragStart")
    if onDrag then onDrag(panel) end
end)

toggleBtn:SetScript("OnDragStop", function()
    local onStop = panel:GetScript("OnDragStop")
    if onStop then onStop(panel) end
end)

toggleBtn:SetScript("OnClick", function(self, button)
    PH_EnsureDB()
    if button == "RightButton" then
        SilveryxdUI:TogglePickHelperWindow()
    else
        SilveryxdUIDB.pickHelper.enabled = not SilveryxdUIDB.pickHelper.enabled
        if not SilveryxdUIDB.pickHelper.enabled then
            HideCardHighlight()
        end
        UpdateToggleBtnVisuals()
        if SilveryxdUI.RefreshPickHelperList then SilveryxdUI:RefreshPickHelperList() end
        PH_Print(SilveryxdUIDB.pickHelper.enabled and "Card Assist |cff00ff00Enabled|r" or "Card Assist |cffff4444Disabled|r", true)
    end
end)

toggleBtn:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("|cff66ccffSilveryxdUI Card Assist|r")
    GameTooltip:AddLine("Left-Click: Toggle Card Highlight ON / OFF", 1, 1, 1)
    GameTooltip:AddLine("Right-Click: Open Class Profile (/cap)", 1, 1, 1)
    GameTooltip:AddLine("Drag: Move (when unlocked in /sui)", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end)
toggleBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)

local function RaiseFrameHierarchy(frame, level)
    if not frame or not frame.SetFrameLevel then return end
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetFrameLevel(level)
    local kids = { frame:GetChildren() }
    for i = 1, table.getn(kids) do
        RaiseFrameHierarchy(kids[i], level + 2)
    end
end

local ui = CreateFrame("Frame", "SilveryxdUIPickHelperFrame", UIParent)
ui:SetWidth(430); ui:SetHeight(532); ui:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
ui:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false, edgeSize = 14, insets = { left = 4, right = 4, top = 4, bottom = 4 }
})
ui:SetBackdropColor(0.05, 0.05, 0.08, 1.0)
ui:SetFrameStrata("FULLSCREEN_DIALOG")
ui:SetFrameLevel(500)
ui:SetMovable(true); ui:EnableMouse(true); ui:RegisterForDrag("LeftButton")
ui:SetScript("OnDragStart", function(self) self:StartMoving() end)
ui:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
ui:SetScript("OnShow", function(self)
    local cf = getglobal("AZSCardsFrame")
    local baseLvl = 500
    if cf and cf.GetFrameLevel then
        baseLvl = math.max(baseLvl, (cf:GetFrameLevel() or 0) + 50)
    end
    if highlightFrame and highlightFrame.GetFrameLevel then
        baseLvl = math.max(baseLvl, (highlightFrame:GetFrameLevel() or 0) + 50)
    end
    RaiseFrameHierarchy(self, baseLvl)
end)
ui:Hide()

local title = ui:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", ui, "TOPLEFT", 14, -12)
title:SetText("|cff66ccffSilveryxdUI|r  |cffaaaaaaCard Assist Checklist|r")
ApplyPHFont(title, 15)

local closeBtn = CreateFrame("Button", nil, ui, "UIPanelCloseButton")
closeBtn:SetPoint("TOPRIGHT", ui, "TOPRIGHT", -4, -4)

local enableCB = CreateFrame("CheckButton", "SilveryxdUIPHEnableCB", ui, "UICheckButtonTemplate")
enableCB:SetPoint("TOPLEFT", ui, "TOPLEFT", 12, -38)
getglobal(enableCB:GetName() .. "Text"):SetText("Enable Card Highlight")

local glowCB = CreateFrame("CheckButton", "SilveryxdUIPHGlowCB", ui, "UICheckButtonTemplate")
glowCB:SetPoint("TOPLEFT", ui, "TOPLEFT", 12, -62)
local glowCBText = getglobal(glowCB:GetName() .. "Text")
glowCBText:SetText("Glowing Border")

local fallbackCB = CreateFrame("CheckButton", "SilveryxdUIPHFallbackCB", ui, "UICheckButtonTemplate")
fallbackCB:SetPoint("TOPLEFT", ui, "TOPLEFT", 195, -38)
getglobal(fallbackCB:GetName() .. "Text"):SetText("Fallback: Highest Color")

local chatPrintCB = CreateFrame("CheckButton", "SilveryxdUIPHChatPrintCB", ui, "UICheckButtonTemplate")
chatPrintCB:SetPoint("TOPLEFT", ui, "TOPLEFT", 195, -62)
getglobal(chatPrintCB:GetName() .. "Text"):SetText("Chat Messages (Prio Pick: ...)")

local thickSlider = CreateFrame("Slider", "SilveryxdUIPHThickSlider", ui, "OptionsSliderTemplate")
thickSlider:SetWidth(155); thickSlider:SetHeight(14)
thickSlider:SetPoint("TOPLEFT", ui, "TOPLEFT", 18, -98)
thickSlider:SetMinMaxValues(2, 12)
thickSlider:SetValueStep(1)
getglobal(thickSlider:GetName() .. "Low"):SetText("")
getglobal(thickSlider:GetName() .. "High"):SetText("")
local thickSliderText = getglobal(thickSlider:GetName() .. "Text")
thickSliderText:SetText("Thickness: 5px")

local colorBtn = CreateFrame("Button", nil, ui)
colorBtn:SetWidth(20); colorBtn:SetHeight(20)
colorBtn:SetPoint("LEFT", thickSlider, "RIGHT", 16, 0)
colorBtn:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 8 })
local colorTex = colorBtn:CreateTexture(nil, "ARTWORK")
colorTex:SetPoint("TOPLEFT", colorBtn, "TOPLEFT", 2, -2)
colorTex:SetPoint("BOTTOMRIGHT", colorBtn, "BOTTOMRIGHT", -2, 2)
colorTex:SetTexture(1, 1, 1, 1)

local colorLbl = ui:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
colorLbl:SetPoint("LEFT", colorBtn, "RIGHT", 6, 0)
colorLbl:SetText("Border Color")
ApplyPHFont(colorLbl)

local function SyncVisualControlsState()
    PH_EnsureDB()
    local ph = SilveryxdUIDB.pickHelper
    local thick = math.max(2, math.min(12, tonumber(ph.borderThickness) or 5))
    local col = (type(ph.borderColor) == "table") and ph.borderColor or { 0.15, 1.0, 0.35 }

    enableCB:SetChecked(ph.enabled)
    glowCB:SetChecked(ph.glowBorder == true)
    thickSlider:SetValue(thick)
    thickSliderText:SetText("Thickness: " .. thick .. "px")
    colorTex:SetVertexColor(col[1] or 0.15, col[2] or 1.0, col[3] or 0.35, 1)

    if ph.enabled then
        glowCB:Enable()
        glowCBText:SetTextColor(1.0, 0.82, 0.0)
        thickSlider:Enable()
        thickSlider:SetAlpha(1.0)
        thickSliderText:SetTextColor(1.0, 0.82, 0.0)
        colorBtn:Enable()
        colorBtn:SetAlpha(1.0)
        colorLbl:SetTextColor(1.0, 1.0, 1.0)
    else
        glowCB:Disable()
        glowCBText:SetTextColor(0.45, 0.45, 0.48)
        thickSlider:Disable()
        thickSlider:SetAlpha(0.45)
        thickSliderText:SetTextColor(0.45, 0.45, 0.48)
        colorBtn:Disable()
        colorBtn:SetAlpha(0.45)
        colorLbl:SetTextColor(0.45, 0.45, 0.48)
    end
end

enableCB:SetScript("OnClick", function(self)
    PH_EnsureDB()
    SilveryxdUIDB.pickHelper.enabled = self:GetChecked() and true or false
    if not SilveryxdUIDB.pickHelper.enabled then
        HideCardHighlight()
    end
    SyncVisualControlsState()
    UpdateToggleBtnVisuals()
    PH_Print(SilveryxdUIDB.pickHelper.enabled and "Card Assist |cff00ff00Enabled|r" or "Card Assist |cffff4444Disabled|r", true)
end)

glowCB:SetScript("OnClick", function(self)
    PH_EnsureDB()
    if not SilveryxdUIDB.pickHelper.enabled then
        self:SetChecked(SilveryxdUIDB.pickHelper.glowBorder == true)
        return
    end
    SilveryxdUIDB.pickHelper.glowBorder = self:GetChecked() and true or false
    SyncVisualControlsState()
    if lastHighlightedCard and highlightFrame:IsShown() then
        ShowCardHighlight(lastHighlightedCard)
    end
end)

thickSlider:SetScript("OnValueChanged", function(self, val)
    PH_EnsureDB()
    local v = math.floor((tonumber(val) or 5) + 0.5)
    SilveryxdUIDB.pickHelper.borderThickness = v
    thickSliderText:SetText("Thickness: " .. v .. "px")
    if lastHighlightedCard and highlightFrame:IsShown() then
        ShowCardHighlight(lastHighlightedCard)
    end
end)

colorBtn:SetScript("OnClick", function()
    PH_EnsureDB()
    if not SilveryxdUIDB.pickHelper.enabled then return end
    local ph = SilveryxdUIDB.pickHelper
    local prevR, prevG, prevB = ph.borderColor[1] or 0.15, ph.borderColor[2] or 1.0, ph.borderColor[3] or 0.35
    ColorPickerFrame.func = function()
        local r, g, b = ColorPickerFrame:GetColorRGB()
        ph.borderColor = { r, g, b }
        SyncVisualControlsState()
        if lastHighlightedCard and highlightFrame:IsShown() then
            ShowCardHighlight(lastHighlightedCard)
        end
    end
    ColorPickerFrame.cancelFunc = function()
        ph.borderColor = { prevR, prevG, prevB }
        SyncVisualControlsState()
        if lastHighlightedCard and highlightFrame:IsShown() then
            ShowCardHighlight(lastHighlightedCard)
        end
    end
    ColorPickerFrame.hasOpacity = false
    RaiseFrameHierarchy(ColorPickerFrame, ui:GetFrameLevel() + 50)
    ColorPickerFrame:SetColorRGB(prevR, prevG, prevB)
    ColorPickerFrame:Show()
end)

fallbackCB:SetScript("OnClick", function(self)
    local _, _, cls = PH_EnsureDB()
    SilveryxdUIDB.pickHelper.fallbackByClass[cls] = self:GetChecked() and true or false
end)

chatPrintCB:SetScript("OnClick", function(self)
    PH_EnsureDB()
    SilveryxdUIDB.pickHelper.chatPrint = self:GetChecked() and true or false
end)

local activeTab = "skills"
local scrollOffset = 0
local searchText = ""

local tabSkillsBtn = SilveryxdUI:CreateButton(ui, 115, 22, "Skills")
tabSkillsBtn:SetPoint("TOPLEFT", ui, "TOPLEFT", 14, -126)

local tabStatsBtn = SilveryxdUI:CreateButton(ui, 115, 22, "Stats / Items")
tabStatsBtn:SetPoint("LEFT", tabSkillsBtn, "RIGHT", 4, 0)

local modeBtn = SilveryxdUI:CreateButton(ui, 155, 22, "Pick: Both")
modeBtn:SetPoint("TOPRIGHT", ui, "TOPRIGHT", -14, -126)
modeBtn:SetScript("OnClick", function()
    local _, _, cls = PH_EnsureDB()
    local cur = SilveryxdUIDB.pickHelper.pickModeByClass[cls] or "both"
    if cur == "both" then
        SilveryxdUIDB.pickHelper.pickModeByClass[cls] = "skills"
    elseif cur == "skills" then
        SilveryxdUIDB.pickHelper.pickModeByClass[cls] = "items"
    else
        SilveryxdUIDB.pickHelper.pickModeByClass[cls] = "both"
    end
    SilveryxdUI:RefreshPickHelperList()
end)
modeBtn:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("|cffffd100Card Assist Mode|r")
    GameTooltip:AddLine("Pick: Both -> Highlights Skills & Stats/Items", 1, 1, 1)
    GameTooltip:AddLine("Pick: Skills Only -> Highlights Skills only", 1, 1, 1)
    GameTooltip:AddLine("Pick: Items Only -> Highlights Items only", 1, 1, 1)
    GameTooltip:Show()
end)
modeBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)

tabSkillsBtn:SetScript("OnClick", function()
    activeTab = "skills"; scrollOffset = 0; SilveryxdUI:RefreshPickHelperList()
end)

tabStatsBtn:SetScript("OnClick", function()
    activeTab = "stats"; scrollOffset = 0; SilveryxdUI:RefreshPickHelperList()
end)

local searchLbl = ui:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
searchLbl:SetPoint("TOPLEFT", ui, "TOPLEFT", 16, -158)
searchLbl:SetText("Search:")
ApplyPHFont(searchLbl)

local searchBox = CreateFrame("EditBox", "SilveryxdUIPHSearchBox", ui, "InputBoxTemplate")
searchBox:SetWidth(315); searchBox:SetHeight(20)
searchBox:SetPoint("LEFT", searchLbl, "RIGHT", 10, 0)
searchBox:SetAutoFocus(false)

local clearSearchBtn = SilveryxdUI:CreateButton(ui, 22, 20, "x")
clearSearchBtn:SetPoint("LEFT", searchBox, "RIGHT", 4, 0)

searchBox:SetScript("OnTextChanged", function(self)
    local txt = self:GetText() or ""
    txt = string.gsub(txt, "^%s+", "")
    txt = string.gsub(txt, "%s+$", "")
    searchText = string.lower(txt)
    scrollOffset = 0
    SilveryxdUI:RefreshPickHelperList()
end)
searchBox:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
end)
clearSearchBtn:SetScript("OnClick", function()
    searchBox:SetText("")
    searchBox:ClearFocus()
end)

local listWrap = CreateFrame("Frame", nil, ui)
listWrap:SetPoint("TOPLEFT", ui, "TOPLEFT", 14, -182)
listWrap:SetPoint("BOTTOMRIGHT", ui, "BOTTOMRIGHT", -14, 76)
listWrap:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 8, insets = { left = 3, right = 3, top = 3, bottom = 3 }
})
listWrap:SetBackdropColor(0.02, 0.02, 0.04, 0.90)
listWrap:EnableMouseWheel(true)

local function GetActiveList()
    local clsSkills, clsStats = PH_EnsureDB()
    return (activeTab == "skills") and clsSkills or clsStats
end

local function BuildFilteredIndices(items)
    local out = {}
    if type(items) ~= "table" then return out end
    for i = 1, table.getn(items) do
        local nm = string.lower(items[i].name or "")
        if searchText == "" or string.find(nm, searchText, 1, true) then
            table.insert(out, i)
        end
    end
    return out
end

local VISIBLE_ROWS = 10
local rowFrames = {}

listWrap:SetScript("OnMouseWheel", function(self, delta)
    local filtered = BuildFilteredIndices(GetActiveList())
    local maxOff = math.max(0, table.getn(filtered) - VISIBLE_ROWS)
    scrollOffset = math.max(0, math.min(maxOff, scrollOffset - delta))
    SilveryxdUI:RefreshPickHelperList()
end)

for i = 1, VISIBLE_ROWS do
    local r = CreateFrame("Frame", nil, listWrap)
    r:SetHeight(23)
    r:SetPoint("TOPLEFT", listWrap, "TOPLEFT", 6, -6 - (i - 1) * 24)
    r:SetPoint("TOPRIGHT", listWrap, "TOPRIGHT", -6, -6 - (i - 1) * 24)

    local bg = r:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(r)
    bg:SetTexture(1, 1, 1, math.mod(i, 2) == 1 and 0.05 or 0.02)

    local cb = CreateFrame("CheckButton", "SilveryxdUIPHRowCB" .. i, r, "UICheckButtonTemplate")
    cb:SetWidth(20); cb:SetHeight(20); cb:SetPoint("LEFT", r, "LEFT", 2, 0)

    local prioBtn = SilveryxdUI:CreateButton(r, 34, 18, "P1")
    prioBtn:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    prioBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    local nameLbl = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    nameLbl:SetPoint("LEFT", prioBtn, "RIGHT", 6, 0)
    nameLbl:SetPoint("RIGHT", r, "RIGHT", -90, 0)
    nameLbl:SetJustifyH("LEFT")
    ApplyPHFont(nameLbl)

    local delBtn = SilveryxdUI:CreateButton(r, 20, 18, "x")
    delBtn:SetPoint("RIGHT", r, "RIGHT", -2, 0)

    local swapBtn = SilveryxdUI:CreateButton(r, 20, 18, ">")
    swapBtn:SetPoint("RIGHT", delBtn, "LEFT", -2, 0)

    local downBtn = SilveryxdUI:CreateButton(r, 20, 18, "v")
    downBtn:SetPoint("RIGHT", swapBtn, "LEFT", -2, 0)

    local upBtn = SilveryxdUI:CreateButton(r, 20, 18, "^")
    upBtn:SetPoint("RIGHT", downBtn, "LEFT", -2, 0)

    cb:SetScript("OnClick", function(self)
        local list = GetActiveList()
        if r.itemIdx and list[r.itemIdx] then
            list[r.itemIdx].enabled = self:GetChecked() and true or false
            SortCheckedToTop(list)
            SilveryxdUI:RefreshPickHelperList()
        end
    end)

    prioBtn:SetScript("OnClick", function(self, button)
        local list = GetActiveList()
        if r.itemIdx and list[r.itemIdx] then
            local cur = tonumber(list[r.itemIdx].prio) or 1
            if button == "RightButton" then
                cur = (cur > 1) and (cur - 1) or 9
            else
                cur = (cur < 9) and (cur + 1) or 1
            end
            list[r.itemIdx].prio = cur
            SilveryxdUI:RefreshPickHelperList()
        end
    end)

    prioBtn:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("|cffffd100Priority & Tie-Breaker|r")
        GameTooltip:AddLine("1. P1 beats P2", 1, 1, 1)
        GameTooltip:AddLine("2. Same Prio -> Higher Rarity Color wins", 1, 1, 1)
        GameTooltip:AddLine("3. Same Color -> Higher row (^/v) wins", 1, 1, 1)
        GameTooltip:Show()
    end)
    prioBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)

    swapBtn:SetScript("OnClick", function()
        local clsSkills, clsStats = PH_EnsureDB()
        local srcList = (activeTab == "skills") and clsSkills or clsStats
        local dstList = (activeTab == "skills") and clsStats or clsSkills
        local dstTabKey = (activeTab == "skills") and "stats" or "skills"
        local idx = r.itemIdx
        if idx and srcList[idx] then
            local entry = table.remove(srcList, idx)
            SilveryxdUIDB.pickHelper.manualTab[string.lower(entry.name)] = dstTabKey
            if not FindInList(dstList, entry.name) then
                table.insert(dstList, 1, entry)
                SortCheckedToTop(dstList)
            end
            SilveryxdUI:RefreshPickHelperList()
            local destLabel = (dstTabKey == "skills") and (UnitClass("player") or "Skills") or "Stats / Items"
            PH_Print(string.format("Moved |cffffd100%s|r -> %s", entry.name, destLabel), true)
        end
    end)
    swapBtn:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(activeTab == "skills" and "Move to Stats / Items" or ("Move to " .. (UnitClass("player") or "Skills")))
        GameTooltip:Show()
    end)
    swapBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)

    upBtn:SetScript("OnClick", function()
        local list = GetActiveList()
        local idx = r.itemIdx
        if idx and idx > 1 then
            if list[idx].enabled == list[idx - 1].enabled then
                local tmp = list[idx - 1]; list[idx - 1] = list[idx]; list[idx] = tmp
                if scrollOffset > 0 then scrollOffset = math.max(0, scrollOffset - 1) end
                SilveryxdUI:RefreshPickHelperList()
            end
        end
    end)

    downBtn:SetScript("OnClick", function()
        local list = GetActiveList()
        local idx = r.itemIdx
        if idx and idx < table.getn(list) then
            if list[idx].enabled == list[idx + 1].enabled then
                local tmp = list[idx + 1]; list[idx + 1] = list[idx]; list[idx] = tmp
                scrollOffset = scrollOffset + 1
                SilveryxdUI:RefreshPickHelperList()
            end
        end
    end)

    delBtn:SetScript("OnClick", function()
        local list = GetActiveList()
        if r.itemIdx and list[r.itemIdx] then
            table.remove(list, r.itemIdx)
            SilveryxdUI:RefreshPickHelperList()
        end
    end)

    r.cb = cb; r.prioBtn = prioBtn; r.nameLbl = nameLbl; r.swapBtn = swapBtn
    rowFrames[i] = r
end

function SilveryxdUI:RefreshPickHelperList()
    local _, _, cls = PH_EnsureDB()
    local ph = SilveryxdUIDB.pickHelper
    SyncVisualControlsState()
    fallbackCB:SetChecked(ph.fallbackByClass[cls] == true)
    chatPrintCB:SetChecked(ph.chatPrint ~= false)
    UpdateToggleBtnVisuals()

    local clsDisplay = UnitClass("player") or "Class"
    title:SetText("|cff66ccffSilveryxdUI|r  |cffaaaaaa" .. clsDisplay .. " Profile|r")
    if activeTab == "skills" then
        tabSkillsBtn:SetText("|cffffd100[" .. clsDisplay .. "]|r")
        tabStatsBtn:SetText("Stats / Items")
    else
        tabSkillsBtn:SetText(clsDisplay)
        tabStatsBtn:SetText("|cffffd100[Stats / Items]|r")
    end

    local mode = ph.pickModeByClass[cls] or "both"
    if mode == "skills" then
        modeBtn:SetText("Pick: |cff66ccffSkills Only|r")
    elseif mode == "items" then
        modeBtn:SetText("Pick: |cffffd100Items Only|r")
    else
        modeBtn:SetText("Pick: Both")
    end

    local items = GetActiveList() or {}
    local filtered = BuildFilteredIndices(items)
    local maxOff = math.max(0, table.getn(filtered) - VISIBLE_ROWS)
    if scrollOffset > maxOff then scrollOffset = maxOff end

    for i = 1, VISIBLE_ROWS do
        local fIdx = scrollOffset + i
        local realIdx = filtered[fIdx]
        local r = rowFrames[i]
        local it = realIdx and items[realIdx] or nil
        if it then
            r.itemIdx = realIdx
            local pNum = tonumber(it.prio) or 1
            r.cb:SetChecked(it.enabled)
            r.prioBtn:SetText(it.enabled and ("|cffffd100P" .. pNum .. "|r") or ("|cff777777P" .. pNum .. "|r"))
            r.swapBtn:SetText(activeTab == "skills" and ">" or "<")
            r.nameLbl:SetText(it.name)
            r.nameLbl:SetTextColor(it.enabled and 1 or 0.65, it.enabled and 1 or 0.65, it.enabled and 1 or 0.65)
            r:Show()
        else
            r.itemIdx = nil
            r:Hide()
        end
    end
end

function SilveryxdUI:TogglePickHelperWindow()
    if ui:IsShown() then
        ui:Hide()
    else
        SyncKnownSpells(true)
        self:RefreshPickHelperList()
        ui:Show()
    end
end

local addBox = CreateFrame("EditBox", "SilveryxdUIPHAddBox", ui, "InputBoxTemplate")
addBox:SetWidth(235); addBox:SetHeight(22); addBox:SetPoint("BOTTOMLEFT", ui, "BOTTOMLEFT", 20, 44)
addBox:SetAutoFocus(false)

local addBtn = SilveryxdUI:CreateButton(ui, 65, 22, "Add")
addBtn:SetPoint("LEFT", addBox, "RIGHT", 6, 0)
local function DoAdd()
    local txt = addBox:GetText() or ""
    txt = string.gsub(txt, "^%s+", ""); txt = string.gsub(txt, "%s+$", "")
    if txt ~= "" then
        local clsSkills, clsStats = PH_EnsureDB()
        local list = (activeTab == "skills") and clsSkills or clsStats
        local otherList = (activeTab == "skills") and clsStats or clsSkills
        local tabName = (activeTab == "skills") and (UnitClass("player") or "Skills") or "Stats / Items"
        local otherTabName = (activeTab == "skills") and "Stats / Items" or (UnitClass("player") or "Skills")

        if FindInList(list, txt) then
            PH_Print("|cffffd100" .. txt .. "|r is already in " .. tabName .. ".", true)
        elseif FindInList(otherList, txt) then
            PH_Print("|cffffd100" .. txt .. "|r is already in " .. otherTabName .. " (use > / < to move it).", true)
        else
            SilveryxdUIDB.pickHelper.manualTab[string.lower(txt)] = activeTab
            table.insert(list, 1, { name = txt, enabled = true, prio = 1 })
            SortCheckedToTop(list)
            scrollOffset = 0
            SilveryxdUI:RefreshPickHelperList()
            PH_Print("Added to " .. tabName .. " (P1): |cffffd100" .. txt .. "|r", true)
        end
        addBox:SetText("")
    end
    addBox:ClearFocus()
end
addBtn:SetScript("OnClick", DoAdd)
addBox:SetScript("OnEnterPressed", DoAdd)

local syncBtn = SilveryxdUI:CreateButton(ui, 72, 22, "Scan All")
syncBtn:SetPoint("LEFT", addBtn, "RIGHT", 4, 0)
syncBtn:SetScript("OnClick", function()
    SyncKnownSpells(true)
    scrollOffset = 0
    SilveryxdUI:RefreshPickHelperList()
    PH_Print("Scanned active skills & jewels for " .. (UnitClass("player") or "your class") .. ".", true)
end)

local resetBtn = SilveryxdUI:CreateButton(ui, 120, 22, "Reset Defaults")
resetBtn:SetPoint("BOTTOMLEFT", ui, "BOTTOMLEFT", 14, 14)
resetBtn:SetScript("OnClick", function()
    local cls = GetPlayerClassKey()
    if SilveryxdUIDB.pickHelper.skillsByClass then
        SilveryxdUIDB.pickHelper.skillsByClass[cls] = nil
    end
    if SilveryxdUIDB.pickHelper.statsByClass then
        SilveryxdUIDB.pickHelper.statsByClass[cls] = nil
    end
    PH_EnsureDB()
    SyncKnownSpells(true)
    scrollOffset = 0
    SilveryxdUI:RefreshPickHelperList()
    PH_Print((UnitClass("player") or "Class") .. " profile reset to defaults.", true)
end)

local closeBottomBtn = SilveryxdUI:CreateButton(ui, 90, 22, "Close")
closeBottomBtn:SetPoint("BOTTOMRIGHT", ui, "BOTTOMRIGHT", -14, 14)
closeBottomBtn:SetScript("OnClick", function() ui:Hide() end)

runner:RegisterEvent("ADDON_LOADED")
runner:RegisterEvent("PLAYER_ENTERING_WORLD")
runner:SetScript("OnEvent", function(self, ev, name)
    if (ev == "ADDON_LOADED" and name == "SilveryxdUI") or ev == "PLAYER_ENTERING_WORLD" then
        PH_EnsureDB()
        SyncKnownSpells(true)
        UpdateToggleBtnVisuals()
        HideCardHighlight()
    end
end)

SLASH_SILVERYXDUIAP1 = "/cap"
SLASH_SILVERYXDUIAP2 = "/ph"
SlashCmdList["SILVERYXDUIAP"] = function(msg)
    PH_EnsureDB()
    local c = string.lower(msg or "")
    if c == "on" then
        SilveryxdUIDB.pickHelper.enabled = true
        SilveryxdUI:RefreshPickHelperList()
        PH_Print("Card Assist |cff00ff00Enabled|r", true)
    elseif c == "off" then
        SilveryxdUIDB.pickHelper.enabled = false
        HideCardHighlight()
        SilveryxdUI:RefreshPickHelperList()
        PH_Print("Card Assist |cffff4444Disabled|r", true)
    else
        SilveryxdUI:TogglePickHelperWindow()
    end
end

























