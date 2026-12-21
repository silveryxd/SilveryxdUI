-- Addon Name: SilveryxdUI
-- File: RunTracker.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.
--
-- Custom Run Tracker: replaces the built-in AZSTrackerFrame — our /sui toggle is
-- the master switch, and while it is ON the game's "Show Run Tracker" setting
-- (CVar azsSettingTracker) is turned OFF through the game's own writer and
-- AZSTrackerFrame is stowed. Reads the exact same live data the built-in reads:
-- AZS_RUN, AZS_ZONE, AZS_SCHEDULE, AZS_HEXES, AZS_KEYS, AZS_GetRunTime,
-- AZS_NextBossProgress.
--
-- Sections, top to bottom: header (level + minibosses + live clock, zone name
-- in gold + difficulty badge, target time), purple boss progress bar
-- ("Boss approaches · X% (m:ss)" — "Boss in m:ss" in endless) with a smooth
-- fill and a subtle glow at the fill's front, the affix/hex/key icon row
-- with crisp borders and countdowns, and the run's objectives (enemies slain +
-- the boss checklist, green when dead, amber while up, muted while to come).
-- Draggable, scalable and snap-able through SilveryxdUI's panel system.

local RT_FONT = "Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf"
-- Crisp TrueType font + dark drop shadow (UI Font Standard: no OUTLINE flag —
-- 3.3.5a's outline bakes small text jagged; the shadow is applied at runtime).
local function ApplyRunFont(fs, size)
    if not fs then return end
    fs:SetFont(RT_FONT, size or 11, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
end

local function L(text)
    if AZS_L then
        local t = AZS_L[text]
        if t then return t end
    end
    return text
end

local WIDTH = 250
local EDGE = 10
local BAR_H = 14
local ICON_BOX = 28
local ICON_STEP = 34
local ROW_H = 18
local MAX_ROWS = 12
local MAX_ICONS = 8

-- Vertical flow, top to bottom — named slots so nothing overlaps:
local Y_ROW1 = -10    -- row 1 top (Level + clock): 10px below the top border
local Y_ROW2 = -28    -- row 2 top (zone + difficulty): 18px below row 1
local Y_TARGET = -44  -- target time line top: 16px below row 2
local Y_BAR  = -50    -- boss bar top: ~10px below row 2's text
local TARGET_DROP = 22  -- the bar shifts this far down while the sub-header line shows (breathing room below the letters)
local ENDLESS_PERIOD_DEF = 120 -- default fill span until the endless boss gap is measured
local ICO_GAP = 8     -- icon row top: 8px below the bar's bottom
local ROW_GAP = 8     -- first objective top: 8px below the icon row's bottom
local BOT_PAD = 10    -- panel height: last row's bottom + 10px padding
local Y_MIN = 96

local GOLD = { 1, 0.82, 0 }
local PURPLE = { 0.62, 0.32, 0.92 }
local AMBER = { 1, 0.60, 0.20 }
local GOLD = { 1, 0.82, 0.28 }   -- bright gold: the next Endless boss highlight
local GREEN = { 0.50, 0.85, 0.30 }
local MUTED = { 0.58, 0.58, 0.64 }
local BORDER = { 0.45, 0.55, 0.75 }

local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local AFFIX_ICON = {
    Bolstering = "Interface\\Icons\\Spell_Nature_Strength",
    Volcanic = "Interface\\Icons\\Spell_Fire_Volcano",
    Explosive = "Interface\\Icons\\Spell_Fire_SelfDestruct",
}
local AFFIX_TEXT = {
    Bolstering = "A slain enemy empowers the enemies near it.",
    Volcanic = "The ground erupts beneath you; keep moving.",
    Explosive = "Orbs appear; destroy them before they burst.",
}
local HEX_ICON = {
    frenzy = "Interface\\Icons\\Spell_Shadow_UnholyFrenzy",
    surge = "Interface\\Icons\\Spell_Shadow_AuraOfDarkness",
    frailty = "Interface\\Icons\\Spell_Shadow_FingerOfDeath",
    wither = "Interface\\Icons\\Ability_Warrior_SavageBlow",
}
local HEX_NAME = {
    frenzy = "Frenzy", surge = "Surge", frailty = "Frailty", wither = "Withering",
}
local HEX_TEXT = {
    frenzy = "A cursed chest's curse: your foes move %d%% faster.",
    surge = "A cursed chest's curse: the horde comes faster and thicker.",
    frailty = "A cursed chest's curse: you take %d%% more damage.",
    wither = "A cursed chest's curse: your healing is cut by %d%%.",
}
local KEY_WON = "Interface\\Icons\\INV_Misc_Key_03"
local KEY_BOSS = "Interface\\Icons\\INV_Misc_Key_14"
local SPARK = "Interface\\CastingBar\\UI-CastingBar-Spark"

local f = SilveryxdUI:CreatePanel("runtracker", "Run Tracker", WIDTH, 220, {
    shown = true, scale = 1.0, snapTo = nil, snapSide = "BOTTOM",
    point = "RIGHT", relPoint = "RIGHT", x = -30, y = 160
})
f:SetFrameStrata("MEDIUM")
-- The generic "Run Tracker" panel title duplicates the header rows below —
-- hide it so the header sits right at the top padding (Core.lua never
-- re-shows it, so this stays hidden through every layout pass).
if f.title then
    f.title:Hide()
end

-- ─── Master-switch logic — registered FIRST, before any decorative frame ────
-- A visual call further down can never kill the stow/watch below: this block
-- loads and runs before the header, bar, glow, icons or rows exist.
-- Ours ON: the game's "Show Run Tracker" checkbox (Settings.lua:711, key
-- "tracker") AND "Show Run Bar" (Settings.lua:704, key "hud") are both turned
-- OFF through the game's own writer — AZS_SetSetting (Settings.lua:78, "the
-- one writer, so the CVar is what every reader sees") — and AZSTrackerFrame
-- is stowed the same frame. The run bar (AZSHudFrame) is dimmed with alpha 0,
-- NOT Hide: its OnUpdate drives the HUD and the end screen
-- (Settings.lua:88) and the game's own ApplySettings re-dims it on every
-- pass. If either box is re-checked later it is turned OFF again on the next
-- pass. Ours OFF: we never touch the built-ins — their own checkboxes own them.
local function BuiltinFrame()
    return getglobal("AZSTrackerFrame")
end

local function BuiltinBarFrame()
    return getglobal("AZSHudFrame")
end

local function ForceBuiltinOff()
    local cfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.runtracker
    if cfg == nil or cfg.shown == false then
        return
    end
    if AZS_SetSetting ~= nil and AZS_Setting ~= nil then
        if AZS_Setting("tracker") ~= false then
            pcall(AZS_SetSetting, "tracker", false)
        end
        if AZS_Setting("hud") ~= false then
            pcall(AZS_SetSetting, "hud", false)
        end
    end
    local bt = BuiltinFrame()
    if bt and bt:IsShown() then
        bt:Hide()
    end
    local bar = BuiltinBarFrame()
    if bar and bar:IsShown() then
        bar:SetAlpha(0)
    end
end

-- Same-frame stow: the built-in's own watch re-Shows its frame twice a second,
-- so a one-shot Hide() would flicker — hide it inside its own OnShow the instant
-- it appears (guarded one-time HookScript, the proven Core.lua:160 pattern).
-- While our toggle is OFF the handler leaves the built-in alone.
local hookedStow = false
local function StowBuiltin()
    if hookedStow then
        return
    end
    local bt = BuiltinFrame()
    if not (bt and bt.HookScript) then
        return
    end
    hookedStow = true
    bt:HookScript("OnShow", function()
        local cfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.runtracker
        if cfg and cfg.shown ~= false then
            bt:Hide()
        end
    end)
end
StowBuiltin()

-- The boss bar drops its "next boss" row while ANY run tracker is shown —
-- keep that true for ours, so we never get two "approaches" bars at once.
AZS_TrackerShown = function()
    if f:IsShown() then
        return true
    end
    local bt = BuiltinFrame()
    return bt ~= nil and bt:IsShown()
end

-- /sui's "Run Tracker" checkbox writes our DB, then calls RefreshAllLayouts
-- (Config.lua:916) — wrap it once (guarded, the DamageMeter ApplyPanelLayout
-- precedent) so the built-in is stowed the same frame; the 0.5s watch below
-- is the backstop.
local hookedRefresh = false
local function HookRefresh()
    if hookedRefresh or type(SilveryxdUI.RefreshAllLayouts) ~= "function" then
        return
    end
    hookedRefresh = true
    local orig = SilveryxdUI.RefreshAllLayouts
    SilveryxdUI.RefreshAllLayouts = function(self)
        orig(self)
        pcall(ForceBuiltinOff)
    end
end
HookRefresh()

-- Forward declarations: the watch below is created before `Refresh` is defined
-- further down. Lua 5.0 closures capture the LOCAL declared here (not a later
-- same-named local), so Refresh must exist now and be assigned at its
-- definition; barShown is reset by the watch when we re-show.
local Refresh
local barShown = 0

-- ─── Show/hide watch ────────────────────────────────────────────────────────
-- Shown while our SilveryxdUI toggle is ON and a run is live (AZS_RUN.ph +
-- AZS_ZONE.zone) — the game's own "Show Run Tracker" setting no longer gates
-- us: while we are ON it is OFF (ForceBuiltinOff), and while we are OFF it is
-- simply not read. Turning the game's box off can never hide our panel.
local watch = CreateFrame("Frame")
local watchWait = 0
watch:SetScript("OnUpdate", function(self, elapsed)
    watchWait = watchWait - (elapsed or 0)
    if watchWait > 0 then return end
    watchWait = 0.5
    local cfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.runtracker
    local run = type(AZS_RUN) == "table" and AZS_RUN or nil
    local zone = type(AZS_ZONE) == "table" and AZS_ZONE or nil
    local visible = (cfg ~= nil and cfg.shown ~= false)
        and (run ~= nil and run.ph ~= nil)
        and (zone ~= nil and zone.zone ~= nil)
    if visible then
        if not f:IsShown() then
            f:Show()
            barShown = 0
            if Refresh then
                Refresh()
            end
        end
        ForceBuiltinOff()
    else
        if f:IsShown() then
            f:Hide()
        end
    end
end)

-- Login/reload: the toggle defaults ON — put the built-in away now, not at
-- the first watch pass. (Border / background opacity are painted by
-- Core.lua:ApplyPanelLayout from panels.runtracker.border / .opacity.)
ForceBuiltinOff()
f:Hide()

-- ─── Header ─────────────────────────────────────────────────────────────────
-- Row 1 (top): Level on the left, live clock on the right — 10px below the
-- top border (the generic panel title above is hidden).
local levelText = f:CreateFontString(nil, "OVERLAY")
ApplyRunFont(levelText, 13)
levelText:SetPoint("TOPLEFT", f, "TOPLEFT", EDGE, Y_ROW1)

local clockText = f:CreateFontString(nil, "OVERLAY")
ApplyRunFont(clockText, 13)
clockText:SetJustifyH("RIGHT")
clockText:SetPoint("TOPRIGHT", f, "TOPRIGHT", -EDGE, Y_ROW1)

-- Row 2 (sub-row, 18px below row 1): zone name in gold on the left,
-- difficulty on the right.
local zoneText = f:CreateFontString(nil, "OVERLAY")
ApplyRunFont(zoneText, 11)
zoneText:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
zoneText:SetPoint("TOPLEFT", f, "TOPLEFT", EDGE, Y_ROW2)

local diffText = f:CreateFontString(nil, "OVERLAY")
ApplyRunFont(diffText, 11)
diffText:SetTextColor(PURPLE[1], PURPLE[2], PURPLE[3])
diffText:SetJustifyH("RIGHT")
diffText:SetPoint("TOPRIGHT", f, "TOPRIGHT", -EDGE, Y_ROW2)

-- Row 3 (a compact sub-header line right above the boss bar — the bar shifts
-- TARGET_DROP px down while it shows, so hiding it folds the bar back with no
-- blank gap): Target time on the LEFT (gold while ahead, soft red once
-- passed), Minibosses on the RIGHT (green once the goal is met, muted white
-- while in progress). The whole line hides and collapses in endless runs.
local targetText = f:CreateFontString(nil, "OVERLAY")
ApplyRunFont(targetText, 11)
targetText:SetPoint("TOPLEFT", f, "TOPLEFT", EDGE, Y_TARGET)

local huntText = f:CreateFontString(nil, "OVERLAY")
ApplyRunFont(huntText, 11)
huntText:SetJustifyH("RIGHT")
huntText:SetPoint("TOPRIGHT", f, "TOPRIGHT", -EDGE, Y_TARGET)

-- ─── Boss progress bar (purple, smooth fill, glow at the front) ────────────
local barSlot = f:CreateTexture(nil, "BACKGROUND")
barSlot:SetTexture(0.09, 0.07, 0.14, 0.95)

local bar = CreateFrame("StatusBar", nil, f)
bar:SetHeight(BAR_H)
-- No SetOrientation: the working bars here (PlayerBar, UnitSkillHUD) never call it —
-- the engine's default is the horizontal left-to-right fill, and it rejects both
-- "LEFT" and "RIGHT" (both logged fatal: lua-errors.log 15:57 / 16:05).
bar:SetMinMaxValues(0, 1)
bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
bar:SetStatusBarColor(PURPLE[1], PURPLE[2], PURPLE[3])
bar:SetValue(0)

-- Layering: the purple fill is a child of `bar`, so it renders ABOVE f's own
-- children — the label and spark parented to f directly were being covered by
-- the fill ("...s Wyrmbreaker approaches"). Both now sit on an overlay frame
-- two levels above the bar, so the white text and spark always draw ON TOP of
-- the fill.
local barOverlay = CreateFrame("Frame", nil, bar)
barOverlay:SetFrameLevel(bar:GetFrameLevel() + 2)
barOverlay:SetAllPoints(bar)

local glow = barOverlay:CreateTexture(nil, "ARTWORK")
glow:SetTexture(SPARK)
glow:SetTexCoord(0, 1, 25 / 80, 55 / 80)
glow:SetBlendMode("ADD")
glow:SetWidth(22)
glow:SetHeight(16)
glow:SetVertexColor(PURPLE[1], PURPLE[2], PURPLE[3])
glow:SetAlpha(0)

local barText = barOverlay:CreateFontString(nil, "OVERLAY")
ApplyRunFont(barText, 11)
barText:SetJustifyH("CENTER")
barText:SetPoint("TOPLEFT", barOverlay, "TOPLEFT")
barText:SetPoint("TOPRIGHT", barOverlay, "TOPRIGHT")
barText:SetPoint("BOTTOM", barOverlay, "BOTTOM")

local barOn = false
local barTarget = 0
local endlessPeriod = 0   -- measured gap between endless bosses (0 = not measured yet)
local endlessPrevAt = 0   -- last seen endless boss run-second (`nbat`)
-- Endless rotation state (list/idx/nbat/wasOn/lastT), persisted into
-- SilveryxdUIDB.endlessState (SavedVariables) so the current boss survives
-- /reload. This local is the stand-in until SilveryxdUIDB exists and
-- SyncEndlessBoss binds the saved state on its first pass.
local endlessState = { list = {}, idx = 0, nbat = 0, wasOn = false, lastT = 0 }

-- ─── Icon row (affixes, then hexes, then keys) ──────────────────────────────
local icons = {}
local function GetIcon(i)
    local b = icons[i]
    if not b then
        b = CreateFrame("Frame", nil, f)
        b:SetWidth(ICON_BOX)
        b:SetHeight(ICON_BOX)
        b:SetBackdrop({
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 8,
            insets = { left = 2, right = 2, top = 2, bottom = 2 }
        })
        b:SetBackdropBorderColor(BORDER[1], BORDER[2], BORDER[3], 1)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
        b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.time = b:CreateFontString(nil, "OVERLAY")
        ApplyRunFont(b.time, 11)
        b.time:SetPoint("CENTER", b, "CENTER", 0, 0)
        b:EnableMouse(true)
        b:SetScript("OnEnter", function(self)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetText(self.name or "", 1, 1, 1)
            if self.tip and self.tip ~= "" then
                GameTooltip:AddLine(self.tip, 1, 0.82, 0, true)
            end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function()
            if GameTooltip then GameTooltip:Hide() end
        end)
        icons[i] = b
    end
    return b
end

local function IconBorder(i, r, g, b)
    local ic = icons[i]
    if ic then ic:SetBackdropBorderColor(r, g, b, 1) end
end

-- ─── Objectives (enemies slain + the boss checklist) ────────────────────────
local rows = {}
local function GetRow(i)
    local r = rows[i]
    if not r then
        r = CreateFrame("Frame", nil, f)
        r:SetHeight(ROW_H)
        r:SetWidth(WIDTH - 16)
        r.bg = r:CreateTexture(nil, "BACKGROUND")
        r.bg:SetAllPoints(r)
        r.dot = r:CreateTexture(nil, "ARTWORK")
        r.dot:SetTexture("Interface\\Buttons\\WHITE8X8")
        r.dot:SetWidth(8)
        r.dot:SetHeight(8)
        r.dot:SetPoint("LEFT", r, "LEFT", 8, 0)
        r.text = r:CreateFontString(nil, "OVERLAY")
        ApplyRunFont(r.text, 11)
        r.text:SetJustifyH("LEFT")
        r.text:SetPoint("LEFT", r, "LEFT", 22, 0)
        rows[i] = r
    end
    r.bg:SetTexture(1, 1, 1, math.mod(i, 2) == 1 and 0.04 or 0.01)
    return r
end

-- ─── Layout (section flow + panel height) ───────────────────────────────────
local function Layout(barVisible, iconsN, rowsN, row3On)
    -- Flow, top to bottom: row 1 → row 2 (fixed above) → [sub-header line] →
    -- [boss bar] → [icon row] → [objectives] → 10px bottom padding. Icons
    -- anchor TOPLEFT so the first icon's left edge sits exactly at the left
    -- padding (the old TOP-center anchor let it poke 4px past the left border).
    local y = Y_BAR
    if row3On then
        y = y - TARGET_DROP
    end
    if barVisible then
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", f, "TOPLEFT", EDGE, y)
        bar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -EDGE, y)
        bar:SetWidth(WIDTH - 2 * EDGE)
        barSlot:SetAllPoints(bar)
        y = y - BAR_H
    end
    if iconsN > 0 then
        y = y - ICO_GAP
        for i = 1, iconsN do
            icons[i]:SetPoint("TOPLEFT", f, "TOPLEFT", EDGE + (i - 1) * ICON_STEP, y)
        end
        y = y - ICON_BOX
    end
    if rowsN > 0 then
        y = y - ROW_GAP
        for i = 1, rowsN do
            rows[i]:SetPoint("TOPLEFT", f, "TOPLEFT", EDGE - 2, y - (i - 1) * ROW_H)
        end
        y = y - rowsN * ROW_H
    end
    f:SetHeight(math.max(Y_MIN, -y + BOT_PAD))
end

-- ─── Refresh (same live data as the built-in tracker) ───────────────────────
local function Clock(seconds)
    local s = math.max(0, math.floor(seconds or 0))
    return string.format("%d:%02d", math.floor(s / 60), math.mod(s, 60))
end

-- The next boss and the time to it, exactly as the game's own Run Bar
-- computes it (Run.lua's NextBoss/EncoreIn):
--  * scheduled runs: first AZS_SCHEDULE entry with state "due" and at > now
--  * endless runs:   the withheld boss at run-second `nbat` (older servers:
--    run-second `t + nbin`), name held back
-- Returns name, secondsLeft, at (run-second); nils when no boss is coming.
local function NextBossInfo(now)
    local sched = AZS_SCHEDULE
    if type(sched) == "table" then
        for i = 1, table.getn(sched) do
            local b = sched[i]
            local at = tonumber(b and b.at)
            if b and b.state == "due" and at and at > now then
                return b.name, at - now, at
            end
        end
    end
    local run = AZS_RUN
    if type(run) == "table" and (tonumber(run.endless) or 0) == 1 and run.nbs == "unknown" then
        local wait = tonumber(run.nbin)
        local at = tonumber(run.nbat) or (wait and wait >= 0 and ((tonumber(run.t) or 0) + wait))
        if at then
            return L("Boss"), math.max(0, at - now), at
        end
    end
    return nil, nil, nil
end

-- The Endless rotation (Magmaw → Arcanotron → Maloriak → Atramedes → Nefarian,
-- then repeat): which boss is coming next, as 1..N of the state's list. The
-- ordered names are cached from AZS_SCHEDULE while the schedule is populated,
-- so the list survives it clearing in endless mode. idx starts at 1 when
-- endless engages and advances (wrapping to 1 after the last boss) each time
-- AZS_RUN.nbat jumps to a later spawn time — the current boss spawned and the
-- timer reset for the next one. A run clock that rolls back (a new run)
-- resets the index and the tracked state. The state lives in
-- SilveryxdUIDB.endlessState (SavedVariables) so the current boss survives
-- /reload, bound lazily here once SilveryxdUIDB exists.
local function SyncEndlessBoss(run, rt)
    if type(SilveryxdUIDB) == "table" then
        if type(SilveryxdUIDB.endlessState) ~= "table" then
            SilveryxdUIDB.endlessState = {}
        end
        local st = SilveryxdUIDB.endlessState
        if type(st.list) ~= "table" then st.list = {} end
        if type(st.idx) ~= "number" then st.idx = 0 end
        if type(st.nbat) ~= "number" then st.nbat = 0 end
        if type(st.lastT) ~= "number" then st.lastT = 0 end
        st.wasOn = (st.wasOn == true)
        endlessState = st
    end
    local st = endlessState
    if st.lastT > 0 and rt < st.lastT - 5 then
        st.idx = 0
        st.nbat = 0
        st.wasOn = false
    end
    st.lastT = rt
    local endlessIs = (run ~= nil) and ((tonumber(run.endless) or 0) == 1)
    if endlessIs and not st.wasOn then
        st.idx = 1
        st.nbat = 0
    end
    st.wasOn = endlessIs
    local sched = AZS_SCHEDULE
    if type(sched) == "table" then
        local n = 0
        local names = {}
        for i = 1, table.getn(sched) do
            local name = sched[i] and sched[i].name
            if name and name ~= "" then
                n = n + 1
                names[n] = name
            end
        end
        if n > 0 then
            st.list = names
        end
    end
    local N = table.getn(st.list)
    if endlessIs and st.idx > 0 and N > 0 then
        local nbat = tonumber(run.nbat)
        if nbat and nbat > st.nbat then
            if st.nbat > 0 then
                st.idx = math.mod(st.idx, N) + 1
            end
            st.nbat = nbat
        end
    end
    return st.idx, (st.idx > 0 and st.list[st.idx]) or nil
end

-- Assigned to the forward-declared local above (the watch's closure captured
-- THAT local — a fresh `local function` here would shadow it and stay nil).
Refresh = function()
    local run = type(AZS_RUN) == "table" and AZS_RUN or nil
    local zone = type(AZS_ZONE) == "table" and AZS_ZONE or nil

    levelText:SetText("Level " .. (tonumber(run and run.lvl) or 1))
    local rt = (AZS_GetRunTime and AZS_GetRunTime()) or (run and (tonumber(run.t) or 0)) or 0
    local endlessIs = (run ~= nil) and ((tonumber(run.endless) or 0) == 1)
    -- A hub has no clock (its boss bar folds: the server lists it no boss).
    if zone and zone.hub == "1" then
        clockText:SetText("")
    elseif endlessIs then
        clockText:SetText(Clock(rt) .. "   ·   Endless")
    else
        clockText:SetText(Clock(rt))
    end
    -- Which Endless boss is next: advances the rotation with the nbat jumps.
    local nextBossIdx, nextBossName = SyncEndlessBoss(run, rt)
    zoneText:SetText((zone and (zone.zname or zone.zone)) or "")
    local diff = ""
    if zone and (tonumber(zone.dt) or 0) > 0 and zone.diff then
        diff = tostring(zone.diff)
    end
    diffText:SetText(diff)

    -- Sub-header line: Target time on the LEFT (gold while ahead, soft red
    -- once passed), Minibosses on the RIGHT (green once the goal is met).
    -- The whole line hides — and the bar folds back up with no blank gap —
    -- in endless runs, in the hub, or when neither value exists.
    local targetOn = false
    local target = tonumber(run and run.target) or 0
    if target > 0 and not endlessIs and not (zone and zone.hub == "1") then
        targetOn = true
        local label = string.format(L("Target time %s"), Clock(target))
        targetText:SetText(rt >= target and "|cffff7777" .. label .. "|r" or "|cffffd100" .. label .. "|r")
        targetText:Show()
    else
        targetText:SetText("")
        targetText:Hide()
    end
    local huntOn = false
    if not endlessIs and run then
        local hunt = tostring(run.hunt or "")
        local c1, c2 = string.find(hunt, ",")
        if c1 and c2 then
            local hunted = tonumber(string.sub(hunt, 1, c1 - 1))
            local goal = tonumber(string.sub(hunt, c1 + 1))
            if hunted and goal and goal > 0 then
                huntOn = true
                local label = string.format(L("Minibosses %d/%d"), hunted, goal)
                huntText:SetText(hunted >= goal and "|cff80df80" .. label .. "|r" or "|cffcccccc" .. label .. "|r")
            end
        end
    end
    if huntOn then
        huntText:Show()
    else
        huntText:SetText("")
        huntText:Hide()
    end
    local row3On = targetOn or huntOn

    -- The way to the next boss, from the same source the built-in reads.
    -- pcall'd: it lives in a different addon (AzerothSurvivorsUI) — a throw
    -- there must not kill the rest of the refresh.
    local share, text = nil, nil
    if AZS_NextBossProgress then
        local ok, s, t = pcall(AZS_NextBossProgress)
        if ok then
            share, text = s, t
        end
    end
    -- The live countdown to that boss (same boss, both modes); in endless it
    -- also drives the bar's fill, since no schedule share exists there.
    local bossNow = (AZS_GetRunTime and AZS_GetRunTime()) or 0
    local _, bossLeft, bossAt = NextBossInfo(bossNow)
    if endlessIs and bossAt and bossAt > 0 then
        -- Measure the gap between back-to-back endless bosses for the fill.
        if endlessPrevAt > 0 and bossAt > endlessPrevAt then
            local p = bossAt - endlessPrevAt
            if p >= 30 then
                endlessPeriod = p
            end
        end
        endlessPrevAt = bossAt
    end
    local endBar = endlessIs and (bossLeft ~= nil and bossLeft > 0)
    barOn = (share ~= nil) or endBar
    if barOn then
        if share ~= nil then
            barTarget = math.max(0, math.min(1, share))
            if not text then
                text = string.format("Next boss  ·  %d%%", math.floor(barTarget * 100))
            end
            if bossLeft and bossLeft > 0 then
                text = text .. " (" .. Clock(bossLeft) .. ")"
            end
        else
            local period = endlessPeriod
            if period < 30 then
                period = ENDLESS_PERIOD_DEF
            end
            barTarget = math.max(0, math.min(1, 1 - (bossLeft / period)))
            text = (nextBossName or L("Boss")) .. " in " .. Clock(bossLeft)
        end
        barText:SetText(text)
        barSlot:Show()
        bar:Show()
        barText:Show()
        glow:Show()
        if barShown > barTarget then barShown = barTarget end
    else
        barSlot:Hide()
        bar:Hide()
        barText:Hide()
        glow:Hide()
    end

    -- The icon row: this week's affixes, then the active hexes, then the keys.
    local now = (AZS_GetRunTime and AZS_GetRunTime()) or 0
    local n = 0
    if zone and zone.affixes then
        for aff in string.gfind(zone.affixes, "[^,]+") do
            if n < MAX_ICONS then
                n = n + 1
                local b = GetIcon(n)
                b.icon:SetTexture(AFFIX_ICON[aff] or QUESTION)
                b.name = L(aff)
                b.tip = L(AFFIX_TEXT[aff] or "")
                b.time:SetText("")
                b:Show()
                IconBorder(n, BORDER[1], BORDER[2], BORDER[3])
            end
        end
    end
    local hexes = AZS_HEXES
    if type(hexes) == "table" then
        local shownHex = 0
        for i = 1, table.getn(hexes) do
            local hex = hexes[i]
            local left = (tonumber(hex["until"]) or 0) - now
            if left > 0 and HEX_ICON[hex.key] and n < MAX_ICONS then
                shownHex = shownHex + 1
                local b = GetIcon(n + shownHex)
                b.icon:SetTexture(HEX_ICON[hex.key])
                b.name = L(HEX_NAME[hex.key] or hex.key)
                b.tip = string.format(L(HEX_TEXT[hex.key] or ""), tonumber(hex.pct) or 0)
                b.time:SetText(tostring(math.ceil(left)))
                b:Show()
                IconBorder(n + shownHex, PURPLE[1], PURPLE[2], PURPLE[3])
            end
        end
        n = n + shownHex
    end
    local keys = AZS_KEYS
    if type(keys) == "table" then
        local shownKeys = 0
        for i = 1, table.getn(keys) do
            local key = keys[i]
            local isBoss = key.kind == "boss"
            local left = (tonumber(key["until"]) or 0) - now
            if (not isBoss or left > 0) and n < MAX_ICONS then
                shownKeys = shownKeys + 1
                local b = GetIcon(n + shownKeys)
                b.icon:SetTexture(isBoss and KEY_BOSS or KEY_WON)
                b.name = L("Key")
                b.tip = isBoss and L("A guardian holds this key. Slay it before the time runs out.")
                    or L("You hold this key. It opens a door in this arena.")
                if isBoss then
                    b.time:SetText(Clock(left))
                else
                    b.time:SetText("")
                end
                b:Show()
                IconBorder(n + shownKeys, (isBoss and AMBER[1] or GOLD[1]),
                    (isBoss and AMBER[2] or GOLD[2]), (isBoss and AMBER[3] or GOLD[3]))
            end
        end
        n = n + shownKeys
    end
    local iconsN = n
    for i = iconsN + 1, table.getn(icons) do
        icons[i]:Hide()
    end

    -- The objectives: the enemies slain, then each boss in its order.
    local list = {}
    table.insert(list, {
        text = string.format(L("Enemies slain  %d"), tonumber(run and run.kills) or 0),
        state = "on"
    })
    local sched = AZS_SCHEDULE
    if type(sched) == "table" then
        for i = 1, table.getn(sched) do
            local boss = sched[i]
            local done = boss.state == "dead"
            table.insert(list, {
                text = string.format(L("%s slain  %d / 1"), boss.name or "?", done and 1 or 0),
                state = done and "done" or (boss.state == "up" and "up" or "due"),
                next = endlessIs and (i == nextBossIdx)
            })
        end
    end
    local rowsN = math.min(table.getn(list), MAX_ROWS)
    for i = 1, rowsN do
        local r = GetRow(i)
        local st = list[i].state
        if list[i].next then
            -- The next Endless boss: arrow + (Next) badge in bright gold with
            -- a subtle gold wash, standing out from the slain green rows.
            r.text:SetText("> " .. list[i].text .. "   (Next)")
            r.dot:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
            r.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
            r.bg:SetTexture(GOLD[1], GOLD[2], GOLD[3], 0.14)
        else
            r.text:SetText(list[i].text)
            local c = (st == "done") and GREEN or ((st == "up") and AMBER or MUTED)
            r.dot:SetVertexColor(c[1], c[2], c[3])
            local dim = (st == "done") and 1.0 or ((st == "up") and 1.0 or 0.75)
            r.text:SetTextColor(c[1] * dim + 0.35 * (1 - dim), c[2] * dim + 0.35 * (1 - dim),
                c[3] * dim + 0.35 * (1 - dim))
        end
        r:Show()
    end
    for i = rowsN + 1, table.getn(rows) do
        rows[i]:Hide()
    end

    Layout(barOn, iconsN, rowsN, row3On)
end

-- ─── Smooth fill (the bar glides to its target; the glow rides the front) ──
local elapsedSince = 0
f:SetScript("OnUpdate", function(self, elapsed)
    local e = elapsed or 0.03
    if barOn then
        local d = barTarget - barShown
        if math.abs(d) > 0.002 then
            barShown = barShown + d * math.min(1, e * 8)
            if math.abs(barTarget - barShown) < 0.002 then
                barShown = barTarget
            end
            bar:SetValue(barShown)
            glow:SetPoint("CENTER", bar:GetStatusBarTexture(), "RIGHT", 0, 1)
        end
        glow:SetAlpha((barShown > 0.01 and barShown < 0.99) and 0.4 or 0)
    end
    elapsedSince = elapsedSince + e
    if elapsedSince < 0.25 then return end
    elapsedSince = 0
    if f:IsShown() then
        Refresh()
    end
end)




