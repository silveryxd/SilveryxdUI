-- Addon Name: SilveryxdUI
-- File: GoldCounter.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.
--
-- Gold & chest-cost bar: current gold (gold-bag icon) and the price of
-- the next chest (chest icon), each followed by a small coin. The
-- numbers come from the run state table AZS_RUN (gold, cache) — the
-- same values the game's own resource display reads. This is a standard
-- panel (Core paints it), so the /sui Modules row gets the usual Border
-- checkbox + BG opacity stepper for free — no owned-style routing.
--
-- Default size (2026-12-20, user request, same mechanic as the minimap's
-- +20% baseline): f.baseScale = 0.6912 (each bump +20%: 0.4 -> 0.48 ->
-- 0.576 -> 0.6912), so the settings scale at 100% renders the panel at
-- 69% of its 265x80 design size. Core multiplies f.baseScale into the
-- applied scale on every layout pass.

local f = SilveryxdUI:CreatePanel("gold", "Gold & Chest", 265, 80, {
    shown = true, scale = 1.0, snapTo = nil, snapSide = "BOTTOM",
    point = "BOTTOMRIGHT", relPoint = "BOTTOMRIGHT", x = -300, y = 30
})

f.baseScale = 0.6912

-- No title: this is a compact resource strip, the icons + numbers are
-- self-explanatory (user request, 2026-12-20). CreatePanel still makes
-- the shared title FontString, so hide it explicitly. With the top
-- strip free, the icon row sits vertically centered (line center -40
-- in the 80px panel) instead of under the title.
f.title:Hide()

local ICON = 44
local COIN = 18
-- Custom icons (built 2026-12-20 from the addon's own Assets): coin-stack
-- for the gold value, chest for the chest-cost, single coin next to each
-- number. Already tight-cropped, so no SetTexCoord inset is applied.
local BAG_ICON   = "Interface\\AddOns\\SilveryxdUI\\Assets\\GoldCoinStack.tga"
local CHEST_ICON = "Interface\\AddOns\\SilveryxdUI\\Assets\\GoldChest.tga"
local COIN_ICON  = "Interface\\AddOns\\SilveryxdUI\\Assets\\GoldCoin.tga"
local NUM_FONT   = "Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf"
local NUM_SIZE   = 14

local function ApplyNumFont(fs)
    -- Project font standard: Segoe UI Semibold, no OUTLINE flag, dark drop shadow.
    fs:SetFont(NUM_FONT, NUM_SIZE, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
end

local bag = f:CreateTexture(nil, "ARTWORK")
bag:SetSize(ICON, ICON)
bag:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -18)
bag:SetTexture(BAG_ICON)

-- Number + coin hug the icon (left-aligned, 2026-12-20: the earlier
-- right-aligned slots left a wide gap between icon and number — user
-- rejected). The coin follows its number; the longest realistic
-- number ("12.3K") still clears the next icon's slot.
local goldVal = f:CreateFontString(nil, "OVERLAY")
goldVal:SetJustifyH("LEFT")
goldVal:SetPoint("TOPLEFT", bag, "RIGHT", 8, 7)
goldVal:SetTextColor(0.95, 0.95, 0.95)
goldVal:SetText("0")
ApplyNumFont(goldVal)

local goldCoin = f:CreateTexture(nil, "ARTWORK")
goldCoin:SetSize(COIN, COIN)
goldCoin:SetPoint("TOPLEFT", goldVal, "RIGHT", 3, 8)
goldCoin:SetTexture(COIN_ICON)

local chest = f:CreateTexture(nil, "ARTWORK")
chest:SetSize(ICON, ICON)
chest:SetPoint("TOPLEFT", f, "TOPLEFT", 152, -18)
chest:SetTexture(CHEST_ICON)

local costVal = f:CreateFontString(nil, "OVERLAY")
costVal:SetJustifyH("LEFT")
costVal:SetPoint("TOPLEFT", chest, "RIGHT", 8, 7)
costVal:SetTextColor(0.55, 0.55, 0.55)
costVal:SetText("0")
ApplyNumFont(costVal)

local costCoin = f:CreateTexture(nil, "ARTWORK")
costCoin:SetSize(COIN, COIN)
costCoin:SetPoint("TOPLEFT", costVal, "RIGHT", 3, 8)
costCoin:SetTexture(COIN_ICON)

-- 999 as-is, then 1K / 1.5K / 12.3K / 250K / 1.2M / 999M / 1.2B.
local function Short(n)
    n = math.floor(tonumber(n) or 0)
    local a = math.abs(n)
    local div, suffix, frac
    if a >= 100000000000 then div, suffix, frac = 1000000000, "B", false
    elseif a >= 100000000 then div, suffix, frac = 100000000, "B", true
    elseif a >= 10000000 then div, suffix, frac = 1000000, "M", false
    elseif a >= 1000000 then div, suffix, frac = 1000000, "M", true
    elseif a >= 100000 then div, suffix, frac = 1000, "K", false
    elseif a >= 1000 then div, suffix, frac = 1000, "K", true
    else return tostring(n) end
    -- Truncate (floor), do NOT round up: the game's built-in gold display
    -- floors to the hundred, so match it exactly (1050 -> 1K, 1150 -> 1.1K,
    -- 1199 -> 1.1K). Rounding (+0.5) showed 0.1K higher than the built-in.
    local d = math.floor(a / div * 10)
    local ip = math.floor(d / 10)
    local fp = math.mod(d, 10)
    local s = tostring(ip)
    if frac and fp > 0 then s = s .. "." .. tostring(fp) end
    return (n < 0 and "-" or "") .. s .. suffix
end

-- Core's scale-grip gesture is written for a baseline of 1: it clamps
-- the effective scale to >= 0.6 (which would trap the 0.6912 baseline so
-- it can never be reached by dragging again) and it stores the EFFECTIVE
-- scale into cfg.scale — which Core then multiplies by baseScale again
-- on the next layout pass (double scaling). Re-implement the same drag
-- gesture in settings space: clamp to the same 60%-200% range relative
-- to the baseline, store effective/baseline.
local grip = f.grip
local BASE = f.baseScale
local gX, gS = 0, 1
grip:SetScript("OnMouseDown", function(self)
    local db = SilveryxdUIDB
    if db and db.locked then return end
    local cfg = db and db.panels and db.panels.gold
    if cfg and cfg.snapTo then return end
    f.isResizing = true
    gX = GetCursorPosition()
    gS = f:GetScale()
end)
grip:SetScript("OnUpdate", function(self, elapsed)
    if f.isResizing then
        local t = gS + (GetCursorPosition() - gX) / 250
        f:SetScale(math.max(BASE * 0.6, math.min(BASE * 2.0, t)))
    end
end)
grip:SetScript("OnMouseUp", function(self)
    if f.isResizing then
        f.isResizing = false
        local cfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.gold
        if cfg then cfg.scale = (f:GetScale() or BASE) / BASE end
        if SilveryxdUI.RefreshAllLayouts then SilveryxdUI:RefreshAllLayouts() end
    end
end)

-- While our panel is on screen, hide the game's built-in gold/chest HUD
-- (the two ring icons at the bottom right, same data). It re-Shows itself
-- every 0.25s during a run, so a plain :Hide() reverts on its next tick:
-- park its Show (no-op) instead. When our panel goes away, put the real
-- Show back and let its own driver decide — it re-Shows only inside a run,
-- so we never show it ourselves.
local NOOP_SHOW = function() end
local stockRealShow
local function SetStockHUD(hidden)
    local ui = getglobal("AzerothSurvivorsUI")
    if not ui or not ui.GetModule then return end
    local ok, mod = pcall(ui.GetModule, ui, "SurvivorsResources", true)
    if not ok or not mod or not mod.frame then return end
    local sf = mod.frame
    if hidden then
        if sf.Show ~= NOOP_SHOW then
            stockRealShow = sf.Show
            sf.Show = NOOP_SHOW
        end
        if sf:IsShown() then sf:Hide() end
    else
        if sf.Show == NOOP_SHOW then
            if stockRealShow then sf.Show = stockRealShow end
            stockRealShow = nil
        end
    end
end

-- The game's end-of-run rewards bar (the "results in …" countdown with its
-- button) stands up at the bottom during the claim window. While it is up,
-- the counter drops to the lowest stratum so the bar renders over it
-- (user request 2026-12-21: "behind the bar — not snap anywhere"): same
-- spot, no hiding, the bar just wins the layer. The condition mirrors the
-- game's own (the same check the game's end screen and bag HUD use): a
-- victory run with chests earned and claim time left. Outside that window
-- the counter sits back at MEDIUM.
local function RewardsBarUp()
    local ok, up = pcall(function()
        local run = AZS_RUN
        local end_ = AZS_END
        if not run or run.ph ~= "victory" then return false end
        if not end_ then return false end
        return (tonumber(end_.rewardchests) or 0) > 0
            and (tonumber(end_.claimleft) or 0) > 0
    end)
    return (ok and up) or false
end

-- 0.25s throttled poll of the run state (the gold and the chest price
-- both live on AZS_RUN and change server-side; no event is needed).
-- Outside a run the panel hides itself (nothing to show), the same as
-- the game's own resource display.
local elapsedSince = 0
f:SetScript("OnUpdate", function(self, elapsed)
    elapsedSince = elapsedSince + (elapsed or 0.03)
    if elapsedSince < 0.25 then return end
    elapsedSince = 0
    local ok, err = pcall(function()
        local cfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.gold
        local run = AZS_RUN
        local inRun = (run ~= nil) and (run.ph ~= nil)
        local want = inRun and (cfg ~= nil) and (cfg.shown ~= false)
        if want then
            if not f:IsShown() then f:Show() end
            -- While the game's rewards bar is up, sit at the LOWEST stratum
            -- so the bar always renders over us (user request 2026-12-21:
            -- "behind the bar, not snap anywhere") — same spot, no hiding,
            -- the bar simply wins the layer. Hiding was tried first and
            -- blinked: Core's layout pass re-Show's from cfg.shown alone.
            -- Re-asserted every poll, the usual re-assert rhythm.
            f:SetFrameStrata(RewardsBarUp() and "BACKGROUND" or "MEDIUM")
            SetStockHUD(true)
            local gold = tonumber(run.gold) or 0
            local price = tonumber(run.cache) or 0
            goldVal:SetText(Short(gold))
            costVal:SetText(Short(price))
            if gold >= price then
                costVal:SetTextColor(1.0, 0.82, 0.0)
                chest:SetVertexColor(1, 1, 1)
                costCoin:SetVertexColor(1, 1, 1)
            else
                costVal:SetTextColor(0.55, 0.55, 0.55)
                chest:SetVertexColor(0.5, 0.5, 0.5)
                costCoin:SetVertexColor(0.5, 0.5, 0.5)
            end
        else
            if f:IsShown() then f:Hide() end
            -- Back to the normal layer: never stay parked at BACKGROUND,
            -- or the next run's counter would render under every panel.
            f:SetFrameStrata("MEDIUM")
            SetStockHUD(false)
        end
    end)
    if not ok and SilveryxdUI.Print then
        SilveryxdUI:Print("GoldCounter: " .. tostring(err))
    end
end)
