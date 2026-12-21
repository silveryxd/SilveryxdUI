-- Addon Name: SilveryxdUI
-- File: BossPlates.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.

local f = CreateFrame("Frame", "SilveryxdUI_BossPlatesFrame", UIParent)
f:RegisterEvent("PLAYER_LEAVING_WORLD")
f:RegisterEvent("PLAYER_ENTERING_WORLD")

local isZoning = false
local zoneSettleTimer = 0

local cachedPlates, lastChildCount = {}, 0
local liveUnitKinds, unitKindMaxHPs = {}, {}
local learnedUnitKinds, learnedUnitHPs = {}, {}
local anchorList, anchorKindsByName = {}, {}

local unitIdToName = {}
local debuffsByUnitId = {}
local debuffsByName = {}
local spellIconCache = {}
local MAX_DEBUFF_ICONS = 8

-- Crisp TrueType font + dark drop shadow for all nameplate text (Segoe UI Semibold).
-- No "OUTLINE" flag (3.3.5a's outline bakes small text jagged); the shadow is applied at runtime instead.
local PLATE_FONT = "Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf"
local function ApplyPlateFont(fs, size)
    if not fs then return end
    fs:SetFont(PLATE_FONT, size or 11, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
end

local KIND_MAP = {
    elite = "elite",
    eliteLair = "elite",
    elitelair = "elite",
    rareelite = "elite",
    rareElite = "elite",
    rare = "elite",
    miniboss = "elite",
    champion = "elite",
    subboss = "elite",
    commander = "elite",
    guardian = "guardian",
    guardianLair = "guardian",
    guardianlair = "guardian",
    boss = "boss",
    worldboss = "boss",
    final = "boss",
    finalBoss = "boss",
    finalboss = "boss",
}

local TRASH_KINDS = {
    [""] = true,
    normal = true,
    trash = true,
    minion = true,
    swarm = true,
    critter = true,
    pet = true,
    totem = true,
    cache = true,
    partymember = true,
    downedpartymember = true,
}

local function NormalizeKind(rawKind)
    local s = tostring(rawKind or "")
    local low = string.lower(s)
    if KIND_MAP[s] then return KIND_MAP[s] end
    if KIND_MAP[low] then return KIND_MAP[low] end
    if not TRASH_KINDS[low] then
        if string.find(low, "boss") or string.find(low, "final") then return "boss" end
        if string.find(low, "guard") then return "guardian" end
        return "elite"
    end
    return nil
end

local function CleanPlateName(raw)
    if not raw then return "" end
    local s = string.gsub(tostring(raw), "|c%x%x%x%x%x%x%x%x", "")
    s = string.gsub(s, "|r", "")
    s = string.gsub(s, "^%s+", "")
    s = string.gsub(s, "%s+$", "")
    return s
end

local function NamesMatch(plateName, refName)
    if not plateName or not refName or plateName == "" or refName == "" then return false end
    return string.lower(plateName) == string.lower(refName)
end

local function RememberUnitKind(uName, kind, maxHP)
    if not uName or uName == "" or not kind or kind == "trash" then return end
    local key = string.lower(uName)
    if maxHP and maxHP > 0 then
        learnedUnitHPs[key] = learnedUnitHPs[key] or {}
        local list = learnedUnitHPs[key]
        local updated = false
        for i = 1, table.getn(list) do
            if math.abs(list[i].hp - maxHP) <= math.max(5, maxHP * 0.05) then
                list[i].kind = kind
                updated = true
                break
            end
        end
        if not updated then
            table.insert(list, { kind = kind, hp = maxHP })
        end
    end
    if kind ~= "guardian" or not learnedUnitKinds[key] then
        learnedUnitKinds[key] = kind
    end
end

local function ExtractUnitIdFromGUID(guid)
    if not guid or type(guid) ~= "string" then return nil end
    local len = string.len(guid)
    if len < 6 then return nil end
    local hexPart = string.sub(guid, len - 5, len)
    return tonumber(hexPart, 16)
end

local function IsNameplateFrame(frame)
    if not frame then return false end
    if frame.sxdIsPlate then return true end
    if frame.isAzeriteStyled then
        frame.sxdIsPlate = true
        return true
    end
    local fn = frame:GetName() or ""
    if string.find(fn, "NamePlate", 1, true) then
        frame.sxdIsPlate = true
        return true
    end
    if fn == "" and frame:GetObjectType() == "Frame" and frame:GetNumChildren() >= 1 then
        local ch = { frame:GetChildren() }
        for i = 1, table.getn(ch) do
            if ch[i] and ch[i]:GetObjectType() == "StatusBar" then
                frame.sxdIsPlate = true
                return true
            end
        end
    end
    return false
end

local function ApplyOverlapMode(onlyBossPlates)
    if type(SetCVar) ~= "function" then return end
    if onlyBossPlates then
        pcall(SetCVar, "nameplateAllowOverlap", 1)
    end
end

f:SetScript("OnEvent", function(self, ev)
    if ev == "PLAYER_LEAVING_WORLD" then
        isZoning = true
        zoneSettleTimer = 0
        cachedPlates, lastChildCount = {}, 0
        anchorList, anchorKindsByName = {}, {}
    elseif ev == "PLAYER_ENTERING_WORLD" then
        isZoning = false
        zoneSettleTimer = 0.80
        cachedPlates, lastChildCount = {}, 0
        liveUnitKinds, unitKindMaxHPs = {}, {}
        anchorList, anchorKindsByName = {}, {}
        unitIdToName, debuffsByUnitId, debuffsByName = {}, {}, {}
        local pCfg = SilveryxdUIDB and SilveryxdUIDB.plates
        if pCfg and pCfg.enabled then
            ApplyOverlapMode(true)
        end
    end
end)

local function GetDebuffIconTex(spellId, rawIcon)
    if rawIcon and rawIcon ~= "" then
        if string.find(rawIcon, "\\", 1, true) then
            return rawIcon
        end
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

local function SyncOfficialUnits()
    if type(AZS_UNITS) ~= "table" then return end
    local count = table.getn(AZS_UNITS)
    local newKinds, newHPs = {}, {}
    for i = 1, count do
        local u = AZS_UNITS[i]
        if type(u) == "table" then
            local uName = CleanPlateName(u.name or u[3])
            local mapped = NormalizeKind(u.kind or u[1])
            local uid = tonumber(u.id or u[2])
            if uid and uName ~= "" then
                unitIdToName[uid] = string.lower(uName)
            end
            if uName ~= "" and mapped then
                local maxHP = tonumber(u.hpm or u[5]) or 0
                if maxHP > 0 then
                    newHPs[uName] = newHPs[uName] or {}
                    table.insert(newHPs[uName], { kind = mapped, hp = maxHP })
                end
                if mapped ~= "guardian" then
                    newKinds[uName] = mapped
                end
                RememberUnitKind(uName, mapped, maxHP)
            end
        end
    end
    liveUnitKinds, unitKindMaxHPs = newKinds, newHPs
end

local function UpsertDebuffEntry(list, entry)
    for i = 1, table.getn(list) do
        local ex = list[i]
        if (entry.spellId > 0 and ex.spellId == entry.spellId) or (entry.name ~= "" and ex.name == entry.name) then
            if entry.count > ex.count then ex.count = entry.count end
            if entry.permanent or entry.expires > ex.expires then
                ex.permanent = entry.permanent
                ex.expires = entry.expires
            end
            return
        end
    end
    table.insert(list, entry)
end

local function SyncOfficialDebuffs()
    local pCfg = SilveryxdUIDB and SilveryxdUIDB.plates
    if (pCfg and pCfg.showDebuffs == false) or type(AZS_DEBUFFS) ~= "table" then
        debuffsByUnitId, debuffsByName = {}, {}
        return
    end

    for i = 1, table.getn(anchorList) do
        local a = anchorList[i]
        if a.unitId and a.name and a.name ~= "" then
            unitIdToName[a.unitId] = string.lower(a.name)
        end
    end

    local now = GetTime()
    local atTime = tonumber(AZS_DEBUFFS_AT) or now
    local elapsedSincePacket = math.max(0, now - atTime)
    local byId, nameOwner = {}, {}

    for _, d in pairs(AZS_DEBUFFS) do
        if type(d) == "table" then
            local uid = tonumber(d.id)
            local lowName = (uid and unitIdToName[uid]) or (d.unitName and string.lower(CleanPlateName(d.unitName)))
            local perm = (tonumber(d.permanent) == 1)
            local secs = tonumber(d.secs) or tonumber(d.duration) or 0
            local rem = (not perm and secs > 0) and (secs - elapsedSincePacket) or 0

            if perm or secs == 0 or rem > -0.5 then
                local entry = {
                    spellId = tonumber(d.spell) or 0,
                    name = d.name or "Debuff",
                    icon = GetDebuffIconTex(d.spell, d.icon),
                    count = tonumber(d.stacks) or 1,
                    permanent = perm,
                    expires = (not perm and rem > 0) and (now + rem) or 0,
                }
                if uid then
                    byId[uid] = byId[uid] or {}
                    UpsertDebuffEntry(byId[uid], entry)
                    if lowName and lowName ~= "" then
                        nameOwner[lowName] = uid
                    end
                elseif lowName and lowName ~= "" then
                    if type(nameOwner[lowName]) ~= "table" then
                        nameOwner[lowName] = {}
                    end
                    UpsertDebuffEntry(nameOwner[lowName], entry)
                end
            end
        end
    end

    local byName = {}
    for lowName, owner in pairs(nameOwner) do
        if type(owner) == "number" then
            byName[lowName] = byId[owner]
        elseif type(owner) == "table" then
            byName[lowName] = owner
        end
    end
    debuffsByUnitId, debuffsByName = byId, byName
end

local ANCHOR_QUERY = { kinds = { "elite", "eliteLair", "rare", "rareElite", "champion", "miniboss", "guardian", "guardianLair", "boss", "finalBoss" }, states = { "alive" } }

local function QueryWorldAnchors()
    if type(AZS_GetWorldAnchors) ~= "function" then return end
    local found, byName, cursor = {}, {}, nil
    for page = 1, 4 do
        local ok, res = pcall(AZS_GetWorldAnchors, ANCHOR_QUERY, cursor, 256)
        if not ok or type(res) ~= "table" or type(res.entries) ~= "table" then break end
        for i = 1, table.getn(res.entries) do
            local e = res.entries[i]
            local mapped = NormalizeKind(e.kind)
            local cleanN = CleanPlateName(e.name)
            local uid = tonumber(e.unitId or e.id) or ExtractUnitIdFromGUID(e.guid or e.anchorId)
            if uid and cleanN ~= "" then
                unitIdToName[uid] = string.lower(cleanN)
            end
            if mapped and cleanN ~= "" and e.anchorId then
                table.insert(found, { id = e.anchorId, unitId = uid, kind = mapped, name = cleanN })
                if byName[cleanN] and byName[cleanN] ~= mapped then
                    byName[cleanN] = "mixed"
                else
                    byName[cleanN] = mapped
                end
                RememberUnitKind(cleanN, mapped, 0)
            end
        end
        if not res.hasMore or not res.nextCursor then break end
        cursor = res.nextCursor
    end
    anchorList, anchorKindsByName = found, byName
end

local function ScanPlateRegions(plate)
    if plate.sxdScanned and plate.sxdBar and plate.sxdNameFS then
        return plate.sxdSk, plate.sxdLvlFS, plate.sxdNameFS, plate.sxdBar
    end

    local sk, lvlFS, nameFS = nil, nil, nil
    local regs = { plate:GetRegions() }
    for i = 1, table.getn(regs) do
        local r = regs[i]
        if r and r ~= plate.sxdSkull then
            local ot = r:GetObjectType()
            if ot == "Texture" then
                local tex = tostring(r:GetTexture() or "")
                if string.find(tex, "Skull") or string.find(tex, "Elite") or string.find(tex, "Rare") or string.find(tex, "Dragon") then
                    sk = r
                end
            elseif ot == "FontString" then
                local txt = CleanPlateName(r:GetText())
                if string.find(txt, "^%d+$") then
                    lvlFS = r
                elseif txt ~= "" and not nameFS then
                    nameFS = r
                end
            end
        end
    end
    if not plate.sxdBar then
        local ch = { plate:GetChildren() }
        for i = 1, table.getn(ch) do
            if ch[i] and ch[i]:GetObjectType() == "StatusBar" then
                plate.sxdBar = ch[i]
                local sRegs = { ch[i]:GetRegions() }
                for j = 1, table.getn(sRegs) do
                    if sRegs[j] and sRegs[j]:GetObjectType() == "FontString" then
                        plate.sxdOrigHP = sRegs[j]
                        break
                    end
                end
                break
            end
        end
    end
    plate.sxdSk = sk
    plate.sxdLvlFS = lvlFS
    plate.sxdNameFS = nameFS
    if plate.sxdBar and nameFS and CleanPlateName(nameFS:GetText() or "") ~= "" then
        plate.sxdScanned = true
    end
    return sk, lvlFS, nameFS, plate.sxdBar
end

local function MatchAnchorsToPlates()
    local count = table.getn(anchorList)
    if count == 0 or count > 256 or type(AZS_ProjectWorldAnchors) ~= "function" then return end
    local req = {}
    for i = 1, count do
        req[i] = { anchorId = anchorList[i].id, attachment = "overhead", offset = { x = 0, y = 0, z = 0 } }
    end
    local ok, res = pcall(AZS_ProjectWorldAnchors, req)
    local entries = (ok and type(res) == "table") and res.entries or nil
    if type(entries) ~= "table" then return end

    local wfScale = WorldFrame:GetEffectiveScale()
    local uiScale = UIParent:GetEffectiveScale()
    local now = GetTime()
    local claimed = {}
    local totalPlates = table.getn(cachedPlates)

    for i = 1, count do
        local spot, anc = entries[i], anchorList[i]
        if spot and spot.state == "onScreen" and spot.x and spot.y then
            local bestPlate, bestDist = nil, nil
            local fbPlate, fbDist = nil, nil
            for j = 1, totalPlates do
                local p = cachedPlates[j]
                if p and p:IsShown() and not claimed[p] then
                    local _, _, nFS = ScanPlateRegions(p)
                    local curName = CleanPlateName(nFS and nFS:GetText() or "")
                    p.sxdUnitName = curName
                    if NamesMatch(curName, anc.name) then
                        local px, py = p:GetCenter()
                        if px and py then
                            local pScale = p:GetEffectiveScale()
                            local s1 = pScale / wfScale
                            local dx1, dy1 = (px * s1) - spot.x, (py * s1) - spot.y
                            local d2_wf = (dx1 * dx1) + (dy1 * dy1)

                            local s2 = pScale / uiScale
                            local dx2, dy2 = (px * s2) - spot.x, (py * s2) - spot.y
                            local d2_ui = (dx2 * dx2) + (dy2 * dy2)

                            local d2 = math.min(d2_wf, d2_ui)
                            if d2 <= 14400 and (not bestDist or d2 < bestDist) then
                                bestPlate, bestDist = p, d2
                            end
                            if not fbDist or d2 < fbDist then
                                fbPlate, fbDist = p, d2
                            end
                        end
                    end
                end
            end
            local chosen = bestPlate or fbPlate
            if chosen then
                claimed[chosen] = true
                chosen.sxdAnchorKind = anc.kind
                chosen.sxdAnchorName = chosen.sxdUnitName
                chosen.sxdAnchorUnitId = anc.unitId
                chosen.sxdAnchorTime = now
            end
        end
    end
end

local function CheckUnitTokenKind(unitTok, uName)
    if type(AZS_UnitKind) ~= "function" or not UnitExists(unitTok) then return nil end
    local tName = CleanPlateName(UnitName(unitTok) or "")
    if NamesMatch(uName, tName) then
        local uid = ExtractUnitIdFromGUID(UnitGUID(unitTok))
        if uid then
            unitIdToName[uid] = string.lower(tName)
        end
        return NormalizeKind(AZS_UnitKind(unitTok)), uid
    end
    return nil
end

local function ClassifyUnit(plate, uName, maxHP, hasNativeSkull, isTarget)
    if not uName or uName == "" then return "trash" end

    if plate.sxdAnchorKind and (GetTime() - (plate.sxdAnchorTime or 0)) < 2.0 then
        if NamesMatch(uName, plate.sxdAnchorName) then
            RememberUnitKind(uName, plate.sxdAnchorKind, maxHP)
            return plate.sxdAnchorKind
        end
    end

    if isTarget then
        local tk, tuid = CheckUnitTokenKind("target", uName)
        if tuid then
            plate.sxdAnchorUnitId = tuid
            plate.sxdAnchorName = uName
        end
        if tk then
            RememberUnitKind(uName, tk, maxHP)
            return tk
        end
    end
    local mk, muid = CheckUnitTokenKind("mouseover", uName)
    if muid then
        plate.sxdAnchorUnitId = muid
        plate.sxdAnchorName = uName
    end
    if mk then
        RememberUnitKind(uName, mk, maxHP)
        return mk
    end

    local hpList = unitKindMaxHPs[uName]
    if hpList then
        for i = 1, table.getn(hpList) do
            local refHP = hpList[i].hp
            if maxHP and maxHP > 0 and math.abs(maxHP - refHP) <= math.max(5, refHP * 0.05) then
                return hpList[i].kind
            end
        end
        if not liveUnitKinds[uName] and not anchorKindsByName[uName] then
            return "guardian"
        end
    end

    local byAnc = anchorKindsByName[uName]
    if byAnc and byAnc ~= "mixed" then return byAnc end

    if liveUnitKinds[uName] then return liveUnitKinds[uName] end

    local lowKey = string.lower(uName)
    local lHpList = learnedUnitHPs[lowKey]
    if lHpList and maxHP and maxHP > 0 then
        for i = 1, table.getn(lHpList) do
            local refHP = lHpList[i].hp
            if math.abs(maxHP - refHP) <= math.max(5, refHP * 0.05) then
                return lHpList[i].kind
            end
        end
    end
    if learnedUnitKinds[lowKey] then
        return learnedUnitKinds[lowKey]
    end

    if hasNativeSkull then
        RememberUnitKind(uName, "boss", maxHP)
        return "boss"
    end
    return "trash"
end

local function HookBar(plate, bar)
    if not bar or bar.sxdBarHooked then return end
    bar.sxdBarHooked = true
    bar.sxdOwnerPlate = plate

    local origSetColor = bar.SetStatusBarColor
    bar.SetStatusBarColor = function(self, r, g, b, a)
        local pCfg = SilveryxdUIDB and SilveryxdUIDB.plates
        local k = plate.sxdKind
        if pCfg and pCfg.enabled and k and k ~= "trash" then
            local col = pCfg[k] or { 0.68, 0.25, 0.95 }
            origSetColor(self, col[1], col[2], col[3], a or 1)
        else
            origSetColor(self, r, g, b, a)
        end
    end

    local origShow = bar.Show
    bar.Show = function(self)
        local pCfg = SilveryxdUIDB and SilveryxdUIDB.plates
        if pCfg and pCfg.enabled and (plate.sxdKind == "trash" or plate.sxdKind == nil) then
            self:Hide()
            return
        end
        origShow(self)
    end
end

local function HidePlateDebuffs(plate)
    if plate.sxdDebuffHolder and plate.sxdDebuffHolder:IsShown() then
        plate.sxdDebuffHolder:Hide()
    end
end

local function EnsurePlateDebuffStrip(plate, bar, nameFS, icSize)
    if not plate.sxdDebuffHolder then
        local dh = CreateFrame("Frame", nil, bar)
        dh:SetHeight(icSize + 2)
        dh:SetFrameLevel(bar:GetFrameLevel() + 6)
        dh.icons = {}
        for i = 1, MAX_DEBUFF_ICONS do
            local ic = CreateFrame("Frame", nil, dh)
            ic:SetWidth(icSize)
            ic:SetHeight(icSize)
            ic:SetBackdrop({
                bgFile = "Interface\\Buttons\\WHITE8X8",
                edgeFile = "Interface\\Buttons\\WHITE8X8",
                tile = false, edgeSize = 1,
                insets = { left = 1, right = 1, top = 1, bottom = 1 }
            })
            ic:SetBackdropColor(0, 0, 0, 0.9)
            ic:SetBackdropBorderColor(0.85, 0.20, 0.20, 1.0)

            local tex = ic:CreateTexture(nil, "ARTWORK")
            tex:SetPoint("TOPLEFT", ic, "TOPLEFT", 1, -1)
            tex:SetPoint("BOTTOMRIGHT", ic, "BOTTOMRIGHT", -1, 1)
            tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            ic.tex = tex

            local stackFS = ic:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
            stackFS:SetPoint("BOTTOMRIGHT", ic, "BOTTOMRIGHT", 1, 0)
            stackFS:SetJustifyH("RIGHT")
            ApplyPlateFont(stackFS)
            ic.stack = stackFS

            local timeFS = ic:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            timeFS:SetPoint("TOP", ic, "TOP", 0, 1)
            timeFS:SetJustifyH("CENTER")
            ApplyPlateFont(timeFS)
            ic.time = timeFS

            ic:Hide()
            dh.icons[i] = ic
        end
        plate.sxdDebuffHolder = dh
    end

    local dh = plate.sxdDebuffHolder
    if dh.curSize ~= icSize then
        dh.curSize = icSize
        dh:SetHeight(icSize + 2)
        for i = 1, MAX_DEBUFF_ICONS do
            dh.icons[i]:SetWidth(icSize)
            dh.icons[i]:SetHeight(icSize)
        end
    end

    dh:ClearAllPoints()
    if nameFS then
        dh:SetPoint("BOTTOM", nameFS, "TOP", 0, 3)
    else
        dh:SetPoint("BOTTOM", bar, "TOP", 0, 16)
    end
    return dh
end

local function UpdatePlateDebuffs(plate, bar, nameFS, uName)
    local pCfg = SilveryxdUIDB and SilveryxdUIDB.plates
    if (pCfg and pCfg.showDebuffs == false) or not uName or uName == "" then
        HidePlateDebuffs(plate)
        return
    end

    local uid = (plate.sxdAnchorUnitId and NamesMatch(uName, plate.sxdAnchorName)) and plate.sxdAnchorUnitId or nil
    local list = (uid and debuffsByUnitId[uid]) or debuffsByName[string.lower(uName)]
    if not list or table.getn(list) == 0 then
        HidePlateDebuffs(plate)
        return
    end

    local icSize = (pCfg and tonumber(pCfg.debuffSize)) or 16
    local step = icSize + 2
    local now = GetTime()
    local total = table.getn(list)
    local dh = EnsurePlateDebuffStrip(plate, bar, nameFS, icSize)
    local showCount = math.min(MAX_DEBUFF_ICONS, total)

    local shown = 0
    for i = 1, showCount do
        local d = list[i]
        if d.permanent or not d.expires or d.expires == 0 or d.expires > now then
            shown = shown + 1
            local ic = dh.icons[shown]
            ic:ClearAllPoints()
            ic:SetPoint("LEFT", dh, "LEFT", (shown - 1) * step, 0)
            ic.tex:SetTexture(d.icon)

            if d.count and d.count > 1 then
                ic.stack:SetText(tostring(d.count))
                ic.stack:Show()
            else
                ic.stack:Hide()
            end

            if not d.permanent and d.expires and d.expires > now then
                local rem = d.expires - now
                if rem >= 10 then
                    ic.time:SetText(tostring(math.floor(rem + 0.5)))
                else
                    ic.time:SetText(string.format("%.1f", rem))
                end
                ic.time:Show()
            else
                ic.time:Hide()
            end
            ic:Show()
        end
    end

    if shown == 0 then
        HidePlateDebuffs(plate)
        return
    end

    dh:SetWidth(shown * step - 2)
    for i = shown + 1, MAX_DEBUFF_ICONS do
        dh.icons[i]:Hide()
    end
    dh:Show()
end

local function SetTrashHidden(plate, bar, nameFS, hide)
    if hide then
        HidePlateDebuffs(plate)
        if plate.sxdHideState == "hidden" and (not bar or not bar:IsShown()) then return end
        plate.sxdHideState = "hidden"
        if not plate.sxdOrigW then
            local w, h = plate:GetWidth(), plate:GetHeight()
            if w and w > 10 then plate.sxdOrigW = w; plate.sxdOrigH = h end
        end
        local regs = { plate:GetRegions() }
        for i = 1, table.getn(regs) do
            local r = regs[i]
            if r and r ~= plate.sxdSkull then r:SetAlpha(0) end
        end
        plate:SetWidth(1)
        plate:SetHeight(1)
        if bar then bar:Hide() end
        if plate.sxdSkull then plate.sxdSkull:Hide() end
        if plate.sxdText then plate.sxdText:SetText("") end
    else
        if plate.sxdHideState == "shown" and (not bar or not bar:IsShown()) then return end
        plate.sxdHideState = "shown"
        local regs = { plate:GetRegions() }
        for i = 1, table.getn(regs) do
            local r = regs[i]
            if r and r ~= plate.sxdSkull then
                r:SetAlpha((r == nameFS) and 1 or 0)
            end
        end
        if plate.sxdOrigW then
            plate:SetWidth(plate.sxdOrigW)
            plate:SetHeight(plate.sxdOrigH)
        end
        if bar then bar:Show() end
    end
end

local function EnsureCleanBarStyle(plate, bar)
    if not bar or plate.sxdCleanStyled then return end
    plate.sxdCleanStyled = true

    local bRegs = { bar:GetRegions() }
    for i = 1, table.getn(bRegs) do
        local br = bRegs[i]
        if br and br:GetObjectType() == "Texture" and br ~= bar:GetStatusBarTexture() then
            br:SetAlpha(0)
        end
    end

    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        tile = false, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 }
    })
    bar:SetBackdropColor(0.05, 0.05, 0.07, 0.90)
    bar:SetBackdropBorderColor(0.0, 0.0, 0.0, 1.0)

    local holder = CreateFrame("Frame", nil, bar)
    holder:SetAllPoints(bar)
    holder:SetFrameLevel(bar:GetFrameLevel() + 5)

    local txt = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    txt:SetPoint("CENTER", holder, "CENTER", 0, 0)
    txt:SetJustifyH("CENTER")
    ApplyPlateFont(txt)
    plate.sxdText = txt
end

local function ProcessPlate(plate, hasTarget, targetName)
    local sk, lvlFS, nameFS, bar = ScanPlateRegions(plate)
    if bar then HookBar(plate, bar) end

    local nativeSkull = (sk and sk:IsShown()) or plate.sxdWasNativeSkull
    if nativeSkull then plate.sxdWasNativeSkull = true end

    local uName = CleanPlateName(nameFS and nameFS:GetText() or "")
    if plate.sxdUnitName ~= uName then
        plate.sxdUnitName = uName
        plate.sxdHideState = nil
        plate.sxdStyledKind = nil
    end

    local maxHP = 0
    if bar then local _, m = bar:GetMinMaxValues(); maxHP = m or 0 end
    local isTarget = hasTarget and (plate:GetAlpha() == 1) and NamesMatch(uName, targetName)

    local kind = ClassifyUnit(plate, uName, maxHP, nativeSkull, isTarget)
    plate.sxdKind = kind

    if kind == "trash" then
        if bar and bar:IsShown() then
            plate.sxdHideState = nil
        end
        SetTrashHidden(plate, bar, nameFS, true)
        return
    end

    SetTrashHidden(plate, bar, nameFS, false)
    if lvlFS then lvlFS:SetAlpha(0) end
    if sk then sk:SetAlpha(0) end
    if not plate.sxdSkull then
        local newSk = plate:CreateTexture(nil, "OVERLAY")
        newSk:SetWidth(15); newSk:SetHeight(15); newSk:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
        plate.sxdSkull = newSk
    end

    local pCfg = SilveryxdUIDB and SilveryxdUIDB.plates
    local col = (pCfg and pCfg[kind]) or { 0.68, 0.25, 0.95 }
    if bar then
        EnsureCleanBarStyle(plate, bar)
        bar:SetStatusBarColor(col[1], col[2], col[3])
        if plate.sxdStyledKind ~= kind then
            plate.sxdStyledKind = kind
            bar:ClearAllPoints()
            bar:SetPoint("CENTER", plate, "CENTER", 0, -4)
            if nameFS then
                nameFS:ClearAllPoints()
                nameFS:SetPoint("BOTTOM", bar, "TOP", 0, 3)
                nameFS:SetJustifyH("CENTER")
                nameFS:SetShadowOffset(1, -1)
            end
            plate.sxdSkull:ClearAllPoints()
            plate.sxdSkull:SetPoint("RIGHT", bar, "LEFT", -3, 0)
            plate.sxdSkull:Show()
        end

        UpdatePlateDebuffs(plate, bar, nameFS, uName)

        local hpStr = ""
        if plate.sxdOrigHP then hpStr = plate.sxdOrigHP:GetText() or ""; plate.sxdOrigHP:SetAlpha(0) end
        local _, maxV = bar:GetMinMaxValues(); local curV = bar:GetValue()
        local pct = (maxV and maxV > 0) and (math.floor(((curV / maxV) * 100) + 0.5) .. "%") or ""
        local fullTxt = hpStr ~= "" and (hpStr .. "  " .. pct) or pct
        if plate.sxdText and plate.sxdLastTxt ~= fullTxt then
            plate.sxdLastTxt = fullTxt
            plate.sxdText:SetText(fullTxt)
        end
    end
end

local function HookPlate(plate)
    if plate.sxdHooked then return end
    plate.sxdHooked = true
    local origOnShow = plate:GetScript("OnShow")
    plate:SetScript("OnShow", function(self)
        self.sxdScanned = nil
        self.sxdWasNativeSkull = false
        self.sxdAnchorKind = nil
        self.sxdAnchorUnitId = nil
        self.sxdUnitName = nil
        self.sxdKind = nil
        self.sxdHideState = nil
        self.sxdStyledKind = nil
        self.sxdLastTxt = nil
        HidePlateDebuffs(self)
        if origOnShow then origOnShow(self) end
        local pCfg = SilveryxdUIDB and SilveryxdUIDB.plates
        if pCfg and pCfg.enabled then
            local hasT = UnitExists("target")
            ProcessPlate(self, hasT, hasT and CleanPlateName(UnitName("target")) or nil)
        else
            local _, _, nFS, b = ScanPlateRegions(self)
            SetTrashHidden(self, b, nFS, false)
        end
    end)
end

local function RebuildPlateCache(pCfg, enabled)
    local allKids = { WorldFrame:GetChildren() }
    local filtered = {}
    local clickThrough = pCfg and pCfg.clickThrough
    local hasTarget = UnitExists("target")
    local targetName = hasTarget and CleanPlateName(UnitName("target")) or nil
    for i = 1, table.getn(allKids) do
        local kid = allKids[i]
        if IsNameplateFrame(kid) then
            table.insert(filtered, kid)
            if not kid.sxdHooked then
                if clickThrough and kid:IsMouseEnabled() then kid:EnableMouse(false) end
                HookPlate(kid)
                if kid:IsShown() and enabled then
                    ProcessPlate(kid, hasTarget, targetName)
                end
            end
        end
    end
    cachedPlates = filtered
end

local syncTimer, anchorTimer, projectTimer, scanTimer, cacheTimer, lastOverlapState = 0, 0, 0, 0, 0, nil
f:SetScript("OnUpdate", function(self, elapsed)
    local dt = elapsed or 0.03
    if isZoning then return end
    if zoneSettleTimer > 0 then
        zoneSettleTimer = zoneSettleTimer - dt
        return
    end

    local pCfg = SilveryxdUIDB and SilveryxdUIDB.plates
    local enabled = pCfg and pCfg.enabled
    if enabled ~= lastOverlapState then
        lastOverlapState = enabled
        ApplyOverlapMode(enabled)
    end

    cacheTimer = cacheTimer + dt
    local curCount = WorldFrame:GetNumChildren()
    if curCount ~= lastChildCount or cacheTimer >= 0.25 then
        lastChildCount = curCount
        cacheTimer = 0
        RebuildPlateCache(pCfg, enabled)
    end

    syncTimer = syncTimer + dt
    if syncTimer >= 0.20 then
        syncTimer = 0
        SyncOfficialUnits()
    end

    anchorTimer = anchorTimer + dt
    if anchorTimer >= 0.15 then
        anchorTimer = 0
        QueryWorldAnchors()
    end

    projectTimer = projectTimer + dt
    if projectTimer >= 0.08 then
        projectTimer = 0
        MatchAnchorsToPlates()
    end

    scanTimer = scanTimer + dt
    if scanTimer < 0.06 then return end
    scanTimer = 0

    SyncOfficialUnits()
    SyncOfficialDebuffs()

    local clickThrough = pCfg and pCfg.clickThrough
    local hasTarget = UnitExists("target")
    local targetName = hasTarget and CleanPlateName(UnitName("target")) or nil

    for i = 1, table.getn(cachedPlates) do
        local plate = cachedPlates[i]
        if clickThrough and plate:IsMouseEnabled() then plate:EnableMouse(false) end
        HookPlate(plate)
        if plate:IsShown() then
            if enabled then
                ProcessPlate(plate, hasTarget, targetName)
            else
                plate.sxdKind = nil
                HidePlateDebuffs(plate)
                local _, _, nFS, b = ScanPlateRegions(plate)
                SetTrashHidden(plate, b, nFS, false)
            end
        end
    end
end)




