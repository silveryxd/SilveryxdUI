-- Addon Name: SilveryxdUI
-- File: DamageMeter.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.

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

-- Crisp TrueType font + dark drop shadow for all meter text (Segoe UI Semibold).
-- No "OUTLINE" flag (3.3.5a's outline bakes small text jagged); the shadow is applied at runtime instead.
local METER_FONT = "Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf"
local function ApplyMeterFont(fs, size)
    if not fs then return end
    fs:SetFont(METER_FONT, size or 11, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
end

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
-- Sticky calibration state (set by /sui bandcal, cleared by /sui bandcal off):
-- { l = leftInset, t = topInset, r = rightInset }. While non-nil, EVERY
-- apply pass (ApplyMeterLook) re-asserts the red/green calibration look —
-- Core.lua:ApplyPanelLayout stomps the backdrop color of all panels on
-- every layout pass, so a one-shot calib apply just "blinks quick"
-- (user-reported 2026-12-17).
local bandCalibState = nil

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

-- GLOBAL BASELINE (2026-12-17, Reset All fix): the server RE-SENDS cumulative
-- run totals on every meter event (meterData[k] = parsed is a plain
-- overwrite), so wiping the store — the old "Reset All" — just gets
-- re-filled with the same numbers within a second (user-reported: window
-- emptied for 1-2s, then the same totals came back). Correct mid-run reset
-- = snapshot the current cumulative values per row and subtract them in
-- the display (the same mechanic the per-window Reset button uses via
-- cfg.base). The store itself stays intact.
local globalBase = {}

-- RESET-TIME KNOT SEED (2026-12-17): when a Reset clears the knot history,
-- the fresh knots must be seeded with the server's cumulative value AT RESET
-- TIME, not 0. A v=0 seed makes GetWindowDelta's "whole history inside the
-- window" branch return the RAW cumulative (current - 0) for the first
-- window after a mid-run reset — the "reset doesn't work in time-window
-- mode" bug. knotSeed[key][id] = cumulative at the last reset for that
-- bucket/row (incl. the "__TOTAL__" entry PushKnot seeds).
local knotSeed = {}

-- The baseline MUST survive /reload: the cumulative totals live in
-- SilveryxdUIDB.meterCache (saved vars, restored on load), so a
-- module-local baseline would vanish and the "reset" totals would come
-- back after a reload (user-reported 2026-12-17: reset, reload, old
-- numbers back). Bind the local table to the saved-vars table.
local function EnsureGlobalBaseTable()
    local mc = (type(SilveryxdUIDB) == "table") and SilveryxdUIDB.meterCache or nil
    if type(mc) == "table" then
        if type(mc.gbase) == "table" then
            globalBase = mc.gbase
        else
            mc.gbase = globalBase
        end
    end
end

-- The knot seed must survive /reload too: the knot HISTORY is module-local
-- (gone after a reload), so the next RecordHistory re-seeds fresh knots —
-- without a persisted seed they'd get v=0 and the 15/30/60s views would
-- show the full cumulative for the first window after "reset, then reload".
local function EnsureKnotSeedTable()
    local mc = (type(SilveryxdUIDB) == "table") and SilveryxdUIDB.meterCache or nil
    if type(mc) == "table" then
        if type(mc.kseed) == "table" then
            knotSeed = mc.kseed
        else
            mc.kseed = knotSeed
        end
    end
end

local function SetGlobalBaseFromCurrent()
    EnsureGlobalBaseTable()
    EnsureKnotSeedTable()
    for k in pairs(globalBase) do
        globalBase[k] = nil
    end
    local keys = { "damage", "boss", "heal", "gdamage", "gboss", "gheal" }
    for i = 1, 6 do
        local k = keys[i]
        local list = meterData[k]
        if list and table.getn(list) > 0 then
            local snap = {}
            for j = 1, table.getn(list) do
                local r = list[j]
                local rowId = tostring(r.name or "?") .. "|" .. tostring(r.spell or 0)
                local v = tonumber(r.dmg) or 0
                if v > (tonumber(snap[rowId]) or 0) then
                    snap[rowId] = v
                end
            end
            -- "__TOTAL__" feeds the knotSeed for PushKnot's __TOTAL__ row.
            local tot = 0
            for _, v in pairs(snap) do
                tot = tot + (tonumber(v) or 0)
            end
            snap["__TOTAL__"] = tot
            globalBase[k] = snap
            knotSeed[k] = snap
        else
            globalBase[k] = nil
            knotSeed[k] = nil
        end
        historyStore[k] = {}
        historyStart[k] = nil
    end
end

local function ClearGlobalBase()
    EnsureGlobalBaseTable()
    EnsureKnotSeedTable()
    for k in pairs(globalBase) do
        globalBase[k] = nil
    end
    -- Drop knot seeds too: a stale (larger) seed would clamp the next
    -- run's 15/30/60s views to 0 forever, same failure mode as the baseline.
    for k in pairs(knotSeed) do
        knotSeed[k] = nil
    end
end

-- STALE-BASELINE INVALIDATION (2026-12-17): if the server's cumulative
-- for a row drops below half of a saved baseline value, the counter
-- restarted (a new run that never sent AZSRUN/AZSZONE/AZSSTART, or a
-- server-side reset) — the old baseline would then clamp the display to
-- 0 forever (max(0, small - big)). Drop the stale entries from the
-- global baseline and every per-window baseline. Mirrors the proven
-- 0.5x detection RecordHistory already uses for knot history.
local function InvalidateStaleBaselines(key, list)
    if type(list) ~= "table" then return end
    local function curValFor(rowId)
        for j = 1, table.getn(list) do
            local r = list[j]
            if (tostring(r.name or "?") .. "|" .. tostring(r.spell or 0)) == rowId then
                return tonumber(r.dmg) or 0
            end
        end
        return nil
    end
    local function DropStale(snap)
        if type(snap) ~= "table" then return end
        for rowId in pairs(snap) do
            local cur = curValFor(rowId)
            if cur ~= nil and cur < (tonumber(snap[rowId]) or 0) * 0.5 then
                snap[rowId] = nil
            end
        end
    end
    EnsureGlobalBaseTable()
    EnsureKnotSeedTable()
    DropStale(globalBase[key])
    DropStale(knotSeed[key])
    local meters = SilveryxdUIDB and SilveryxdUIDB.meters
    if type(meters) == "table" then
        for i = 1, MAX_WINDOWS do
            local m = meters[i]
            if m and m.base then DropStale(m.base[key]) end
        end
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
            -- Seed with the reset-time cumulative (knotSeed), not 0: after a
            -- mid-run Reset the server counter does NOT restart, so a 0 seed
            -- would make the 15/30/60s views show the full cumulative for the
            -- first window after the click (see knotSeed declaration).
            local seedV = 0
            if knotSeed[key] then seedV = tonumber(knotSeed[key][id]) or 0 end
            table.insert(knots, { t = math.max(historyStart[key], now - 1), v = seedV })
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
        -- The whole history is inside the window: delta = current minus
        -- the value when history started. Returning the RAW currentVal
        -- here is what made time-window (15/30/60s) views show the FULL
        -- cumulative for the first winSec seconds after a Reset click —
        -- the server counter did NOT restart, only our knot history did
        -- (user-reported 2026-12-17: reset button "doesn't work").
        local startVal = (knots[1] and tonumber(knots[1].v)) or 0
        return math.max(0, currentVal - startVal), elapsed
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

local function BuildRowsForConfig(cfg, baseAll)
    local metric = cfg.metric or "damage"
    local winSec = tonumber(cfg.window) or 0
    local out = {}
    local grandTotal, grandDps = 0, 0

    if cfg.scope == "solo" then
        local src = meterData[metric] or {}
        local base = (winSec == 0) and ((baseAll and baseAll[metric]) or (globalBase and globalBase[metric])) or nil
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
            elseif base then
                local rowId = tostring(r.name or "?") .. "|" .. tostring(r.spell or 0)
                dmg = math.max(0, rawDmg - (tonumber(base[rowId]) or 0))
                dps = (dmg > 0) and rawDps or 0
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
        local base = (winSec == 0) and ((baseAll and baseAll[gKey]) or (globalBase and globalBase[gKey])) or nil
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
                    elseif base then
                        local rowId = tostring(r.name or "?") .. "|" .. tostring(r.spell or 0)
                        dmg = math.max(0, rawDmg - (tonumber(base[rowId]) or 0))
                        dps = (dmg > 0) and rawDps or 0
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
                elseif base then
                    local rowId = tostring(r.name or "?") .. "|" .. tostring(r.spell or 0)
                    dmg = math.max(0, rawDmg - (tonumber(base[rowId]) or 0))
                    dps = (dmg > 0) and rawDps or 0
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

    -- Slightly darker band across the header (title + button row + total line).
    -- These anchors are START VALUES only — AlignHeaderBand (below, called
    -- from ApplyMeterLook on every apply pass) re-measures the panel's live
    -- backdrop background rectangle and re-anchors the band to its exact
    -- left/top/right lines. Do not "fix" the numbers here; the measured
    -- values win (2026-12-17: every hardcoded variant was user-rejected).
    local headerBg = f:CreateTexture(nil, "BACKGROUND")
    -- Calibrated band geometry (2026-12-17, /sui bandcal user-verified:
    -- L=3 T=-3 R=3): 3px inward left/right, TOP pokes 3px ABOVE the
    -- window edge (negative T), bottom fixed at -40.
    headerBg:SetPoint("TOPLEFT", f, "TOPLEFT", 3, -3)
    headerBg:SetPoint("TOPRIGHT", f, "TOPRIGHT", -3, -3)
    headerBg:SetPoint("BOTTOM", f, "TOP", 0, -40)
    headerBg:SetColorTexture(0, 0, 0, 0.40)
    f.headerBg = headerBg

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

    -- Windows 2+ hang their row off the close button (which sits at y=-6),
    -- so window 1 must use the same -6 offset or the row pokes above the
    -- panel's top border.
    local yPad = (winIdx == 1) and -6 or 0
    local addWinBtn = SilveryxdUI:CreateButton(f, 18, 16, "+")
    addWinBtn:SetPoint("TOPRIGHT", rightAnchor, relEdge, xPad, yPad)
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
    ApplyMeterFont(totalHeader)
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
        ApplyMeterFont(rankName)

        local valText = sb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        valText:SetPoint("RIGHT", sb, "RIGHT", -4, 0)
        valText:SetJustifyH("RIGHT")
        ApplyMeterFont(valText)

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

    local rightEdge = -20
    if winIdx == 1 then
        local resetAllBtn = SilveryxdUI:CreateButton(f, 46, 14, "Reset All")
        resetAllBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -20, 2)
        resetAllBtn:SetScript("OnClick", function()
            -- pcall: chat is dead in this client, so an uncaught error
            -- inside the handler would be invisible. Surface it on the
            -- window instead.
            local ok, err = pcall(SilveryxdUI.ResetAllMeterWindows, SilveryxdUI)
            local f = meterWindows[1]
            if not ok and f and f.totalHeader then
                f.totalHeader:SetText("RESET ERROR: " .. tostring(err))
            end
        end)
        resetAllBtn:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("Reset All Meter Windows")
            GameTooltip:AddLine("Clears damage/boss/heal data for every open meter window.", 0.8, 0.8, 0.8)
            GameTooltip:Show()
        end)
        resetAllBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)
        rightEdge = -20 - 46 - 2
    end

    local resetBtn = SilveryxdUI:CreateButton(f, 34, 14, "Reset")
    resetBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", rightEdge, 2)
    resetBtn:SetScript("OnClick", function()
        -- pcall: see Reset All above — surface handler errors on the
        -- window (chat prints are invisible in this client).
        local ok, err = pcall(SilveryxdUI.ResetMeterWindow, SilveryxdUI, winIdx)
        local f = meterWindows[winIdx]
        if not ok and f and f.totalHeader then
            f.totalHeader:SetText("RESET ERROR: " .. tostring(err))
        end
    end)
    resetBtn:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Reset This Window")
        GameTooltip:AddLine("Resets this window's current metric to 0 without touching the others.", 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    resetBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)

    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(self, delta)
        self.scroll = math.max(0, self.scroll - delta)
        SilveryxdUI:RefreshDamageMeter()
    end)

    return f
end

local function ClearAllMeterBases()
    for i = 1, MAX_WINDOWS do
        local c = SilveryxdUIDB and SilveryxdUIDB.meters and SilveryxdUIDB.meters[i]
        if c then c.base = nil end
    end
end

-- Per-window reset: the data store is shared, so instead of wiping data we
-- snapshot the current cumulative value of every row for this window's
-- metric and display `current - baseline` from then on.
function SilveryxdUI:ResetMeterWindow(winIdx)
    EnsureMeterDB()
    EnsureKnotSeedTable()
    local cfg = SilveryxdUIDB.meters[winIdx]
    local metric = cfg.metric or "damage"
    local base = cfg.base or {}
    local keys = { metric, "g" .. metric }
    for i = 1, table.getn(keys) do
        -- BOTH buckets must exist: the old `base[metric] = {}` only
        -- initialized the solo bucket, so when the group store had rows
        -- `rows[rowId]` below crashed on nil — the whole click handler
        -- died silently (chat is dead in this client) and the reset did
        -- nothing (user-reported 2026-12-17).
        base[keys[i]] = {}
        local k = keys[i]
        local rows = base[k]
        local src = meterData[k] or {}
        for j = 1, table.getn(src) do
            local r = src[j]
            local rowId = tostring(r.name or "?") .. "|" .. tostring(r.spell or 0)
            local v = tonumber(r.dmg) or 0
            if v > (tonumber(rows[rowId]) or 0) then
                rows[rowId] = v
            end
        end
        -- Knot seed for this bucket: the snapshot IS the reset-time
        -- cumulative per row; add the __TOTAL__ entry PushKnot needs.
        local tot = 0
        for _, v in pairs(rows) do
            tot = tot + (tonumber(v) or 0)
        end
        rows["__TOTAL__"] = tot
        knotSeed[k] = rows
    end
    cfg.base = base
    -- Restart the time-window (15s/30s/60s) history for this metric too, so
    -- a window in time-window mode visibly resets as well.
    for i = 1, table.getn(keys) do
        local k = keys[i]
        historyStore[k] = {}
        historyStart[k] = nil
    end
    if meterWindows[winIdx] then
        meterWindows[winIdx].scroll = 0
        meterWindows[winIdx].resetFlashUntil = GetTime() + 2
    end
    self:RefreshDamageMeter()
    self:Print("Damage Meter reset (" .. metric .. ").")
end

function SilveryxdUI:ResetAllMeterWindows()
    -- Baseline reset, NOT a store wipe: the server re-sends cumulative run
    -- totals on the next meter event, so a wiped store just re-fills with
    -- the same numbers within a second (the old behavior, user-reported).
    -- Snapshot current values as the global baseline and clear the
    -- per-window baselines so every window resets from this moment.
    EnsureMeterDB()
    SetGlobalBaseFromCurrent()
    ClearAllMeterBases()
    for i = 1, MAX_WINDOWS do
        if meterWindows[i] then
            meterWindows[i].scroll = 0
            meterWindows[i].resetFlashUntil = GetTime() + 2
        end
    end
    self:RefreshDamageMeter()
    self:Print("All damage meter windows reset.")
end

for i = 1, MAX_WINDOWS do
    meterWindows[i] = CreateMeterWindow(i)
end

-- Border toggle (/sui -> Damage Meter -> "Window Border") + opacity
-- sliders. Applied per window below, and re-applied on every layout pass
-- (see the ApplyPanelLayout hook) so nothing can stomp the state back.
-- Row backgrounds (the spell rows) intentionally keep their own fixed alpha.
local METER_BORDER_BD = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 }
}
local METER_NO_BORDER_BD = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    tile = true, tileSize = 16, insets = { left = 3, right = 3, top = 3, bottom = 3 }
}
-- Align the header band's left/top/right edges to the panel's ACTUAL
-- background rectangle (the "Panel Op" area) instead of guessing the
-- backdrop insets. This client's rendered insets can't be inferred from
-- the SetBackdrop table — 2026-12-17 iteration history: full-width 0,0
-- bled, a 3px inset bled the other way, and even a fixed +3 top was off.
-- So: read the live background texture's anchors (BackdropTemplate names
-- it <frame>Background / keeps it in f.backgroundTexture) and copy the
-- left/top/right offsets verbatim onto the band. Bottom stays -40.
local headerBandDiagPrinted = false
local function BandDebugLabel(f, text)
    -- On-window diagnostic (2026-12-17): chat Print may be invisible/filtered
    -- in this client, so the measurement is also shown as a small label
    -- under the header band. Remove once the band is confirmed aligned.
    if not f or not f.headerBg then return end
    if not f.bandDebug then
        f.bandDebug = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        f.bandDebug:SetPoint("BOTTOMLEFT", f.headerBg, "BOTTOMLEFT", 4, -14)
        f.bandDebug:SetTextColor(1, 0.85, 0)
        ApplyMeterFont(f.bandDebug)
    end
    f.bandDebug:SetText(text)
end
local function AlignHeaderBand(f)
    if not f or not f.headerBg then return end
    local bg = f.backgroundTexture
    if (not bg or not bg.GetTexture) then
        bg = f.bgTexture or f.background or f.backdropTexture
        if (not bg or not bg.GetTexture) then bg = nil end
    end
    if (not bg or not bg.GetTexture) then
        local n = f:GetName()
        local g = getglobal(n .. "Background") or getglobal(n .. "Backdrop")
        if g and g.GetTexture then bg = g end
    end
    if not bg then
        -- CALIBRATED DEFAULT (2026-12-17, user-verified via /sui bandcal
        -- at L=3 T=-3 R=3 — red band sitting exactly on the green body
        -- edges): 3px inward left/right, top pokes 3px above the window
        -- edge (negative T), bottom fixed at -40.
        -- This client does NOT expose the backdrop texture (all probes
        -- nil), so this fallback is the path that runs here — re-asserted
        -- on every apply pass, same as the sticky calibration.
        f.headerBg:SetPoint("TOPLEFT", f, "TOPLEFT", 3, -3)
        f.headerBg:SetPoint("TOPRIGHT", f, "TOPRIGHT", -3, -3)
        f.headerBg:SetPoint("BOTTOM", f, "TOP", 0, -40)
        if f.bandDebug then f.bandDebug:SetText("") end
        return
    end
    local left, top, right = nil, nil, nil
    local ok, n = pcall(function() return bg:GetNumPoints() end)
    if ok and n and n > 0 then
        for i = 1, n do
            local p, rel, _, x, y = bg:GetPoint(i)
            if rel == f then
                if p == "TOPLEFT" then
                    left = x; top = y
                elseif p == "BOTTOMLEFT" and left == nil then
                    left = x
                elseif p == "TOPRIGHT" then
                    right = x
                    if top == nil then top = y end
                elseif p == "BOTTOMRIGHT" and right == nil then
                    right = x
                end
            end
        end
    end
    left = left or 0
    top = top or 3
    right = right or 0
    f.headerBg:SetPoint("TOPLEFT", f, "TOPLEFT", left, top)
    f.headerBg:SetPoint("TOPRIGHT", f, "TOPRIGHT", right, top)
    f.headerBg:SetPoint("BOTTOM", f, "TOP", 0, -40)
    BandDebugLabel(f, ("band L=%s T=%s R=%s"):format(tostring(left), tostring(top), tostring(right)))
    if not headerBandDiagPrinted then
        headerBandDiagPrinted = true
        SilveryxdUI:Print(("Header band aligned to panel area: left=%s top=%s right=%s"):format(tostring(left), tostring(top), tostring(right)))
    end
end

-- NOTE: no change-tracking flag here — a shared flag previously caused the
-- backdrop to be applied to window 1 only and skipped for 2-4.
local function ApplyMeterLook(f)
    local wantBorder = (SilveryxdUIDB and SilveryxdUIDB.meterBorder ~= false) or false
    f:SetBackdrop(wantBorder and METER_BORDER_BD or METER_NO_BORDER_BD)
    -- STICKY CALIBRATION (see bandCalibState): while /sui bandcal is on,
    -- every apply pass re-asserts red band / green body — otherwise the
    -- layout-pass stomps (Core.lua:ApplyPanelLayout) revert it within a
    -- blink (user-reported 2026-12-17).
    if bandCalibState and f.headerBg then
        f:SetBackdropColor(0, 1, 0, 1)
        f.headerBg:SetColorTexture(1, 0, 0, 1)
        f.headerBg:SetPoint("TOPLEFT", f, "TOPLEFT", bandCalibState.l, bandCalibState.t)
        f.headerBg:SetPoint("TOPRIGHT", f, "TOPRIGHT", -bandCalibState.r, bandCalibState.t)
        f.headerBg:SetPoint("BOTTOM", f, "TOP", 0, -40)
        BandDebugLabel(f, ("CAL L=%d T=%d R=%d (red=band, green=body)"):format(bandCalibState.l, bandCalibState.t, bandCalibState.r))
        return
    end
    local headerA = (SilveryxdUIDB and tonumber(SilveryxdUIDB.meterHeaderOp)) or 0.40
    local panelA = (SilveryxdUIDB and tonumber(SilveryxdUIDB.meterPanelOp)) or 0.85
    -- Proven calls only: SetBackdropColor (Core.lua uses it on these exact
    -- windows every layout pass) and SetColorTexture with alpha (the very
    -- call that created the visible header band). No SetVertexColor.
    f:SetBackdropColor(0.05, 0.05, 0.08, panelA)
    -- Geometry: align the band to the panel's ACTUAL background rectangle
    -- (measured, see AlignHeaderBand above) so its edges sit on the same
    -- X/Y lines as the "Panel Op" area.
    if pcall(AlignHeaderBand, f) then end
    -- Header band alpha is ABSOLUTE and INDEPENDENT of Panel Op (user
    -- requirement, 2026-12-17 FINAL): Header Op = header region only,
    -- Panel Op = panel body only. The intermediate "relative" model
    -- (headerA * panelA) was wrong — at Header 100% / Panel 0% the
    -- header vanished. Do NOT multiply them.
    if f.headerBg then f.headerBg:SetColorTexture(0, 0, 0, headerA) end
end

function SilveryxdUI:ApplyMeterBorder()
    for i = 1, MAX_WINDOWS do
        if meterWindows[i] then ApplyMeterLook(meterWindows[i]) end
    end
end

function SilveryxdUI:ApplyMeterOpacities()
    for i = 1, MAX_WINDOWS do
        if meterWindows[i] then ApplyMeterLook(meterWindows[i]) end
    end
end

-- CALIBRATION MODE (2026-12-17): this client does NOT expose the panel
-- background texture (f.backgroundTexture / getglobal <frame>Background
-- both nil — confirmed on-window), so the exact geometry of the
-- "Panel Op" area can only be measured visually. /sui bandcal paints the
-- band pure RED and the body pure GREEN (both alpha 1) so a screenshot —
-- or just looking at the window — shows exactly where each edge sits.
-- Optional insets: /sui bandcal <left> <top> <right> in pixels
-- (positive = inward from the window edge) lets us nudge live and land
-- the numbers without another code edit. /sui bandcal off restores the
-- normal look.
function SilveryxdUI:SetBandCalib(on, lIn, tIn, rIn)
    if on then
        bandCalibState = { l = lIn or 0, t = tIn or 0, r = rIn or 0 }
    else
        bandCalibState = nil
    end
    for i = 1, MAX_WINDOWS do
        local f = meterWindows[i]
        if f then
            ApplyMeterLook(f)
            if not bandCalibState and f.bandDebug then f.bandDebug:SetText("") end
        end
    end
end
SilveryxdUI:ApplyMeterOpacities()

local origMeterApplyLayout = SilveryxdUI.ApplyPanelLayout
SilveryxdUI.ApplyPanelLayout = function(self, id)
    origMeterApplyLayout(self, id)
    local pId = tostring(id or "")
    local _, _, numStr = string.find(pId, "^meter(%d+)$")
    local idx = tonumber(numStr)
    -- Re-assert border/opacity after every layout pass (Core.lua resets
    -- the backdrop color of all panels, which would stomp "Panel Op").
    if pId == "meter" then
        if meterWindows[1] then ApplyMeterLook(meterWindows[1]) end
    elseif idx and idx >= 2 and idx <= MAX_WINDOWS then
        if meterWindows[idx] then ApplyMeterLook(meterWindows[idx]) end
    end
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

    -- Keep the frame at least as wide as its base width so the header button
    -- chain (All/Solo/Dmg/+/x) always fits inside the panel border.
    local minW = f.baseWidth or 255
    local curW = f:GetWidth()
    if curW < minW then
        f:SetWidth(minW)
    end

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

    local rows, grandTotal, grandDps = BuildRowsForConfig(cfg, cfg.base or {})
    local totalRows = table.getn(rows)
    -- On-window reset confirmation: chat prints are INVISIBLE in this
    -- client (DEFAULT_CHAT_FRAME is dead), so the window itself is the
    -- only reliable channel for "the click landed" (user can't tell
    -- whether a Reset click did anything otherwise).
    if GetTime() < (f.resetFlashUntil or 0) then
        f.totalHeader:SetText("RESET OK")
    else
        f.totalHeader:SetText(string.format("%s  (%s/s)", FormatCompact(grandTotal), FormatCompact(grandDps)))
    end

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
        EnsureGlobalBaseTable()
        EnsureKnotSeedTable()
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
                            InvalidateStaleBaselines(k, parsed)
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
                                ClearAllMeterBases()
                                ClearGlobalBase()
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



