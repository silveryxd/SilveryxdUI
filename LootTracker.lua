-- Addon Name: SilveryxdUI
-- File: LootTracker.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.

local f = SilveryxdUI:CreatePanel("loot", "Loot Tracker", 200, 118, {
    shown = true, scale = 1.0, snapTo = nil, point = "CENTER", relPoint = "CENTER", x = -300, y = 165
})

local RARITY_RGB = {
    [0] = { 1.00, 1.00, 1.00 },
    [1] = { 0.12, 1.00, 0.00 },
    [2] = { 0.00, 0.44, 0.87 },
    [3] = { 0.64, 0.21, 0.93 },
    [4] = { 1.00, 0.50, 0.00 },
    [5] = { 0.90, 0.75, 0.45 },
}

local RARITY_LABELS = {
    [0] = "Common", [1] = "Uncommon", [2] = "Rare",
    [3] = "Epic", [4] = "Legendary", [5] = "Artifact",
}

local SLOT_LABELS = {
    [0] = "Head", [1] = "Shoulders", [2] = "Back", [3] = "Chest",
    [4] = "Shirt", [5] = "Tabard", [6] = "Wrists", [7] = "Hands",
    [8] = "Waist", [9] = "Legs", [10] = "Feet", [11] = "Neck",
    [12] = "Ring", [13] = "Trinket", [14] = "Main Hand", [15] = "Off Hand",
}

local NICE_STAT_LABELS = {
    armor = "Armor", stam = "Max Health", str = "Damage", agi = "Crit", int = "Cooldown",
    hp = "Max Health", ap = "Damage", sp = "Damage",
    damage = "Damage", crit = "Crit", critdmg = "Crit Damage",
    haste = "Haste", cd = "Cooldown", cooldown = "Cooldown",
    echo = "Echo", area = "Area", targets = "Targets",
    dr = "Damage Reduction", leech = "Leech", speed = "Movement Speed",
    pickup = "Pickup Radius", luck = "Luck", gold = "Gold Gain", xp = "XP Gain",
}

local itemMetaCache, setBonusCache = {}, {}
local runState = { id = nil, entries = {}, totalCount = 0, scroll = 0 }
local trophyState = {}

local function BindSavedLootState()
    if type(SilveryxdUIDB) ~= "table" then return end
    if type(SilveryxdUIDB.lootRun) ~= "table" then
        SilveryxdUIDB.lootRun = {
            id = runState.id, entries = runState.entries,
            totalCount = runState.totalCount, scroll = runState.scroll,
        }
    else
        SilveryxdUIDB.lootRun.entries = SilveryxdUIDB.lootRun.entries or {}
        SilveryxdUIDB.lootRun.totalCount = tonumber(SilveryxdUIDB.lootRun.totalCount) or table.getn(SilveryxdUIDB.lootRun.entries)
        SilveryxdUIDB.lootRun.scroll = tonumber(SilveryxdUIDB.lootRun.scroll) or 0
        runState = SilveryxdUIDB.lootRun
    end
    if type(SilveryxdUIDB.lootMeta) ~= "table" then
        SilveryxdUIDB.lootMeta = itemMetaCache
    else
        for k, v in pairs(itemMetaCache) do SilveryxdUIDB.lootMeta[k] = v end
        itemMetaCache = SilveryxdUIDB.lootMeta
    end
    if type(SilveryxdUIDB.setBonusCache) ~= "table" then
        SilveryxdUIDB.setBonusCache = setBonusCache
    else
        for k, v in pairs(setBonusCache) do SilveryxdUIDB.setBonusCache[k] = v end
        setBonusCache = SilveryxdUIDB.setBonusCache
    end
    SilveryxdUIDB.itemToSetCache = nil
end

local function CleanItemName(raw)
    local s = tostring(raw or "")
    s = string.gsub(s, "|c%x%x%x%x%x%x%x%x", "")
    s = string.gsub(s, "|r", "")
    s = string.gsub(s, "|H.-|h(.-)|h", "%1")
    s = string.gsub(s, "^%s+", "")
    s = string.gsub(s, "%s+$", "")
    return s
end

local function CapitalizeWords(s)
    return string.gsub(tostring(s or ""), "(%a)([%w']*)", function(a, b) return string.upper(a) .. b end)
end

-- Per-run trophy & seal ledger (AZSTROPHY: key, icon, name, n copies), kept per key in
-- SilveryxdUIDB.trophies; wiped on each new run and by the Clear button, just like the drop list.
local function BindTrophyState()
    if type(SilveryxdUIDB) ~= "table" then return end
    if type(SilveryxdUIDB.trophies) ~= "table" then
        SilveryxdUIDB.trophies = trophyState
    else
        for k, v in pairs(trophyState) do
            if SilveryxdUIDB.trophies[k] == nil then SilveryxdUIDB.trophies[k] = v end
        end
        trophyState = SilveryxdUIDB.trophies
    end
end

local function RecordTrophy(name, icon, n, key)
    BindTrophyState()
    local k = (type(key) == "string" and key ~= "") and key or string.lower(tostring(name or ""))
    if k == "" then return end
    local copies = math.floor(tonumber(n) or 1)
    if copies < 1 then return end
    local row = trophyState[k]
    if type(row) ~= "table" then
        row = {}
        trophyState[k] = row
    end
    row.n = (tonumber(row.n) or 0) + copies
    if type(icon) == "string" and icon ~= "" then row.icon = icon end
    if type(name) == "string" and name ~= "" then row.name = CleanItemName(name) end
end

local function GetRarityColor(r)
    if r ~= nil and type(AZS_GEAR_RARITY) == "table" and AZS_GEAR_RARITY[r] then
        local c = AZS_GEAR_RARITY[r]
        return c[2] or 1, c[3] or 1, c[4] or 1
    end
    local c = RARITY_RGB[r]
    if c then return c[1], c[2], c[3] end
    return 0.75, 0.75, 0.78
end

local function InferSlotFromName(cleanName)
    local low = string.lower(cleanName or "")
    if string.find(low, "bracer") or string.find(low, "wrist") or string.find(low, "bindings") or string.find(low, "vambrace") or string.find(low, "cuffs") then return "Wrists" end
    if string.find(low, "helm") or string.find(low, "hood") or string.find(low, "crown") or string.find(low, "cowl") or string.find(low, "mask") or string.find(low, "headguard") then return "Head" end
    if string.find(low, "shoulder") or string.find(low, "pauldron") or string.find(low, "mantle") or string.find(low, "spaulder") then return "Shoulders" end
    if string.find(low, "cloak") or string.find(low, "cape") or string.find(low, "drape") or string.find(low, "shroud") then return "Back" end
    if string.find(low, "chest") or string.find(low, "breastplate") or string.find(low, "tunic") or string.find(low, "robe") or string.find(low, "cuirass") or string.find(low, "jerkin") then return "Chest" end
    if string.find(low, "glove") or string.find(low, "gauntlet") or string.find(low, "handguard") or string.find(low, "grips") then return "Hands" end
    if string.find(low, "belt") or string.find(low, "girdle") or string.find(low, "waist") or string.find(low, "sash") or string.find(low, "cord") then return "Waist" end
    if string.find(low, "legging") or string.find(low, "legplate") or string.find(low, "pant") or string.find(low, "greaves") or string.find(low, "kilt") or string.find(low, "breeches") then return "Legs" end
    if string.find(low, "boot") or string.find(low, "sabaton") or string.find(low, "sandal") or string.find(low, "treads") or string.find(low, "footpad") then return "Feet" end
    if string.find(low, "shield") or string.find(low, "buckler") or string.find(low, "aegis") or string.find(low, "bulwark") then return "Off Hand" end
    return nil
end

local function ExtractRawFields(raw, baseFields)
    local out = {}
    if type(baseFields) == "table" then
        for k, v in pairs(baseFields) do out[k] = v end
    end
    if type(raw) == "string" then
        for k, v in string.gfind(raw, "([%a_][%w_]*)=([^|\t\r\n]+)") do
            if out[k] == nil or out[k] == "" then out[k] = v end
        end
    end
    return out
end

local function AppendSplitLines(rawStr, targetList)
    if type(rawStr) ~= "string" or rawStr == "" then return end
    for line in string.gfind(rawStr, "([^%^,\r\n]+)") do
        local trimmed = CleanItemName(line)
        if trimmed ~= "" then table.insert(targetList, trimmed) end
    end
end

local function CloneDetails(src)
    if type(src) ~= "table" then return nil end
    local copy = {
        ilvl = src.ilvl,
        stars = src.stars,
        kind = src.kind,
        slotName = src.slotName,
        implicitLines = {},
        affixLines = {},
        set = src.set,
        setCount = src.setCount,
        setTwo = src.setTwo,
        setFour = src.setFour,
    }
    if type(src.implicitLines) == "table" then
        for i = 1, table.getn(src.implicitLines) do
            table.insert(copy.implicitLines, src.implicitLines[i])
        end
    end
    if type(src.affixLines) == "table" then
        for i = 1, table.getn(src.affixLines) do
            table.insert(copy.affixLines, src.affixLines[i])
        end
    end
    return copy
end

local function HasStatLines(info)
    if type(info) ~= "table" then return false end
    return (type(info.implicitLines) == "table" and table.getn(info.implicitLines) > 0)
        or (type(info.affixLines) == "table" and table.getn(info.affixLines) > 0)
end

local function ParseItemDetails(src, cleanName)
    local info = {
        ilvl = tonumber(src.ilvl),
        stars = tonumber(src.stars) or 0,
        kind = (type(src.kind) == "string" and src.kind ~= "") and src.kind or nil,
        slotName = InferSlotFromName(cleanName),
        implicitLines = {},
        affixLines = {},
        set = (type(src.set) == "string" and src.set ~= "") and src.set or nil,
        setCount = tonumber(src.setCount),
        setTwo = (type(src.setTwo) == "string" and src.setTwo ~= "") and src.setTwo or nil,
        setFour = (type(src.setFour) == "string" and src.setFour ~= "") and src.setFour or nil,
    }

    if info.set and (info.setTwo or info.setFour) then
        BindSavedLootState()
        local existing = setBonusCache[string.lower(info.set)] or { name = info.set }
        if info.setTwo then existing.setTwo = info.setTwo end
        if info.setFour then existing.setFour = info.setFour end
        setBonusCache[string.lower(info.set)] = existing
    end

    if not info.slotName then
        local slotNum = tonumber(src.slot)
        if slotNum and SLOT_LABELS[slotNum] then
            info.slotName = SLOT_LABELS[slotNum]
        elseif type(src.slot) == "string" and src.slot ~= "" then
            info.slotName = CapitalizeWords(src.slot)
        end
    end

    AppendSplitLines(src.implicit, info.implicitLines)
    if type(src.affixes) == "string" and src.affixes ~= "" then
        AppendSplitLines(src.affixes, info.affixLines)
    elseif type(src.stats) == "string" and src.stats ~= "" then
        for chunk in string.gfind(src.stats, "([^/]+)") do
            local _, _, k, v = string.find(chunk, "^([^:]+):(.+)$")
            if k and v then
                local lbl = NICE_STAT_LABELS[string.lower(k)] or k
                table.insert(info.affixLines, string.format("+%s%% %s", tostring(v), lbl))
            end
        end
    end
    AppendSplitLines(src.text, info.affixLines)
    return info
end

local function CacheItemMeta(name, icon, rarity, extra)
    BindSavedLootState()
    local clean = CleanItemName(name)
    if clean == "" then return nil, nil end
    local key = string.lower(clean)
    local entry = itemMetaCache[key] or { name = clean }
    if icon and icon ~= "" then entry.icon = icon end
    if tonumber(rarity) then entry.rarity = tonumber(rarity) end
    local parsed = nil
    if type(extra) == "table" then
        parsed = ParseItemDetails(extra, clean)
        local hasNewStats = HasStatLines(parsed) or (parsed.set ~= nil)
        local hadOldStats = entry.details and (HasStatLines(entry.details) or (entry.details.set ~= nil))
        if hasNewStats or not hadOldStats then entry.details = parsed end
    end
    itemMetaCache[key] = entry
    return entry, parsed
end

local function ScanItemTable(tbl)
    if type(tbl) ~= "table" then return end
    for _, item in pairs(tbl) do
        if type(item) == "table" and item.name then
            CacheItemMeta(item.name, item.icon, item.rarity, item)
        end
    end
end

local function SyncArmorCache()
    ScanItemTable(AZS_ARMOR)
    ScanItemTable(AZS_BAGS)
    ScanItemTable(AZS_VAULT)
    ScanItemTable(AZS_END_LOOT)
end

local function AttachScrapedStatsToLatestDrop(key, details)
    for i = table.getn(runState.entries), 1, -1 do
        local e = runState.entries[i]
        if e and e.key == key and not HasStatLines(e.details) then
            e.details = CloneDetails(details)
            break
        end
    end
end

local function InspectToastFrame(fr, depth)
    if not fr or not fr:IsShown() or depth > 3 then return end
    if fr == f or fr == GameTooltip then return end

    local regs = { fr:GetRegions() }
    local headerInfo, itemTitle = nil, nil
    local goldLines, greenLines = {}, {}
    for j = 1, table.getn(regs) do
        local r = regs[j]
        if r and r:IsShown() and r:GetObjectType() == "FontString" then
            local txt = CleanItemName(r:GetText())
            if txt ~= "" then
                local cr, cg = r:GetTextColor()
                if string.find(txt, "Item Level %d+") then
                    headerInfo = txt
                elseif (string.find(txt, "^[%+%-]?%d") or string.find(txt, "%%")) and not string.find(txt, "slain") then
                    if cg and cg > 0.75 and (cr or 0) < 0.45 then
                        AppendSplitLines(txt, greenLines)
                    else
                        AppendSplitLines(txt, goldLines)
                    end
                elseif not string.find(txt, "slain") and not string.find(txt, "^Level %d+") and string.len(txt) >= 4 then
                    if not itemTitle or string.len(txt) > string.len(itemTitle) then itemTitle = txt end
                end
            end
        end
    end

    if headerInfo and itemTitle and (table.getn(goldLines) > 0 or table.getn(greenLines) > 0) then
        BindSavedLootState()
        local key = string.lower(itemTitle)
        local entry = itemMetaCache[key] or { name = itemTitle }
        local _, _, ilvlStr = string.find(headerInfo, "Item Level (%d+)")
        local _, _, slotStr = string.find(headerInfo, "•%s*([^•]+)%s*•")
        local scraped = CloneDetails(entry.details) or { implicitLines = {}, affixLines = {} }
        if ilvlStr then scraped.ilvl = tonumber(ilvlStr) end
        if slotStr and slotStr ~= "" then scraped.slotName = CleanItemName(slotStr) end
        if table.getn(goldLines) > 0 then scraped.implicitLines = goldLines end
        if table.getn(greenLines) > 0 then scraped.affixLines = greenLines end
        entry.details = scraped
        itemMetaCache[key] = entry
        AttachScrapedStatsToLatestDrop(key, scraped)
        return
    end

    local kids = { fr:GetChildren() }
    for i = 1, table.getn(kids) do
        InspectToastFrame(kids[i], depth + 1)
    end
end

local function ScrapeVisibleLootToasts()
    local kids = { UIParent:GetChildren() }
    for i = 1, table.getn(kids) do InspectToastFrame(kids[i], 1) end
end

local function ResetLootRun(newId)
    BindSavedLootState()
    if newId and newId ~= "" then runState.id = newId end
    runState.entries = {}
    runState.totalCount = 0
    runState.scroll = 0
    -- Trophies and seals follow the run exactly like drops: a new run (or the Clear button)
    -- wipes the ledger, so a fresh start shows a clean tracker.
    BindTrophyState()
    for k in pairs(trophyState) do
        trophyState[k] = nil
    end
end

local function RecordDrop(name, icon, rarity, rawFields)
    BindSavedLootState()
    SyncArmorCache()
    local clean = CleanItemName(name)
    if clean == "" then return end
    local meta, parsed = CacheItemMeta(name, icon, rarity, rawFields)
    local dropDetails = CloneDetails(parsed or (meta and meta.details))
    runState.totalCount = runState.totalCount + 1
    table.insert(runState.entries, {
        name = clean, key = string.lower(clean),
        icon = (meta and meta.icon) or icon,
        rarity = (meta and meta.rarity) or tonumber(rarity),
        details = dropDetails,
    })
    if table.getn(runState.entries) > 400 then table.remove(runState.entries, 1) end
    runState.scroll = 0
    ScrapeVisibleLootToasts()
end

local function ExpandLines(lines)
    local out = {}
    if type(lines) ~= "table" then return out end
    for i = 1, table.getn(lines) do AppendSplitLines(lines[i], out) end
    return out
end

local function GetEquippedSetCount(setName)
    if not setName or type(AZS_ARMOR) ~= "table" then return 0 end
    local lowSet = string.lower(setName)
    local cnt = 0
    for _, item in pairs(AZS_ARMOR) do
        if type(item) == "table" and item.set and string.lower(item.set) == lowSet then cnt = cnt + 1 end
    end
    return cnt
end

local function ShowLootItemTooltip(btn)
    if not btn or not btn.data then return end
    BindSavedLootState()
    SyncArmorCache()
    ScrapeVisibleLootToasts()
    local d = btn.data
    local meta = itemMetaCache[string.lower(d.name or "")]
    local info = HasStatLines(d.details) and d.details or ((meta and meta.details) or d.details)
    local r, g, bl = GetRarityColor(d.rarity)

    GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
    GameTooltip:ClearLines()

    local titleStr = d.name
    if info and info.stars and info.stars > 0 then
        titleStr = titleStr .. string.format("  |cffffd100(%d★)|r", info.stars)
    end
    if info and info.ilvl and info.ilvl > 0 then
        GameTooltip:AddDoubleLine(titleStr, "iLvl " .. tostring(info.ilvl), r, g, bl, 1.0, 0.82, 0.0)
    else
        GameTooltip:SetText(titleStr, r, g, bl)
    end

    local subParts = {}
    if d.rarity ~= nil then table.insert(subParts, RARITY_LABELS[d.rarity] or ("Tier " .. tostring(d.rarity))) end
    local slotLbl = (info and info.slotName) or InferSlotFromName(d.name)
    if slotLbl then table.insert(subParts, slotLbl) end
    if info and info.kind then table.insert(subParts, info.kind) end
    if table.getn(subParts) > 0 then GameTooltip:AddLine(table.concat(subParts, "  •  "), 0.80, 0.80, 0.85) end

    local impLines = info and ExpandLines(info.implicitLines) or {}
    local affLines = info and ExpandLines(info.affixLines) or {}
    if table.getn(impLines) > 0 then
        GameTooltip:AddLine(" ")
        for i = 1, table.getn(impLines) do GameTooltip:AddLine(impLines[i], 1.0, 0.82, 0.25, 1) end
    end
    if table.getn(affLines) > 0 then
        if table.getn(impLines) == 0 then GameTooltip:AddLine(" ") end
        for i = 1, table.getn(affLines) do GameTooltip:AddLine(affLines[i], 0.15, 1.0, 0.25, 1) end
    end

    local setName = (info and info.set) or (meta and meta.details and meta.details.set)
    if setName then
        GameTooltip:AddLine(" ")
        local cachedSet = setBonusCache[string.lower(setName)]
        local setTwo = (info and info.setTwo) or (cachedSet and cachedSet.setTwo)
        local setFour = (info and info.setFour) or (cachedSet and cachedSet.setFour)
        local eqCount = (info and info.setCount) or GetEquippedSetCount(setName)
        local headerText = setName .. " (Set Piece)"
        if eqCount > 0 then
            headerText = string.format("%s (%d Equipped)", setName, eqCount)
        end
        GameTooltip:AddLine(headerText, 1.0, 0.82, 0.0)
        if setTwo then
            local active2 = (eqCount >= 2)
            GameTooltip:AddLine("(2) Set: " .. setTwo, active2 and 0.15 or 0.55, active2 and 1.0 or 0.55, active2 and 0.25 or 0.58, 1)
        end
        if setFour then
            local active4 = (eqCount >= 4)
            GameTooltip:AddLine("(4) Set: " .. setFour, active4 and 0.15 or 0.55, active4 and 1.0 or 0.55, active4 and 0.25 or 0.58, 1)
        end
    end

    GameTooltip:Show()
end

local function TrophyTotal()
    BindTrophyState()
    local total = 0
    for k, v in pairs(trophyState) do
        if type(v) == "table" and (tonumber(v.n) or 0) > 0 then
            total = total + (tonumber(v.n) or 0)
        end
    end
    return total
end

local clearBtn = SilveryxdUI:CreateButton(f, 42, 16, "Clear")
clearBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -6)
clearBtn:SetScript("OnClick", function()
    ResetLootRun(runState.id)
    SilveryxdUI:RefreshLootTracker()
end)

f:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("|cff66ccffSilveryxdUI Loot Tracker|r")
    GameTooltip:AddLine("Trophies: " .. tostring(TrophyTotal()), 1.0, 0.82, 0.2)
    GameTooltip:AddLine("Items: " .. runState.totalCount, 1, 1, 1)
    GameTooltip:AddLine("Trophies & seals: copies this run, hover one for its name", 0.7, 0.7, 0.7)
    GameTooltip:AddLine("Hover any item to view its stats & set bonuses", 0.7, 0.7, 0.7)
    GameTooltip:AddLine("Scroll wheel to browse items", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end)
f:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- Crisp TrueType font + dark drop shadow for all loot text (Segoe UI Semibold).
-- No "OUTLINE" flag (3.3.5a's outline bakes small text jagged); the shadow is applied at runtime instead.
local LOOT_FONT = "Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf"
local function ApplyLootFont(fs, size)
    if not fs then return end
    fs:SetFont(LOOT_FONT, size or 11, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
end

local emptyText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
emptyText:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -28)
emptyText:SetTextColor(0.6, 0.6, 0.65)
ApplyLootFont(emptyText)
emptyText:SetText("No drops yet this run")

local COLS, ROWS = 5, 3
local SLOTS = COLS * ROWS
local slotBtns = {}
-- Trophy section over the drops grid: a 5-wide icon row, per-run counts, gold ring.
local TROPHY_COLS, TROPHY_MAX = 5, 25
local TROPHY_SIZE = 28
local TROPHY_PITCH = 32
local TROPHY_LABEL_Y = 28
local TROPHY_TOP = 48
local TROPHY_GAP = 28

for i = 1, SLOTS do
    local col = math.mod(i - 1, COLS)
    local row = math.floor((i - 1) / COLS)
    local b = CreateFrame("Frame", nil, f)
    b:SetWidth(28); b:SetHeight(28)
    b:SetPoint("TOPLEFT", f, "TOPLEFT", 12 + col * 34, -26 - row * 32)
    b:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    b:EnableMouse(true)

    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    b.count = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
    ApplyLootFont(b.count)

    b:SetScript("OnEnter", function(self) ShowLootItemTooltip(self) end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:Hide()
    slotBtns[i] = b
end

local trophyLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
trophyLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -TROPHY_LABEL_Y)
trophyLabel:SetPoint("RIGHT", f, "RIGHT", -10, 0)
trophyLabel:SetJustifyH("LEFT")
trophyLabel:SetTextColor(1.0, 0.82, 0.2)
ApplyLootFont(trophyLabel)
trophyLabel:Hide()

local dropsLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
dropsLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -26)
dropsLabel:SetPoint("RIGHT", f, "RIGHT", -10, 0)
dropsLabel:SetJustifyH("LEFT")
dropsLabel:SetTextColor(0.80, 0.80, 0.85)
ApplyLootFont(dropsLabel)
dropsLabel:Hide()

local trophySlots = {}
for i = 1, TROPHY_MAX do
    local col = math.mod(i - 1, TROPHY_COLS)
    local row = math.floor((i - 1) / TROPHY_COLS)
    local b = CreateFrame("Frame", nil, f)
    b:SetWidth(TROPHY_SIZE); b:SetHeight(TROPHY_SIZE)
    b:SetPoint("TOPLEFT", f, "TOPLEFT", 12 + col * 34, -TROPHY_TOP - row * TROPHY_PITCH)
    b:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    b:SetBackdropBorderColor(1.0, 0.82, 0.0, 1)
    b:EnableMouse(true)

    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    b.count = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
    ApplyLootFont(b.count)

    b:SetScript("OnEnter", function(self)
        if not self.data then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(self.data.name, 1.0, 0.82, 0.2)
        GameTooltip:AddLine("Copies: " .. tostring(self.data.n), 0.80, 0.80, 0.85)
        GameTooltip:AddLine(self.data.key, 0.60, 0.60, 0.65)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:Hide()
    trophySlots[i] = b
end

local function BuildDropList()
    BindSavedLootState()
    SyncArmorCache()
    local list = {}
    for i = table.getn(runState.entries), 1, -1 do
        local e = runState.entries[i]
        local meta = itemMetaCache[e.key]
        if meta then
            if not e.icon and meta.icon then e.icon = meta.icon end
            if e.rarity == nil and meta.rarity ~= nil then e.rarity = meta.rarity end
            if not e.details and meta.details then e.details = CloneDetails(meta.details) end
        end
        table.insert(list, {
            name = e.name,
            icon = e.icon,
            rarity = e.rarity,
            details = e.details,
        })
    end
    return list
end

local function LayoutItemGrid(itemTop)
    for i = 1, SLOTS do
        local col = math.mod(i - 1, COLS)
        local row = math.floor((i - 1) / COLS)
        slotBtns[i]:SetPoint("TOPLEFT", f, "TOPLEFT", 12 + col * 34, -itemTop - row * 32)
    end
    emptyText:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -(itemTop + 2))
end

local function RefreshTrophySection()
    BindTrophyState()
    local rows = {}
    for k, v in pairs(trophyState) do
        if type(v) == "table" and (tonumber(v.n) or 0) > 0 then
            rows[table.getn(rows) + 1] = { key = k, icon = v.icon, name = v.name or k, n = v.n }
        end
    end
    table.sort(rows, function(a, b) return a.key < b.key end)
    if table.getn(rows) == 0 then
        trophyLabel:Hide()
        for i = 1, TROPHY_MAX do trophySlots[i].data = nil; trophySlots[i]:Hide() end
        return 0
    end
    local total = 0
    for i = 1, table.getn(rows) do total = total + rows[i].n end
    trophyLabel:Show()
    trophyLabel:SetText("TROPHIES  (total " .. tostring(total) .. ")")
    local shown = 0
    for i = 1, TROPHY_MAX do
        local d = rows[i]
        local b = trophySlots[i]
        if d then
            shown = i
            local tex = d.icon or "INV_Misc_QuestionMark"
            if not string.find(tex, "[\\/]") then tex = "Interface\\Icons\\" .. tex end
            b.icon:SetTexture(tex)
            b.count:SetText(tostring(d.n))
            b.data = d
            b:Show()
        else
            b.data = nil
            b:Hide()
        end
    end
    return math.ceil(shown / TROPHY_COLS)
end

function SilveryxdUI:RefreshLootTracker()
    local trophyRows = RefreshTrophySection()
    local itemTop
    if trophyRows > 0 then
        local lastTrophyBottom = TROPHY_TOP + (trophyRows - 1) * TROPHY_PITCH + TROPHY_SIZE
        itemTop = lastTrophyBottom + TROPHY_GAP
        dropsLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -(lastTrophyBottom + 8))
    else
        itemTop = 26
    end
    LayoutItemGrid(itemTop)

    local rows = BuildDropList()
    local total = table.getn(rows)

    if total == 0 then
        emptyText:Show()
        dropsLabel:Hide()
        for i = 1, SLOTS do slotBtns[i].data = nil; slotBtns[i]:Hide() end
        local h = itemTop + 30
        if h < 58 then h = 58 end
        f:SetHeight(h)
        return
    end

    emptyText:Hide()
    if trophyRows > 0 then
        dropsLabel:Show()
        dropsLabel:SetText("DROPS THIS RUN (" .. tostring(total) .. ")")
    else
        dropsLabel:Hide()
    end
    local maxScroll = math.max(0, math.ceil(total / COLS) - ROWS)
    if runState.scroll > maxScroll then runState.scroll = maxScroll end
    local startIdx = runState.scroll * COLS

    local visibleCount = 0
    for i = 1, SLOTS do
        local d = rows[startIdx + i]
        local b = slotBtns[i]
        if d then
            visibleCount = i
            local tex = d.icon or "INV_Misc_QuestionMark"
            if not string.find(tex, "[\\/]") then tex = "Interface\\Icons\\" .. tex end
            b.icon:SetTexture(tex)
            local r, g, bl = GetRarityColor(d.rarity)
            b:SetBackdropBorderColor(r, g, bl, 1)
            b.count:SetText("")
            b.data = d
            b:Show()
        else
            b.data = nil
            b:Hide()
        end
    end

    local numRows = math.max(1, math.ceil(visibleCount / COLS))
    f:SetHeight(itemTop + numRows * 32 + 6)
end

f:EnableMouseWheel(true)
f:SetScript("OnMouseWheel", function(self, delta)
    BindSavedLootState()
    runState.scroll = math.max(0, runState.scroll - delta)
    SilveryxdUI:RefreshLootTracker()
end)

local toastWatchLeft = 0
f:SetScript("OnUpdate", function(self, elapsed)
    if toastWatchLeft <= 0 then return end
    toastWatchLeft = toastWatchLeft - (elapsed or 0.03)
    ScrapeVisibleLootToasts()
end)

local evFrame = CreateFrame("Frame")
evFrame:RegisterEvent("ADDON_LOADED")
evFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
evFrame:SetScript("OnEvent", function(self, event, arg1)
    if (event == "ADDON_LOADED" and arg1 == "SilveryxdUI") or event == "PLAYER_ENTERING_WORLD" then
        BindSavedLootState()
        BindTrophyState()
        if event == "ADDON_LOADED" and type(AZS) == "table" and type(AZS.On) == "function" and type(AZS_Fields) == "function" then
            AZS.On("AZSLOOT", function(raw)
                local fields = ExtractRawFields(raw, AZS_Fields(raw))
                if fields and fields.name then
                    toastWatchLeft = 4.0
                    RecordDrop(fields.name, fields.icon, fields.rarity, fields)
                    SilveryxdUI:RefreshLootTracker()
                end
            end)
            AZS.On("AZSTROPHY", function(raw)
                local fields = ExtractRawFields(raw, AZS_Fields(raw))
                if fields and fields.name then
                    RecordTrophy(fields.name, fields.icon, fields.n, fields.key)
                    SilveryxdUI:RefreshLootTracker()
                end
            end)
            -- New-run reset, the game's own way (see AzerothSurvivors' Run.lua and Settings.lua):
            -- the run's own id is AZSZONE's `run` field ("r" + eight hex digits on our server,
            -- the same all the run through and after a /reload — see the API's run-id note).
            -- A different id = a new run -> reset; the same id (/reload, rejoin) = the same run
            -- -> the tracker's drops and trophies are left exactly as they were.
            -- On an older server `run` is a constant; there the run's clock (AZSRUN's `t`)
            -- starting over is the new-run signal instead (the API's own run counter, same test).
            local lastRunClock = nil
            local function BeginNewRun(run)
                if run and run ~= "" then runState.id = run end
                ResetLootRun(runState.id)
                SilveryxdUI:RefreshLootTracker()
            end
            AZS.On("AZSZONE", function(raw)
                local fields = ExtractRawFields(raw, AZS_Fields(raw))
                local run = fields and tostring(fields.run or "") or ""
                if run == "" then return end
                if not runState.id or runState.id ~= run then
                    BeginNewRun(run)
                else
                    runState.id = run
                end
                lastRunClock = nil
            end)
            AZS.On("AZSRUN", function(raw)
                local t = nil
                local fields = ExtractRawFields(raw, AZS_Fields(raw))
                if fields then t = tonumber(fields.t) end
                if not t and type(AZS_RUN) == "table" then t = tonumber(AZS_RUN.t) end
                if not t then return end
                if lastRunClock and t + 5 < lastRunClock then
                    BeginNewRun(nil)
                end
                lastRunClock = t
            end)
            local syncEvents = { "AZSARMOR", "AZSBAGS", "AZSVAULT", "AZSENDLOOT" }
            for i = 1, table.getn(syncEvents) do
                AZS.On(syncEvents[i], function()
                    SyncArmorCache()
                    SilveryxdUI:RefreshLootTracker()
                end)
            end
        end
        SyncArmorCache()
        SilveryxdUI:RefreshLootTracker()
    end
end)



