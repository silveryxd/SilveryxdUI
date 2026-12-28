-- Addon Name: SilveryxdUI
-- File: Core.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.

SilveryxdUI = SilveryxdUI or {}
SilveryxdUIDB = SilveryxdUIDB or {}

local DEFAULTS = {
    locked = false,
    racialPickOnRun = true,
    hideDefaultHUD = true,
    bgAlpha = 0.85,
    cfgAlpha = 0.95,
    minimapPos = { point = "TOPLEFT", relPoint = "TOPLEFT", x = 2, y = -2 },
    grid = {
        enabled = false,
        size = 32,
    },
    theme = {
        btnBg     = { 0.14, 0.16, 0.22 },
        btnBorder = { 0.45, 0.55, 0.75 },
        btnHover  = { 0.24, 0.30, 0.42 },
    },
    levelUpBtn = {
        color = { 0.95, 0.72, 0.10 },
    },
    targetDebuffs = {
        enabled = true,
        side = "TOP",
    },
    plates = {
        enabled = true,
        clickThrough = true,
        showDebuffs = true,
        debuffSize = 16,
        elite = { 0.15, 0.85, 0.20 },
        guardian = { 0.20, 0.60, 1.00 },
        boss = { 0.68, 0.25, 0.95 },
    },
    partyMarks = {
        enabled = true,
        size = 34,
        yOffset = 22,
        showName = true,
        showSelf = false,
    },
    chestMarks = {
        enabled = true,
        size = 34,
        yOffset = 50,
    },
    spellCols = {
        tgt = true,
        rng = true,
        aoe = true,
        dur = true,
        cd  = true,
    },
    playerBar = {
        width = 165,
        hpMode = "both",
        showShieldText = true,
        shieldAlpha = 0.45,
        shieldMeshBright = 0.85,
        showBuffs = true,
        showSprint = true,
    },
    chat = {
        width = 380,
        height = 210,
        fontSize = 12,
        alwaysShow = false,
    },
    panels = {
        spells      = { shown = true, scale = 1.0, snapTo = nil,           snapSide = "BOTTOM", point = "CENTER",     relPoint = "CENTER",     x = -300, y = 0 },
        jewelry     = { shown = true, scale = 1.0, snapTo = "spells",      snapSide = "BOTTOM", point = "CENTER",     relPoint = "CENTER",     x = -300, y = -160 },
        run         = { shown = true, scale = 1.0, snapTo = nil,           snapSide = "BOTTOM", point = "CENTER",     relPoint = "CENTER",     x = 300,  y = 140 },
        crits       = { shown = true, scale = 1.0, snapTo = "run",         snapSide = "BOTTOM", point = "CENTER",     relPoint = "CENTER",     x = 300,  y = -145 },
        stats       = { shown = true, scale = 1.0, snapTo = nil,           snapSide = "BOTTOM", point = "CENTER",     relPoint = "CENTER",     x = 300,  y = -150 },
        playerbar   = { shown = true, scale = 1.0, snapTo = nil,           snapSide = "BOTTOM", point = "CENTER",     relPoint = "CENTER",     x = 0,    y = -95 },
        levelupbtn  = { shown = true, scale = 1.0, snapTo = nil,           snapSide = "BOTTOM", point = "CENTER",     relPoint = "CENTER",     x = 0,    y = 115 },
        dashhud     = { shown = true, scale = 1.0, snapTo = "playerhud",   snapSide = "LEFT",   point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 18,   y = 26 },
        playerhud   = { shown = true, scale = 1.0, snapTo = nil,           snapSide = "BOTTOM", point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 54,   y = 26 },
        skillbarhud = { shown = true, scale = 1.0, snapTo = "playerhud",   snapSide = "RIGHT",  point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 254,  y = 26 },
        targethud   = { shown = true, scale = 1.0, snapTo = "skillbarhud", snapSide = "RIGHT",  point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 476,  y = 26 },
    },
}

local function CopyDefaults(dst, src)
    if type(dst) ~= "table" then return end
    for k, v in pairs(src) do
        if type(v) == "table" then
            -- A saved value here may be a stray scalar (e.g. a string, or a
            -- frame object stored where a table belongs) — recurse only into
            -- a real table, replacing any non-table with a fresh one.
            if type(dst[k]) ~= "table" then
                dst[k] = {}
            end
            CopyDefaults(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

function SilveryxdUI:InitDB()
    SilveryxdUIDB = SilveryxdUIDB or {}
    CopyDefaults(SilveryxdUIDB, DEFAULTS)
    for id, cfg in pairs(SilveryxdUIDB.panels) do
        if cfg.snapTo == "none" or cfg.snapTo == false or cfg.snapTo == id then
            cfg.snapTo = nil
        end
        if not cfg.snapSide then
            cfg.snapSide = "BOTTOM"
        end
    end
end

function SilveryxdUI:Print(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffSilveryxdUI:|r " .. tostring(msg))
    end
end

function SilveryxdUI:FormatSpacedInt(n)
    local s = tostring(math.floor((tonumber(n) or 0) + 0.5))
    local out, len = "", string.len(s)
    for i = 1, len do
        out = out .. string.sub(s, i, i)
        local rem = len - i
        if rem > 0 and math.mod(rem, 3) == 0 then out = out .. " " end
    end
    return out
end

SilveryxdUI.themedButtons = {}

-- Crisp TrueType font + dark drop shadow for shared UI text (button labels, panel titles).
-- No "OUTLINE" flag (3.3.5a's outline bakes small text jagged); the shadow is applied at runtime instead.
local CORE_FONT = "Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf"
local function ApplyCoreFont(fs, size)
    if not fs then return end
    fs:SetFont(CORE_FONT, size or 11, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
end

function SilveryxdUI:StyleButton(b)
    if not b then return end
    local th = (SilveryxdUIDB and SilveryxdUIDB.theme) or DEFAULTS.theme
    local bg = b.isHover and (th.btnHover or DEFAULTS.theme.btnHover) or (th.btnBg or DEFAULTS.theme.btnBg)
    local bd = th.btnBorder or DEFAULTS.theme.btnBorder
    b:SetBackdropColor(bg[1], bg[2], bg[3], 0.95)
    b:SetBackdropBorderColor(bd[1], bd[2], bd[3], 1.0)
end

function SilveryxdUI:RefreshButtonTheme()
    for i = 1, table.getn(self.themedButtons) do
        self:StyleButton(self.themedButtons[i])
    end
    if self.RefreshLevelUpButton then
        self:RefreshLevelUpButton()
    end
end

if GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnShow", function(self)
        if SilveryxdUIDB and not SilveryxdUIDB.locked then
            self:Hide()
        end
    end)
end

function SilveryxdUI:CreateButton(parent, width, height, text)
    local b = CreateFrame("Button", nil, parent)
    if width then b:SetWidth(width) end
    if height then b:SetHeight(height) end
    b:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = false, edgeSize = 8,
        insets = { left = 2, right = 2, top = 2, bottom = 2 }
    })
    local lbl = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lbl:SetPoint("CENTER", b, "CENTER", 0, 0)
    lbl:SetText(text or "")
    ApplyCoreFont(lbl)
    b.label = lbl
    b.SetText = function(self, t) self.label:SetText(t or "") end
    b.GetText = function(self) return self.label:GetText() end

    b:HookScript("OnEnter", function(self)
        self.isHover = true
        SilveryxdUI:StyleButton(self)
    end)
    b:HookScript("OnLeave", function(self)
        self.isHover = false
        SilveryxdUI:StyleButton(self)
    end)

    self:StyleButton(b)
    table.insert(self.themedButtons, b)
    return b
end

local gridFrame = nil
local gridLines = {}

function SilveryxdUI:UpdateAlignmentGrid()
    local gCfg = SilveryxdUIDB and SilveryxdUIDB.grid
    if not gCfg or not gCfg.enabled then
        if gridFrame then gridFrame:Hide() end
        return
    end

    if not gridFrame then
        gridFrame = CreateFrame("Frame", "SilveryxdUI_AlignmentGrid", UIParent)
        gridFrame:SetAllPoints(UIParent)
        gridFrame:SetFrameStrata("BACKGROUND")
        gridFrame:SetFrameLevel(1)
    end

    for i = 1, table.getn(gridLines) do
        gridLines[i]:Hide()
    end

    local step = math.max(16, math.min(128, tonumber(gCfg.size) or 32))
    local sw = UIParent:GetWidth() or 1920
    local sh = UIParent:GetHeight() or 1080
    local halfW = sw / 2
    local halfH = sh / 2
    local idx = 0

    local function GetLine()
        idx = idx + 1
        if not gridLines[idx] then
            gridLines[idx] = gridFrame:CreateTexture(nil, "BACKGROUND")
        end
        return gridLines[idx]
    end

    local cx = GetLine()
    cx:ClearAllPoints()
    cx:SetWidth(2)
    cx:SetHeight(sh)
    cx:SetPoint("CENTER", gridFrame, "CENTER", 0, 0)
    cx:SetTexture(0.25, 0.85, 1.0, 0.65)
    cx:Show()

    local cy = GetLine()
    cy:ClearAllPoints()
    cy:SetWidth(sw)
    cy:SetHeight(2)
    cy:SetPoint("CENTER", gridFrame, "CENTER", 0, 0)
    cy:SetTexture(0.25, 0.85, 1.0, 0.65)
    cy:Show()

    local x = step
    while x < halfW do
        local isMajor = (math.mod(x, step * 4) == 0)
        local a = isMajor and 0.35 or 0.16
        local l1 = GetLine()
        l1:ClearAllPoints()
        l1:SetWidth(1)
        l1:SetHeight(sh)
        l1:SetPoint("CENTER", gridFrame, "CENTER", x, 0)
        l1:SetTexture(1, 1, 1, a)
        l1:Show()

        local l2 = GetLine()
        l2:ClearAllPoints()
        l2:SetWidth(1)
        l2:SetHeight(sh)
        l2:SetPoint("CENTER", gridFrame, "CENTER", -x, 0)
        l2:SetTexture(1, 1, 1, a)
        l2:Show()

        x = x + step
    end

    local y = step
    while y < halfH do
        local isMajor = (math.mod(y, step * 4) == 0)
        local a = isMajor and 0.35 or 0.16
        local l1 = GetLine()
        l1:ClearAllPoints()
        l1:SetWidth(sw)
        l1:SetHeight(1)
        l1:SetPoint("CENTER", gridFrame, "CENTER", 0, y)
        l1:SetTexture(1, 1, 1, a)
        l1:Show()

        local l2 = GetLine()
        l2:ClearAllPoints()
        l2:SetWidth(sw)
        l2:SetHeight(1)
        l2:SetPoint("CENTER", gridFrame, "CENTER", 0, -y)
        l2:SetTexture(1, 1, 1, a)
        l2:Show()

        y = y + step
    end

    gridFrame:Show()
end

SilveryxdUI.modules = {}
SilveryxdUI.moduleOrder = {}

function SilveryxdUI:RegisterModule(id, title, frame, defaultPos)
    DEFAULTS.panels[id] = DEFAULTS.panels[id] or defaultPos or { shown = true, scale = 1.0, snapTo = nil, snapSide = "BOTTOM", point = "CENTER", relPoint = "CENTER", x = 0, y = 0 }
    if SilveryxdUIDB and SilveryxdUIDB.panels then
        CopyDefaults(SilveryxdUIDB.panels, { [id] = DEFAULTS.panels[id] })
    end
    self.modules[id] = { id = id, title = title, frame = frame, defaultPos = DEFAULTS.panels[id] }
    table.insert(self.moduleOrder, id)
end

-- ─── Panel backdrop style (2026-12-19) ─────────────────────────────
-- Paints one panel's backdrop from its saved style:
--   fill alpha = panels[id].opacity (0.05 grid, default 0.85) when set,
--                otherwise the global bgAlpha —
--   border     = panels[id].border (default ON): (1,1,1,1) / (0,0,0,0).
-- SetBackdropColor/BorderColor touch ONLY the backdrop textures — the frame
-- is never SetAlpha'd, so all text, icons and bars stay 100% crisp.
-- Exempt (they own their look): ^meter panels keep the Damage Meter page
-- settings (meterPanelOp fill + "Window Border" toggle, re-asserted after
-- this pass); chat owns its auto-fading chrome (ChatBox.lua OnUpdate);
-- levelupbtn owns its gold fill/border (ApplyButtonColor, LevelUpButton.lua);
-- minimap owns its square border color (Minimap.lua ApplyBorder).
local OWN_STYLE = { chat = true, levelupbtn = true, minimap = true }

local function PaintPanelStyle(f, cfg, id)
    local isMeter = string.find(tostring(id), "^meter") ~= nil
    local a = SilveryxdUIDB.bgAlpha or 0.85
    if isMeter and tonumber(SilveryxdUIDB.meterPanelOp) then
        a = SilveryxdUIDB.meterPanelOp
    end
    if not isMeter and not OWN_STYLE[id] then
        local pOp = tonumber(cfg.opacity)
        if pOp then
            if pOp < 0 then pOp = 0 end
            if pOp > 1 then pOp = 1 end
            pOp = math.floor(pOp / 0.05 + 0.5) * 0.05   -- snap to the 5% grid
            a = pOp
        end
        if cfg.border == false then
            f:SetBackdropBorderColor(0, 0, 0, 0)
        else
            f:SetBackdropBorderColor(1, 1, 1, 1)
        end
    end
    f:SetBackdropColor(0.05, 0.05, 0.08, a)
end

function SilveryxdUI:ApplyPanelLayout(id)
    local mod = self.modules[id]
    local cfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels[id]
    if not mod or not cfg then return end
    local f = mod.frame

    if f.isDragging or f.isResizing then return end

    if not f.isCustomHUD then
        PaintPanelStyle(f, cfg, id)
    end
    if cfg.shown == false then
        f:Hide()
        return
    elseif not f:IsShown() then
        f:Show()
    end

    if cfg.snapTo == "none" or cfg.snapTo == false or cfg.snapTo == id then
        cfg.snapTo = nil
    end

    if f.grip then
        f.grip:SetFrameLevel(f:GetFrameLevel() + 10)
        if SilveryxdUIDB.locked or cfg.snapTo then f.grip:Hide() else f.grip:Show() end
    end

    local targetMod = cfg.snapTo and self.modules[cfg.snapTo] or nil
    local target = targetMod and targetMod.frame or nil
    if target and target:IsShown() and target ~= f then
        local side = cfg.snapSide or "BOTTOM"
        f:SetScale(target:GetScale())
        f:ClearAllPoints()
        if side == "TOP" then
            if not f.isCustomHUD then f:SetWidth(target:GetWidth()) end
            f:SetPoint("BOTTOMLEFT", target, "TOPLEFT", 0, -2)
        elseif side == "LEFT" then
            f:SetWidth(f.baseWidth or 235)
            f:SetPoint("BOTTOMRIGHT", target, "BOTTOMLEFT", -4, 0)
        elseif side == "RIGHT" then
            f:SetWidth(f.baseWidth or 235)
            f:SetPoint("BOTTOMLEFT", target, "BOTTOMRIGHT", 4, 0)
        else
            if not f.isCustomHUD then f:SetWidth(target:GetWidth()) end
            f:SetPoint("TOPLEFT", target, "BOTTOMLEFT", 0, 2)
        end
        return
    end

    f:SetScale((cfg.scale or 1.0) * (f.baseScale or 1.0))
    f:SetWidth(f.baseWidth or 235)
    f:ClearAllPoints()
    f:SetPoint(cfg.point or "CENTER", UIParent, cfg.relPoint or cfg.point or "CENTER", cfg.x or 0, cfg.y or 0)
end

function SilveryxdUI:RefreshAllLayouts()
    for i = 1, table.getn(self.moduleOrder) do
        self:ApplyPanelLayout(self.moduleOrder[i])
    end
end

-- Instant style-only refresh for one panel (2026-12-19): the /sui row
-- controls call this right after writing panels[id].border / .opacity.
-- Re-paints the backdrop from the saved values WITHOUT re-running the full
-- snap/drag/point layout pass.
function SilveryxdUI:ApplyPanelStyle(id)
    local mod = self.modules[id]
    local cfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels[id]
    if not mod or not cfg then return end
    local f = mod.frame
    if f.isDragging or f.isResizing then return end
    if not f.isCustomHUD then
        PaintPanelStyle(f, cfg, id)
    end
end

function SilveryxdUI:ResetAllDefaults()
    for id, mod in pairs(self.modules) do
        local def = mod.defaultPos
        local cfg = SilveryxdUIDB.panels[id]
        if def and cfg then
            cfg.shown = def.shown
            cfg.scale = def.scale
            cfg.snapTo = def.snapTo
            cfg.snapSide = def.snapSide or "BOTTOM"
            cfg.point = def.point
            cfg.relPoint = def.relPoint
            cfg.x = def.x
            cfg.y = def.y
        end
    end
    SilveryxdUIDB.racialPickOnRun = true
    SilveryxdUIDB.hideDefaultHUD = true
    SilveryxdUIDB.targetDebuffs = { enabled = true, side = "TOP" }
    SilveryxdUIDB.cfgAlpha = 0.95
    SilveryxdUIDB.minimapPos = { point = "TOPLEFT", relPoint = "TOPLEFT", x = 2, y = -2 }
    SilveryxdUIDB.grid = { enabled = false, size = 32 }
    SilveryxdUIDB.theme = {
        btnBg     = { 0.14, 0.16, 0.22 },
        btnBorder = { 0.45, 0.55, 0.75 },
        btnHover  = { 0.24, 0.30, 0.42 },
    }
    SilveryxdUIDB.levelUpBtn = {
        color = { 0.95, 0.72, 0.10 },
    }
    SilveryxdUIDB.spellCols = { tgt = true, rng = true, aoe = true, dur = true, cd = true }
    SilveryxdUIDB.playerBar = {
        width = 165,
        hpMode = "both",
        showShieldText = true,
        shieldAlpha = 0.45,
        shieldMeshBright = 0.85,
        showBuffs = true,
        showSprint = true,
    }
    SilveryxdUIDB.chat = { width = 380, height = 210, fontSize = 12, alwaysShow = false }
    SilveryxdUIDB.partyMarks = { enabled = true, size = 34, yOffset = 22, showName = true, showSelf = false }
    SilveryxdUIDB.chestMarks = { enabled = true, size = 34, yOffset = 50 }
    SilveryxdUIDB.plates.showDebuffs = true
    SilveryxdUIDB.plates.debuffSize = 16
    SilveryxdUIDB.plates.elite = { 0.15, 0.85, 0.20 }
    SilveryxdUIDB.plates.guardian = { 0.20, 0.60, 1.00 }
    SilveryxdUIDB.plates.boss = { 0.68, 0.25, 0.95 }
    self:RefreshButtonTheme()
    self:UpdateAlignmentGrid()
    if SilveryxdUI.LayoutTargetDebuffs then SilveryxdUI:LayoutTargetDebuffs() end
    if SilveryxdUI.ApplyDefaultHUDVisibility then SilveryxdUI:ApplyDefaultHUDVisibility() end
    if SilveryxdUI.RefreshMinimapButton then SilveryxdUI:RefreshMinimapButton() end
    if SilveryxdUI.UpdateSpellColumns then SilveryxdUI:UpdateSpellColumns() end
    if SilveryxdUI.UpdatePlayerBarStyle then SilveryxdUI:UpdatePlayerBarStyle() end
    if SilveryxdUI.RefreshChatBox then SilveryxdUI:RefreshChatBox() end
    if SilveryxdUI.RefreshPartyMarks then SilveryxdUI:RefreshPartyMarks() end
    if SilveryxdUI.RefreshChestMarks then SilveryxdUI:RefreshChestMarks() end
    self:RefreshAllLayouts()
end

function SilveryxdUI:CreatePanel(id, titleText, width, height, defaultPos)
    local f = CreateFrame("Frame", "SilveryxdUI_" .. id, UIParent)
    f.baseWidth = width or 235
    f:SetWidth(f.baseWidth); f:SetHeight(height or 120)
    f:SetClampedToScreen(true)
    f:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 }
    })
    f:SetBackdropColor(0.05, 0.05, 0.08, 0.85)
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")

    local grip = CreateFrame("Button", nil, f)
    grip:SetWidth(16); grip:SetHeight(16); grip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
    grip:SetFrameLevel(f:GetFrameLevel() + 10)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    f.grip = grip

    local startX, startScale = 0, 1
    grip:SetScript("OnMouseDown", function()
        local cfg = SilveryxdUIDB.panels[id]
        if SilveryxdUIDB.locked or (cfg and cfg.snapTo) then return end
        f.isResizing = true; startX = GetCursorPosition(); startScale = f:GetScale()
    end)
    grip:SetScript("OnMouseUp", function()
        if f.isResizing then
            f.isResizing = false
            local cfg = SilveryxdUIDB.panels[id]
            if cfg then cfg.scale = f:GetScale() end
            SilveryxdUI:RefreshAllLayouts()
        end
    end)
    grip:SetScript("OnUpdate", function()
        if f.isResizing then
            local newScale = math.max(0.6, math.min(2.0, startScale + (GetCursorPosition() - startX) / 250))
            f:SetScale(newScale)
        end
    end)

    f:SetScript("OnDragStart", function(self)
        local cfg = SilveryxdUIDB.panels[id]
        if SilveryxdUIDB.locked then return end
        if cfg and cfg.snapTo then
            cfg.snapTo = nil
            if SilveryxdUI.UpdateConfigWindow then SilveryxdUI:UpdateConfigWindow() end
        end
        self.isDragging = true
        if GameTooltip then GameTooltip:Hide() end
        self:StartMoving()
    end)
    f:SetScript("OnDragStop", function(self)
        self.isDragging = false
        self:StopMovingOrSizing()
        local cfg = SilveryxdUIDB.panels[id]
        if cfg then
            local p, _, rp, x, y = self:GetPoint()
            cfg.point, cfg.relPoint, cfg.x, cfg.y = p, rp, x, y
        end
        SilveryxdUI:RefreshAllLayouts()
    end)

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -8)
    title:SetText(titleText)
    ApplyCoreFont(title)
    f.title = title

    self:RegisterModule(id, titleText, f, defaultPos)
    return f
end





