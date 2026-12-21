-- Addon Name: SilveryxdUI
-- File: UnitSkillHUD.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.

local CLASS_COLORS = {
    WARRIOR     = { 0.78, 0.61, 0.43 },
    PALADIN     = { 0.96, 0.55, 0.73 },
    HUNTER      = { 0.67, 0.83, 0.45 },
    ROGUE       = { 1.00, 0.96, 0.41 },
    PRIEST      = { 1.00, 1.00, 1.00 },
    DEATHKNIGHT = { 0.77, 0.12, 0.23 },
    SHAMAN      = { 0.00, 0.44, 0.87 },
    MAGE        = { 0.25, 0.78, 0.92 },
    WARLOCK     = { 0.53, 0.53, 0.93 },
    DRUID       = { 1.00, 0.49, 0.04 },
}

local KIND_MAP = {
    elite = "elite", elitelair = "elite", rareelite = "elite", rare = "elite",
    miniboss = "elite", champion = "elite", subboss = "elite", commander = "elite",
    guardian = "guardian", guardianlair = "guardian",
    boss = "boss", worldboss = "boss", final = "boss", finalboss = "boss",
}

local TRASH_KINDS = {
    [""] = true, normal = true, trash = true, minion = true, swarm = true,
    critter = true, pet = true, totem = true, cache = true, partymember = true, downedpartymember = true,
}

local function CleanUnitName(raw)
    if not raw then return "" end
    local s = string.gsub(tostring(raw), "|c%x%x%x%x%x%x%x%x", "")
    s = string.gsub(s, "|r", "")
    s = string.gsub(s, "^%s+", "")
    s = string.gsub(s, "%s+$", "")
    return s
end

-- Compact HP formatting for long boss names: 1957501 -> "1.96M", 45231 -> "45.2K", 999 -> "999"
local function CompactHP(v)
    v = tonumber(v) or 0
    if v >= 1000000 then return string.format("%.2fM", v / 1000000) end
    if v >= 1000 then return string.format("%.1fK", v / 1000) end
    return string.format("%d", v)
end

-- Target tier classification + color — exact same logic as BossPlates.lua:
-- AZS_UnitKind -> NormalizeKind ("elite" | "guardian" | "boss" | trash), color from SilveryxdUIDB.plates[kind]
local TARGET_TIER_MAP = {
    elite = "elite", eliteLair = "elite", elitelair = "elite", rareelite = "elite",
    rareElite = "elite", rare = "elite", miniboss = "elite", champion = "elite",
    subboss = "elite", commander = "elite",
    guardian = "guardian", guardianLair = "guardian", guardianlair = "guardian",
    boss = "boss", worldboss = "boss", final = "boss", finalBoss = "boss", finalboss = "boss",
}
local TARGET_TRASH = {
    [""] = true, normal = true, trash = true, minion = true, swarm = true,
    critter = true, pet = true, totem = true, cache = true,
    partymember = true, downedpartymember = true,
}
local function TargetTier(unit)
    if not UnitExists(unit) then return nil end
    -- 1) BOSS FIRST: skull level (UnitLevel == -1) or worldboss ALWAYS means boss/purple,
    --    overriding the game's AZS_UnitKind (which reports the Heroic Training Dummy as elite).
    --    Mirrors BossPlates' skull -> boss signal; must win over the elite/guardian rules below.
    local classif = UnitClassification(unit) or "normal"
    local lvl = UnitLevel(unit) or 0
    if classif == "worldboss" or lvl == -1 then return "boss" end
    -- 2) Game's own classification (AZS_UnitKind), same KIND_MAP as BossPlates.lua
    if type(AZS_UnitKind) == "function" then
        local low = string.lower(tostring(AZS_UnitKind(unit) or ""))
        if TARGET_TIER_MAP[low] then return TARGET_TIER_MAP[low] end
        if not TARGET_TRASH[low] then
            if string.find(low, "boss") or string.find(low, "final") then return "boss" end
            if string.find(low, "guard") then return "guardian" end
            return "elite"
        end
    end
    -- 3) Non-skull tiers via vanilla classification (rare/rareelite -> guardian, elite -> elite)
    if classif == "rareelite" or classif == "rare" then return "guardian" end
    if classif == "elite" then return "elite" end
    return nil
end
local function TargetTierColor(unit)
    local tier = TargetTier(unit)
    if not tier then return nil end
    local pCfg = SilveryxdUIDB and SilveryxdUIDB.plates
    return (pCfg and pCfg[tier]) or { 0.68, 0.25, 0.95 }
end

-- Crisp TrueType font + dark drop shadow for all unit-frame text (Segoe UI Semibold).
-- No "OUTLINE" flag (3.3.5a's outline bakes small text jagged); the shadow is applied at runtime instead.
local HUD_FONT = "Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf"
local function ApplyHUDFont(fs, size)
    if not fs then return end
    fs:SetFont(HUD_FONT, size or 11, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
end

local function ExtractUnitIdFromGUID(guid)
    if not guid or type(guid) ~= "string" then return nil end
    local len = string.len(guid)
    if len < 6 then return nil end
    return tonumber(string.sub(guid, len - 5, len), 16)
end

local function GetOfficialUnitKind(unit)
    if type(AZS_UnitKind) == "function" and UnitExists(unit) then
        local raw = AZS_UnitKind(unit)
        local low = string.lower(tostring(raw or ""))
        if KIND_MAP[low] then return KIND_MAP[low] end
        if not TRASH_KINDS[low] then
            if string.find(low, "boss") or string.find(low, "final") then return "boss" end
            if string.find(low, "guard") then return "guardian" end
            return "elite"
        end
    end
    local classif = UnitClassification(unit) or "normal"
    local lvl = UnitLevel(unit) or 0
    if classif == "worldboss" or lvl == -1 then return "boss" end
    if classif == "rareelite" or classif == "rare" then return "guardian" end
    if classif == "elite" then return "elite" end
    return nil
end

local function GetUnitBarColor(unit)
    if UnitIsPlayer(unit) then
        local _, cls = UnitClass(unit)
        local c = cls and CLASS_COLORS[string.upper(cls)]
        if c then return c[1], c[2], c[3], "player" end
    end

    local pCfg = (SilveryxdUIDB and SilveryxdUIDB.plates) or {}
    local kind = GetOfficialUnitKind(unit)
    if kind == "boss" then
        local c = pCfg.boss or { 0.68, 0.25, 0.95 }
        return c[1], c[2], c[3], "boss"
    elseif kind == "guardian" then
        local c = pCfg.guardian or { 0.20, 0.60, 1.00 }
        return c[1], c[2], c[3], "guardian"
    elseif kind == "elite" then
        local c = pCfg.elite or { 0.15, 0.85, 0.20 }
        return c[1], c[2], c[3], "elite"
    end

    if UnitIsEnemy("player", unit) or UnitCanAttack("player", unit) then
        return 0.82, 0.24, 0.22, "enemy"
    elseif UnitIsFriend("player", unit) then
        return 0.18, 0.75, 0.25, "friend"
    end
    return 0.88, 0.68, 0.18, "neutral"
end

local function CreateBorderedBox(parent, w, h)
    local box = CreateFrame("Frame", nil, parent)
    if w then box:SetWidth(w) end
    if h then box:SetHeight(h) end
    box:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        tile = false, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 }
    })
    box:SetBackdropColor(0.06, 0.06, 0.08, 0.95)
    box:SetBackdropBorderColor(0, 0, 0, 1)
    return box
end

local ASSET_TEX = "Interface\\AddOns\\SilveryxdUI\\Assets\\"

local function CreateUnitHUD(id, title, isTarget, defaultPos)
    local RING_SZ = 76
    local NAME_H = 14
    local HP_H = 12
    local STRIP_H = 12
    local TOP_PAD = 18
    local BAR_OVERLAP = 12
    local TOTAL_W = 209
    local TOTAL_H = RING_SZ

    local p = SilveryxdUI:CreatePanel(id, title, TOTAL_W, TOTAL_H, defaultPos)
    p:SetFrameStrata("BACKGROUND")
    p:SetBackdrop(nil)
    p.title:Hide()
    p.isCustomHUD = true

    -- Portrait + gold ring: plain frame (no black background), overlaps the bar left edge
    local portBox = CreateFrame("Frame", nil, p)
    portBox:SetWidth(RING_SZ)
    portBox:SetHeight(RING_SZ)
    portBox:SetFrameLevel(10)
    if isTarget then
        portBox:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, 0)
    else
        portBox:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
    end

    -- Portrait fills the ring's inner circle edge-to-edge (ring inner rim = 92/128 of the box, per ring_portrait.tga)
    local portInset = (RING_SZ - RING_SZ * (92 / 128)) / 2
    local portTex = portBox:CreateTexture(nil, "ARTWORK")
    portTex:SetPoint("TOPLEFT", portBox, "TOPLEFT", portInset, -portInset)
    portTex:SetPoint("BOTTOMRIGHT", portBox, "BOTTOMRIGHT", -portInset, portInset)

    local ringTex = portBox:CreateTexture(nil, "OVERLAY")
    ringTex:SetAllPoints(portBox)
    ringTex:SetTexture(ASSET_TEX .. "ring_portrait")
    if isTarget then
        ringTex:SetTexCoord(1, 0, 0, 1)  -- mirror: diamond flair lands bottom-left (player ring: bottom-right)
    end

    -- Name plate strip (name + level / HP text on top)
    local plate = CreateFrame("Frame", nil, p)
    plate:SetHeight(NAME_H)
    if isTarget then
        plate:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -TOP_PAD)
        plate:SetPoint("TOPRIGHT", portBox, "TOPLEFT", BAR_OVERLAP, -TOP_PAD)
    else
        plate:SetPoint("TOPLEFT", portBox, "TOPRIGHT", -BAR_OVERLAP, -TOP_PAD)
        plate:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, -TOP_PAD)
    end
    local plateBg = plate:CreateTexture(nil, "BACKGROUND")
    plateBg:SetAllPoints(plate)
    plateBg:SetTexture(ASSET_TEX .. "plate_header")

    local lvlTxt = plate:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lvlTxt:SetPoint("LEFT", plate, "LEFT", 12, 0)
    lvlTxt:SetTextColor(0.92, 0.80, 0.45)
    ApplyHUDFont(lvlTxt)
    lvlTxt:SetText("")

    -- No level text on the plate: the name takes the full left side (target = red, player = gold)
    local nameTxt = plate:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    nameTxt:SetJustifyH("LEFT")
    ApplyHUDFont(nameTxt)
    if isTarget then
        nameTxt:SetTextColor(1.00, 0.35, 0.35)
    else
        nameTxt:SetTextColor(1.00, 0.82, 0.0)
    end
    nameTxt:SetPoint("LEFT", plate, "LEFT", isTarget and 8 or 12, 0)

    local hpTxt = plate:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hpTxt:SetPoint("RIGHT", plate, "RIGHT", -6, 0)
    hpTxt:SetJustifyH("RIGHT")
    ApplyHUDFont(hpTxt)

    local shieldTxt = plate:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    shieldTxt:SetPoint("BOTTOM", plate, "BOTTOM", 0, 1)
    shieldTxt:SetTextColor(0.82, 0.92, 1.0)
    ApplyHUDFont(shieldTxt)
    shieldTxt:SetText("")

    nameTxt:SetPoint("RIGHT", hpTxt, "LEFT", -6, 0)

    -- Health bar (below the plate, beside the portrait)
    local barTop = -(TOP_PAD + NAME_H + 2)
    local barBox = CreateFrame("Frame", nil, p)
    barBox:SetHeight(HP_H)
    if isTarget then
        barBox:SetPoint("TOPLEFT", p, "TOPLEFT", 0, barTop)
        barBox:SetPoint("TOPRIGHT", portBox, "TOPLEFT", BAR_OVERLAP, barTop)
    else
        barBox:SetPoint("TOPLEFT", portBox, "TOPRIGHT", -BAR_OVERLAP, barTop)
        barBox:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, barTop)
    end
    local barBg = barBox:CreateTexture(nil, "BACKGROUND")
    barBg:SetAllPoints(barBox)
    barBg:SetTexture(ASSET_TEX .. "bar_back", true)

    local hpBar = CreateFrame("StatusBar", nil, barBox)
    hpBar:SetPoint("TOPLEFT", barBox, "TOPLEFT", 1, -1)
    hpBar:SetPoint("BOTTOMRIGHT", barBox, "BOTTOMRIGHT", -1, 1)
    hpBar:SetStatusBarTexture(ASSET_TEX .. "bar_health", true)
    hpBar:SetStatusBarColor(1, 1, 1)
    hpBar:SetMinMaxValues(0, 100)
    hpBar:SetValue(100)

    -- Absorb shield: silver segment over the bar (left-anchored, width = shield ratio)
    local shieldWrap = CreateFrame("Frame", nil, hpBar)
    shieldWrap:SetPoint("TOPLEFT", hpBar, "TOPLEFT", 0, 0)
    shieldWrap:SetPoint("BOTTOMLEFT", hpBar, "BOTTOMLEFT", 0, 0)
    shieldWrap:SetWidth(1)
    shieldWrap:SetFrameLevel(hpBar:GetFrameLevel() + 1)
    shieldWrap:Hide()

    local shieldBg = shieldWrap:CreateTexture(nil, "ARTWORK")
    shieldBg:SetAllPoints(shieldWrap)
    shieldBg:SetTexture(0.18, 0.20, 0.24, 0.42)

    local shieldMesh = shieldWrap:CreateTexture(nil, "OVERLAY")
    shieldMesh:SetAllPoints(shieldWrap)
    shieldMesh:SetTexture(ASSET_TEX .. "bar_shield", true)
    shieldMesh:SetVertexColor(0.88, 0.92, 0.98, 0.55)
    shieldMesh:SetTexCoord(0, 8, 0, 2)

    local shieldCap = shieldWrap:CreateTexture(nil, "OVERLAY")
    shieldCap:SetWidth(2)
    shieldCap:SetPoint("TOPRIGHT", shieldWrap, "TOPRIGHT", 0, 0)
    shieldCap:SetPoint("BOTTOMRIGHT", shieldWrap, "BOTTOMRIGHT", 0, 0)
    shieldCap:SetTexture(0.95, 0.98, 1.0, 0.90)

    if isTarget then
        -- Dark metallic strip under the target health bar
        local strip = CreateFrame("Frame", nil, p)
        strip:SetHeight(STRIP_H)
        local stripTop = barTop - HP_H
        strip:SetPoint("TOPLEFT", p, "TOPLEFT", 0, stripTop)
        strip:SetPoint("TOPRIGHT", portBox, "TOPLEFT", BAR_OVERLAP, stripTop)
        local stripBg = strip:CreateTexture(nil, "BACKGROUND")
        stripBg:SetAllPoints(strip)
        stripBg:SetTexture(ASSET_TEX .. "bar_dark", true)
        p.strip = strip
    end

    if p.grip then
        p.grip:SetFrameLevel(p:GetFrameLevel() + 12)
    end

    p.portBox = portBox
    p.barBox = barBox
    p.barLeftX = isTarget and 0 or (RING_SZ - BAR_OVERLAP)
    p.buffX = isTarget and 0 or (RING_SZ - 4)
    p.plateTop = TOP_PAD
    p.portTex = portTex
    p.ringTex = ringTex
    p.plate = plate
    p.lvlTxt = lvlTxt
    p.hpBar = hpBar
    p.shieldWrap = shieldWrap
    p.shieldBg = shieldBg
    p.shieldMesh = shieldMesh
    p.shieldCap = shieldCap
    p.shieldTxt = shieldTxt
    p.nameTxt = nameTxt
    p.hpTxt = hpTxt
    p.unit = isTarget and "target" or "player"
    return p
end

local dashHUD = SilveryxdUI:CreatePanel("dashhud", "Dash / Sprint (HUD)", 32, 32, {
    shown = true, scale = 1.0, snapTo = "playerhud", snapSide = "LEFT", point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 18, y = 26
})
dashHUD:SetFrameStrata("BACKGROUND")
dashHUD:SetBackdrop(nil)
dashHUD.title:Hide()
dashHUD.isCustomHUD = true

local dashBox = CreateBorderedBox(dashHUD, 32, 32)
dashBox:SetAllPoints(dashHUD)

local dashIcon = dashBox:CreateTexture(nil, "ARTWORK")
dashIcon:SetPoint("TOPLEFT", dashBox, "TOPLEFT", 1, -1)
dashIcon:SetPoint("BOTTOMRIGHT", dashBox, "BOTTOMRIGHT", -1, 1)
dashIcon:SetTexture("Interface\\Icons\\Ability_Mount_Charger")
dashIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

local dashCDTxt = dashBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
dashCDTxt:SetPoint("CENTER", dashBox, "CENTER", 0, 0)
ApplyHUDFont(dashCDTxt, 12)

local MAX_DASH_DOTS = 4
local dashDots = {}
for i = 1, MAX_DASH_DOTS do
    local dot = dashHUD:CreateTexture(nil, "OVERLAY")
    dot:SetWidth(7)
    dot:SetHeight(7)
    dot:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
    dot:Hide()
    dashDots[i] = dot
end

if dashHUD.grip then
    dashHUD.grip:SetFrameLevel(dashHUD:GetFrameLevel() + 12)
end

local playerHUD = CreateUnitHUD("playerhud", "Player Frame (HUD)", false, {
    shown = true, scale = 1.0, snapTo = nil, snapSide = "BOTTOM", point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 54, y = 26
})

-- Dash icon: pinned right beside the portrait ring (right edge 6px left of the ring, vertically centered).
-- Anchored once at load; the layout hook below re-asserts the SAME anchor only when Core re-runs a
-- layout pass (login, drag/resize of any panel), so it always lands in the identical spot and never drifts.
local function ApplyDashStaticAnchor()
    if not playerHUD:IsShown() then return end
    local pt, rp = dashHUD:GetPoint(1)
    if pt == "RIGHT" and rp == playerHUD.portBox then return end
    dashHUD:ClearAllPoints()
    -- The ring's visible gold edge sits ~3.6px right of the box edge (transparent padding in the 128px .tga);
    -- -0.44 leaves a ~4px gap between the icon and the VISIBLE ring edge (matching the buff-to-bar gap)
    dashHUD:SetPoint("RIGHT", playerHUD.portBox, "LEFT", -0.44, 0)
end

local dashLayoutHooked = false
if SilveryxdUI and SilveryxdUI.ApplyPanelLayout then
    local baseApplyPanelLayout = SilveryxdUI.ApplyPanelLayout
    SilveryxdUI.ApplyPanelLayout = function(self, id)
        if id == "dashhud" then
            local dCfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.dashhud
            if dCfg and (type(dCfg.relPoint) ~= "string" or type(dCfg.point) ~= "string") then
                dCfg.point = "LEFT"
                dCfg.relPoint = "LEFT"
                dCfg.x = 120
                dCfg.y = 24
            end
            baseApplyPanelLayout(self, id)
            ApplyDashStaticAnchor()
        elseif id == "skillbarhud" then
            -- Snapped RIGHT to the Player Frame: vertically centered on the bar block with a ~6px gap
            -- (Core's default RIGHT snap bottom-aligns, which drops the bar low)
            local sCfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.skillbarhud
            if sCfg and sCfg.snapTo == "playerhud" and (sCfg.snapSide or "") == "RIGHT" and playerHUD:IsShown() then
                baseApplyPanelLayout(self, id)
                local sMod = SilveryxdUI.modules.skillbarhud
                if sMod and sMod.frame then
                    sMod.frame:ClearAllPoints()
                    sMod.frame:SetPoint("LEFT", playerHUD, "RIGHT", 6, 0)
                end
            else
                baseApplyPanelLayout(self, id)
            end
        elseif id == "targethud" then
            -- Snapped RIGHT (to the Skill Bar or the Player Frame): vertically centered on the bar block
            -- with the same ~6px gap (Core's default RIGHT snap bottom-aligns, so the frame sat too high)
            local tCfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.targethud
            local tSnapId = nil
            if tCfg and (tCfg.snapSide or "") == "RIGHT" then
                if tCfg.snapTo == "skillbarhud" and SilveryxdUI.modules.skillbarhud and SilveryxdUI.modules.skillbarhud.frame:IsShown() then
                    tSnapId = "skillbarhud"
                elseif tCfg.snapTo == "playerhud" and playerHUD:IsShown() then
                    tSnapId = "playerhud"
                end
            end
            baseApplyPanelLayout(self, id)
            if tSnapId then
                local tMod = SilveryxdUI.modules.targethud
                local rMod = SilveryxdUI.modules[tSnapId]
                if tMod and tMod.frame and rMod and rMod.frame then
                    tMod.frame:ClearAllPoints()
                    tMod.frame:SetPoint("LEFT", rMod.frame, "RIGHT", 6, 0)
                end
            end
        else
            baseApplyPanelLayout(self, id)
        end
    end
    dashLayoutHooked = true
end
ApplyDashStaticAnchor()

local XP_BAR_H = 12
local xpBox = CreateFrame("Frame", nil, playerHUD)
xpBox:SetHeight(XP_BAR_H)
xpBox:SetFrameLevel(playerHUD:GetFrameLevel() + 5)
local xpBg = xpBox:CreateTexture(nil, "BACKGROUND")
xpBg:SetAllPoints(xpBox)
xpBg:SetTexture(ASSET_TEX .. "bar_back", true)

local xpBar = CreateFrame("StatusBar", nil, xpBox)
xpBar:SetPoint("TOPLEFT", xpBox, "TOPLEFT", 1, -1)
xpBar:SetPoint("BOTTOMRIGHT", xpBox, "BOTTOMRIGHT", -1, 1)
xpBar:SetStatusBarTexture(ASSET_TEX .. "bar_xp", true)
xpBar:SetStatusBarColor(1, 1, 1)
xpBar:SetMinMaxValues(0, 100)
xpBar:SetValue(0)

local xpTxtLayer = CreateFrame("Frame", nil, xpBox)
xpTxtLayer:SetAllPoints(xpBar)
xpTxtLayer:SetFrameLevel(xpBar:GetFrameLevel() + 2)

local xpTxt = xpTxtLayer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
xpTxt:SetPoint("CENTER", xpTxtLayer, "CENTER", 0, 0)
ApplyHUDFont(xpTxt)
xpTxt:SetText("Lvl 1 • 0 / 100 (0%)")

local lastPlayerXPSide = nil
function SilveryxdUI:LayoutPlayerXPBar()
    local xpCfg = (SilveryxdUIDB and SilveryxdUIDB.playerXP) or { enabled = true, side = "BOTTOM" }
    local side = xpCfg.side or "BOTTOM"
    if xpCfg.enabled == false then
        xpBox:Hide()
        lastPlayerXPSide = "OFF"
        return
    end
    xpBox:Show()
    if lastPlayerXPSide == side then return end
    lastPlayerXPSide = side
    xpBox:ClearAllPoints()
    if side == "TOP" then
        xpBox:SetPoint("BOTTOMLEFT", playerHUD, "TOPLEFT", 0, -2)
        xpBox:SetPoint("BOTTOMRIGHT", playerHUD, "TOPRIGHT", 0, -2)
    else
        xpBox:SetPoint("TOPLEFT", playerHUD.barBox, "BOTTOMLEFT", 0, 0)
        xpBox:SetPoint("TOPRIGHT", playerHUD.barBox, "BOTTOMRIGHT", 0, 0)
    end
end

local skillHUD = SilveryxdUI:CreatePanel("skillbarhud", "Skill Bar (HUD)", 218, 32, {
    shown = true, scale = 1.0, snapTo = "playerhud", snapSide = "RIGHT", point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 254, y = 26
})
skillHUD:SetFrameStrata("BACKGROUND")
skillHUD:SetBackdrop(nil)
skillHUD.title:Hide()
skillHUD.isCustomHUD = true

local targetHUD = CreateUnitHUD("targethud", "Target Frame (HUD)", true, {
    shown = true, scale = 1.0, snapTo = "skillbarhud", snapSide = "RIGHT", point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 476, y = 26
})

local MAX_PLY_BUFFS = 10
local plyBuffs = {}
for i = 1, MAX_PLY_BUFFS do
    local pb = CreateBorderedBox(playerHUD, 20, 20)
    pb:SetFrameLevel(playerHUD:GetFrameLevel() + 6)
    pb:SetBackdropBorderColor(0.35, 0.72, 1.0, 1.0)
    pb:EnableMouse(true)

    pb.icon = pb:CreateTexture(nil, "ARTWORK")
    pb.icon:SetPoint("TOPLEFT", pb, "TOPLEFT", 1, -1)
    pb.icon:SetPoint("BOTTOMRIGHT", pb, "BOTTOMRIGHT", -1, 1)
    pb.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    pb.timer = pb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ApplyHUDFont(pb.timer)

    pb.count = pb:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    pb.count:SetPoint("BOTTOMRIGHT", pb, "BOTTOMRIGHT", 1, 0)
    ApplyHUDFont(pb.count)

    pb:SetScript("OnEnter", function(self)
        if not self.buffName or (SilveryxdUIDB and not SilveryxdUIDB.locked) then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        if self.buffIdx then
            GameTooltip:SetUnitBuff("player", self.buffIdx)
        else
            GameTooltip:SetText(self.buffName, 0.40, 0.85, 1.0)
        end
        GameTooltip:Show()
    end)
    pb:SetScript("OnLeave", function() GameTooltip:Hide() end)

    pb:Hide()
    plyBuffs[i] = pb
end

local lastPlayerBuffKey = nil
function SilveryxdUI:LayoutPlayerBuffs()
    local side = (SilveryxdUIDB and SilveryxdUIDB.playerBuffs and SilveryxdUIDB.playerBuffs.side) or "TOP"
    local xpCfg = (SilveryxdUIDB and SilveryxdUIDB.playerXP) or { enabled = true, side = "BOTTOM" }
    local xpOn = (xpCfg.enabled ~= false)
    local xpSide = xpCfg.side or "BOTTOM"
    local key = side .. ":" .. (xpOn and xpSide or "NONE")
    if lastPlayerBuffKey == key then return end
    lastPlayerBuffKey = key

    local buffY = -((playerHUD.plateTop or 18) - 6)
    if xpOn and xpSide == "TOP" then buffY = buffY - (XP_BAR_H + 4) end
    local botOffset = (xpOn and xpSide == "BOTTOM") and -(XP_BAR_H + 2) or -3

    for i = 1, MAX_PLY_BUFFS do
        local pb = plyBuffs[i]
        pb:ClearAllPoints()
        pb.timer:ClearAllPoints()
        if side == "BOTTOM" then
            pb:SetPoint("TOPLEFT", playerHUD.barBox, "BOTTOMLEFT", (i - 1) * 21, botOffset)
            pb.timer:SetPoint("TOP", pb, "BOTTOM", 0, -1)
        elseif side == "LEFT" then
            pb:SetPoint("RIGHT", playerHUD, "LEFT", -3 - (i - 1) * 21, 0)
            pb.timer:SetPoint("BOTTOM", pb, "TOP", 0, 1)
        elseif side == "RIGHT" then
            pb:SetPoint("LEFT", playerHUD, "RIGHT", 3 + (i - 1) * 21, 0)
            pb.timer:SetPoint("BOTTOM", pb, "TOP", 0, 1)
        else
            pb:SetPoint("BOTTOMLEFT", playerHUD, "TOPLEFT", (playerHUD.buffX or 0) + (i - 1) * 21, buffY)
            pb.timer:SetPoint("BOTTOM", pb, "TOP", 0, 1)
        end
    end
end

local MAX_TGT_DEBUFFS = 8
local tgtDebuffs = {}
for i = 1, MAX_TGT_DEBUFFS do
    local db = CreateBorderedBox(targetHUD, 20, 20)
    db:SetFrameLevel(targetHUD:GetFrameLevel() + 6)
    db:SetBackdropBorderColor(0.85, 0.20, 0.20, 1.0)
    db:EnableMouse(true)

    db.icon = db:CreateTexture(nil, "ARTWORK")
    db.icon:SetPoint("TOPLEFT", db, "TOPLEFT", 1, -1)
    db.icon:SetPoint("BOTTOMRIGHT", db, "BOTTOMRIGHT", -1, 1)
    db.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    db.timer = db:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ApplyHUDFont(db.timer)

    db.count = db:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    db.count:SetPoint("BOTTOMRIGHT", db, "BOTTOMRIGHT", 1, 0)
    ApplyHUDFont(db.count)

    db:SetScript("OnEnter", function(self)
        if not self.debuffName or (SilveryxdUIDB and not SilveryxdUIDB.locked) then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        if self.debuffIdx then
            GameTooltip:SetUnitDebuff("target", self.debuffIdx)
        else
            GameTooltip:SetText(self.debuffName, 1, 0.25, 0.25)
        end
        GameTooltip:Show()
    end)
    db:SetScript("OnLeave", function() GameTooltip:Hide() end)

    db:Hide()
    tgtDebuffs[i] = db
end

local lastDebuffSide = nil
function SilveryxdUI:LayoutTargetDebuffs()
    local side = (SilveryxdUIDB and SilveryxdUIDB.targetDebuffs and SilveryxdUIDB.targetDebuffs.side) or "TOP"
    if lastDebuffSide == side then return end
    lastDebuffSide = side
    for i = 1, MAX_TGT_DEBUFFS do
        local db = tgtDebuffs[i]
        db:ClearAllPoints()
        db.timer:ClearAllPoints()
        if side == "BOTTOM" then
            db:SetPoint("TOPLEFT", targetHUD, "BOTTOMLEFT", (i - 1) * 21, -3)
            db.timer:SetPoint("TOP", db, "BOTTOM", 0, -1)
        elseif side == "LEFT" then
            db:SetPoint("RIGHT", targetHUD, "LEFT", -3 - (i - 1) * 21, 0)
            db.timer:SetPoint("BOTTOM", db, "TOP", 0, 1)
        elseif side == "RIGHT" then
            db:SetPoint("LEFT", targetHUD, "RIGHT", 3 + (i - 1) * 21, 0)
            db.timer:SetPoint("BOTTOM", db, "TOP", 0, 1)
        else
            db:SetPoint("BOTTOMLEFT", targetHUD, "TOPLEFT", (targetHUD.buffX or 0) + (i - 1) * 21, -((targetHUD.plateTop or 18) - 6))
            db.timer:SetPoint("BOTTOM", db, "TOP", 0, 1)
        end
    end
end

local NUM_SLOTS = 7
local ICON_SZ = 32
local slots = {}

for i = 1, NUM_SLOTS do
    local box = CreateBorderedBox(skillHUD, ICON_SZ, ICON_SZ)
    box:SetPoint("BOTTOMLEFT", skillHUD, "BOTTOMLEFT", (i - 1) * (ICON_SZ - 1), 0)
    box:EnableMouse(true)
    box:RegisterForDrag("LeftButton")

    local icon = box:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", box, "TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local cdTxt = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    cdTxt:SetPoint("CENTER", box, "CENTER", 0, 0)
    cdTxt:SetShadowOffset(1, -1)

    local topRow = CreateFrame("Frame", nil, box)
    topRow:SetHeight(14)
    topRow:SetPoint("BOTTOMLEFT", box, "TOPLEFT", 0, 1)
    topRow:SetPoint("BOTTOMRIGHT", box, "TOPRIGHT", 0, 1)

    local durTxt = topRow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    durTxt:SetPoint("BOTTOM", topRow, "BOTTOM", 0, 0)
    durTxt:SetShadowOffset(1, -1)

    local botRow = CreateFrame("Frame", nil, box)
    botRow:SetHeight(14)
    botRow:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -1)
    botRow:SetPoint("TOPRIGHT", box, "BOTTOMRIGHT", 0, -1)

    local rankTxt = botRow:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    rankTxt:SetPoint("TOP", botRow, "TOP", 0, 0)
    rankTxt:SetShadowOffset(1, -1)

    box:SetScript("OnEnter", function(self)
        if SilveryxdUIDB and not SilveryxdUIDB.locked then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        if self.racialTitle then
            GameTooltip:SetText(self.racialTitle, 0.40, 0.85, 1.0)
            if self.racialState then
                GameTooltip:AddLine(self.racialState, 1, 0.82, 0)
            end
        elseif self.slotIndex then
            GameTooltip:SetAction(self.slotIndex)
        end
        GameTooltip:Show()
    end)
    box:SetScript("OnLeave", function() GameTooltip:Hide() end)

    box:SetScript("OnDragStart", function()
        local onDrag = skillHUD:GetScript("OnDragStart")
        if onDrag then onDrag(skillHUD) end
    end)
    box:SetScript("OnDragStop", function()
        local onStop = skillHUD:GetScript("OnDragStop")
        if onStop then onStop(skillHUD) end
    end)

    slots[i] = {
        box = box,
        icon = icon,
        cdTxt = cdTxt,
        rankTxt = rankTxt,
        durTxt = durTxt,
        lastStart = 0,
        lastRawCD = 0,
        lastRawAt = 0,
    }
end

if skillHUD.grip then
    skillHUD.grip:SetFrameLevel(skillHUD:GetFrameLevel() + 12)
end

local function SetHUDAlphaVisible(hud, visible)
    if hud.isAlphaVisible == visible then return end
    hud.isAlphaVisible = visible
    if visible then
        hud:SetAlpha(1)
        hud:EnableMouse(true)
        if hud.grip and SilveryxdUIDB and not SilveryxdUIDB.locked then
            hud.grip:Show()
        end
    else
        hud:SetAlpha(0)
        hud:EnableMouse(false)
        if hud.grip then
            hud.grip:Hide()
        end
    end
end

local spellIconCache = {}
local function ResolveDebuffIcon(spellId, rawIcon)
    if rawIcon and rawIcon ~= "" then
        if string.find(rawIcon, "\\", 1, true) then return rawIcon end
        return "Interface\\Icons\\" .. rawIcon
    end
    local id = tonumber(spellId) or 0
    if id > 0 then
        if spellIconCache[id] then return spellIconCache[id] end
        if GetSpellInfo then
            local _, _, icon = GetSpellInfo(id)
            if icon and icon ~= "" then
                spellIconCache[id] = icon
                return icon
            end
        end
    end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function CollectPlayerBuffs(now)
    local out = {}
    local seen = {}
    for i = 1, 32 do
        local bName, _, bTex, count, _, _, expTime = UnitBuff("player", i)
        if not bName then break end
        seen[string.lower(bName)] = true
        table.insert(out, {
            idx = i,
            name = bName,
            icon = bTex or "Interface\\Icons\\INV_Misc_QuestionMark",
            count = count or 1,
            rem = (expTime and expTime > now) and (expTime - now) or nil,
        })
    end
    if type(AZS_BUFFS) == "table" then
        for _, ab in pairs(AZS_BUFFS) do
            if type(ab) == "table" and tonumber(ab.spell) then
                local sp = tonumber(ab.spell)
                local spName = (type(AZS_SpellName) == "function") and AZS_SpellName(sp) or nil
                if spName and spName ~= "" and not seen[string.lower(spName)] then
                    seen[string.lower(spName)] = true
                    local left = tonumber(ab.left)
                    table.insert(out, {
                        name = spName,
                        icon = ResolveDebuffIcon(sp, ab.icon),
                        count = tonumber(ab.stacks) or 1,
                        rem = (left and left > 0) and left or nil,
                    })
                end
            end
        end
    end
    return out
end

local BUFF_PREVIEW_ICONS = {
    "Interface\\Icons\\Spell_Holy_PowerWordShield",
    "Interface\\Icons\\Spell_Nature_Regeneration",
    "Interface\\Icons\\Spell_Holy_MagicalSentry",
}

local function UpdatePlayerBuffs(unlocked, now)
    local pbCfg = (SilveryxdUIDB and SilveryxdUIDB.playerBuffs) or { enabled = true, side = "TOP" }
    if pbCfg.enabled == false then
        for i = 1, MAX_PLY_BUFFS do
            plyBuffs[i].buffIdx = nil
            plyBuffs[i].buffName = nil
            plyBuffs[i]:Hide()
        end
        return
    end

    SilveryxdUI:LayoutPlayerBuffs()

    local list = CollectPlayerBuffs(now)
    local shown = 0
    local limit = math.min(MAX_PLY_BUFFS, table.getn(list))
    if limit > 0 then
        for i = 1, limit do
            local b = list[i]
            shown = shown + 1
            local pb = plyBuffs[shown]
            pb.buffIdx = b.idx
            pb.buffName = b.name
            pb.icon:SetTexture(b.icon)
            pb.count:SetText((b.count and b.count > 1) and tostring(b.count) or "")
            if b.rem and b.rem > 0.05 then
                if b.rem >= 10 then
                    pb.timer:SetText(string.format("%ds", math.floor(b.rem + 0.5)))
                else
                    pb.timer:SetText(string.format("%.1fs", b.rem))
                end
            else
                pb.timer:SetText("")
            end
            pb:Show()
        end
    elseif unlocked then
        for i = 1, 3 do
            shown = shown + 1
            local pb = plyBuffs[shown]
            pb.buffIdx = nil
            pb.buffName = "Preview Buff"
            pb.icon:SetTexture(BUFF_PREVIEW_ICONS[i])
            pb.count:SetText("")
            pb.timer:SetText(string.format("%.1fs", 6.0 + i * 3.0))
            pb:Show()
        end
    end

    for i = shown + 1, MAX_PLY_BUFFS do
        plyBuffs[i].buffIdx = nil
        plyBuffs[i].buffName = nil
        plyBuffs[i]:Hide()
    end
end

local function CollectTargetDebuffs(now)
    local out = {}
    local seen = {}

    if type(AZS_DEBUFFS) == "table" then
        local tGuid = UnitGUID("target")
        local tUid = ExtractUnitIdFromGUID(tGuid)
        local tLowName = string.lower(CleanUnitName(UnitName("target") or ""))
        local atTime = tonumber(AZS_DEBUFFS_AT) or now
        local elapsedSincePacket = math.max(0, now - atTime)

        for _, d in pairs(AZS_DEBUFFS) do
            if type(d) == "table" then
                local uid = tonumber(d.id)
                local dName = d.unitName and string.lower(CleanUnitName(d.unitName)) or ""
                local matches = (tUid and uid and uid == tUid) or (not uid and dName ~= "" and dName == tLowName)
                if matches then
                    local perm = (tonumber(d.permanent) == 1)
                    local secs = tonumber(d.secs) or tonumber(d.duration) or 0
                    local rem = (not perm and secs > 0) and (secs - elapsedSincePacket) or 0
                    if perm or secs == 0 or rem > -0.2 then
                        local spId = tonumber(d.spell) or 0
                        local key = (spId > 0) and tostring(spId) or tostring(d.name or "")
                        if not seen[key] then
                            seen[key] = true
                            table.insert(out, {
                                name = d.name or "Debuff",
                                icon = ResolveDebuffIcon(spId, d.icon),
                                count = tonumber(d.stacks) or 1,
                                rem = (not perm and rem > 0) and rem or nil,
                            })
                        end
                    end
                end
            end
        end
    end

    if table.getn(out) == 0 then
        for i = 1, 32 do
            local dName, _, dTex, count, _, _, expTime = UnitDebuff("target", i)
            if not dName then break end
            table.insert(out, {
                idx = i,
                name = dName,
                icon = dTex or "Interface\\Icons\\INV_Misc_QuestionMark",
                count = count or 1,
                rem = (expTime and expTime > now) and (expTime - now) or nil,
            })
        end
    end

    return out
end

local PREVIEW_ICONS = {
    "Interface\\Icons\\Ability_Rogue_Rupture",
    "Interface\\Icons\\Spell_Shadow_ShadowWordPain",
    "Interface\\Icons\\Ability_Gouge",
}

local function UpdateTargetDebuffs(exists, unlocked, now)
    local tdCfg = (SilveryxdUIDB and SilveryxdUIDB.targetDebuffs) or { enabled = true, side = "TOP" }
    if tdCfg.enabled == false then
        for i = 1, MAX_TGT_DEBUFFS do
            tgtDebuffs[i].debuffIdx = nil
            tgtDebuffs[i].debuffName = nil
            tgtDebuffs[i]:Hide()
        end
        return
    end

    SilveryxdUI:LayoutTargetDebuffs()

    local shown = 0
    if exists then
        local list = CollectTargetDebuffs(now)
        local limit = math.min(MAX_TGT_DEBUFFS, table.getn(list))
        for i = 1, limit do
            local d = list[i]
            shown = shown + 1
            local db = tgtDebuffs[shown]
            db.debuffIdx = d.idx
            db.debuffName = d.name
            db.icon:SetTexture(d.icon)
            db.count:SetText((d.count and d.count > 1) and tostring(d.count) or "")
            if d.rem and d.rem > 0.05 then
                if d.rem >= 10 then
                    db.timer:SetText(string.format("%ds", math.floor(d.rem + 0.5)))
                else
                    db.timer:SetText(string.format("%.1fs", d.rem))
                end
            else
                db.timer:SetText("")
            end
            db:Show()
        end
    elseif unlocked then
        for i = 1, 3 do
            shown = shown + 1
            local db = tgtDebuffs[shown]
            db.debuffIdx = nil
            db.debuffName = "Preview Debuff"
            db.icon:SetTexture(PREVIEW_ICONS[i])
            db.count:SetText("")
            db.timer:SetText(string.format("%.1fs", 4.0 + i * 2.5))
            db:Show()
        end
    end

    for i = shown + 1, MAX_TGT_DEBUFFS do
        tgtDebuffs[i].debuffIdx = nil
        tgtDebuffs[i].debuffName = nil
        tgtDebuffs[i]:Hide()
    end
end

local function UpdatePlayerXPBar()
    SilveryxdUI:LayoutPlayerXPBar()
    if not xpBox:IsShown() then return end

    local xp = (type(AZS_RUN) == "table" and tonumber(AZS_RUN.xp)) or UnitXP("player") or 0
    local maxXp = (type(AZS_RUN) == "table" and tonumber(AZS_RUN.xpn)) or UnitXPMax("player") or 100
    local lvl = (type(AZS_RUN) == "table" and tonumber(AZS_RUN.lvl)) or UnitLevel("player") or 1
    if maxXp <= 0 then maxXp = 100 end
    if xp < 0 then xp = 0 end
    local pct = math.min(100, math.floor(((xp / maxXp) * 100) + 0.5))

    xpBar:SetMinMaxValues(0, maxXp)
    xpBar:SetValue(math.min(xp, maxXp))
    xpTxt:SetText(string.format("Lvl %d  •  %d / %d (%d%%)", lvl, xp, maxXp, pct))
end

local function UpdateUnitFrame(hud, now)
    local isTarget = (hud == targetHUD)
    local id = isTarget and "targethud" or "playerhud"
    local cfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels[id]
    if cfg and cfg.shown == false then
        hud:Hide()
        if not isTarget then
            xpBox:Hide()
            for i = 1, MAX_PLY_BUFFS do plyBuffs[i]:Hide() end
        end
        return
    end
    if not hud:IsShown() then
        hud:Show()
    end

    local unit = hud.unit
    local exists = UnitExists(unit)
    local unlocked = SilveryxdUIDB and not SilveryxdUIDB.locked
    if not exists and not unlocked then
        SetHUDAlphaVisible(hud, false)
        if isTarget then
            UpdateTargetDebuffs(false, false, now)
        else
            xpBox:Hide()
            for i = 1, MAX_PLY_BUFFS do plyBuffs[i]:Hide() end
        end
        return
    end
    SetHUDAlphaVisible(hud, true)

    if exists then
        SetPortraitTexture(hud.portTex, unit)
        local hp = UnitHealth(unit) or 0
        local maxHp = UnitHealthMax(unit) or 1
        if maxHp <= 0 then maxHp = 1 end
        local pct = math.floor(((hp / maxHp) * 100) + 0.5)
        if isTarget then
            local tierCol = TargetTierColor(unit)
            if tierCol then
                -- Tier unit: plain bar + exact BossPlates tier color (green/blue/purple)
                hud.hpBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
                hud.hpBar:SetStatusBarColor(tierCol[1], tierCol[2], tierCol[3])
            else
                hud.hpBar:SetStatusBarTexture(ASSET_TEX .. "bar_health", true)
                hud.hpBar:SetStatusBarColor(1, 1, 1)
            end
        else
            hud.hpBar:SetStatusBarTexture(ASSET_TEX .. "bar_health", true)
            hud.hpBar:SetStatusBarColor(1, 1, 1)
        end
        hud.hpBar:SetMinMaxValues(0, maxHp)
        hud.hpBar:SetValue(hp)
        hud.nameTxt:SetText(CleanUnitName(UnitName(unit)) or unit)

        if not isTarget then
            local shield = (type(AZS_RUN) == "table" and tonumber(AZS_RUN.sh)) or 0
            local pbCfg = (SilveryxdUIDB and SilveryxdUIDB.playerBar) or {}
            local showShield = (pbCfg.showShieldText ~= false)
            local bgAlpha = tonumber(pbCfg.shieldBgAlpha) or 0.42
            local meshBright = tonumber(pbCfg.shieldMeshBright) or 0.88
            local totalHP = hp + math.max(0, shield)
            local hpMode = (SilveryxdUIDB and SilveryxdUIDB.playerBar and SilveryxdUIDB.playerBar.hpMode) or "both"
            if hpMode == "off" then
                hud.hpTxt:SetText("")
            elseif hpMode == "num" then
                hud.hpTxt:SetText(string.format("%d", totalHP))
            elseif hpMode == "pct" then
                hud.hpTxt:SetText(string.format("%d%%", pct))
            else
                hud.hpTxt:SetText(string.format("%d | %d%%", totalHP, pct))
            end
            hud.shieldTxt:SetText("")
            if shield > 0 and showShield then
                local barW = hud.hpBar:GetWidth() or 163
                local ratio = math.min(1.0, shield / maxHp)
                local w = math.max(4, barW * ratio)
                hud.shieldWrap:SetWidth(w)
                hud.shieldBg:SetTexture(0.18, 0.20, 0.24, bgAlpha)
                hud.shieldMesh:SetVertexColor(meshBright, math.min(1, meshBright + 0.04), math.min(1, meshBright + 0.10), math.min(1, meshBright * 0.70))
                hud.shieldMesh:SetTexCoord(0, math.max(1, w / 16), 0, 2)
                hud.shieldWrap:Show()
            else
                hud.shieldWrap:Hide()
            end
            UpdatePlayerXPBar()
            UpdatePlayerBuffs(unlocked, now)
        else
            hud.hpTxt:SetText(CompactHP(hp) .. " | " .. pct .. "%")
            UpdateTargetDebuffs(true, unlocked, now)
        end
    else
        SetPortraitTexture(hud.portTex, "player")
        local c = (SilveryxdUIDB and SilveryxdUIDB.plates and SilveryxdUIDB.plates.boss) or { 0.68, 0.25, 0.95 }
        hud.hpBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        hud.hpBar:SetStatusBarColor(c[1], c[2], c[3])
        hud.hpBar:SetMinMaxValues(0, 100)
        hud.hpBar:SetValue(100)
        hud.nameTxt:SetText("Target Preview")
        hud.hpTxt:SetText("100 | 100%")
        if not isTarget then
            hud.shieldTxt:SetText("")
            hud.shieldWrap:Hide()
            UpdatePlayerXPBar()
            UpdatePlayerBuffs(unlocked, now)
        else
            UpdateTargetDebuffs(false, unlocked, now)
        end
    end
end

local function UpdateDashHUD(now)
    local cfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.dashhud
    if cfg and cfg.shown == false then
        dashHUD:Hide()
        return
    end
    if not dashHUD:IsShown() then
        dashHUD:Show()
    end

    local curCharges = 2
    local maxCharges = 2
    local rem = 0

    if type(AZS_DASH) == "table" and AZS_DASH.seen then
        curCharges = tonumber(AZS_DASH.n) or 0
        maxCharges = math.max(1, math.min(MAX_DASH_DOTS, tonumber(AZS_DASH.m) or 2))
        local at = tonumber(AZS_DASH.at) or 0
        local cd = tonumber(AZS_DASH.cd) or 0
        local rc = tonumber(AZS_DASH.rc) or cd
        if curCharges <= 0 and at > 0 and cd > 0 then
            rem = (at + cd) - now
        elseif curCharges < maxCharges and at > 0 and rc > 0 then
            rem = (at + rc) - now
        end
    end

    local totalW = maxCharges * 7 + (maxCharges - 1) * 3
    local startX = -totalW / 2
    for i = 1, MAX_DASH_DOTS do
        local dot = dashDots[i]
        if i <= maxCharges then
            dot:ClearAllPoints()
            dot:SetPoint("TOPLEFT", dashBox, "BOTTOM", startX + (i - 1) * 10, -2)
            if i <= curCharges then
                dot:SetVertexColor(0.95, 0.80, 0.20, 1.0)
            else
                dot:SetVertexColor(0.30, 0.30, 0.35, 0.65)
            end
            dot:Show()
        else
            dot:Hide()
        end
    end

    if rem > 0.05 then
        if curCharges <= 0 then
            dashIcon:SetVertexColor(0.45, 0.45, 0.45, 1)
            dashCDTxt:SetTextColor(1.0, 0.25, 0.25)
        else
            dashIcon:SetVertexColor(0.80, 0.80, 0.80, 1)
            dashCDTxt:SetTextColor(1.0, 0.92, 0.45)
        end
        dashCDTxt:SetText(string.format("%.1f", rem))
    else
        dashIcon:SetVertexColor(1, 1, 1, 1)
        dashCDTxt:SetText("")
    end
end

local function BuildActivePlayerBuffMap(now)
    local byName, byTex, list = {}, {}, {}
    for j = 1, 32 do
        local bName, _, bTex, _, _, dur, expTime = UnitBuff("player", j)
        if not bName then break end
        local rem = (expTime and expTime > now) and (expTime - now) or nil
        if rem then
            byName[string.lower(bName)] = rem
            if bTex then byTex[string.lower(bTex)] = rem end
        end
        table.insert(list, {
            name = bName,
            lowName = string.lower(bName),
            tex = bTex,
            lowTex = bTex and string.lower(bTex) or "",
            dur = tonumber(dur) or 0,
            expTime = tonumber(expTime) or 0,
            rem = rem,
        })
    end
    return byName, byTex, list
end

local function NormalizeTotemName(raw)
    local s = string.lower(CleanUnitName(raw or ""))
    s = string.gsub(s, "%s*%(rank%s*%d+%)", "")
    s = string.gsub(s, "%s+[ivx]+$", "")
    s = string.gsub(s, "%s+%d+$", "")
    s = string.gsub(s, "^%s+", "")
    s = string.gsub(s, "%s+$", "")
    return s
end

local function BuildActiveTotemCounts()
    local bySpell, byName = {}, {}
    local runNow = (type(AZS_RUN) == "table" and tonumber(AZS_RUN.t)) or 0
    if type(AZS_TOTEMS) == "table" then
        for _, t in pairs(AZS_TOTEMS) do
            if type(t) == "table" then
                local cnt = tonumber(t.count) or 0
                local ends = tonumber(t.ends) or 0
                if cnt > 0 and (ends <= 0 or runNow <= 0 or ends > runNow) then
                    local spId = tonumber(t.spell) or 0
                    if spId > 0 then
                        bySpell[spId] = (bySpell[spId] or 0) + cnt
                    end
                    local norm = NormalizeTotemName(t.name or "")
                    if norm ~= "" then
                        byName[norm] = (byName[norm] or 0) + cnt
                    end
                end
            end
        end
    end
    return bySpell, byName
end

local function FormatCDValue(rem)
    if rem >= 10 then
        return tostring(math.floor(rem + 0.5))
    else
        return string.format("%.1f", rem)
    end
end

local function GetSlotCooldownRemaining(i, s, entry, spellName, now)
    local cdMax = (type(entry) == "table" and tonumber(entry.cdmax)) or nil
    local start, dur, enable = GetActionCooldown(i)
    if (not enable or enable ~= 1 or not start or start <= 0 or not dur or dur <= 1.5) and spellName and spellName ~= "" and GetSpellCooldown then
        start, dur, enable = GetSpellCooldown(spellName)
    end
    if enable == 1 and start and start > 0 and dur and dur > 1.5 then
        local effectiveDur = (cdMax and cdMax > 0) and math.min(dur, cdMax) or dur
        local rem = (start + effectiveDur) - now
        if rem > 0 then
            return rem
        end
    end
    if type(entry) == "table" then
        local rawCD = tonumber(entry.cd) or tonumber(entry.rem) or 0
        if rawCD > 0 then
            if cdMax and cdMax > 0 then rawCD = math.min(rawCD, cdMax) end
            return rawCD
        end
    end
    return 0
end

local RACIAL_DEFS = {
    ["perception"]            = { cycle = 30.0, dur = 10.0, icon = "Interface\\Icons\\Spell_Nature_Sleep" },
    ["blood fury"]            = { cycle = 40.0, dur = 12.0, icon = "Interface\\Icons\\Racial_Orc_BerserkerStrength" },
    ["berserking"]            = { cycle = 35.0, dur = 10.0, icon = "Interface\\Icons\\Racial_Troll_Berserk", reqId = 26297 },
    ["stoneform"]             = { cycle = 30.0, dur = 0.0,  icon = "Interface\\Icons\\Spell_Shadow_UnholyStrength" },
    ["will of the forsaken"]  = { cycle = 60.0, dur = 4.0,  icon = "Interface\\Icons\\Spell_Shadow_RaiseDead" },
    ["shadowmeld"]            = { cycle = 60.0, dur = 3.0,  icon = "Interface\\Icons\\Ability_Ambush" },
    ["darkflight"]            = { cycle = 30.0, dur = 6.0,  icon = "Interface\\Icons\\Ability_Druid_Dash" },
    ["dash"]                  = { cycle = 30.0, dur = 6.0,  icon = "Interface\\Icons\\Ability_Druid_Dash" },
    ["war stomp"]             = { cycle = 15.0, dur = 0.0,  icon = "Interface\\Icons\\Ability_WarStomp" },
    ["warstomp"]              = { cycle = 15.0, dur = 0.0,  icon = "Interface\\Icons\\Ability_WarStomp" },
    ["quaking palm"]          = { cycle = 20.0, dur = 0.0,  icon = "Interface\\Icons\\Ability_Druid_Bash" },
    ["escape artist"]         = { cycle = 20.0, dur = 0.0,  icon = "Interface\\Icons\\Ability_Rogue_Trip" },
    ["arcane torrent"]        = { cycle = 25.0, dur = 0.0,  icon = "Interface\\Icons\\Spell_Shadow_Teleport" },
    ["gift of the naaru"]     = { cycle = 60.0, dur = 5.0,  icon = "Interface\\Icons\\Spell_Holy_HolyProtection" },
    ["rocket jump"]           = { cycle = 70.0, dur = 3.0,  icon = "Interface\\Icons\\INV_Gizmo_RocketBoot_01" },
    ["every man for himself"] = { cycle = 35.0, dur = 0.0,  icon = "Interface\\Icons\\Spell_Shadow_Charm" },
}

local RUNE_SPELL_IDS = {
    [24378] = true,
    [23505] = true,
    [23493] = true,
    [22734] = true,
}

local learnedRacialCycle = {}
local racialState = nil
local lastRunT = 0
local racialLastClock = nil

local function TriggerRacialProc(spellName, iconPath, now)
    local low = string.lower(spellName)
    local def = RACIAL_DEFS[low]
    if not def then return end

    local cycle = learnedRacialCycle[low] or def.cycle
    if racialState and racialState.lowName == low and racialState.procAt then
        local elapsedSinceLast = now - racialState.procAt
        if elapsedSinceLast < 3.0 then
            return
        elseif elapsedSinceLast >= 14.0 and elapsedSinceLast <= 60.0 then
            cycle = elapsedSinceLast
            learnedRacialCycle[low] = cycle
        end
    end
    racialState = {
        name = spellName,
        lowName = low,
        icon = iconPath or def.icon,
        procAt = now,
        activeEnd = (def.dur > 0) and (now + def.dur) or 0,
        cycleLen = cycle,
        cycleEnd = now + cycle,
        isBuffPresent = true,
    }
end

local combatWatcher = CreateFrame("Frame")
combatWatcher:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
combatWatcher:SetScript("OnEvent", function(_, _, _, subEvent, srcGUID, _, _, _, _, _, spellId, spellName)
    if srcGUID ~= UnitGUID("player") or not spellName then return end
    if subEvent ~= "SPELL_CAST_SUCCESS" and subEvent ~= "SPELL_AURA_APPLIED" and subEvent ~= "SPELL_DAMAGE" and subEvent ~= "SPELL_MISSED" then
        return
    end
    local sId = tonumber(spellId) or 0
    if RUNE_SPELL_IDS[sId] then return end
    local low = string.lower(spellName)
    local def = RACIAL_DEFS[low]
    if not def then return end
    if def.reqId and sId > 0 and sId ~= def.reqId then return end
    TriggerRacialProc(spellName, def.icon, GetTime())
end)

-- ── Racial picker ────────────────────────────────────────────────
-- Icon grid shown on new run. Click a racial to place it in slot 7.
-- Trigger-based racials start Ready; timer-based start with their
-- cooldown already running from run start (AZS_RUN.t).

local RACIAL_PICKER = {
    { key = "will of the forsaken", label = "Will of the Forsaken", trigger = true  },
    { key = "shadowmeld",           label = "Shadowmeld",           trigger = true  },
    { key = "gift of the naaru",    label = "Gift of the Naaru",    trigger = true  },
    { key = "rocket jump",          label = "Rocket Jump",          trigger = true  },
    { key = "perception",           label = "Perception",           trigger = false },
    { key = "blood fury",           label = "Blood Fury",           trigger = false },
    { key = "berserking",           label = "Berserking",           trigger = false },
    { key = "darkflight",           label = "Darkflight",           trigger = false },
    { key = "stoneform",            label = "Stoneform",            trigger = false },
    { key = "war stomp",            label = "War Stomp",            trigger = false },
    { key = "escape artist",        label = "Escape Artist",        trigger = false },
    { key = "arcane torrent",       label = "Arcane Torrent",       trigger = false },
    { key = "quaking palm",         label = "Quaking Palm",         trigger = false },
}

local racialPickerFrame = nil

-- Same raw-line field parser as LootTracker.lua's ExtractRawFields (local there).
local function ExtractRacialRawFields(raw, baseFields)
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

local function FindPickerEntry(key)
    for i = 1, table.getn(RACIAL_PICKER) do
        if RACIAL_PICKER[i].key == key then return i end
    end
    return nil
end

-- Rebuild racialState from the saved pick (SilveryxdUIDB.racialPick) so slot 7 is
-- restored after a /reload. Timer-based racials resume their cooldown from the run
-- clock, exactly as at selection time.
local function ReseedRacialFromSaved()
    local saved = (type(SilveryxdUIDB) == "table") and SilveryxdUIDB.racialPick or nil
    if type(saved) ~= "table" or type(saved.key) ~= "string" then return false end
    local idx = FindPickerEntry(saved.key)
    if not idx then return false end
    local entry = RACIAL_PICKER[idx]
    local def = RACIAL_DEFS[entry.key]
    if not def then return false end
    local now = GetTime()
    local runT = (type(AZS_RUN) == "table" and tonumber(AZS_RUN.t)) or 0
    local remainingCD = 0
    if not entry.trigger then
        remainingCD = math.max(0, def.cycle - runT)
    end
    racialState = {
        name          = entry.label,
        lowName       = entry.key,
        icon          = def.icon,
        procAt        = now,
        activeEnd     = 0,
        cycleLen      = def.cycle,
        cycleEnd      = now + remainingCD,
        isBuffPresent = false,
    }
    return true
end

-- True when the saved pick still belongs to the CURRENT run (so it can be restored
-- silently instead of re-prompting). Two independent checks:
--  1. run id: the pick's run must match the last known run id (SilveryxdUIDB.racialRunId,
--     set from AZSZONE's `run`, stable all the run through and after a /reload).
--  2. run clock: the pick was made at run-clock `at`; within a run the clock only
--     advances, so the clock being >2s behind `at` means a new run started.
local function RacialPickIsCurrent(curRunT)
    local saved = (type(SilveryxdUIDB) == "table") and SilveryxdUIDB.racialPick or nil
    if type(saved) ~= "table" or type(saved.key) ~= "string" or saved.key == "" then return false end
    local runId = (type(SilveryxdUIDB.racialRunId) == "string" and SilveryxdUIDB.racialRunId) or ""
    local pickRun = (type(saved.run) == "string" and saved.run) or ""
    if runId ~= "" and (pickRun == "" or (pickRun ~= "noid" and runId ~= pickRun)) then return false end
    local at = tonumber(saved.at) or 0
    if curRunT > 0 and at > 0 and curRunT + 2 < at then return false end
    return true
end

-- New run: the saved pick is from the previous run and no longer applies.
local function RacialNewRun()
    if type(SilveryxdUIDB) == "table" then SilveryxdUIDB.racialPick = nil end
    racialState = nil
    if racialPickerFrame and racialPickerFrame:IsShown() then
        racialPickerFrame:Hide()
    end
end

local function SelectRacialFromPicker(idx)
    local entry = RACIAL_PICKER[idx]
    if not entry then return end
    if not RACIAL_DEFS[entry.key] then return end
    -- Persist the pick for this run (SavedVariables survive a /reload), so the picker
    -- does NOT re-appear on reload and slot 7 is restored from here.
    if type(SilveryxdUIDB) == "table" then
        local runId = (type(SilveryxdUIDB.racialRunId) == "string" and SilveryxdUIDB.racialRunId) or ""
        SilveryxdUIDB.racialPick = {
            run = (runId ~= "") and runId or "noid",
            key = entry.key,
            at  = (type(AZS_RUN) == "table" and tonumber(AZS_RUN.t)) or 0,
        }
    end
    ReseedRacialFromSaved()
    if racialPickerFrame then racialPickerFrame:Hide() end
end

local function BuildRacialPicker()
    if racialPickerFrame then return end

    local ICON  = 36
    local GAP   = 6
    local COLS  = 4
    local PAD   = 12
    local TITLE = 26

    local count = table.getn(RACIAL_PICKER)
    local rows  = math.ceil(count / COLS)
    local w = COLS * ICON + (COLS - 1) * GAP + PAD * 2
    local h = rows * ICON + (rows - 1) * GAP + PAD * 2 + TITLE

    local f = CreateFrame("Frame", "SilveryxdRacialPicker", UIParent)
    f:SetWidth(w)
    f:SetHeight(h)
    f:SetPoint("CENTER")
    f:SetFrameStrata("MEDIUM")

    local border = f:CreateTexture(nil, "BORDER")
    border:SetAllPoints(f)
    border:SetTexture("Interface\\Buttons\\WHITE8X8")
    border:SetColorTexture(0.18, 0.18, 0.22, 1)

    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    bg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
    bg:SetTexture("Interface\\Buttons\\WHITE8X8")
    bg:SetColorTexture(0.07, 0.07, 0.09, 0.97)

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    title:SetPoint("TOP", f, "TOP", 0, -8)
    title:SetText("Choose Racial")

    for i = 1, count do
        local entry = RACIAL_PICKER[i]
        local def = RACIAL_DEFS[entry.key]
        if not def then break end

        local col = math.mod(i - 1, COLS)
        local row = math.floor((i - 1) / COLS)
        local x = PAD + col * (ICON + GAP)
        local y = -(TITLE + PAD + row * (ICON + GAP))

        local btn = CreateFrame("Button", "SilveryxdRacialBtn" .. i, f)
        btn:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
        btn:SetWidth(ICON)
        btn:SetHeight(ICON)

        local btnBg = btn:CreateTexture(nil, "BACKGROUND")
        btnBg:SetAllPoints(btn)
        btnBg:SetTexture("Interface\\Buttons\\WHITE8X8")
        btnBg:SetColorTexture(0.13, 0.13, 0.16, 1)

        local icon = btn:CreateTexture(nil, "OVERLAY")
        icon:SetPoint("CENTER", btn, "CENTER", 0, 0)
        icon:SetWidth(ICON - 6)
        icon:SetHeight(ICON - 6)
        icon:SetTexture(def.icon)

        btn._bg = btnBg
        btn._entry = entry
        btn._def = def

        btn:SetScript("OnEnter", function(self)
            self._bg:SetColorTexture(0.22, 0.22, 0.28, 1)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(self._entry.label)
            if self._entry.trigger then
                GameTooltip:AddLine("|cff888888Trigger-based — starts Ready|r")
            else
                GameTooltip:AddLine("|cff888888" .. math.floor(self._def.cycle) .. "s cooldown from run start|r")
            end
            if self._def.dur > 0 then
                GameTooltip:AddLine("|cff888888" .. math.floor(self._def.dur) .. "s active duration|r")
            end
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function(self)
            self._bg:SetColorTexture(0.13, 0.13, 0.16, 1)
            GameTooltip:Hide()
        end)
        btn:SetScript("OnClick", function()
            SelectRacialFromPicker(i)
        end)
    end

    f:Hide()
    racialPickerFrame = f
end

local function ShowRacialPicker()
    BuildRacialPicker()
    racialPickerFrame:Show()
end

local function UpdateRacialSlot(s, buffList, now)
    local curRunT = (type(AZS_RUN) == "table" and tonumber(AZS_RUN.t)) or 0
    if curRunT > 0 and lastRunT > 0 and curRunT + 2 < lastRunT then
        -- Run clock rolled back vs. what this session tracked: a genuinely new run
        -- (the AZS_RUN.t-starting-over fallback for servers without a run id).
        -- Note: lastRunT == 0 is the /reload case and is NOT a new run - the saved
        -- pick below restores slot 7 instead of re-prompting.
        RacialNewRun()
    end
    lastRunT = curRunT

    if not racialState then
        local restored = false
        if RacialPickIsCurrent(curRunT) then
            restored = ReseedRacialFromSaved()
        end
        if not restored then
            if type(SilveryxdUIDB) == "table" then SilveryxdUIDB.racialPick = nil end
            if SilveryxdUIDB.racialPickOnRun ~= false then
                ShowRacialPicker()
            end
        end
    end

    local azsName = nil
    local hasRuneBerserking = false
    if type(AZS_BUFFS) == "table" then
        for _, ab in pairs(AZS_BUFFS) do
            if type(ab) == "table" and tonumber(ab.spell) then
                local sp = tonumber(ab.spell)
                if RUNE_SPELL_IDS[sp] then
                    hasRuneBerserking = true
                else
                    local spName = (type(AZS_SpellName) == "function") and AZS_SpellName(sp) or nil
                    if spName then
                        local lowSp = string.lower(spName)
                        local def = RACIAL_DEFS[lowSp]
                        if def and (not def.reqId or sp == def.reqId) then
                            azsName = spName
                            break
                        end
                    end
                end
            end
        end
    end

    local matchedBuff = nil
    for i = 1, table.getn(buffList) do
        local b = buffList[i]
        local def = RACIAL_DEFS[b.lowName]
        if def then
            if b.lowName == "berserking" and (hasRuneBerserking or (azsName and string.lower(azsName) ~= "berserking") or not azsName) then
                -- Skip Berserking rune buff unless spell ID 26297 is active
            else
                matchedBuff = b
                break
            end
        end
    end

    if matchedBuff or azsName then
        local dispName = azsName or matchedBuff.name
        local lowKey = string.lower(dispName)
        local def = RACIAL_DEFS[lowKey]
        local tex = (matchedBuff and matchedBuff.tex) or def.icon

        if not racialState or racialState.lowName ~= lowKey or not racialState.isBuffPresent then
            TriggerRacialProc(dispName, tex, now)
        end
        if racialState then
            racialState.icon = tex
            racialState.isBuffPresent = true
            if matchedBuff and matchedBuff.expTime and matchedBuff.expTime > now then
                racialState.activeEnd = matchedBuff.expTime
            end
        end
    elseif racialState and racialState.isBuffPresent then
        racialState.isBuffPresent = false
        if racialState.activeEnd > now then
            racialState.activeEnd = now
        end
    end

    s.rankTxt:SetText("")
    if not racialState then
        s.box.racialTitle = nil
        s.box.racialState = nil
        s.icon:SetTexture(0.05, 0.05, 0.07, 0.85)
        s.cdTxt:SetText("")
        s.durTxt:SetText("")
        return
    end

    s.icon:SetTexture(racialState.icon)
    s.box.racialTitle = racialState.name

    local activeRem = racialState.activeEnd - now
    local cdRem = racialState.cycleEnd - now

    if activeRem > 0.05 then
        s.icon:SetVertexColor(1, 1, 1, 1)
        s.cdTxt:SetText("")
        s.durTxt:ClearAllPoints()
        s.durTxt:SetPoint("BOTTOM", s.box, "TOP", 0, 1)
        if activeRem >= 10 then
            s.durTxt:SetText(string.format("%ds", math.floor(activeRem + 0.5)))
        else
            s.durTxt:SetText(string.format("%.1fs", activeRem))
        end
        s.box.racialState = string.format("Active: %.1fs remaining", activeRem)
    elseif cdRem > 0.05 then
        s.icon:SetVertexColor(0.45, 0.45, 0.45, 1)
        s.durTxt:SetText("")
        if cdRem < 3.0 then
            s.cdTxt:SetTextColor(1.0, 0.25, 0.25)
        else
            s.cdTxt:SetTextColor(1.0, 0.92, 0.45)
        end
        s.cdTxt:SetText(FormatCDValue(cdRem))
        s.box.racialState = string.format("Cooldown: %.1fs remaining", cdRem)
    else
        s.icon:SetVertexColor(1, 1, 1, 1)
        s.cdTxt:SetText("")
        s.durTxt:SetText("")
        s.box.racialState = "Ready"
    end
end

-- /reload-safe new-run detection for the racial pick (same proven pattern as
-- LootTracker.lua): the run's own id is AZSZONE's `run` field ("r" + eight hex digits,
-- the same all the run through AND after a /reload - see AzerothSurvivorsAPI/Api.lua's
-- run-id note). A different id = a new run -> wipe the saved pick (picker re-appears
-- once the run clock is running). The same id (/reload, rejoin) = the same run -> the
-- saved pick is left in place and restored silently into slot 7. On older servers
-- where `run` is a constant, the AZSRUN clock jumping back >5s is the new-run signal
-- instead (the API's own run-counter test).
local racialEvFrame = CreateFrame("Frame")
racialEvFrame:RegisterEvent("ADDON_LOADED")
racialEvFrame:SetScript("OnEvent", function(self, event, arg1)
    if event ~= "ADDON_LOADED" or arg1 ~= "SilveryxdUI" then return end
    if type(AZS) ~= "table" or type(AZS.On) ~= "function" or type(AZS_Fields) ~= "function" then return end
    AZS.On("AZSZONE", function(raw)
        local fields = ExtractRacialRawFields(raw, AZS_Fields(raw))
        local run = fields and tostring(fields.run or "") or ""
        if run == "" then return end
        local last = (type(SilveryxdUIDB) == "table" and type(SilveryxdUIDB.racialRunId) == "string") and SilveryxdUIDB.racialRunId or ""
        if last == "" or last ~= run then
            RacialNewRun()
        end
        if type(SilveryxdUIDB) == "table" then SilveryxdUIDB.racialRunId = run end
    end)
    AZS.On("AZSRUN", function(raw)
        local t = nil
        local fields = ExtractRacialRawFields(raw, AZS_Fields(raw))
        if fields then t = tonumber(fields.t) end
        if not t and type(AZS_RUN) == "table" then t = tonumber(AZS_RUN.t) end
        if not t then return end
        if racialLastClock and t + 5 < racialLastClock then
            RacialNewRun()
        end
        racialLastClock = t
    end)
end)

local function UpdateSkillSlots(now)
    local cfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.skillbarhud
    if cfg and cfg.shown == false then
        skillHUD:Hide()
        return
    end
    if not skillHUD:IsShown() then
        skillHUD:Show()
    end

    local buffByName, _, buffList = BuildActivePlayerBuffMap(now)
    local totemBySpell, totemByName = BuildActiveTotemCounts()

    for i = 1, 6 do
        local s = slots[i]
        s.box.slotIndex = i
        s.box.racialTitle = nil
        local entry = (type(AZS_SPELLS) == "table") and AZS_SPELLS[i] or nil
        local hasEntrySpell = (type(entry) == "table") and ((entry.spell and entry.spell ~= 0) or (entry.key and entry.key ~= ""))
        local sName = (hasEntrySpell and entry.spell and type(AZS_SpellName) == "function") and AZS_SpellName(entry.spell) or nil
        local tex = GetActionTexture(i)
        if not tex and hasEntrySpell then
            local origBtn = getglobal("AzerothSurvivorsActionBar1Button" .. i .. "Icon")
            if origBtn and origBtn.GetTexture then
                tex = origBtn:GetTexture()
            end
        end

        if tex or hasEntrySpell then
            s.icon:SetTexture(tex or "Interface\\Icons\\INV_Misc_QuestionMark")
            s.icon:SetVertexColor(1, 1, 1, 1)

            local rawRem = GetSlotCooldownRemaining(i, s, entry, sName, now)
            local remCD = 0
            if rawRem > 0 then
                if math.abs(rawRem - s.lastRawCD) > 0.15 then
                    s.lastRawCD = rawRem
                    s.lastRawAt = now
                end
                remCD = math.max(0, s.lastRawCD - (now - s.lastRawAt))
            else
                s.lastRawCD = 0
            end

            if remCD > 0.05 then
                s.icon:SetVertexColor(0.45, 0.45, 0.45, 1)
                if remCD < 3.0 then
                    s.cdTxt:SetTextColor(1.0, 0.25, 0.25)
                else
                    s.cdTxt:SetTextColor(1.0, 0.92, 0.45)
                end
                s.cdTxt:SetText(FormatCDValue(remCD))
            else
                s.cdTxt:SetText("")
            end

            local rank = hasEntrySpell and tonumber(entry.rank) or nil
            local showRank = (rank and rank > 1) and true or false
            if showRank then
                if rank >= 6 then
                    s.rankTxt:SetTextColor(1.0, 0.30, 0.30)
                elseif rank >= 4 then
                    s.rankTxt:SetTextColor(0.35, 0.72, 1.0)
                else
                    s.rankTxt:SetTextColor(0.35, 0.90, 1.0)
                end
                s.rankTxt:SetText(tostring(rank))
            else
                s.rankTxt:SetText("")
            end

            local spId = (hasEntrySpell and tonumber(entry.spell)) or 0
            local normSpell = sName and NormalizeTotemName(sName) or ""
            local totemCount = (spId > 0 and totemBySpell[spId]) or (normSpell ~= "" and totemByName[normSpell]) or 0

            local activeRem = sName and buffByName[string.lower(sName)] or nil

            if totemCount > 0 then
                s.durTxt:SetTextColor(0.35, 0.85, 1.0)
                s.durTxt:SetText("x" .. tostring(totemCount))
            elseif activeRem and activeRem > 0.05 then
                s.durTxt:SetTextColor(1.0, 1.0, 1.0)
                if activeRem >= 10 then
                    s.durTxt:SetText(string.format("%ds", math.floor(activeRem + 0.5)))
                else
                    s.durTxt:SetText(string.format("%.1fs", activeRem))
                end
            else
                s.durTxt:SetText("")
            end
        else
            s.lastRawCD = 0
            s.icon:SetTexture(0.05, 0.05, 0.07, 0.85)
            s.cdTxt:SetText("")
            s.rankTxt:SetText("")
            s.durTxt:SetText("")
        end
    end

    UpdateRacialSlot(slots[7], buffList, now)
end

local DEFAULT_FRAMES_TO_HIDE = {
    "AzerothSurvivorsUnitFramePlayer",
    "AzerothSurvivorsUnitFrameTarget",
    "AzerothSurvivorsActionBar1",
    "AZSGearRow",
    "AZSDashButton",
}

function SilveryxdUI:ApplyDefaultHUDVisibility()
    local hideDef = SilveryxdUIDB and SilveryxdUIDB.hideDefaultHUD
    for i = 1, table.getn(DEFAULT_FRAMES_TO_HIDE) do
        local fr = getglobal(DEFAULT_FRAMES_TO_HIDE[i])
        if fr then
            if hideDef then
                fr:SetAlpha(0)
                fr:EnableMouse(false)
                fr:Hide()
            else
                fr:SetAlpha(1)
                fr:EnableMouse(true)
                if DEFAULT_FRAMES_TO_HIDE[i] ~= "AzerothSurvivorsUnitFrameTarget" or UnitExists("target") then
                    fr:Show()
                end
            end
        end
    end
end

local hudWatcher = CreateFrame("Frame", nil, UIParent)
local isZoning = false
hudWatcher:RegisterEvent("PLAYER_LEAVING_WORLD")
hudWatcher:RegisterEvent("PLAYER_ENTERING_WORLD")
hudWatcher:RegisterEvent("UNIT_PORTRAIT_UPDATE")
hudWatcher:RegisterEvent("PLAYER_TARGET_CHANGED")
hudWatcher:RegisterEvent("UNIT_CLASSIFICATION_CHANGED")
hudWatcher:SetScript("OnEvent", function(self, ev)
    if ev == "PLAYER_LEAVING_WORLD" then
        isZoning = true
    elseif ev == "PLAYER_ENTERING_WORLD" then
        isZoning = false
        -- Re-apply the live portrait + full frame right after entering the world
        UpdateUnitFrame(playerHUD, GetTime())
        UpdateUnitFrame(targetHUD, GetTime())
    elseif ev == "UNIT_PORTRAIT_UPDATE" then
        -- Player portrait changed (hero select / reload / zone-in)
        SetPortraitTexture(playerHUD.portTex, "player")
    elseif ev == "PLAYER_TARGET_CHANGED" or ev == "UNIT_CLASSIFICATION_CHANGED" then
        -- Re-tier the target health bar immediately (same tier logic as BossPlates)
        UpdateUnitFrame(targetHUD, GetTime())
    end
end)

local elapsedSince = 0
hudWatcher:SetScript("OnUpdate", function(self, elapsed)
    if isZoning or not SilveryxdUIDB then return end
    elapsedSince = elapsedSince + (elapsed or 0.02)
    if elapsedSince < 0.03 then return end
    elapsedSince = 0
    local now = GetTime()
    UpdateUnitFrame(playerHUD, now)
    UpdateUnitFrame(targetHUD, now)
    UpdateDashHUD(now)
    UpdateSkillSlots(now)
    if SilveryxdUIDB.hideDefaultHUD then
        for i = 1, table.getn(DEFAULT_FRAMES_TO_HIDE) do
            local fr = getglobal(DEFAULT_FRAMES_TO_HIDE[i])
            if fr and (fr:IsShown() or fr:GetAlpha() > 0) then
                fr:SetAlpha(0)
                fr:EnableMouse(false)
                fr:Hide()
            end
        end
    end
end)











