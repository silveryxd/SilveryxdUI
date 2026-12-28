-- Addon Name: SilveryxdUI
-- File: ChestMarks.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.
--
-- A gold chest badge above every cache currently in the world, using the
-- same world-anchor API as PartyMarks (kinds = "cache"). Icon only, no
-- label, visible at all distances. Caches keep their place (server-
-- provided), so the badge sits still on the ground chest.

local holder = CreateFrame("Frame", "SilveryxdUIChestMarksHolder", UIParent)
holder:SetFrameStrata("LOW")
holder:SetAllPoints(UIParent)

local isZoning = false
local zoneSettleTimer = 0

local markFrames = {}
local projReq = {}
local chestKinds = {}
local chestCount = 0
local cachedScaleRatio = 1.0
-- A chest this close to the hero (yards) hides its mark: either it is right there to be
-- looted (the mark would cover it) or it is already opened - the server pins an opened
-- chest's place to the hero and keeps it listed until the next spawn, so a dead chest
-- reads as "hugging" the hero. The check runs every tick on the live distance, so a
-- chest the hero walks away from (e.g. one they could not afford to open) gets its
-- mark back at once; nothing is dropped from the list.
local NEAR_YARDS = 5

local function UpdateScaleRatio()
    local uiScale = UIParent:GetEffectiveScale()
    local wfScale = WorldFrame:GetEffectiveScale()
    cachedScaleRatio = (uiScale and uiScale > 0) and (wfScale / uiScale) or 1.0
end

local function BuildChestBadge()
    local mf = CreateFrame("Frame", nil, holder)
    mf:SetWidth(30)
    mf:SetHeight(30)
    mf:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        tile = false, edgeSize = 2,
        insets = { left = 1, right = 1, top = 1, bottom = 1 }
    })
    mf:SetBackdropColor(0.04, 0.04, 0.06, 0.85)
    mf:SetBackdropBorderColor(0.90, 0.72, 0.25, 1.0)

    local tex = mf:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", mf, "TOPLEFT", 2, -2)
    tex:SetPoint("BOTTOMRIGHT", mf, "BOTTOMRIGHT", -2, 2)
    tex:SetTexture("Interface\\AddOns\\SilveryxdUI\\Assets\\GoldChest.tga")
    mf.icon = tex

    mf:Hide()
    return mf
end

local function ApplyChestStyle(mf, sz)
    if mf.curSize ~= sz then
        mf.curSize = sz
        mf:SetWidth(sz)
        mf:SetHeight(sz)
    end
end

local function GetChestBadge(idx)
    if not markFrames[idx] then
        markFrames[idx] = BuildChestBadge()
    end
    return markFrames[idx]
end

local function HideAllChestMarks()
    for i = 1, table.getn(markFrames) do
        if markFrames[i]:IsShown() then
            markFrames[i]:Hide()
        end
    end
end

local ANCHOR_QUERY = { kinds = { "cache" } }

local function QueryChestAnchors()
    if isZoning or zoneSettleTimer > 0 or type(AZS_GetWorldAnchors) ~= "function" then
        projReq = {}
        chestCount = 0
        return
    end

    local req = {}
    local kinds = {}
    local idx = 0
    local ok, res = pcall(AZS_GetWorldAnchors, ANCHOR_QUERY, nil, 128)
    if ok and type(res) == "table" and type(res.entries) == "table" then
        for i = 1, table.getn(res.entries) do
            local e = res.entries[i]
            if e.anchorId then
                idx = idx + 1
                req[idx] = {
                    anchorId = e.anchorId,
                    attachment = "overhead",
                    offset = { x = 0, y = 0, z = 0 },
                }
                kinds[idx] = e.cacheKind
            end
        end
    end
    projReq = req
    chestKinds = kinds
    chestCount = idx
end

local function UpdateChestMarksPositions()
    if isZoning or zoneSettleTimer > 0 or chestCount == 0 or type(AZS_ProjectWorldAnchors) ~= "function" then
        HideAllChestMarks()
        return
    end

    local ok, res = pcall(AZS_ProjectWorldAnchors, projReq)
    local entries = (ok and type(res) == "table") and res.entries or nil
    if not entries then return end

    local cfg = (SilveryxdUIDB and SilveryxdUIDB.chestMarks) or { size = 34, yOffset = 50 }
    local sz = tonumber(cfg.size) or 34
    local yOff = tonumber(cfg.yOffset) or 50
    local ratio = cachedScaleRatio

    local shownIdx = 0
    for i = 1, chestCount do
        local spot = entries[i]
        local pd = spot and spot.playerDistance
        if spot and spot.state == "onScreen" and spot.x and spot.y and not (pd and pd < NEAR_YARDS) then
            shownIdx = shownIdx + 1
            local mf = GetChestBadge(shownIdx)
            ApplyChestStyle(mf, sz)

            -- Border color carries the chest type: gold = normal, green = boss,
            -- red = cursed. The icon itself stays the same for all three.
            local kind = chestKinds[i]
            if mf.curKind ~= kind then
                mf.curKind = kind
                if kind == "boss" then
                    mf:SetBackdropBorderColor(0.30, 0.80, 0.30, 1.0)
                elseif kind == "cursed" then
                    mf:SetBackdropBorderColor(0.85, 0.22, 0.22, 1.0)
                else
                    mf:SetBackdropBorderColor(0.90, 0.72, 0.25, 1.0)
                end
            end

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

function SilveryxdUI:RefreshChestMarks()
    UpdateScaleRatio()
    local cfg = (SilveryxdUIDB and SilveryxdUIDB.chestMarks) or {}
    if cfg.enabled == false then
        HideAllChestMarks()
        return
    end
    QueryChestAnchors()
    UpdateChestMarksPositions()
end

holder:RegisterEvent("PLAYER_LEAVING_WORLD")
holder:RegisterEvent("PLAYER_ENTERING_WORLD")
holder:RegisterEvent("UI_SCALE_CHANGED")
holder:SetScript("OnEvent", function(self, ev)
    if ev == "PLAYER_LEAVING_WORLD" then
        isZoning = true
        zoneSettleTimer = 0
        projReq = {}
        chestCount = 0
        HideAllChestMarks()
        return
    elseif ev == "PLAYER_ENTERING_WORLD" then
        isZoning = false
        zoneSettleTimer = 0.80
        projReq = {}
        chestCount = 0
        HideAllChestMarks()
    end
    UpdateScaleRatio()
    local cfg = (SilveryxdUIDB and SilveryxdUIDB.chestMarks) or {}
    if cfg.enabled == false then
        HideAllChestMarks()
        return
    end
    if zoneSettleTimer <= 0 then
        QueryChestAnchors()
        UpdateChestMarksPositions()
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

    local cfg = SilveryxdUIDB and SilveryxdUIDB.chestMarks
    if cfg and cfg.enabled == false then
        HideAllChestMarks()
        return
    end

    queryTimer = queryTimer + dt
    if queryTimer >= 0.40 then
        queryTimer = 0
        QueryChestAnchors()
    end

    if chestCount > 0 then
        UpdateChestMarksPositions()
    end
end)
