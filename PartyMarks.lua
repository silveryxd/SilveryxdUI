-- Addon Name: SilveryxdUI
-- File: PartyMarks.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.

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

-- Crisp TrueType font + dark drop shadow for the mark name label (Segoe UI Semibold).
-- No "OUTLINE" flag (3.3.5a's outline bakes small text jagged); the shadow is applied at runtime instead.
local MARK_FONT = "Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf"
local function ApplyMarkFont(fs, size)
    if not fs then return end
    fs:SetFont(MARK_FONT, size or 11, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
end

local CLASS_COLORS = {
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

local holder = CreateFrame("Frame", "SilveryxdUIPartyMarksHolder", UIParent)
holder:SetFrameStrata("LOW")
holder:SetAllPoints(UIParent)

local isZoning = false
local zoneSettleTimer = 0

local markFrames = {}
local selfFrame = nil
local partyAnchors = {}
local partyCount = 0
local projReq = {}
local classCache = {}
local cachedScaleRatio = 1.0

local function UpdateScaleRatio()
    local uiScale = UIParent:GetEffectiveScale()
    local wfScale = WorldFrame:GetEffectiveScale()
    cachedScaleRatio = (uiScale and uiScale > 0) and (wfScale / uiScale) or 1.0
end

local function CleanName(raw)
    if not raw then return "" end
    local s = string.gsub(tostring(raw), "|c%x%x%x%x%x%x%x%x", "")
    s = string.gsub(s, "|r", "")
    s = string.gsub(s, "^%s+", "")
    s = string.gsub(s, "%s+$", "")
    return s
end

local function ResolveMemberClass(name)
    if not name or name == "" then return "WARRIOR" end
    local low = string.lower(name)
    if classCache[low] then return classCache[low] end

    local pName = CleanName(UnitName("player") or "")
    if pName ~= "" and string.lower(pName) == low then
        local _, tok = UnitClass("player")
        if tok and CLASS_ICON_TCOORDS[tok] then
            classCache[low] = tok
            return tok
        end
    end

    for i = 1, 4 do
        local u = "party" .. i
        if UnitExists(u) then
            local uName = CleanName(UnitName(u) or "")
            if uName ~= "" and string.lower(uName) == low then
                local _, tok = UnitClass(u)
                if tok and CLASS_ICON_TCOORDS[tok] then
                    classCache[low] = tok
                    return tok
                end
            end
        end
    end

    if type(AZS_PEERS) == "table" then
        for k, v in pairs(AZS_PEERS) do
            if string.lower(CleanName(k)) == low and type(v) == "table" and v.class then
                local tok = string.upper(tostring(v.class))
                if CLASS_ICON_TCOORDS[tok] then
                    classCache[low] = tok
                    return tok
                end
            end
        end
    end

    return "WARRIOR"
end

local function BuildBadgeFrame()
    local mf = CreateFrame("Frame", nil, holder)
    mf:SetWidth(34)
    mf:SetHeight(34)
    mf:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        tile = false, edgeSize = 2,
        insets = { left = 1, right = 1, top = 1, bottom = 1 }
    })
    mf:SetBackdropColor(0.04, 0.04, 0.06, 0.85)
    mf:SetBackdropBorderColor(0.8, 0.8, 0.8, 1.0)

    local tex = mf:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", mf, "TOPLEFT", 2, -2)
    tex:SetPoint("BOTTOMRIGHT", mf, "BOTTOMRIGHT", -2, 2)
    tex:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
    mf.icon = tex

    local lbl = mf:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lbl:SetPoint("TOP", mf, "BOTTOM", 0, -2)
    lbl:SetJustifyH("CENTER")
    ApplyMarkFont(lbl)
    mf.label = lbl

    mf:Hide()
    return mf
end

local function ApplyBadgeStyle(mf, cls, name, sz, showName, isDowned)
    local tc = CLASS_ICON_TCOORDS[cls] or CLASS_ICON_TCOORDS.WARRIOR
    local col = CLASS_COLORS[cls] or { 1.0, 1.0, 1.0 }

    if mf.curSize ~= sz then
        mf.curSize = sz
        mf:SetWidth(sz)
        mf:SetHeight(sz)
    end
    if mf.curClass ~= cls or mf.curDowned ~= isDowned then
        mf.curClass = cls
        mf.curDowned = isDowned
        mf.icon:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
        if isDowned then
            mf.icon:SetDesaturated(true)
            mf.icon:SetVertexColor(0.85, 0.35, 0.35, 0.85)
            mf:SetBackdropBorderColor(0.95, 0.20, 0.20, 1.0)
            mf.label:SetTextColor(0.95, 0.35, 0.35)
        else
            mf.icon:SetDesaturated(false)
            mf.icon:SetVertexColor(1.0, 1.0, 1.0, 1.0)
            mf:SetBackdropBorderColor(col[1], col[2], col[3], 1.0)
            mf.label:SetTextColor(col[1], col[2], col[3])
        end
    end

    if showName then
        if mf.curName ~= name then
            mf.curName = name
            mf.label:SetText(name)
        end
        if not mf.label:IsShown() then mf.label:Show() end
    elseif mf.label:IsShown() then
        mf.label:Hide()
    end
end

local function GetMarkFrame(idx)
    if not markFrames[idx] then
        markFrames[idx] = BuildBadgeFrame()
    end
    return markFrames[idx]
end

local function HideAllMarks()
    for i = 1, table.getn(markFrames) do
        if markFrames[i]:IsShown() then
            markFrames[i]:Hide()
        end
    end
    if selfFrame and selfFrame:IsShown() then
        selfFrame:Hide()
    end
end

local function UpdateSelfMark(cfg)
    if not cfg or cfg.enabled == false or cfg.showSelf ~= true then
        if selfFrame and selfFrame:IsShown() then selfFrame:Hide() end
        return
    end
    if not selfFrame then
        selfFrame = BuildBadgeFrame()
    end
    local sz = tonumber(cfg.size) or 34
    local yOff = tonumber(cfg.yOffset) or 22
    local showName = (cfg.showName ~= false)
    local pName = CleanName(UnitName("player") or "Me")
    local _, pClass = UnitClass("player")
    pClass = (pClass and CLASS_ICON_TCOORDS[pClass]) and pClass or "WARRIOR"
    local isDowned = UnitIsDeadOrGhost("player") and true or false

    ApplyBadgeStyle(selfFrame, pClass, pName, sz, showName, isDowned)
    local sy = math.floor(42 + yOff + 0.5)
    if selfFrame.lastY ~= sy or not selfFrame:IsShown() then
        selfFrame.lastY = sy
        selfFrame:ClearAllPoints()
        selfFrame:SetPoint("CENTER", UIParent, "CENTER", 0, sy)
        selfFrame:Show()
    end
end

local ANCHOR_QUERY = { kinds = { "partyMember", "downedPartyMember" } }

local function QueryPartyAnchors()
    if isZoning or zoneSettleTimer > 0 or GetNumPartyMembers() == 0 or type(AZS_GetWorldAnchors) ~= "function" then
        partyAnchors = {}
        partyCount = 0
        projReq = {}
        return
    end

    local selfName = string.lower(CleanName(UnitName("player") or ""))
    local found = {}
    local req = {}
    local idx = 0
    local ok, res = pcall(AZS_GetWorldAnchors, ANCHOR_QUERY, nil, 32)
    if ok and type(res) == "table" and type(res.entries) == "table" then
        for i = 1, table.getn(res.entries) do
            local e = res.entries[i]
            local cleanN = CleanName(e.name)
            if e.anchorId and cleanN ~= "" and string.lower(cleanN) ~= selfName then
                idx = idx + 1
                found[idx] = {
                    id = e.anchorId,
                    name = cleanN,
                    class = ResolveMemberClass(cleanN),
                    downed = (e.kind == "downedPartyMember" or (e.state ~= nil and e.state ~= "alive")),
                }
                req[idx] = {
                    anchorId = e.anchorId,
                    attachment = "overhead",
                    offset = { x = 0, y = 0, z = 0 },
                }
            end
        end
    end
    partyAnchors = found
    partyCount = idx
    projReq = req
end

local function UpdatePartyMarksPositions()
    if isZoning or zoneSettleTimer > 0 or partyCount == 0 or type(AZS_ProjectWorldAnchors) ~= "function" then
        for i = 1, table.getn(markFrames) do
            if markFrames[i]:IsShown() then markFrames[i]:Hide() end
        end
        return
    end

    local ok, res = pcall(AZS_ProjectWorldAnchors, projReq)
    local entries = (ok and type(res) == "table") and res.entries or nil
    if not entries then return end

    local cfg = (SilveryxdUIDB and SilveryxdUIDB.partyMarks) or { size = 34, yOffset = 22, showName = true }
    local sz = tonumber(cfg.size) or 34
    local yOff = tonumber(cfg.yOffset) or 22
    local showName = (cfg.showName ~= false)
    local ratio = cachedScaleRatio

    local shownIdx = 0
    for i = 1, partyCount do
        local spot = entries[i]
        local anc = partyAnchors[i]
        if spot and spot.state == "onScreen" and spot.x and spot.y then
            shownIdx = shownIdx + 1
            local mf = GetMarkFrame(shownIdx)
            ApplyBadgeStyle(mf, anc.class or "WARRIOR", anc.name, sz, showName, anc.downed)

            local sx = math.floor((spot.x * ratio) + 0.5)
            local sy = math.floor((spot.y * ratio) + yOff + 0.5)
            if mf.lastX ~= sx or mf.lastY ~= sy or not mf:IsShown() then
                mf.lastX = sx
                mf.lastY = sy
                mf:ClearAllPoints()
                mf:SetPoint("CENTER", UIParent, "BOTTOMLEFT", sx, sy)
                mf:Show()
            end
        end
    end

    for i = shownIdx + 1, table.getn(markFrames) do
        if markFrames[i]:IsShown() then
            markFrames[i]:Hide()
        end
    end
end

function SilveryxdUI:RefreshPartyMarks()
    classCache = {}
    UpdateScaleRatio()
    local cfg = (SilveryxdUIDB and SilveryxdUIDB.partyMarks) or {}
    if cfg.enabled == false then
        HideAllMarks()
        return
    end
    UpdateSelfMark(cfg)
    QueryPartyAnchors()
    UpdatePartyMarksPositions()
end

holder:RegisterEvent("PLAYER_LEAVING_WORLD")
holder:RegisterEvent("PLAYER_ENTERING_WORLD")
holder:RegisterEvent("PARTY_MEMBERS_CHANGED")
holder:RegisterEvent("UI_SCALE_CHANGED")
holder:SetScript("OnEvent", function(self, ev)
    if ev == "PLAYER_LEAVING_WORLD" then
        isZoning = true
        zoneSettleTimer = 0
        partyAnchors, partyCount, projReq = {}, 0, {}
        HideAllMarks()
        return
    elseif ev == "PLAYER_ENTERING_WORLD" then
        isZoning = false
        zoneSettleTimer = 0.80
        partyAnchors, partyCount, projReq = {}, 0, {}
        HideAllMarks()
    end
    classCache = {}
    UpdateScaleRatio()
    local cfg = (SilveryxdUIDB and SilveryxdUIDB.partyMarks) or {}
    if cfg.enabled == false then
        HideAllMarks()
        return
    end
    UpdateSelfMark(cfg)
    if zoneSettleTimer <= 0 then
        QueryPartyAnchors()
        UpdatePartyMarksPositions()
    end
end)

local queryTimer = 0
holder:SetScript("OnUpdate", function(self, elapsed)
    local dt = elapsed or 0.03
    if isZoning then return end
    if zoneSettleTimer > 0 then
        zoneSettleTimer = zoneSettleTimer - dt
        return
    end

    local cfg = SilveryxdUIDB and SilveryxdUIDB.partyMarks
    if cfg and cfg.enabled == false then
        HideAllMarks()
        return
    end

    UpdateSelfMark(cfg)

    queryTimer = queryTimer + dt
    if queryTimer >= 0.40 then
        queryTimer = 0
        QueryPartyAnchors()
    end

    if partyCount > 0 then
        UpdatePartyMarksPositions()
    end
end)


