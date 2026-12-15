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

local SOLO_FIELDS  = { "name", "dmg", "dps", "share", "proc", "spell" }
local GROUP_FIELDS = { "name", "dmg", "dps", "share", "proc", "spell", "class" }

local meterData = {
    damage = {}, boss = {}, heal = {},
    gdamage = {}, gboss = {}, gheal = {},
}

local overflowState = {
    damage = {}, boss = {}, heal = {},
    gdamage = {}, gboss = {}, gheal = {},
}

local historyStore = {
    damage = {}, boss = {}, heal = {},
    gdamage = {}, gboss = {}, gheal = {},
}
local historyStart = {}
local meterRunId = nil

local MAX_WINDOWS = 4
local meterWindows = {}

local function BindSavedMeterCache()
    if type(SilveryxdUIDB) ~= "table" then return end
    if type(SilveryxdUIDB.meterCache) ~= "table" then
        SilveryxdUIDB.meterCache = {
            runId = meterRunId,
            data = meterData,
            overflow = overflowState,
        }
    else
        local mc = SilveryxdUIDB.meterCache
        mc.data = mc.data or meterData
        mc.overflow = mc.overflow or overflowState
        local keys = { "damage", "boss", "heal", "gdamage", "gboss", "gheal" }
        for i = 1, 6 do
            local k = keys[i]
            mc.data[k] = mc.data[k] or {}
            mc.overflow[k] = mc.overflow[k] or {}
        end
        meterData = mc.data
        overflowState = mc.overflow
        meterRunId = mc.runId
    end
end

local function ResetAllMeterData(newRunId)
    BindSavedMeterCache()
    local keys = { "damage", "boss", "heal", "gdamage", "gboss", "gheal" }
    for i = 1, 6 do
        local k = keys[i]
        meterData[k] = {}
        overflowState[k] = {}
        historyStore[k] = {}
        historyStart[k] = nil
    end
    if newRunId and newRunId ~= "" then
        meterRunId = newRunId
    end
    if SilveryxdUIDB and SilveryxdUIDB.meterCache then
        SilveryxdUIDB.meterCache.runId = meterRunId
    end
end

local function FormatCompact(n)
    n = tonumber(n) or 0
    if n >= 1000000000000000 then
        return string.format("%.2fQa", n / 1000000000000000)
    elseif n >= 1000000000000 then
        return string.format("%.2fT", n / 1000000000000)
    elseif n >= 1000000000 then
        return string.format("%.2fB", n / 1000000000)
    elseif n >= 1000000 then
        return string.format("%.2fM", n / 1000000)
    elseif n >= 10000 then
        return string.format("%.1fK", n / 1000)
    else
        return tostring(math.floor(n + 0.5))
    end
end

local function ApplyOverflowToParsed(key, list)
    BindSavedMeterCache()
    local now = GetTime()
    local bucket = overflowState[key]
    if not bucket then
        bucket = {}
        overflowState[key] = bucket
    end

    local sumRaw = 0
    for i = 1, table.getn(list) do
        sumRaw = sumRaw + (tonumber(list[i].dmg) or 0)
    end
    local nearServerCap = (sumRaw >= 900000000000)

    for i = 1, table.getn(list) do
        local r = list[i]
        local rowId = tostring(r.name or "?") .. "|" .. tostring(r.spell or 0)
        local rawDmg = tonumber(r.dmg) or 0
        local rawDps = tonumber(r.dps) or 0
        local st = bucket[rowId]

        if not st then
            bucket[rowId] = { prevRaw = rawDmg, extra = 0, lastT = now, lastMoveT = now }
        else
            local dt = math.max(0, math.min(2.0, now - (st.lastT or now)))
            if (st.lastT or 0) > now then dt = 0 end
            st.lastT = now
            if rawDmg < (st.prevRaw * 0.5) then
                st.prevRaw = rawDmg
                st.extra = 0
                st.lastMoveT = now
            elseif rawDmg > st.prevRaw then
                st.prevRaw = rawDmg
                st.lastMoveT = now
            elseif (nearServerCap or rawDmg >= 900000000000) and (now - (st.lastMoveT or now)) >= 0.5 and rawDps > 0 and dt > 0 then
                st.extra = st.extra + (rawDps * dt)
            end
            r.dmg = rawDmg + (st.extra or 0)
        end
    end
end

local function ResolveClassToken(classId, heroName)
    local id = tonumber(classId) or 0
    if id > 0 and type(AZS_GEN) == "table" and AZS_GEN.classById and AZS_GEN.classById[id] then
        return string.upper(AZS_GEN.classById[id].token or "")
    end
    if heroName == UnitName("player") then
        local _, tok = UnitClass("player")
        return tok
    end
    for i = 1, 4 do
        local u = "party" .. i
        if UnitExists(u) and UnitName(u) == heroName then
            local _, tok = UnitClass(u)
            return tok
        end
    end
    if type(AZS_PEERS) == "table" and AZS_PEERS[heroName] and AZS_PEERS[heroName].class then
        return string.upper(AZS_PEERS[heroName].class)
    end
    return nil
end

local function GetSpellIconPath(spellId)
    local id = tonumber(spellId) or 0
    if id > 0 and GetSpellInfo then
        local _, _, icon = GetSpellInfo(id)
        if icon and icon ~= "" then return icon end
    end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function SplitHeroSpell(rawName)
    local s = tostring(rawName or "?")
    local _, _, hero, spell = string.find(s, "^(.-):%s*(.*)$")
    if hero and hero ~= "" then
        return hero, (spell and spell ~= "") and spell or s
    end
    return s, s
end

local function RecordHistory(key, list)
    local now = GetTime()
    local bucket = historyStore[key]
    if not bucket then
        bucket = {}
        historyStore[key] = bucket
    end
    if not historyStart[key] then
        historyStart[key] = now
    end

    local totalNow = 0
    for i = 1, table.getn(list) do
        totalNow = totalNow + (tonumber(list[i].dmg) or 0)
    end

    local totKnots = bucket["__TOTAL__"]
    if totKnots and table.getn(totKnots) > 0 then
        local prevTot = totKnots[table.getn(totKnots)].v
        if totalNow < (prevTot * 0.5) then
            bucket = {}
            historyStore[key] = bucket
            historyStart[key] = now
        end
    end

    local function PushKnot(id, val)
        local knots = bucket[id]
        if not knots then
            knots = {}
            bucket[id] = knots
            table.insert(knots, { t = math.max(historyStart[key], now - 1), v = 0 })
        end
        local n = table.getn(knots)
        if n > 0 and (now - knots[n].t) < 0.20 then
            knots[n].v = val
        else
            table.insert(knots, { t = now, v = val })
        end
        while table.getn(knots) > 2 and knots[2].t < (now - 130) do
            table.remove(knots, 1)
        end
    end

    PushKnot("__TOTAL__", totalNow)
    for i = 1, table.getn(list) do
        local r = list[i]
        local rowId = tostring(r.name or "?") .. "|" .. tostring(r.spell or 0)
        PushKnot(rowId, tonumber(r.dmg) or 0)
    end
end

local function GetWindowDelta(key, rowId, currentVal, winSec)
    local now = GetTime()
    local bucket = historyStore[key]
    local knots = bucket and bucket[rowId]
    if not knots or table.getn(knots) == 0 then
        return 0, 1
    end
    local cutoff = now - winSec
    local startT = historyStart[key] or knots[1].t
    local elapsed = math.max(1, math.min(winSec, now - startT))

    if startT >= cutoff then
        return math.max(0, currentVal), elapsed
    end

    local baseVal = knots[1].v
    for i = table.getn(knots), 1, -1 do
        local k = knots[i]
        if k.t <= cutoff then
            local nxt = knots[i + 1]
            if nxt and nxt.t > k.t then
                local frac = (cutoff - k.t) / (nxt.t - k.t)
                baseVal = k.v + (nxt.v - k.v) * frac
            else
                baseVal = k.v
            end
            break
        end
    end

    local delta = math.max(0, currentVal - baseVal)
    return delta, elapsed
end

local function EnsureMeterDB()
    SilveryxdUIDB = SilveryxdUIDB or {}
    if type(SilveryxdUIDB.meters) ~= "table" or not SilveryxdUIDB.meters[1] then
        SilveryxdUIDB.meters = {
            [1] = { active = true, metric = "damage", scope = "solo", window = 0 },
        }
    end
    SilveryxdUIDB.meters[1].active = true
    BindSavedMeterCache()
end

local function BuildRowsForConfig(cfg)
    local metric = cfg.metric or "damage"
    local winSec = tonumber(cfg.window) or 0
    local out = {}
    local grandTotal, grandDps = 0, 0

    if cfg.scope == "solo" then
        local src = meterData[metric] or {}
        for i = 1, table.getn(src) do
            local r = src[i]
            local rawDmg = tonumber(r.dmg) or 0
            local rawDps = tonumber(r.dps) or 0
            local dmg, dps = rawDmg, rawDps
            if winSec > 0 then
                local rowId = tostring(r.name or "?") .. "|" .. tostring(r.spell or 0)
                local delta, el = GetWindowDelta(metric, rowId, rawDmg, winSec)
                dmg = delta
                dps = delta / el
            end
            if dmg > 0 then
                grandTotal = grandTotal + dmg
                grandDps = grandDps + dps
                table.insert(out, {
                    name = tostring(r.name or "?"),
                    dmg = dmg,
                    dps = dps,
                    share = 0,
                    icon = GetSpellIconPath(r.spell),
                    color = (metric == "heal") and { 0.20, 0.85, 0.35 }
                        or (metric == "boss" and { 0.82, 0.35, 0.95 } or { 0.28, 0.65, 0.95 }),
                })
            end
        end
    else
        local gKey = "g" .. metric
        local src = meterData[gKey] or {}
        if cfg.inspectHero then
            for i = 1, table.getn(src) do
                local r = src[i]
                local hero, spell = SplitHeroSpell(r.name)
                if hero == cfg.inspectHero then
                    local rawDmg = tonumber(r.dmg) or 0
                    local rawDps = tonumber(r.dps) or 0
                    local dmg, dps = rawDmg, rawDps
                    if winSec > 0 then
                        local rowId = tostring(r.name or "?") .. "|" .. tostring(r.spell or 0)
                        local delta, el = GetWindowDelta(gKey, rowId, rawDmg, winSec)
                        dmg = delta
                        dps = delta / el
                    end
                    if dmg > 0 then
                        grandTotal = grandTotal + dmg
                        grandDps = grandDps + dps
                        table.insert(out, {
                            name = tostring(spell or r.name or "?"),
                            dmg = dmg,
                            dps = dps,
                            share = 0,
                            icon = GetSpellIconPath(r.spell),
                            color = { 0.35, 0.75, 0.98 },
                        })
                    end
                end
            end
        else
            local byHero, heroList = {}, {}
            for i = 1, table.getn(src) do
                local r = src[i]
                local hero = SplitHeroSpell(r.name)
                local rawDmg = tonumber(r.dmg) or 0
                local rawDps = tonumber(r.dps) or 0
                local dmg, dps = rawDmg, rawDps
                if winSec > 0 then
                    local rowId = tostring(r.name or "?") .. "|" .. tostring(r.spell or 0)
                    local delta, el = GetWindowDelta(gKey, rowId, rawDmg, winSec)
                    dmg = delta
                    dps = delta / el
                end
                if dmg > 0 then
                    grandTotal = grandTotal + dmg
                    grandDps = grandDps + dps
                    local entry = byHero[hero]
                    if not entry then
                        local tok = ResolveClassToken(r.class, hero)
                        local col = (tok and CLASS_RGB[tok]) or { 0.45, 0.72, 0.95 }
                        entry = {
                            name = hero,
                            heroName = hero,
                            dmg = 0,
                            dps = 0,
                            share = 0,
                            icon = "Interface\\Icons\\INV_BannerPVP_02",
                            color = col,
                        }
                        byHero[hero] = entry
                        table.insert(heroList, entry)
                    end
                    entry.dmg = entry.dmg + dmg
                    entry.dps = entry.dps + dps
                end
            end
            out = heroList
        end
    end

    table.sort(out, function(a, b) return a.dmg > b.dmg end)
    for i = 1, table.getn(out) do
        out[i].share = (grandTotal > 0) and ((out[i].dmg / grandTotal) * 100) or 0
    end
    return out, grandTotal, grandDps
end

function SilveryxdUI:GetHeroDamageBreakdown(heroName, maxRows, metricOverride, winOverride)
    if not heroName or heroName == "" then return nil, 0, 0 end
    local m = metricOverride or "damage"
    local winSec = tonumber(winOverride) or 0
    local gKey = "g" .. m
    local src = meterData[gKey] or {}
    local rows, totDmg, totDps = {}, 0, 0
    for i = 1, table.getn(src) do
        local r = src[i]
        local hero, spell = SplitHeroSpell(r.name)
        if hero == heroName then
            local rawDmg = tonumber(r.dmg) or 0
            local rawDps = tonumber(r.dps) or 0
            local dmg, dps = rawDmg, rawDps
            if winSec > 0 then
                local rowId = tostring(r.name or "?") .. "|" .. tostring(r.spell or 0)
                local delta, el = GetWindowDelta(gKey, rowId, rawDmg, winSec)
                dmg = delta
                dps = delta / el
            end
            if dmg > 0 then
                totDmg = totDmg + dmg
                totDps = totDps + dps
                table.insert(rows, {
                    name = tostring(spell or r.name or "?"),
                    dmg = dmg,
                    dps = dps,
                    share = 0,
                })
            end
        end
    end
    if table.getn(rows) == 0 then return nil, 0, 0 end
    table.sort(rows, function(a, b) return a.dmg > b.dmg end)
    local out = {}
    local limit = math.min(maxRows or 6, table.getn(rows))
    for i = 1, limit do
        rows[i].share = (totDmg > 0) and ((rows[i].dmg / totDmg) * 100) or 0
        table.insert(out, rows[i])
    end
    return out, totDmg, totDps
end

local MAX_BARS = 8

local function CreateMeterWindow(winIdx)
    local panelId = (winIdx == 1) and "meter" or ("meter" .. winIdx)
    local panelTitle = (winIdx == 1) and "Damage Meter" or ("Damage Meter #" .. winIdx)

    local f = SilveryxdUI:CreatePanel(panelId, panelTitle, 255, 225, {
        shown = (winIdx == 1), scale = 1.0, snapTo = nil, point = "CENTER", relPoint = "CENTER", x = -300, y = -225
    })
    f.winIdx = winIdx
    f.panelId = panelId
    f.scroll = 0

    if winIdx > 1 then
        f:HookScript("OnDragStart", function(self)
            if SilveryxdUIDB.locked then return end
            EnsureMeterDB()
            if SilveryxdUIDB.meters[winIdx] then
                SilveryxdUIDB.meters[winIdx].snapLeft = false
            end
        end)
    end

    local rightAnchor, relEdge, xPad = f, "TOPRIGHT", -8
    if winIdx > 1 then
        local closeBtn = SilveryxdUI:CreateButton(f, 18, 16, "x")
        closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -6)
        closeBtn:SetScript("OnClick", function()
            EnsureMeterDB()
            SilveryxdUIDB.meters[winIdx].active = false
            SilveryxdUIDB.panels[panelId].shown = false
            f:Hide()
            SilveryxdUI:RefreshAllLayouts()
            SilveryxdUI:RefreshDamageMeter()
            if SilveryxdUI.UpdateConfigWindow then SilveryxdUI:UpdateConfigWindow() end
        end)
        rightAnchor, relEdge, xPad = closeBtn, "TOPLEFT", -2
    end

    local addWinBtn = SilveryxdUI:CreateButton(f, 18, 16, "+")
    addWinBtn:SetPoint("TOPRIGHT", rightAnchor, relEdge, xPad, 0)
    addWinBtn:SetScript("OnClick", function() SilveryxdUI:OpenNewDamageMeter() end)
    addWinBtn:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Open New Meter Window (Snaps Left)")
        GameTooltip:Show()
    end)
    addWinBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)

    local modeBtn = SilveryxdUI:CreateButton(f, 38, 16, "Dmg")
    modeBtn:SetPoint("RIGHT", addWinBtn, "LEFT", -2, 0)
    modeBtn:SetScript("OnClick", function()
        EnsureMeterDB()
        local cfg = SilveryxdUIDB.meters[winIdx]
        if cfg.metric == "damage" then cfg.metric = "boss"
        elseif cfg.metric == "boss" then cfg.metric = "heal"
        else cfg.metric = "damage" end
        f.scroll = 0
        SilveryxdUI:RefreshDamageMeter()
    end)

    local scopeBtn = SilveryxdUI:CreateButton(f, 40, 16, "Solo")
    scopeBtn:SetPoint("RIGHT", modeBtn, "LEFT", -2, 0)
    scopeBtn:SetScript("OnClick", function()
        EnsureMeterDB()
        local cfg = SilveryxdUIDB.meters[winIdx]
        if cfg.inspectHero then
            cfg.inspectHero = nil
        else
            cfg.scope = (cfg.scope == "solo") and "party" or "solo"
        end
        f.scroll = 0
        SilveryxdUI:RefreshDamageMeter()
    end)

    local winBtn = SilveryxdUI:CreateButton(f, 32, 16, "All")
    winBtn:SetPoint("RIGHT", scopeBtn, "LEFT", -2, 0)
    winBtn:SetScript("OnClick", function()
        EnsureMeterDB()
        local cfg = SilveryxdUIDB.meters[winIdx]
        local order = { 0, 30, 15, 60 }
        local cur = tonumber(cfg.window) or 0
        local nxt = 0
        for i = 1, 4 do
            if order[i] == cur then nxt = order[i < 4 and (i + 1) or 1]; break end
        end
        cfg.window = nxt
        f.scroll = 0
        SilveryxdUI:RefreshDamageMeter()
    end)
    winBtn:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Time Window: All / 30s / 15s / 60s")
        GameTooltip:Show()
    end)
    winBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)

    local totalHeader = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    totalHeader:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -25)
    totalHeader:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -25)
    totalHeader:SetJustifyH("LEFT")
    totalHeader:SetTextColor(0.85, 0.88, 0.95)
    totalHeader:SetText("Total: 0  (0/s)")

    f.modeBtn = modeBtn; f.scopeBtn = scopeBtn; f.winBtn = winBtn; f.totalHeader = totalHeader
    f.bars = {}
    for i = 1, MAX_BARS do
        local row = CreateFrame("Button", nil, f)
        row:SetHeight(19)
        row:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -42 - (i - 1) * 21)
        row:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -42 - (i - 1) * 21)

        local bg = row:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(row)
        bg:SetTexture(0.08, 0.08, 0.11, 0.75)

        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetWidth(17); icon:SetHeight(17)
        icon:SetPoint("LEFT", row, "LEFT", 1, 0)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        local sb = CreateFrame("StatusBar", nil, row)
        sb:SetPoint("TOPLEFT", icon, "TOPRIGHT", 2, 0)
        sb:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -1, 0)
        sb:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
        sb:SetMinMaxValues(0, 1000)
        sb:SetValue(0)

        local rankName = sb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        rankName:SetPoint("LEFT", sb, "LEFT", 4, 0)
        rankName:SetPoint("RIGHT", sb, "RIGHT", -92, 0)
        rankName:SetJustifyH("LEFT")
        rankName:SetShadowOffset(1, -1)

        local valText = sb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        valText:SetPoint("RIGHT", sb, "RIGHT", -4, 0)
        valText:SetJustifyH("RIGHT")
        valText:SetShadowOffset(1, -1)

        row:SetScript("OnClick", function(self)
            EnsureMeterDB()
            local cfg = SilveryxdUIDB.meters[winIdx]
            if self.data and self.data.heroName and cfg.scope == "party" and not cfg.inspectHero then
                cfg.inspectHero = self.data.heroName
                f.scroll = 0
                SilveryxdUI:RefreshDamageMeter()
            elseif cfg.inspectHero then
                cfg.inspectHero = nil
                f.scroll = 0
                SilveryxdUI:RefreshDamageMeter()
            end
        end)

        row:SetScript("OnEnter", function(self)
            if not self.data then return end
            local d = self.data
            EnsureMeterDB()
            local cfg = SilveryxdUIDB.meters[winIdx] or {}
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(d.name, 1, 0.82, 0)
            GameTooltip:AddLine("Amount: " .. SilveryxdUI:FormatSpacedInt(d.dmg), 1, 1, 1)
            GameTooltip:AddLine("Rate: " .. FormatCompact(d.dps) .. "/s", 0.7, 0.9, 1.0)
            GameTooltip:AddLine(string.format("Share: %.1f%%", d.share), 0.8, 0.8, 0.8)

            if d.heroName and cfg.scope == "party" and not cfg.inspectHero then
                local bdRows = SilveryxdUI:GetHeroDamageBreakdown(d.heroName, 8, cfg.metric, cfg.window)
                if bdRows and table.getn(bdRows) > 0 then
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddLine("Skills Breakdown:", 1, 0.82, 0)
                    for idx = 1, table.getn(bdRows) do
                        local sk = bdRows[idx]
                        GameTooltip:AddDoubleLine(
                            string.format("%d. %s", idx, sk.name),
                            string.format("%s (%.0f%%)", FormatCompact(sk.dmg), sk.share),
                            0.92, 0.92, 0.96, 0.75, 0.95, 0.75
                        )
                    end
                    GameTooltip:AddLine("Left-Click to expand", 0.35, 1.0, 0.45)
                end
            end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)

        row.icon = icon; row.sb = sb; row.rankName = rankName; row.valText = valText
        row:Hide()
        f.bars[i] = row
    end

    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(self, delta)
        self.scroll = math.max(0, self.scroll - delta)
        SilveryxdUI:RefreshDamageMeter()
    end)

    return f
end

for i = 1, MAX_WINDOWS do
    meterWindows[i] = CreateMeterWindow(i)
end

local origMeterApplyLayout = SilveryxdUI.ApplyPanelLayout
SilveryxdUI.ApplyPanelLayout = function(self, id)
    origMeterApplyLayout(self, id)
    local _, _, numStr = string.find(tostring(id or ""), "^meter(%d+)$")
    local idx = tonumber(numStr)
    if idx and idx >= 2 and idx <= MAX_WINDOWS then
        local f = meterWindows[idx]
        local mCfg = SilveryxdUIDB and SilveryxdUIDB.meters and SilveryxdUIDB.meters[idx]
        local pCfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels[id]
        if f and f:IsShown() and not f.isDragging and mCfg and mCfg.snapLeft ~= false and not (pCfg and pCfg.snapTo) then
            local anchorWin = meterWindows[1]
            for prev = idx - 1, 1, -1 do
                if meterWindows[prev] and meterWindows[prev]:IsShown() then
                    anchorWin = meterWindows[prev]
                    break
                end
            end
            if anchorWin and anchorWin:IsShown() then
                f:SetScale(anchorWin:GetScale())
                f:SetWidth(anchorWin:GetWidth())
                f:SetHeight(anchorWin:GetHeight())
                f:ClearAllPoints()
                f:SetPoint("TOPRIGHT", anchorWin, "TOPLEFT", 2, 0)
            end
        end
    end
end

function SilveryxdUI:OpenNewDamageMeter()
    EnsureMeterDB()
    for i = 2, MAX_WINDOWS do
        local mCfg = SilveryxdUIDB.meters[i]
        if not mCfg or not mCfg.active then
            local basePanel = SilveryxdUIDB.panels and SilveryxdUIDB.panels.meter
            local baseScale = (basePanel and basePanel.scale) or 1.0
            SilveryxdUIDB.meters[i] = {
                active = true,
                snapLeft = true,
                metric = "damage",
                scope  = "solo",
                window = 30,
            }
            local pId = "meter" .. i
            if SilveryxdUIDB.panels and SilveryxdUIDB.panels[pId] then
                SilveryxdUIDB.panels[pId].shown = true
                SilveryxdUIDB.panels[pId].snapTo = nil
                SilveryxdUIDB.panels[pId].scale = baseScale
            end
            self:RefreshAllLayouts()
            self:RefreshDamageMeter()
            if self.UpdateConfigWindow then self:UpdateConfigWindow() end
            self:Print("Opened Damage Meter #" .. i)
            return
        end
    end
    self:Print("Maximum of " .. MAX_WINDOWS .. " meter windows already open.")
end

local function RefreshSingleWindow(f)
    EnsureMeterDB()
    local idx = f.winIdx
    local cfg = SilveryxdUIDB.meters[idx]
    local pCfg = SilveryxdUIDB.panels and SilveryxdUIDB.panels[f.panelId]

    if idx > 1 and (not cfg or not cfg.active) then
        if pCfg then pCfg.shown = false end
        f:Hide()
        return
    end
    if pCfg and pCfg.shown == false then
        f:Hide()
        return
    end

    cfg = cfg or { active = true, metric = "damage", scope = "solo", window = 0 }
    local metricLabels = { damage = "Dmg", boss = "Boss", heal = "Heal" }
    local shortTitles  = { damage = "Dmg", boss = "Boss", heal = "Heal" }
    local winSec = tonumber(cfg.window) or 0

    f.modeBtn:SetText(metricLabels[cfg.metric] or "Dmg")
    f.winBtn:SetText(winSec > 0 and (winSec .. "s") or "All")

    if cfg.inspectHero then
        f.scopeBtn:SetText("Back")
        f.title:SetText(cfg.inspectHero)
    else
        f.scopeBtn:SetText(cfg.scope == "party" and "Party" or "Solo")
        local suffix = (winSec > 0) and (" (" .. winSec .. "s)") or ""
        f.title:SetText((shortTitles[cfg.metric] or "Dmg") .. suffix)
    end

    local rows, grandTotal, grandDps = BuildRowsForConfig(cfg)
    local totalRows = table.getn(rows)
    f.totalHeader:SetText(string.format("%s  (%s/s)", FormatCompact(grandTotal), FormatCompact(grandDps)))

    local maxScroll = math.max(0, totalRows - MAX_BARS)
    if f.scroll > maxScroll then f.scroll = maxScroll end

    local topVal = (rows[1] and rows[1].dmg > 0) and rows[1].dmg or 1
    for i = 1, MAX_BARS do
        local rIdx = f.scroll + i
        local d = rows[rIdx]
        local bar = f.bars[i]
        if d then
            bar.data = d
            bar.icon:SetTexture(d.icon)
            bar.sb:SetStatusBarColor(d.color[1], d.color[2], d.color[3], 0.90)
            bar.sb:SetMinMaxValues(0, 1000)
            bar.sb:SetValue(math.max(0, math.min(1000, math.floor((d.dmg / topVal) * 1000 + 0.5))))
            bar.rankName:SetText(string.format("%d. %s", rIdx, d.name))
            bar.valText:SetText(string.format("%s (%.0f%%)", FormatCompact(d.dmg), d.share))
            bar:Show()
        else
            bar.data = nil
            bar:Hide()
        end
    end
end

function SilveryxdUI:RefreshDamageMeter()
    for i = 1, MAX_WINDOWS do
        RefreshSingleWindow(meterWindows[i])
    end
end

local PREFIX_MAP = {
    AZSMETER     = { key = "damage",  group = false },
    AZSBOSSDMG   = { key = "boss",    group = false },
    AZSHEAL      = { key = "heal",    group = false },
    AZSGROUP     = { key = "gdamage", group = true  },
    AZSGROUPBOSS = { key = "gboss",   group = true  },
    AZSGROUPHEAL = { key = "gheal",   group = true  },
}

local evFrame = CreateFrame("Frame")
evFrame:RegisterEvent("ADDON_LOADED")
evFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
evFrame:SetScript("OnEvent", function(self, event, arg1)
    if (event == "ADDON_LOADED" and arg1 == "SilveryxdUI") or event == "PLAYER_ENTERING_WORLD" then
        EnsureMeterDB()
        if event == "ADDON_LOADED" then
            for i = 2, MAX_WINDOWS do
                local mCfg = SilveryxdUIDB.meters[i]
                local pCfg = SilveryxdUIDB.panels and SilveryxdUIDB.panels["meter" .. i]
                if pCfg then
                    pCfg.shown = (mCfg and mCfg.active) and true or false
                end
            end
            if type(AZS) == "table" and type(AZS.On) == "function" and type(AZS_List) == "function" then
                for prefix, info in pairs(PREFIX_MAP) do
                    local p = prefix
                    local k = info.key
                    local fields = info.group and GROUP_FIELDS or SOLO_FIELDS
                    AZS.On(p, function(raw)
                        local parsed = AZS_List(raw or "", fields)
                        if parsed and table.getn(parsed) > 0 then
                            ApplyOverflowToParsed(k, parsed)
                            meterData[k] = parsed
                            RecordHistory(k, parsed)
                            SilveryxdUI:RefreshDamageMeter()
                        end
                    end)
                end
                local resetEvents = { "AZSRUN", "AZSZONE", "AZSSTART" }
                for i = 1, table.getn(resetEvents) do
                    AZS.On(resetEvents[i], function(raw)
                        local newSig = nil
                        if type(AZS_Fields) == "function" then
                            local flds = AZS_Fields(raw)
                            if flds and (flds.id or flds.run or flds.zone) then
                                newSig = tostring(flds.id or flds.run or flds.zone)
                            end
                        end
                        if newSig and newSig ~= "" then
                            if meterRunId and meterRunId ~= newSig then
                                ResetAllMeterData(newSig)
                                SilveryxdUI:RefreshDamageMeter()
                            else
                                meterRunId = newSig
                                if SilveryxdUIDB and SilveryxdUIDB.meterCache then
                                    SilveryxdUIDB.meterCache.runId = newSig
                                end
                            end
                        end
                    end)
                end
            end
            SilveryxdUI:RefreshAllLayouts()
        end
        SilveryxdUI:RefreshDamageMeter()
    end
end)

local tick = 0
evFrame:SetScript("OnUpdate", function(self, elapsed)
    tick = tick + (elapsed or 0.03)
    if tick < 0.25 then return end
    tick = 0
    for k, list in pairs(meterData) do
        if list and table.getn(list) > 0 then
            RecordHistory(k, list)
        end
    end
    SilveryxdUI:RefreshDamageMeter()
end)



