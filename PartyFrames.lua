-- Addon Name: SilveryxdUI
-- File: PartyFrames.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.

local f = SilveryxdUI:CreatePanel("party", "Party Frames", 215, 190, {
    shown = true, scale = 1.0, snapTo = nil, point = "TOPLEFT", relPoint = "TOPLEFT", x = 24, y = -205
})

local CLASS_RGB = {
    WARRIOR     = { 0.78, 0.61, 0.43 },
    PALADIN     = { 0.96, 0.55, 0.73 },
    HUNTER      = { 0.67, 0.83, 0.45 },
    ROGUE       = { 1.00, 0.96, 0.41 },
    PRIEST      = { 1.00, 1.00, 1.00 },
    DEATHKNIGHT = { 0.77, 0.12, 0.23 },
    SHAMAN      = { 0.00, 0.44, 0.87 },
    MAGE        = { 0.41, 0.80, 0.94 },
    WARLOCK     = { 0.58, 0.51, 0.79 },
    MONK        = { 0.00, 1.00, 0.59 },
    DRUID       = { 1.00, 0.49, 0.04 },
    DEMONHUNTER = { 0.64, 0.19, 0.79 },
}

local CLASS_NAMES = {
    WARRIOR = "Warrior", MAGE = "Mage", ROGUE = "Rogue", PALADIN = "Paladin",
    PRIEST = "Priest", HUNTER = "Hunter", DRUID = "Druid", SHAMAN = "Shaman",
    WARLOCK = "Warlock", DEATHKNIGHT = "Death Knight", MONK = "Monk",
    DEMONHUNTER = "Demon Hunter",
}

local RARITY_RGB = {
    [0] = { 0.92, 0.92, 0.95 },
    [1] = { 0.12, 1.00, 0.00 },
    [2] = { 0.00, 0.44, 0.87 },
    [3] = { 0.64, 0.21, 0.93 },
    [4] = { 1.00, 0.50, 0.00 },
    [5] = { 1.00, 0.50, 0.00 },
}

local previewMode = false

local function EnsurePartyDB()
    SilveryxdUIDB = SilveryxdUIDB or {}
    SilveryxdUIDB.party = SilveryxdUIDB.party or {}
    if SilveryxdUIDB.party.showSolo == nil then
        SilveryxdUIDB.party.showSolo = true
    end
    if not tonumber(SilveryxdUIDB.party.tooltipScale) then
        SilveryxdUIDB.party.tooltipScale = 1.0
    end
end

local function IsLinkInfoEnabled()
    local cb = getglobal("AZSOption_linkInfo")
    if cb and cb.GetChecked then
        return cb:GetChecked() and true or false
    end
    return false
end

local function SetLinkInfoEnabled(enable)
    local cb = getglobal("AZSOption_linkInfo")
    if cb then
        cb:SetChecked(enable and true or false)
        local onClick = cb:GetScript("OnClick")
        if onClick then onClick(cb) end
    end
    if type(AZS_ApplyLinkInfo) == "function" then
        AZS_ApplyLinkInfo()
    end
end

local function FormatShortHP(n)
    n = tonumber(n)
    if not n then return "?" end
    if n >= 1000000000 then
        return string.format("%.1fB", n / 1000000000)
    elseif n >= 1000000 then
        return string.format("%.1fM", n / 1000000)
    elseif n >= 1000 then
        return string.format("%.1fK", n / 1000)
    else
        return tostring(math.floor(n + 0.5))
    end
end

local function GetClassRGB(tok)
    local c = tok and CLASS_RGB[string.upper(tok)]
    if c then return c[1], c[2], c[3] end
    return 0.45, 0.75, 0.95
end

local function GetUnitAbsorbShield(u)
    if type(UnitGetTotalAbsorbs) == "function" then
        local ok, val = pcall(UnitGetTotalAbsorbs, u)
        if ok and tonumber(val) and tonumber(val) > 0 then
            return tonumber(val)
        end
    end
    return 0
end

local function ResolveEntryNameAndRank(entry)
    local name, rar, rank, amount, bonus = nil, 0, nil, nil, nil
    if type(entry) == "table" then
        name = entry.name or entry.title or entry.spellName or entry.itemName
        rar = tonumber(entry.rarity or entry.quality or entry.tier) or 0
        rank = tonumber(entry.rank or entry.level or entry.upgrade or entry.stacks)
        amount = tonumber(entry.amount)
        bonus = tostring(entry.bonus or "")
        if string.find(bonus, "^legendary") and rar < 4 then
            rar = 4
        end
        local sid = tonumber(entry.spell or entry.id or entry.spellId or entry.item)
        if (not name or name == "") and entry.key and type(AZS_SPELL_NAMES) == "table" then
            name = AZS_SPELL_NAMES[entry.key]
        end
        if (not name or name == "") and sid and sid > 0 then
            if type(AZS_SpellName) == "function" then name = AZS_SpellName(sid) end
            if (not name or name == "") and GetSpellInfo then name = GetSpellInfo(sid) end
            if (not name or name == "") and GetItemInfo then name = GetItemInfo(sid) end
        end
    elseif type(entry) == "string" then
        name = entry
    elseif type(entry) == "number" and entry > 0 then
        if type(AZS_SpellName) == "function" then name = AZS_SpellName(entry) end
        if (not name or name == "") and GetSpellInfo then name = GetSpellInfo(entry) end
        if (not name or name == "") and GetItemInfo then name = GetItemInfo(entry) end
    end
    return name, rar, rank, amount, bonus
end

local function GetPeerJewelryList(peer)
    local items = {}
    if not peer or type(peer.gear) ~= "table" then return items end
    for _, g in pairs(peer.gear) do
        local name, rar, rank, amount, bonus = ResolveEntryNameAndRank(g)
        if name and name ~= "" then
            table.insert(items, { name = name, rarity = rar, rank = rank, amount = amount, bonus = bonus })
        end
    end
    return items
end

local function GetPeerAbilityList(peer)
    local spells = {}
    if not peer or type(peer.spells) ~= "table" then return spells end
    for _, s in pairs(peer.spells) do
        local name, rar, rank = ResolveEntryNameAndRank(s)
        if name and name ~= "" then
            table.insert(spells, { name = name, rarity = rar, rank = rank })
        end
    end
    return spells
end

local function HideNativeParty()
    local prefixes = { "AzerothSurvivorsPartyUnitButton", "AzeritePartyUnitButton", "PartyMemberFrame", "RaidPlayerFrame" }
    for p = 1, table.getn(prefixes) do
        for i = 1, 10 do
            local frame = getglobal(prefixes[p] .. i)
            if frame then
                frame:SetAlpha(0)
                if frame.EnableMouse then frame:EnableMouse(false) end
            end
        end
    end
    local container = getglobal("CompactRaidFrameContainer")
    if container then
        container:SetAlpha(0)
        if container.EnableMouse then container:EnableMouse(false) end
    end
    -- The game's own group frame modules (AzerothSurvivorsUI) draw groups of
    -- 6+ (its RaidFrame25 module, on by default for 6-10). Their frames have
    -- no global names, so reach them through the addon's module API (the same
    -- way the game's own EditMode.lua does).
    -- NOTE: mod.frame is only a wrapper (Raid25.lua:887-890 spawns the oUF
    -- header via oUF:SpawnHeader and stores it as mod.frame.content). The
    -- header is parented to PetBattleFrameHider (ouf.lua:640), NOT to
    -- mod.frame, and the visible unit frames are its children -- fading
    -- mod.frame alone hides nothing. The game's own GetUnitFrameOrHeader
    -- (UnitFrame.lua:211) reads it the same way: frame.content or frame.
    local function fade(f)
        if f and f.SetAlpha then
            f:SetAlpha(0)
            if f.EnableMouse then f:EnableMouse(false) end
        end
    end
    local ui = getglobal("AzerothSurvivorsUI")
    if ui and ui.GetModule then
        local mods = { "PartyFrames", "RaidFrame5", "RaidFrame25", "RaidFrame40" }
        for m = 1, table.getn(mods) do
            local ok, mod = pcall(ui.GetModule, ui, mods[m], true)
            if ok and mod and mod.frame then
                fade(mod.frame)
                fade(mod.frame.content)
            end
        end
    end
end

-- Warband groups of 6+ are "raid" mode in this client: the game's own code
-- (Meter.lua, Anchors.lua, Spectate.lua) enumerates raid1..N when
-- GetNumRaidMembers() > 0, party1..N otherwise. Mirror that exactly.
local function MemberTokens()
    local tokens = {}
    local raid = 0
    if type(GetNumRaidMembers) == "function" then
        local ok, n = pcall(GetNumRaidMembers)
        if ok and tonumber(n) and tonumber(n) > 0 then raid = tonumber(n) end
    end
    if raid > 0 then
        for i = 1, raid do tokens[i] = "raid" .. i end
    else
        local party = 0
        if type(GetNumPartyMembers) == "function" then
            local ok, n = pcall(GetNumPartyMembers)
            if ok and tonumber(n) and tonumber(n) > 0 then party = tonumber(n) end
        end
        for i = 1, party do tokens[i] = "party" .. i end
    end
    return tokens
end

local function CollectPartyMembers()
    local out = {}
    local rev = (type(AZS_GetRevive) == "function" and AZS_GetRevive()) or (type(AZS_REVIVE) == "table" and AZS_REVIVE) or {}
    local downMap = {}
    if type(rev.friends) == "table" then
        for i = 1, table.getn(rev.friends) do
            local entry = rev.friends[i]
            if entry and entry.name then downMap[entry.name] = entry end
        end
    end
    if type(AZS_GetDownedPartyMembers) == "function" then
        local deadList = AZS_GetDownedPartyMembers()
        if type(deadList) == "table" then
            for i = 1, table.getn(deadList) do
                local entry = deadList[i]
                if entry and entry.name then downMap[entry.name] = entry end
            end
        end
    end

    local meterMap = {}
    if type(AZS_PARTY) == "table" then
        for i = 1, table.getn(AZS_PARTY) do
            local m = AZS_PARTY[i]
            if m and m.name then meterMap[m.name] = m end
        end
    end

    local tokens = MemberTokens()
    for i = 1, table.getn(tokens) do
        local u = tokens[i]
        if UnitExists(u) and not UnitIsUnit(u, "player") then
            local name = UnitName(u) or "?"
            local _, classTok = UnitClass(u)
            local hp = UnitHealth(u) or 0
            local maxHp = UnitHealthMax(u) or 1
            if maxHp <= 0 then maxHp = 1 end
            local shield = GetUnitAbsorbShield(u)
            local downInfo = downMap[name]
            local isDown = (downInfo ~= nil) or (hp <= 0) or UnitIsDeadOrGhost(u)
            local revShare = downInfo and (tonumber(downInfo.reviveShare) or tonumber(downInfo.share))
            if rev.reviving == name then
                revShare = tonumber(rev.rshare) or revShare
            end
            local isRescuing = (rev.down == 1 or rev.down == true) and (rev.by == name)
            local rescueShare = isRescuing and tonumber(rev.rshare) or nil

            table.insert(out, {
                unit = u,
                name = name,
                class = classTok,
                level = UnitLevel(u) or 0,
                hp = hp,
                maxHp = maxHp,
                shield = shield,
                connected = UnitIsConnected(u) and true or false,
                leader = UnitIsPartyLeader(u) and true or false,
                down = isDown,
                revive = revShare,
                rescuing = isRescuing,
                rescueShare = rescueShare,
                meter = meterMap[name],
                peer = (type(AZS_PEERS) == "table") and AZS_PEERS[name] or nil,
            })
        end
    end
    return out
end

local prevBtn = SilveryxdUI:CreateButton(f, 34, 16, "Prev")
prevBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -6)
prevBtn:SetScript("OnClick", function()
    previewMode = not previewMode
    SilveryxdUI:RefreshPartyFrames()
end)

local soloBtn = SilveryxdUI:CreateButton(f, 34, 16, "Solo")
soloBtn:SetPoint("RIGHT", prevBtn, "LEFT", -2, 0)
soloBtn:SetScript("OnClick", function()
    EnsurePartyDB()
    SilveryxdUIDB.party.showSolo = false
    if SilveryxdUIDB.panels and SilveryxdUIDB.panels.party then
        SilveryxdUIDB.panels.party.shown = false
    end
    f:Hide()
    if SilveryxdUI.UpdateConfigWindow then SilveryxdUI:UpdateConfigWindow() end
end)
soloBtn:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Hide Party Window While Solo")
    GameTooltip:AddLine("Auto-shows when someone joins, or re-enable in /sui!", 0.7, 0.9, 1.0)
    GameTooltip:Show()
end)
soloBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)

local pingBtn = SilveryxdUI:CreateButton(f, 34, 16, "Ping")
pingBtn:SetPoint("RIGHT", soloBtn, "LEFT", -2, 0)
pingBtn:SetScript("OnClick", function()
    local nextState = not IsLinkInfoEnabled()
    SetLinkInfoEnabled(nextState)
    SilveryxdUI:RefreshPartyFrames()
    SilveryxdUI:Print("Co-op Connection Bar " .. (nextState and "|cff00ff00Enabled|r" or "|cffff4444Disabled|r"))
end)
pingBtn:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Toggle Co-op Connection / Ping Bar")
    GameTooltip:AddLine("Quick-toggles 'Show Connection in Group Frames'", 0.7, 0.9, 1.0)
    GameTooltip:Show()
end)
pingBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)

-- Crisp TrueType font + dark drop shadow for all party-frame text (Segoe UI Semibold).
-- No "OUTLINE" flag (3.3.5a's outline bakes small text jagged); the shadow is applied at runtime instead.
local PARTY_FONT = "Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf"
local function ApplyPartyFont(fs, size)
    if not fs then return end
    fs:SetFont(PARTY_FONT, size or 11, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
end

local soloHint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
soloHint:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -28)
soloHint:SetTextColor(0.6, 0.62, 0.68)
ApplyPartyFont(soloHint)
soloHint:SetText("Solo (No party members)")

local MAX_CARDS = 10
local cards = {}

for i = 1, MAX_CARDS do
    local c = CreateFrame("Button", nil, f)
    c:SetHeight(38)
    c:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -26 - (i - 1) * 41)
    c:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -26 - (i - 1) * 41)
    c:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = false, edgeSize = 8,
        insets = { left = 2, right = 2, top = 2, bottom = 2 }
    })
    c:SetBackdropColor(0.06, 0.07, 0.09, 0.92)
    c:RegisterForClicks("LeftButtonUp")
    c:RegisterForDrag("LeftButton")

    c:SetScript("OnDragStart", function()
        local onDrag = f:GetScript("OnDragStart")
        if onDrag then onDrag(f) end
    end)
    c:SetScript("OnDragStop", function()
        local onStop = f:GetScript("OnDragStop")
        if onStop then onStop(f) end
    end)

    local nameText = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    nameText:SetPoint("TOPLEFT", c, "TOPLEFT", 6, -4)
    nameText:SetPoint("TOPRIGHT", c, "TOPRIGHT", -34, -4)
    nameText:SetJustifyH("LEFT")
    ApplyPartyFont(nameText)

    local lvlText = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lvlText:SetPoint("TOPRIGHT", c, "TOPRIGHT", -6, -4)
    lvlText:SetJustifyH("RIGHT")
    lvlText:SetTextColor(0.75, 0.78, 0.85)
    ApplyPartyFont(lvlText)

    local barBg = c:CreateTexture(nil, "BACKGROUND")
    barBg:SetPoint("TOPLEFT", c, "TOPLEFT", 5, -18)
    barBg:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -5, 5)
    barBg:SetTexture(0.03, 0.03, 0.04, 0.90)

    local hpBar = CreateFrame("StatusBar", nil, c)
    hpBar:SetPoint("TOPLEFT", c, "TOPLEFT", 5, -18)
    hpBar:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -5, 5)
    hpBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    hpBar:SetMinMaxValues(0, 1)
    hpBar:SetValue(1)

    local shieldTex = hpBar:CreateTexture(nil, "ARTWORK")
    shieldTex:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
    shieldTex:SetVertexColor(0.25, 0.85, 1.0, 0.75)
    shieldTex:Hide()

    local shieldEdge = hpBar:CreateTexture(nil, "OVERLAY")
    shieldEdge:SetWidth(2)
    shieldEdge:SetTexture("Interface\\Buttons\\WHITE8X8")
    shieldEdge:SetVertexColor(0.75, 0.98, 1.0, 0.95)
    shieldEdge:Hide()

    local textHolder = CreateFrame("Frame", nil, hpBar)
    textHolder:SetAllPoints(hpBar)
    textHolder:SetFrameLevel(hpBar:GetFrameLevel() + 3)

    local hpLabel = textHolder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hpLabel:SetPoint("CENTER", textHolder, "CENTER", 0, 0)
    ApplyPartyFont(hpLabel)

    c:SetScript("OnClick", function(self)
        local m = self.member
        if not m or m.preview or SilveryxdUIDB.locked == false then return end
        if m.unit and UnitExists(m.unit) and type(AZS_InspectUnit) == "function" then
            AZS_InspectUnit(m.unit)
        end
    end)

    c:SetScript("OnEnter", function(self)
        self.isHovered = true
        local m = self.member
        if not m or m.preview then return end
        EnsurePartyDB()
        local ttScale = tonumber(SilveryxdUIDB.party.tooltipScale) or 1.0
        local r, g, b = GetClassRGB(m.class)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetScale(ttScale)
        GameTooltip:SetText(m.name, r, g, b)
        local cLabel = (m.class and CLASS_NAMES[string.upper(m.class)]) or tostring(m.class or "")
        GameTooltip:AddLine(string.format("%s  •  Level %s", cLabel, tostring(m.level or "?")), 0.85, 0.85, 0.9)
        GameTooltip:AddLine(string.format("Health: %s / %s", FormatShortHP(m.hp), FormatShortHP(m.maxHp)), 1, 1, 1)
        if m.shield and m.shield > 0 then
            GameTooltip:AddLine("Shield: " .. FormatShortHP(m.shield), 0.30, 0.88, 1.0)
        end

        local rows, totDmg, totDps
        if SilveryxdUI.GetHeroDamageBreakdown then
            rows, totDmg, totDps = SilveryxdUI:GetHeroDamageBreakdown(m.name, 6)
        end

        if totDmg and totDmg > 0 then
            GameTooltip:AddLine(string.format("Damage: %s  (%s/s)", FormatShortHP(totDmg), FormatShortHP(totDps)), 0.7, 0.9, 1.0)
        elseif m.meter then
            GameTooltip:AddLine(string.format("Damage: %s  (%s/s)", FormatShortHP(m.meter.dmg), FormatShortHP(m.meter.dps)), 0.7, 0.9, 1.0)
        end

        if rows and table.getn(rows) > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Top Damage Skills:", 1, 0.82, 0)
            for idx = 1, table.getn(rows) do
                local sk = rows[idx]
                GameTooltip:AddDoubleLine(
                    string.format("%d. %s", idx, sk.name),
                    string.format("%s (%.0f%%)", FormatShortHP(sk.dmg), sk.share),
                    0.92, 0.92, 0.96, 0.75, 0.95, 0.75
                )
            end
        end

        if m.peer then
            local jewelList = GetPeerJewelryList(m.peer)
            local spellList = GetPeerAbilityList(m.peer)
            local grCount = table.getn(jewelList)
            local spCount = table.getn(spellList)

            if grCount > 0 then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("Jewelry (" .. grCount .. "):", 1, 0.82, 0)
                for jIdx = 1, grCount do
                    local jw = jewelList[jIdx]
                    local rc = RARITY_RGB[jw.rarity] or RARITY_RGB[0]
                    local suffix = ""
                    if jw.amount and jw.amount > 0 then
                        if string.find(jw.bonus or "", "^legendary") then
                            suffix = " (Rank " .. jw.amount .. ")"
                        else
                            suffix = " (" .. jw.amount .. "%)"
                        end
                    elseif jw.rank and jw.rank > 1 then
                        suffix = " (Rank " .. jw.rank .. ")"
                    end
                    GameTooltip:AddLine("  • " .. jw.name .. suffix, rc[1], rc[2], rc[3])
                end
            end

            if spCount > 0 then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("Skills (" .. spCount .. "):", 1, 0.82, 0)
                for sIdx = 1, spCount do
                    local sp = spellList[sIdx]
                    local suffix = (sp.rank and sp.rank > 1) and (" (Rank " .. sp.rank .. ")") or ""
                    GameTooltip:AddLine("  • " .. sp.name .. suffix, 0.85, 0.92, 1.0)
                end
            end
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Left-Click to inspect hero", 0.35, 1.0, 0.45)
        GameTooltip:Show()
    end)
    c:SetScript("OnLeave", function(self)
        self.isHovered = false
        GameTooltip:SetScale(1.0)
        GameTooltip:Hide()
    end)

    c.nameText = nameText
    c.lvlText = lvlText
    c.hpBar = hpBar
    c.shieldTex = shieldTex
    c.shieldEdge = shieldEdge
    c.hpLabel = hpLabel
    c:Hide()
    cards[i] = c
end

local function UpdateCardShieldOverlay(c, frac, shield, maxHp, isAlive)
    if not isAlive or not shield or shield <= 0 or not maxHp or maxHp <= 0 then
        c.shieldTex:Hide()
        c.shieldEdge:Hide()
        return
    end
    local barW = c.hpBar:GetWidth()
    if not barW or barW <= 2 then
        barW = 185
    end
    local sFrac = math.min(1.0, shield / maxHp)
    local sWidth = math.max(3, barW * sFrac)
    local hpEnd = barW * frac

    local startX = hpEnd
    if startX + sWidth > barW then
        startX = math.max(0, barW - sWidth)
    end

    c.shieldTex:ClearAllPoints()
    c.shieldTex:SetPoint("TOPLEFT", c.hpBar, "TOPLEFT", startX, 0)
    c.shieldTex:SetPoint("BOTTOMLEFT", c.hpBar, "BOTTOMLEFT", startX, 0)
    c.shieldTex:SetWidth(sWidth)
    c.shieldTex:Show()

    c.shieldEdge:ClearAllPoints()
    c.shieldEdge:SetPoint("TOPLEFT", c.hpBar, "TOPLEFT", startX, 0)
    c.shieldEdge:SetPoint("BOTTOMLEFT", c.hpBar, "BOTTOMLEFT", startX, 0)
    c.shieldEdge:Show()
end

function SilveryxdUI:RefreshPartyFrames()
    EnsurePartyDB()
    local pCfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.party
    local members = CollectPartyMembers()
    local isRealParty = table.getn(members) > 0

    if isRealParty and pCfg and pCfg.shown == false then
        pCfg.shown = true
        if SilveryxdUI.UpdateConfigWindow then SilveryxdUI:UpdateConfigWindow() end
    end

    if pCfg and pCfg.shown == false then
        f:Hide()
        return
    end

    if not isRealParty and previewMode then
        members = {
            { name = "Arthas",     level = 40, class = "PALADIN",     hp = 1850, maxHp = 2200, shield = 0,   leader = true, preview = true },
            { name = "Jaina",      level = 39, class = "MAGE",        hp = 1120, maxHp = 1600, shield = 480, preview = true },
            { name = "Valeera",    level = 38, class = "ROGUE",       hp = 0,    maxHp = 1750, shield = 0,   down = true, revive = 0.65, preview = true },
            { name = "Thrall",     level = 40, class = "SHAMAN",      hp = 1900, maxHp = 1900, shield = 650, rescuing = true, rescueShare = 0.45, preview = true },
            { name = "Sylvanas",   level = 41, class = "HUNTER",      hp = 2400, maxHp = 2600, shield = 0,   preview = true },
            { name = "Uther",      level = 37, class = "PRIEST",      hp = 950,  maxHp = 1500, shield = 0,   preview = true },
            { name = "Tyrande",    level = 40, class = "DRUID",       hp = 2100, maxHp = 2300, shield = 300, preview = true },
            { name = "Varian",     level = 39, class = "WARRIOR",     hp = 3000, maxHp = 3100, shield = 0,   preview = true },
            { name = "Kel'Thuzad", level = 38, class = "WARLOCK",     hp = 0,    maxHp = 1800, shield = 0,   down = true, preview = true },
            { name = "Vereesa",    level = 36, class = "DEATHKNIGHT", hp = 1500, maxHp = 2000, shield = 0,   connected = false, preview = true },
        }
    end

    local count = table.getn(members)
    if count == 0 and not SilveryxdUIDB.party.showSolo then
        if pCfg then pCfg.shown = false end
        f:Hide()
        return
    end
    f:Show()

    if isRealParty then
        HideNativeParty()
    end

    local totalCount = isRealParty and (count + 1) or count
    f.title:SetText(count > 0 and ("Party (" .. totalCount .. ")") or "Party")
    prevBtn:SetText(previewMode and "|cffffd100Prev|r" or "Prev")
    soloBtn:SetText("Solo")
    pingBtn:SetText(IsLinkInfoEnabled() and "|cffffd100Ping|r" or "Ping")

    local th = (SilveryxdUIDB and SilveryxdUIDB.theme) or {}
    local bd = th.btnBorder or { 0.45, 0.55, 0.75 }
    local hv = th.btnHover or { 0.24, 0.30, 0.42 }

    -- Saved style (the /sui Party-page Border + BG controls): the container
    -- is painted from the same keys in Core.lua (ApplyPanelStyle), and the
    -- cards re-assert border + fill from it on EVERY pass below — backdrop
    -- colors only, so bars, names, shields and icons stay at 100%. Card
    -- fill falls back to the untouched 0.92 when BG was never steppered.
    local borderOn = true
    local cardOp = 0.92
    if pCfg then
        borderOn = (pCfg.border ~= false)
        local pOp = tonumber(pCfg.opacity)
        if pOp then
            if pOp < 0 then pOp = 0 end
            if pOp > 1 then pOp = 1 end
            cardOp = math.floor(pOp / 0.05 + 0.5) * 0.05
        end
    end

    if count == 0 then
        soloHint:Show()
        for i = 1, MAX_CARDS do
            cards[i].member = nil
            cards[i]:Hide()
        end
        f:SetHeight(48)
        return
    end

    soloHint:Hide()
    for i = 1, MAX_CARDS do
        local m = members[i]
        local c = cards[i]
        if m then
            c.member = m
            local r, g, b = GetClassRGB(m.class)
            local prefix = m.leader and "|cffffd100*|r " or ""
            c.nameText:SetText(prefix .. m.name)
            c.nameText:SetTextColor(r, g, b)
            c.lvlText:SetText(m.level and m.level > 0 and ("Lv" .. m.level) or "")

            if not borderOn then
                c:SetBackdropBorderColor(0, 0, 0, 0)
            elseif c.isHovered then
                c:SetBackdropBorderColor(math.min(1, hv[1] + 0.35), math.min(1, hv[2] + 0.35), math.min(1, hv[3] + 0.35), 1.0)
            else
                c:SetBackdropBorderColor(bd[1], bd[2], bd[3], 1.0)
            end
            c:SetBackdropColor(0.06, 0.07, 0.09, cardOp)

            local frac = (m.maxHp > 0) and math.max(0, math.min(1, m.hp / m.maxHp)) or 0
            local pct = math.floor(frac * 100 + 0.5)
            local shield = tonumber(m.shield) or 0
            local shieldTag = (shield > 0) and (" |cff4ce6ff+" .. FormatShortHP(shield) .. "|r") or ""

            if not m.connected and not m.preview then
                c.hpBar:SetStatusBarColor(0.35, 0.35, 0.38)
                c.hpBar:SetValue(0)
                c.hpLabel:SetText("|cffaaaaaaOffline|r")
                UpdateCardShieldOverlay(c, 0, 0, 1, false)
            elseif m.down then
                UpdateCardShieldOverlay(c, 0, 0, 1, false)
                if m.revive and m.revive > 0 then
                    c.hpBar:SetStatusBarColor(0.95, 0.78, 0.15)
                    c.hpBar:SetValue(math.max(0.05, math.min(1, m.revive)))
                    c.hpLabel:SetText(string.format("Reviving %d%%", math.floor(m.revive * 100 + 0.5)))
                else
                    c.hpBar:SetStatusBarColor(0.75, 0.15, 0.15)
                    c.hpBar:SetValue(0)
                    c.hpLabel:SetText("|cffff4444Down|r")
                end
            else
                c.hpBar:SetStatusBarColor(r, g, b)
                c.hpBar:SetValue(frac)
                UpdateCardShieldOverlay(c, frac, shield, m.maxHp, true)
                if m.rescuing then
                    if m.rescueShare and m.rescueShare > 0 then
                        c.hpLabel:SetText(string.format("|cff66ff66Reviving You (%d%%)|r", math.floor(m.rescueShare * 100 + 0.5)))
                    else
                        c.hpLabel:SetText(string.format("|cff66ff66Reviving You|r (%d%%)", pct))
                    end
                else
                    c.hpLabel:SetText(string.format("%s%s / %s (%d%%)", FormatShortHP(m.hp), shieldTag, FormatShortHP(m.maxHp), pct))
                end
            end

            c:SetAlpha((m.connected == false and not m.preview) and 0.65 or 1.0)
            c:Show()
        else
            c.member = nil
            c:Hide()
        end
    end

    f:SetHeight(28 + count * 41 + 4)
end

-- Instant style refresh for the /sui Party-page Border + BG controls:
-- re-paints the panel container from the saved values (Core.lua), then
-- re-asserts the per-card border + fill through the normal refresh pass.
-- Backdrop colors only — no frame is ever SetAlpha'd. Show/hide logic
-- stays inside RefreshPartyFrames itself.
function SilveryxdUI:ApplyPartyStyle()
    if SilveryxdUI.ApplyPanelStyle then
        SilveryxdUI:ApplyPanelStyle("party")
    end
    if SilveryxdUIDB then
        SilveryxdUI:RefreshPartyFrames()
    end
end

local origPartyApplyLayout = SilveryxdUI.ApplyPanelLayout
SilveryxdUI.ApplyPanelLayout = function(self, id)
    origPartyApplyLayout(self, id)
    if id == "party" then
        EnsurePartyDB()
        local pCfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.party
        if pCfg and pCfg.shown ~= false then
            SilveryxdUIDB.party.showSolo = true
            SilveryxdUI:RefreshPartyFrames()
        end
    end
end

local tick = 0
f:SetScript("OnUpdate", function(self, elapsed)
    tick = tick + (elapsed or 0.03)
    if tick < 0.15 then return end
    tick = 0
    SilveryxdUI:RefreshPartyFrames()
end)

local evFrame = CreateFrame("Frame")
evFrame:RegisterEvent("ADDON_LOADED")
evFrame:RegisterEvent("PARTY_MEMBERS_CHANGED")
evFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
evFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
evFrame:RegisterEvent("UNIT_ABSORB_AMOUNT_CHANGED")
evFrame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == "SilveryxdUI" then
        EnsurePartyDB()
        if SilveryxdUIDB.panels and SilveryxdUIDB.panels.party then
            SilveryxdUIDB.panels.party.shown = SilveryxdUIDB.party.showSolo
        end
        SilveryxdUI:RefreshPartyFrames()
    elseif event == "UNIT_ABSORB_AMOUNT_CHANGED" then
        SilveryxdUI:RefreshPartyFrames()
    elseif event == "PARTY_MEMBERS_CHANGED" or event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
        EnsurePartyDB()
        local members = CollectPartyMembers()
        if table.getn(members) > 0 and SilveryxdUIDB.panels and SilveryxdUIDB.panels.party then
            SilveryxdUIDB.panels.party.shown = true
        end
        SilveryxdUI:RefreshPartyFrames()
    end
end)


