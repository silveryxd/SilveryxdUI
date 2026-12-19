-- Addon Name: SilveryxdUI
-- File: TalentView.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. All rights reserved.
--
-- Unauthorized copying, modification, or redistribution of this file,
-- via any medium, is strictly prohibited without express permission.
--
-- Current Talents — a read-only in-run view of the talent build this run started with.
-- The game seals the stock talent window for runs (AzerothSurvivors\StockWindows.lua
-- noops ToggleTalentFrame; the real talent UI lives in the hero menu), so this panel
-- shows what the run already has:
--   trees  = AZS_TALENT_TREES[class]  (per tree: name/icon/background FIELDS + an
--            array of talents, index 1 = FIRST TALENT, each with key/name/icon/
--            row(0-6)/col(0-2)/ranks/v/text, optionally req (a talent key in the
--            same tree), exclusive, startInstead)
--   build  = AZS_PG.st.tal ("b<build>") while Proving Grounds is active — otherwise the
--            azsTalents<CLASS> CVar the hero menu spent and Run.lua ships to the server
--   codec  = AZS_TALENT_BUILD.parse (v1.<hubs>.<key,rank,...> or legacy positional digits)
-- Rendered as the main menu's 3-column visual tree: three tree cards side by side,
-- 7 rows x 3 columns of nodes, golden prerequisite lines (req + same-column spines),
-- learned nodes bright with a glowing border + r/max badge, unlearned dimmed.
-- Open: the HUD talent-icon button (built at the bottom of this file), /talents, or the
-- /sui Modules row. Close: the × button, ESC (UISpecialFrames), or click the button
-- again. No game files are touched.

local f = SilveryxdUI:CreatePanel("talents", "Current Talents", 560, 496, {
    shown = false, scale = 1.0, snapTo = nil, point = "CENTER", relPoint = "CENTER", x = 360, y = 0
})

-- ESC close: this client's native CloseSpecialWindows ("the blizzard function to close
-- windows on Esc" — AzerothSurvivorsUI\MovableFrameManager.lua) resolves UISpecialFrames
-- entries via getglobal(name) and hides the first shown one — so the panel is registered
-- under the exact global "SilveryxdUITalentView". Hiding ALONE is not enough: Core's
-- ApplyPanelLayout re-Shows any frame whose cfg.shown is still true, so the OnHide
-- handler below (in the Wiring section) syncs cfg.shown = false whenever the frame is
-- closed externally (ESC).
_G["SilveryxdUITalentView"] = f

-- ------------------------------------------------------------ Layout constants (named, per house rules)
local EDGE = 14          -- panel content inset
local CLASS_Y = 40       -- class bar (icon + name left, POINTS right)
local CARD_Y = 64        -- tree card top (below the class bar)
local NODE = 44          -- node size
local GAP = 10           -- node gap (columns and rows)
local GRID_W = NODE * 3 + GAP * 2            -- 152: the 3-column grid
local GRID_H = NODE * 7 + GAP * 6            -- 368: the 7-row grid
local GRID_TOP = 44      -- row 0's top from the card top (below the tree header)
local CARD_PAD = 8       -- card content padding
local CARD_W = GRID_W + CARD_PAD * 2         -- 168: tree card width
local CARD_H = GRID_TOP + GRID_H + 8         -- 420: header + grid + bottom padding
local CARD_GAP = 14      -- between the three tree cards
local PANE_W = CARD_W * 3 + CARD_GAP * 2 + EDGE * 2   -- 560: panel width
local PANE_H = CARD_Y + CARD_H + 12                   -- 496: panel height

-- Crisp TrueType font + dark drop shadow for all talent-view text (Segoe UI Semibold).
-- No "OUTLINE" flag (3.3.5a's outline bakes small text jagged); the shadow is applied at runtime instead.
local TALENT_FONT = "Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf"
local function ApplyTalentFont(fs)
    if not fs then return end
    fs:SetFont(TALENT_FONT, 11, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
end

-- Icon path: tree/talent `icon` fields hold the SHORT icon name; the game's own
-- Icon() (ProvingGround.lua) prefixes Interface\Icons\ unless a path is already there.
local function Icon(name)
    if not name or name == "" then
        return "Interface\\Icons\\INV_Misc_QuestionMark"
    end
    if string.find(name, "\\", 1, true) then
        return name
    end
    return "Interface\\Icons\\" .. name
end

-- Tree background art: `background` holds a short key (e.g. "DruidBalance"). The art
-- ships in the game's packs (the hero menu's armory reads it); probe the two most
-- likely loose paths and return the working one, or nil (card keeps its dark fill).
local function TreeBg(key)
    if not key or key == "" then
        return nil
    end
    local probes = { "Interface\\Icons\\" .. key, "Interface\\TalentFrame\\" .. key }
    for i = 1, 2 do
        local probe = CreateFrame("Frame")
        local ptx = probe:CreateTexture(nil, "ARTWORK")
        ptx:SetTexture(probes[i])
        if ptx:GetTexture() ~= nil then
            return probes[i]
        end
    end
    return nil
end

-- Per-class crest slice — proven in THIS client by PartyMarks.lua's overhead
-- badges: a 4x4 sheet of class icons on UI-CharacterCreate-Classes (the client's
-- UnitClassIcon is unreliable — in the field it returned the red "?" — so the
-- sheet slice is primary and UnitClassIcon the fallback). Values are the
-- (left, right, top, bottom) tcoords; keys are UnitClass tokens.
local CLASS_ICON_TCOORDS = {
    WARRIOR     = { 0.00, 0.25, 0.00, 0.25 },
    MAGE        = { 0.25, 0.50, 0.00, 0.25 },
    ROGUE       = { 0.50, 0.75, 0.00, 0.25 },
    DRUID       = { 0.75, 1.00, 0.00, 0.25 },
    HUNTER      = { 0.00, 0.25, 0.25, 0.50 },
    SHAMAN      = { 0.25, 0.50, 0.25, 0.50 },
    PRIEST      = { 0.50, 0.75, 0.25, 0.50 },
    WARLOCK     = { 0.75, 1.00, 0.25, 0.50 },
    PALADIN     = { 0.00, 0.25, 0.50, 0.75 },
    DEATHKNIGHT = { 0.25, 0.50, 0.50, 0.75 },
    MONK        = { 0.50, 0.75, 0.50, 0.75 },
    DEMONHUNTER = { 0.75, 1.00, 0.50, 0.75 },
}

-- ------------------------------------------------------------ Header (class bar + close)

local classIcon = f:CreateTexture(nil, "ARTWORK")
classIcon:SetWidth(20); classIcon:SetHeight(20)
classIcon:SetPoint("TOPLEFT", f, "TOPLEFT", EDGE, -CLASS_Y)

local classText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
classText:SetPoint("LEFT", classIcon, "RIGHT", 8, 0)
classText:SetJustifyH("LEFT")
ApplyTalentFont(classText)
classText:SetText("")

local totalText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
totalText:SetPoint("TOPRIGHT", f, "TOPRIGHT", -EDGE, -43)
totalText:SetJustifyH("RIGHT")
ApplyTalentFont(totalText)
totalText:SetText("")

local hdrLine = f:CreateTexture(nil, "ARTWORK")
hdrLine:SetHeight(1)
hdrLine:SetPoint("TOPLEFT", f, "TOPLEFT", EDGE, -60)
hdrLine:SetPoint("TOPRIGHT", f, "TOPRIGHT", -EDGE, -60)
hdrLine:SetTexture(1, 1, 1, 0.15)

f:SetWidth(PANE_W)
f:SetHeight(PANE_H)

-- Close button (top-right, house pattern).
local closeBtn = SilveryxdUI:CreateButton(f, 16, 16, "×")
closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -5)
closeBtn:SetScript("OnClick", function()
    local cfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.talents
    if cfg then
        cfg.shown = false
    end
    if SilveryxdUI.RefreshAllLayouts then
        SilveryxdUI:RefreshAllLayouts()
    end
end)

-- ------------------------------------------------------------ Data

local function PlayerClass()
    local _, class = UnitClass("player")
    return class
end

-- The build string: Proving Grounds' live server state while active, else the CVar the
-- hero menu spent (the same value Run.lua ships to the server at run start).
local function ReadBuildString()
    local class = PlayerClass()
    if not class then
        return nil
    end
    local pg = AZS_PG
    if pg and pg.active and pg.st and pg.st.tal then
        local tal = string.gsub(tostring(pg.st.tal), "^b", "")
        if string.len(tal) > 1 then
            return tal
        end
    end
    local ok, build = pcall(GetCVar, "azsTalents" .. class)
    if ok and build and string.len(build) > 0 then
        return build
    end
    return nil
end

-- Per-talent ranks for the class, via the game's own codec (pcall'd; graceful if absent).
-- ranks[t] = { [j] = rank (clamped), hub = true-or-nil } — aligned with trees[t][j].
local function ReadRanks()
    local class = PlayerClass()
    local build = ReadBuildString()
    if not class or not build then
        return nil, class
    end
    if type(AZS_TALENT_TREES) ~= "table" or not AZS_TALENT_TREES[class] then
        return nil, class
    end
    local codec = AZS_TALENT_BUILD
    if type(codec) ~= "table" or type(codec.parse) ~= "function" then
        return nil, class
    end
    local ok, ranks = pcall(codec.parse, class, build)
    if not ok or type(ranks) ~= "table" then
        return nil, class
    end
    return ranks, class
end

-- The tree text's {v}: value per rank; a percentage is kept as a fraction (the game's own
-- formatter from ProvingGround.lua, mirrored).
local function Amount(tl, rank)
    if not tl.v then
        return "?"
    end
    local v = tl.v * math.max(rank, 1)
    if string.find(tl.text, "{v}%", 1, true) and math.abs(tl.v) < 2 then
        v = v * 100
    end
    if math.abs(v - math.floor(v + 0.5)) < 0.01 then
        return string.format("%d", math.floor(v + 0.5))
    end
    return (string.gsub(string.format("%.1f", v), "%.0$", ""))
end

local function Describe(tl, rank)
    if not tl or not tl.text then
        return ""
    end
    return (string.gsub(tl.text, "{v}", Amount(tl, rank)))
end

local function IsCapstone(tl)
    return string.find(tl.text, "^Capstone%.") ~= nil
end

local function IsMilestone(tl)
    return string.find(tl.text, "^Milestone%.") ~= nil
end

-- Points a tree holds: the hub point (1 once any talent is bought, the game's
-- TreeSpent/HUB_POINTS) + every talent rank.
local function TreeSpent(tree, rl)
    local n = (rl and rl.hub) and 1 or 0
    local j
    for j = 1, table.getn(tree) do
        local r = (rl and rl[j]) or 0
        if r > 0 then
            n = n + r
        end
    end
    return n
end

-- ------------------------------------------------------------ View state

local cards = {}       -- tree cards, created once, reused
local nodes = {}       -- node frames, created once, reused
local nodeBy = {}      -- nodeBy[t] = { [talentKey] = node } (built for the current class)
local builtSig = nil

local GOLD2  = { 1.0, 0.90, 0.55 }   -- milestone/capstone border
local GREEN  = { 0.45, 0.95, 0.50 }  -- maxed regular border

-- Real node art, loose on disk in AzerothSurvivors\Menu (the main menu's own
-- talent node textures): circle + glow for regular talents, square + ring glow
-- for milestones/capstones.
local TEXDIR   = "Interface\\AddOns\\AzerothSurvivors\\Menu\\"
local TEX_GLOW   = TEXDIR .. "talent-glow.tga"
local TEX_CIRCLE = TEXDIR .. "talent-circle.tga"
local TEX_SQUARE = TEXDIR .. "talent-square.tga"
local TEX_RING   = TEXDIR .. "ring-glow.tga"

-- ------------------------------------------------------------ Builders

local function NewCard()
    local c = CreateFrame("Frame", nil, f)
    c:SetWidth(CARD_W); c:SetHeight(CARD_H)
    c.bg = c:CreateTexture(nil, "BACKGROUND")
    c.bg:SetAllPoints(c)
    c.bg:SetTexture(0.03, 0.04, 0.06, 0.95)
    c.art = c:CreateTexture(nil, "ARTWORK")
    c.art:SetAllPoints(c)
    c:SetBackdrop({
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = false, edgeSize = 1,
        insets = { left = 2, right = 2, top = 2, bottom = 2 }
    })
    c:SetBackdropBorderColor(0.45, 0.55, 0.75, 0.55)
    -- Header row pinned to the card's TOP: icon 18px at -10, divider at -34,
    -- and row 0 starts GRID_TOP (44) from the top, so the header can never
    -- touch a node (it used to float at the card's vertical center).
    c.headIcon = c:CreateTexture(nil, "ARTWORK")
    c.headIcon:SetWidth(18); c.headIcon:SetHeight(18)
    c.headIcon:SetPoint("TOPLEFT", c, "TOPLEFT", 10, -10)
    c.headName = c:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    c.headName:SetPoint("LEFT", c.headIcon, "RIGHT", 6, 0)
    c.headName:SetJustifyH("LEFT")
    ApplyTalentFont(c.headName)
    c.headPts = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    c.headPts:SetPoint("TOPRIGHT", c, "TOPRIGHT", -8, -10)
    c.headPts:SetJustifyH("RIGHT")
    ApplyTalentFont(c.headPts)
    c.hdr = c:CreateTexture(nil, "ARTWORK")
    c.hdr:SetHeight(1)
    c.hdr:SetPoint("LEFT", c, "LEFT", 8, -34)
    c.hdr:SetPoint("RIGHT", c, "RIGHT", -8, -34)
    c.hdr:SetTexture(1, 1, 1, 0.15)
    cards[table.getn(cards) + 1] = c
    return c
end

-- Per-(tree, row) mirror rule, straight from the main menu — Druid-calibrated
-- (the row mirrors were matched against the Druid main-menu screenshot; every
-- OTHER class uses the unflipped displayCol = talent.col layout):
--   Balance       — rows 3-6 mirror (rows 0-2 stay: Omen of Clarity left,
--                   Vengeance right; Moonglow/Starfall/Nature's Reach/Force
--                   of Nature left, Improved Starfire/Moonfury right)
--   Feral Combat  — ONLY row 3 mirrors (Thick Hide left, Predatory Strikes
--                   right); every other row stays (Rending Claws left, Cat
--                   Form right)
--   Restoration   — ONLY row 0 mirrors (Furor left, Improved Mark of the
--                   Wild right); rows 1-6 stay (Swiftmend left, Reflection
--                   right)
-- Returns true when that talent's data col should flip to (2 - col).
local function ColMirror(cls, t, row)
    if cls ~= "DRUID" then
        return false
    end
    if t == 1 then
        return row >= 3
    end
    if t == 2 then
        return row == 3
    end
    return row == 0
end

local function NewNode()
    local n = CreateFrame("Frame", nil, f)
    n:SetWidth(NODE); n:SetHeight(NODE)
    -- Node art stack, bottom to top (main-menu textures from AzerothSurvivors\Menu):
    -- dark plate -> halo glow -> spell icon -> square frame -> rank text.
    -- Square frames on ALL nodes: the portrait-cropped icons fit them cleanly
    -- with zero corner bleed (the circle ring left square corners sticking out).
    n.ground = n:CreateTexture(nil, "BACKGROUND")
    n.ground:SetWidth(24); n.ground:SetHeight(24)
    n.ground:SetPoint("CENTER", n, "CENTER", 0, 0)
    n.ground:SetTexture(0.02, 0.03, 0.05, 0.95)
    n.glow = n:CreateTexture(nil, "ARTWORK")
    n.glow:SetTexture(TEX_GLOW)
    n.glow:SetWidth(NODE + 10); n.glow:SetHeight(NODE + 10)
    n.glow:SetPoint("CENTER", n, "CENTER", 0, 0)
    n.icon = n:CreateTexture(nil, "ARTWORK")
    n.icon:SetWidth(32); n.icon:SetHeight(32)
    n.icon:SetPoint("CENTER", n, "CENTER", 0, 0)
    n.frame = n:CreateTexture(nil, "ARTWORK")
    n.frame:SetTexture(TEX_SQUARE)
    n.frame:SetWidth(NODE); n.frame:SetHeight(NODE)
    n.frame:SetPoint("CENTER", n, "CENTER", 0, 0)
    -- Borderless rank text (no box behind it) in the node's bottom-right corner.
    n.rank = n:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    n.rank:SetPoint("BOTTOMRIGHT", n, "BOTTOMRIGHT", 3, 3)
    n.rank:SetJustifyH("RIGHT")
    n.rank:SetJustifyV("BOTTOM")
    n.rank:SetFont(TALENT_FONT, 9, "")
    n.rank:SetShadowOffset(1, -1)
    n.rank:SetShadowColor(0, 0, 0, 1)
    n:EnableMouse(true)
    n:SetScript("OnEnter", function(self)
        local tl, r = self.tl, self.rankVal
        if not tl then return end
        local cap = IsCapstone(tl)
        local ms = (not cap) and IsMilestone(tl) or false
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(tl.name or "",
            (cap and 1.0) or (ms and 1.0) or 0.90,
            (cap and 0.58) or (ms and 0.84) or 0.90,
            (cap and 0.20) or (ms and 0.45) or 0.90)
        local kind = cap and "Capstone" or (ms and "Milestone" or "Talent")
        GameTooltip:AddLine(string.format("Rank %d / %d", r or 0, tl.ranks or 1) .. "  ·  " .. kind, 0.6, 0.6, 0.6)
        local desc = Describe(tl, r or 0)
        if desc ~= "" then
            GameTooltip:AddLine(desc, 1, 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    n:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    nodes[table.getn(nodes) + 1] = n
    return n
end

-- Node look for one talent: real square frame + glow (bright gold when learned,
-- dimmed when not) + borderless r/max text in the corner.
local function PaintNode(n, tl, r)
    local cap = IsCapstone(tl)
    local ms = (not cap) and IsMilestone(tl) or false
    local spec = (cap or ms) or false
    n.tl = tl
    n.rankVal = r
    if tl.icon and tl.icon ~= "" then
        local path = Icon(tl.icon)
        if n.icon.SetPortraitToTexture then
            n.icon:SetPortraitToTexture(path)
        else
            n.icon:SetTexture(path)
        end
    end
    if r > 0 then
        n.icon:SetDesaturated(false)
        n.icon:SetVertexColor(1, 1, 1, 1)
    else
        n.icon:SetDesaturated(true)
        n.icon:SetVertexColor(0.55, 0.55, 0.60, 0.8)
    end
    -- Frame + halo: square frame for EVERY node; milestones/capstones are
    -- slightly larger. Learned = bright gold (orange for capstones), unlearned
    -- = dimmed (spec 0.35, 0.35, 0.4). Textures are fixed at creation.
    if spec then
        n.frame:SetWidth(NODE + 6); n.frame:SetHeight(NODE + 6)
        n.glow:SetWidth(NODE + 14); n.glow:SetHeight(NODE + 14)
    else
        n.frame:SetWidth(NODE); n.frame:SetHeight(NODE)
        n.glow:SetWidth(NODE + 10); n.glow:SetHeight(NODE + 10)
    end
    if r > 0 then
        if spec then
            n.glow:SetVertexColor(1.0, 0.66, 0.16, 1.0)
            n.frame:SetVertexColor(1.0, 0.90, 0.60, 1.0)
        else
            n.glow:SetVertexColor(1.0, 0.82, 0.20, 0.9)
            n.frame:SetVertexColor(0.95, 0.95, 1.0, 1.0)
        end
    else
        n.glow:SetVertexColor(0.35, 0.35, 0.40, 0.55)
        n.frame:SetVertexColor(0.45, 0.45, 0.50, 0.9)
    end
    n.rank:SetText(string.format("%d/%d", r, tl.ranks or 1))
    if r > 0 then
        n.rank:SetTextColor(1.0, 0.85, 0.45, 1.0)
    else
        n.rank:SetTextColor(0.58, 0.58, 0.64, 0.95)
    end
    n.glow:Show()
    n.frame:Show()
    n:Show()
end

local function BuildView()
    local ranks, class = ReadRanks()
    local trees = nil
    if type(AZS_TALENT_TREES) == "table" and class then
        trees = AZS_TALENT_TREES[class]
    end

    -- Reset the reusable pools.
    local i
    for i = 1, table.getn(cards) do
        cards[i]:Hide()
        if cards[i].art then
            cards[i].art:Hide()
        end
    end
    for i = 1, table.getn(nodes) do
        nodes[i]:Hide()
    end
    nodeBy = {}

    -- Class bar: the crest is a slice of the character-creation sheet (the
    -- client's own class badges work this way — PartyMarks.lua); UnitClassIcon
    -- is the fallback only, then the plain "?" icon.
    local tc = CLASS_ICON_TCOORDS[tostring(class)]
    if tc then
        classIcon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
        classIcon:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
    else
        local ok, portrait = pcall(UnitClassIcon, "player")
        if ok and portrait and portrait ~= "" then
            classIcon:SetTexture(portrait)
            classIcon:SetTexCoord(0, 1, 0, 1)
        else
            classIcon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
            classIcon:SetTexCoord(0, 1, 0, 1)
        end
    end
    classText:SetText("|cffd8e0f0" .. tostring(class) .. "|r")

    local total = 0
    local nTrees = (trees and table.getn(trees)) or 0
    local nodeUsed = 0

    local t
    for t = 1, nTrees do
        local tree = (type(trees[t]) == "table") and trees[t] or nil
        if tree and tree.name then
            local card = (t <= table.getn(cards)) and cards[t] or NewCard()
            card:SetPoint("TOPLEFT", f, "TOPLEFT",
                EDGE + (t - 1) * (CARD_W + CARD_GAP), -CARD_Y)
            -- Background art (probed path, or the card's dark fill if absent).
            local artPath = TreeBg(tree.background)
            if artPath then
                card.art:SetTexture(artPath)
                card.art:SetVertexColor(1, 1, 1, 0.22)
                card.art:Show()
            else
                card.art:Hide()
            end
            local rl = (ranks and ranks[t]) or nil
            local spent = TreeSpent(tree, rl)
            total = total + spent
            if tree.icon and tree.icon ~= "" then
                card.headIcon:SetTexture(Icon(tree.icon))
            end
            card.headName:SetText(tree.name or "")
            if spent > 0 then
                card.headPts:SetText("|cffffd100" .. string.format("%d", spent) .. "|r")
            else
                card.headPts:SetText("|cff808080" .. string.format("%d", spent) .. "|r")
            end
            card:Show()

            nodeBy[t] = {}
            local nT = table.getn(tree)
            local j

            -- Nodes (all of them — learned bright, unlearned dimmed). nodeUsed is
            -- GLOBAL across the three trees — the pool is shared, each tree
            -- continues where the previous one left off.
            for j = 1, nT do
                local tl = tree[j]
                if tl and tl.key then
                    local r = (rl and rl[j]) or 0
                    local col = (type(tl.col) == "number") and tl.col or 0
                    local row = (type(tl.row) == "number") and tl.row or 0
                    nodeUsed = nodeUsed + 1
                    local n = (nodeUsed <= table.getn(nodes)) and nodes[nodeUsed] or NewNode()
                    local dc = ColMirror(class, t, row) and (2 - col) or col  -- per-tree/row side (Druid only)
                    n:SetPoint("TOPLEFT", card, "TOPLEFT",
                        CARD_PAD + dc * (NODE + GAP), -(GRID_TOP + row * (NODE + GAP)))
                    nodeBy[t][tl.key] = n
                    PaintNode(n, tl, r)
                end
            end

        end
    end

    -- Totals: hide any leftover cards (fewer trees than the pool holds).
    for i = nTrees + 1, table.getn(cards) do
        cards[i]:Hide()
    end
    totalText:SetText("|cffffd100" .. string.format("%d", total) .. " POINTS|r  |cff888888"
        .. tostring(class) .. " · THIS RUN|r")

    builtSig = tostring(class) .. "\1" .. tostring(ReadBuildString())
end

-- ------------------------------------------------------------ Toggle / refresh

function SilveryxdUI:ToggleTalentView()
    local cfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.talents
    if not cfg then
        return
    end
    cfg.shown = (cfg.shown == false) and true or false
    if cfg.shown then
        BuildView()
    end
    if SilveryxdUI.RefreshAllLayouts then
        SilveryxdUI:RefreshAllLayouts()
    end
end

-- While shown: refresh within 0.5s of the build changing (a Proving Grounds apply, a new
-- run's CVar, /reload). Cheap — two string reads plus a compare.
local tick = 0
f:SetScript("OnUpdate", function(self, elapsed)
    if not self:IsShown() then
        tick = 0
        return
    end
    tick = tick + elapsed
    if tick < 0.5 then
        return
    end
    tick = 0
    local sig = tostring(PlayerClass()) .. "\1" .. tostring(ReadBuildString())
    if sig ~= builtSig then
        BuildView()
    end
end)

-- ------------------------------------------------------------ Wiring

-- ESC close, state-synced: ESC's native CloseSpecialWindows only Hides the frame (it
-- resolves "SilveryxdUITalentView" via getglobal — the global alias assigned after
-- CreatePanel). Core's ApplyPanelLayout would then RESURRECT the panel on the next
-- RefreshAllLayouts because cfg.shown is still true — so whenever the frame goes hidden
-- while cfg.shown == true, sync it to false (our own close paths set it first, so the
-- guard makes them no-ops here). Hide() fires OnHide only on the shown->hidden
-- transition, so the RefreshAllLayouts below cannot re-enter this handler.
f:SetScript("OnHide", function(self)
    local cfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.talents
    if cfg and cfg.shown == true then
        cfg.shown = false
    end
    if SilveryxdUI.RefreshAllLayouts then
        SilveryxdUI:RefreshAllLayouts()
    end
end)

if type(UISpecialFrames) == "table" then
    table.insert(UISpecialFrames, "SilveryxdUITalentView")
end

SLASH_SILVERYXDTALENT1 = "/talents"
SLASH_SILVERYXDTALENT2 = "/talent"
SlashCmdList["SILVERYXDTALENT"] = function()
    SilveryxdUI:ToggleTalentView()
end

-- If it was left open last session, build the content once now.
local cfg0 = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.talents
if cfg0 and cfg0.shown == true then
    BuildView()
end

-- ------------------------------------------------------------ HUD icon button
-- A compact, draggable talent-icon button on the HUD. It is the primary in-run
-- opener for the Current Talents panel (the stock talent window is sealed for
-- runs). Visible ONLY while a run is live AND its /sui Modules toggle is ON —
-- the LevelUpButton alpha pattern (preserves position; Core.lua:ApplyPanelLayout
-- separately owns Show/Hide from the /sui checkbox, so the two never fight).
local BTN = SilveryxdUI:CreatePanel("talentbtn", "Current Talents Button", 60, 60, {
    shown = true, scale = 1.0, snapTo = nil, point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 48, y = 96
})
BTN.title:Hide()

local abtn = CreateFrame("Button", "SilveryxdUI_TalentActionBtn", BTN)
abtn:SetPoint("TOPLEFT", BTN, "TOPLEFT", 8, -8)
abtn:SetPoint("BOTTOMRIGHT", BTN, "BOTTOMRIGHT", -8, 8)
abtn:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false, edgeSize = 8,
    insets = { left = 2, right = 2, top = 2, bottom = 2 }
})
abtn:SetBackdropColor(0.12, 0.14, 0.20, 0.95)
abtn:SetBackdropBorderColor(0.45, 0.55, 0.75, 1.0)
abtn:RegisterForDrag("LeftButton")
abtn:RegisterForClicks("LeftButtonUp")

local aicon = abtn:CreateTexture(nil, "ARTWORK")
aicon:SetWidth(30); aicon:SetHeight(30)
aicon:SetPoint("CENTER", abtn, "CENTER", 0, 0)
aicon:SetTexture("Interface\\Icons\\Ability_Marksmanship")
aicon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

local function ApplyBtnColor(isHover)
    if isHover then
        abtn:SetBackdropColor(0.18, 0.21, 0.30, 0.98)
        abtn:SetBackdropBorderColor(0.78, 0.86, 1.0, 1.0)
    else
        abtn:SetBackdropColor(0.12, 0.14, 0.20, 0.95)
        abtn:SetBackdropBorderColor(0.45, 0.55, 0.75, 1.0)
    end
end
ApplyBtnColor(false)

abtn:SetScript("OnEnter", function(self)
    if BTN:GetAlpha() == 0 then return end
    self.isHover = true
    ApplyBtnColor(true)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("|cffffd100Current Talents|r")
    GameTooltip:AddLine("Click to open / close the panel", 1, 1, 1)
    GameTooltip:AddLine("Drag to move (when unlocked in /sui)", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end)

abtn:SetScript("OnLeave", function(self)
    self.isHover = false
    ApplyBtnColor(false)
    GameTooltip:Hide()
end)

abtn:SetScript("OnDragStart", function()
    if BTN:GetAlpha() == 0 then return end
    local onDrag = BTN:GetScript("OnDragStart")
    if onDrag then onDrag(BTN) end
end)

abtn:SetScript("OnDragStop", function()
    local onStop = BTN:GetScript("OnDragStop")
    if onStop then onStop(BTN) end
end)

abtn:SetScript("OnClick", function()
    if BTN:GetAlpha() == 0 then return end
    if SilveryxdUI and SilveryxdUI.ToggleTalentView then
        SilveryxdUI:ToggleTalentView()
    end
end)

local btnVisible = nil
local function SetBtnVisible(show)
    if btnVisible == show then return end
    btnVisible = show
    if show then
        BTN:SetAlpha(1)
        BTN:EnableMouse(true)
        abtn:EnableMouse(true)
        ApplyBtnColor(abtn.isHover)
    else
        BTN:SetAlpha(0)
        BTN:EnableMouse(false)
        abtn:EnableMouse(false)
        if GameTooltip:IsOwned(abtn) then
            GameTooltip:Hide()
        end
    end
end

local function RunIsActive()
    local run = type(AZS_RUN) == "table" and AZS_RUN or nil
    local zone = type(AZS_ZONE) == "table" and AZS_ZONE or nil
    return (run ~= nil and run.ph ~= nil) and (zone ~= nil and zone.zone ~= nil)
end

local function UpdateTalentBtn()
    local cfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.talentbtn
    local show = (cfg ~= nil and cfg.shown ~= false) and RunIsActive()
    SetBtnVisible(show)
end

local talentWatchWait = 0
local talentWatch = CreateFrame("Frame")
talentWatch:SetScript("OnUpdate", function(self, elapsed)
    talentWatchWait = talentWatchWait - (elapsed or 0)
    if talentWatchWait > 0 then return end
    talentWatchWait = 0.25
    UpdateTalentBtn()
end)

UpdateTalentBtn()
