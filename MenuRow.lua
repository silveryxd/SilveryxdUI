-- Addon Name: SilveryxdUI
-- File: MenuRow.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.

-- ═══════════════════════════════════════════════════════════════════
--  MENU ROW — one draggable strip of three round buttons
-- ═══════════════════════════════════════════════════════════════════
--   1  ?          — the FAQ window (FaqWindow.lua)
--   2  /sui       — the Control Panel
--   3  talents    — our Current Talents panel (TalentView.lua)
--
-- The client's own minimap buttons (character / friends / gear) stay
-- where the game puts them — the client guards their layout, so we
-- leave them entirely alone. This strip is purely our three buttons.
-- It is a regular module: the /sui Modules page gives it the standard
-- show / snap / scale / border controls for free, and it is draggable
-- with its position persisted.
--
-- While the row is SHOWN the two old standalone buttons are also kept
-- hidden (the old 33px /sui button, the old square Current-Talents
-- button); when the row is turned OFF in /sui they come back as the
-- fallback.
--
-- Lua 5.0 safe: no `#`, no `%`, no string.match/gmatch, no varargs;
-- every client-frame call is pcall-guarded; the watch is a 0.5s
-- throttled OnUpdate that pauses across loading screens.
-- NOTE for the .toc step: this file loads AFTER Core.lua (needs
-- CreatePanel) and BEFORE Config.lua (Config's Modules-page rows are
-- built at ADDON_LOADED).

local FONT        = "Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf"
local FACE_TEX    = "Interface\\AddOns\\AzerothSurvivors\\Menu\\ring-glow-round.tga"
local RING_TEX    = "Interface\\AddOns\\SilveryxdUI\\Assets\\glow-ring"
local SUI_ICON    = "Interface\\AddOns\\SilveryxdUI\\Assets\\SilveryxdIcon"
local QUESTION_ICON = "Interface\\AddOns\\SilveryxdUI\\Assets\\SilveryxdQuestionMarkIcon"
local TALENT_ICON = "Interface\\AddOns\\SilveryxdUI\\Assets\\TalentButton"

local BTN        = 37          -- 38px minus 3% (user-tuned from the 56px original)
local ICON_SIZE  = BTN - 9   -- icon sits ~4.5px inside the rim so the hover glow band is clearly visible
local GAP        = 3
local SLOT_PITCH = BTN + GAP
local COUNT      = 3
local ROW_W      = COUNT * BTN + (COUNT - 1) * GAP   -- 117
local ROW_H      = BTN + 8                           -- 45
local WATCH_EVERY = 0.5

local function SlotX(i)
    return BTN / 2 + (i - 1) * SLOT_PITCH
end

-- ─── Container (house panel: drag, position persist, /sui row) ──────
-- Default spot: centered below the map (clear of the clock), computed
-- from the map's live position; a fixed fallback if the map is unknown.
local defX, defY = 400, 300
local mm = getglobal("Minimap")
if type(mm) == "table" and type(mm.GetCenter) == "function" then
    local ok, cx, cy = pcall(mm.GetCenter, mm)
    if ok and type(cx) == "number" and type(cy) == "number" then
        local hh = (mm:GetHeight() or 100) / 2
        defX = cx - ROW_W / 2
        defY = cy - hh - 92
    end
end

local row = SilveryxdUI:CreatePanel("menurow", "Menu Row", ROW_W, ROW_H, {
    shown = true, scale = 1.0, snapTo = nil,
    point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = defX, y = defY
})
row.title:Hide()
-- No resize grip on a button strip: drop it (ApplyPanelLayout skips a
-- nil grip, so the layout pass can never resurrect it).
if row.grip then pcall(row.grip.Hide, row.grip) end
row.grip = nil

local function RowOn()
    return type(row) == "table" and row:IsShown() == true
end

-- Sit the strip one level above the map so the buttons keep drawing
-- over it (the same strata/level read the old /sui button used).
local rowButtons = {}
local function SyncStrata()
    local m = getglobal("Minimap")
    if type(m) ~= "table" or type(m.GetFrameStratum) ~= "function" then
        return
    end
    local okS, st = pcall(m.GetFrameStratum, m)
    if okS and type(st) == "string" then
        pcall(row.SetFrameStrata, row, st)
    end
    local okL, ml = pcall(m.GetFrameLevel, m)
    if okL and type(ml) == "number" then
        pcall(row.SetFrameLevel, row, ml + 5)
    end
    local n = table.getn(rowButtons)
    for i = 1, n do
        pcall(rowButtons[i].SetFrameLevel, rowButtons[i], row:GetFrameLevel() + 2)
    end
end
SyncStrata()

-- ─── Round button factory ───────────────────────────────────────────
-- opts: icon = texture path, crop = center-crop that icon,
--       glyph = "?"-style center text, onClick, tip, tipLine.
local function MakeRoundBtn(slot, opts)
    local b = CreateFrame("Button", nil, row)
    b:SetWidth(BTN)
    b:SetHeight(BTN)
    b:SetPoint("CENTER", row, "CENTER", SlotX(slot) - ROW_W / 2, 0)
    b:SetFrameLevel(row:GetFrameLevel() + 2)
    table.insert(rowButtons, b)

    local face = b:CreateTexture(nil, "BACKGROUND")
    face:SetAllPoints(b)
    face:SetTexture(FACE_TEX)
    face:SetVertexColor(0.10, 0.12, 0.18, 0.95)
    local ring = b:CreateTexture(nil, "OVERLAY")
    ring:SetAllPoints(b)
    ring:SetTexture(RING_TEX)
    ring:SetVertexColor(1.0, 1.0, 1.0, 0)   -- hidden until hovered

    if opts.icon then
        local t = b:CreateTexture(nil, "ARTWORK")
        t:SetWidth(ICON_SIZE)
        t:SetHeight(ICON_SIZE)
        t:SetPoint("CENTER", b, "CENTER", 0, 0)
        t:SetTexture(opts.icon)
        if opts.crop then
            t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
    end
    if opts.glyph then
        local fs = b:CreateFontString(nil, "OVERLAY", nil)
        fs:SetAllPoints(b)
        fs:SetJustifyH("CENTER")
        fs:SetJustifyV("CENTER")
        fs:SetFont(FONT, 24, "")
        fs:SetShadowOffset(1, -1)
        fs:SetShadowColor(0, 0, 0, 1)
        fs:SetTextColor(0.85, 0.92, 1.0, 1.0)
        fs:SetText(opts.glyph)
    end

    local function setHover(h)
        if h then
            face:SetVertexColor(0.30, 0.40, 0.62, 0.98)
            ring:SetVertexColor(1.0, 1.0, 1.0, 1)
        else
            face:SetVertexColor(0.10, 0.12, 0.18, 0.95)
            ring:SetVertexColor(1.0, 1.0, 1.0, 0)   -- hidden when not hovered
        end
    end
    b:SetScript("OnEnter", function(self)
        setHover(true)
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(opts.tip)
            if opts.tipLine then
                GameTooltip:AddLine(opts.tipLine, 1, 1, 1)
            end
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function()
        setHover(false)
        if GameTooltip then
            GameTooltip:Hide()
        end
    end)
    if opts.onClick then
        b:RegisterForClicks("LeftButtonUp")
        b:SetScript("OnClick", function()
            opts.onClick()
        end)
    end
    return b
end

-- Slot 3: Current Talents (the panel opener lives in TalentView.lua).
-- The icon is a pre-cut circular button texture (transparent corners),
-- so it fills its round button with no extra masking.
MakeRoundBtn(3, {
    icon = TALENT_ICON,
    onClick = function()
        if SilveryxdUI and SilveryxdUI.ToggleTalentView then
            SilveryxdUI:ToggleTalentView()
        end
    end,
    tip = "|cffffd100Current Talents|r",
    tipLine = "Click to open / close the panel",
})

-- Slot 2: /sui (same toggle logic the old minimap button used).
MakeRoundBtn(2, {
    icon = SUI_ICON,
    onClick = function()
        local cfg = getglobal("SilveryxdUIConfigFrame")
        if cfg and type(cfg.IsShown) == "function" and cfg:IsShown() then
            cfg:Hide()
        else
            if SilveryxdUI and SilveryxdUI.UpdateConfigWindow then
                SilveryxdUI:UpdateConfigWindow()
            end
            if cfg then
                cfg:Show()
            end
        end
    end,
    tip = "|cff66ccffSilveryxdUI|r",
    tipLine = "Click to open Control Panel (/sui)",
})

-- Slot 1: the "?" button — opens the FAQ window (FaqWindow.lua).
MakeRoundBtn(1, {
    icon = QUESTION_ICON,
    onClick = function()
        if SilveryxdUI and SilveryxdUI.ToggleFaqWindow then
            SilveryxdUI:ToggleFaqWindow()
        end
    end,
    tip = "|cffffd100Help / FAQ|r",
    tipLine = "Click to open the FAQ",
})

-- ─── Old standalone button: hidden while the row is on ──────────────
-- The old /sui minimap button keeps working as the fallback: when the
-- row is turned OFF in /sui it is re-shown (and re-anchored through
-- the existing refresh). A guarded one-shot OnShow hook re-hides it
-- if anything re-Shows it while the row is on.
local oldMm = getglobal("SilveryxdUIMinimapButton")

local function ForceHiddenWhileRow(f)
    if type(f) ~= "table" then return end
    if f:IsShown() then
        pcall(f.Hide, f)
    end
    if not f.suiRowPinned and type(f.HookScript) == "function" then
        pcall(f.HookScript, f, "OnShow", function(self)
            if RowOn() then
                pcall(self.Hide, self)
            end
        end)
        f.suiRowPinned = true
    end
end

local lastRowOn = nil
local function RefreshRow()
    local on = RowOn()
    if on then
        ForceHiddenWhileRow(oldMm)
    elseif lastRowOn == true then
        -- The row just went OFF: the old standalone button comes back
        -- as the fallback.
        if oldMm then pcall(oldMm.Show, oldMm) end
        if SilveryxdUI and SilveryxdUI.RefreshMinimapButton then
            SilveryxdUI:RefreshMinimapButton()
        end
        if SilveryxdUI and SilveryxdUI.RefreshAllLayouts then
            SilveryxdUI:RefreshAllLayouts()
        end
    end
    lastRowOn = on
end

-- ─── Watch (0.5s) + zoning pause ────────────────────────────────────
local zoning = false
local evFrame = CreateFrame("Frame")
evFrame:RegisterEvent("PLAYER_LEAVING_WORLD")
evFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
evFrame:SetScript("OnEvent", function(self, ev)
    if ev == "PLAYER_LEAVING_WORLD" then
        zoning = true
    else
        zoning = false
    end
end)

local watchWait = 0
local watch = CreateFrame("Frame")
watch:SetScript("OnUpdate", function(self, elapsed)
    if zoning then return end
    watchWait = watchWait - (elapsed or 0)
    if watchWait > 0 then return end
    watchWait = WATCH_EVERY
    SyncStrata()
    RefreshRow()
end)

RefreshRow()
