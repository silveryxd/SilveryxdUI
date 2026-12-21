-- Addon Name: SilveryxdUI
-- File: ChatBox.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.

local f = SilveryxdUI:CreatePanel("chat", "Chat Box", 380, 210, {
    shown = true, scale = 1.0, snapTo = nil, point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 24, y = 95
})
f.title:Hide()
f:SetResizable(true)
f:SetMinResize(220, 140)
f:SetMaxResize(850, 550)

local chatHistory = {}
local hookedFrames = {}
local activeChat = ChatFrame1

local function StripChatCodes(text)
    local s = tostring(text or "")
    s = string.gsub(s, "|c%x%x%x%x%x%x%x%x", "")
    s = string.gsub(s, "|r", "")
    s = string.gsub(s, "|H.-|h(.-)|h", "%1")
    s = string.gsub(s, "|T.-|t", "")
    return s
end

local function HookChatHistory(cf)
    if not cf or hookedFrames[cf] or not cf.AddMessage then return end
    hookedFrames[cf] = true
    chatHistory[cf] = chatHistory[cf] or {}
    local origAdd = cf.AddMessage
    cf.AddMessage = function(self, msg, ...)
        if msg then
            local list = chatHistory[self]
            table.insert(list, tostring(msg))
            if table.getn(list) > 250 then
                table.remove(list, 1)
            end
        end
        return origAdd(self, msg, unpack(arg))
    end
end

-- Copy Chat Popup Frame
local copyFrame = CreateFrame("Frame", "SilveryxdUIChatCopyFrame", UIParent)
copyFrame:SetWidth(480); copyFrame:SetHeight(320)
copyFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
copyFrame:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 14, insets = { left = 4, right = 4, top = 4, bottom = 4 }
})
copyFrame:SetBackdropColor(0.05, 0.05, 0.08, 0.96)
copyFrame:SetFrameStrata("DIALOG")
copyFrame:SetMovable(true); copyFrame:EnableMouse(true); copyFrame:RegisterForDrag("LeftButton")
copyFrame:SetScript("OnDragStart", function(self) self:StartMoving() end)
copyFrame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
copyFrame:Hide()

-- Crisp TrueType font + dark drop shadow for the Copy-Chat popup text (Segoe UI Semibold).
-- No "OUTLINE" flag (3.3.5a's outline bakes small text jagged); the shadow is applied at runtime instead.
-- NOTE: the main chat body font is user-configurable (Chat page "Font Size") and is intentionally NOT changed here.
local CHAT_FONT = "Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf"
local function ApplyChatFont(fs, size)
    if not fs then return end
    fs:SetFont(CHAT_FONT, size or 11, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
end

local copyTitle = copyFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
copyTitle:SetPoint("TOPLEFT", copyFrame, "TOPLEFT", 14, -12)
copyTitle:SetText("|cff66ccffSilveryxdUI|r  |cffaaaaaaCopy Chat (Ctrl+C)|r")
ApplyChatFont(copyTitle, 12)

local copyClose = CreateFrame("Button", nil, copyFrame, "UIPanelCloseButton")
copyClose:SetPoint("TOPRIGHT", copyFrame, "TOPRIGHT", -4, -4)

local copyScroll = CreateFrame("ScrollFrame", "SilveryxdUIChatCopyScroll", copyFrame, "UIPanelScrollFrameTemplate")
copyScroll:SetPoint("TOPLEFT", copyFrame, "TOPLEFT", 14, -36)
copyScroll:SetPoint("BOTTOMRIGHT", copyFrame, "BOTTOMRIGHT", -32, 42)

local copyEdit = CreateFrame("EditBox", "SilveryxdUIChatCopyEdit", copyScroll)
copyEdit:SetWidth(420); copyEdit:SetHeight(240)
copyEdit:SetMultiLine(true); copyEdit:SetAutoFocus(false)
copyEdit:SetFontObject("GameFontHighlightSmall")
ApplyChatFont(copyEdit)
copyEdit:SetScript("OnEscapePressed", function() copyFrame:Hide() end)
copyScroll:SetScrollChild(copyEdit)

local copySelectBtn = SilveryxdUI:CreateButton(copyFrame, 120, 22, "Select All")
copySelectBtn:SetPoint("BOTTOMLEFT", copyFrame, "BOTTOMLEFT", 14, 12)
copySelectBtn:SetScript("OnClick", function()
    copyEdit:SetFocus()
    copyEdit:HighlightText()
end)

local function OpenCopyWindow()
    local cf = activeChat or ChatFrame1
    local lines = {}
    local list = chatHistory[cf] or {}
    for i = 1, table.getn(list) do
        table.insert(lines, StripChatCodes(list[i]))
    end
    local fullText = table.concat(lines, "\n")
    if fullText == "" then fullText = "(No messages recorded yet)" end
    copyEdit:SetText(fullText)
    copyFrame:Show()
    copyEdit:SetFocus()
    copyEdit:HighlightText()
end

local function BeginChatSlash(prefix)
    local target = activeChat or ChatFrame1
    if ChatFrame_OpenChat then
        ChatFrame_OpenChat(prefix, target)
    else
        local edit = getglobal(target:GetName() .. "EditBox") or getglobal("ChatFrameEditBox")
        if edit then
            edit:Show()
            edit:SetText(prefix)
            edit:SetFocus()
        end
    end
end

-- Channel Picker Popup
local chanMenu = CreateFrame("Frame", "SilveryxdUIChatChanMenu", UIParent)
chanMenu:SetWidth(110); chanMenu:SetHeight(142)
chanMenu:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 10, insets = { left = 3, right = 3, top = 3, bottom = 3 }
})
chanMenu:SetBackdropColor(0.05, 0.05, 0.08, 0.96)
chanMenu:SetFrameStrata("TOOLTIP")
chanMenu:Hide()

local CHANNELS = {
    { label = "Say (/s)",     cmd = "/s " },
    { label = "Party (/p)",   cmd = "/p " },
    { label = "Raid (/raid)", cmd = "/raid " },
    { label = "Yell (/y)",    cmd = "/y " },
    { label = "Whisper (/w)", cmd = "/w " },
    { label = "Emote (/e)",   cmd = "/e " },
}
for i = 1, table.getn(CHANNELS) do
    local ch = CHANNELS[i]
    local b = SilveryxdUI:CreateButton(chanMenu, 98, 20, ch.label)
    b:SetPoint("TOPLEFT", chanMenu, "TOPLEFT", 6, -6 - (i - 1) * 22)
    b:SetScript("OnClick", function()
        chanMenu:Hide()
        BeginChatSlash(ch.cmd)
    end)
end

-- Top Header Controls (Copy + Tabs)
local copyBtn = SilveryxdUI:CreateButton(f, 42, 18, "Copy")
copyBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -6)
copyBtn:SetScript("OnClick", OpenCopyWindow)

local tabButtons = {}
for i = 1, 5 do
    local tb = SilveryxdUI:CreateButton(f, 64, 18, "")
    tb:SetPoint("TOPLEFT", f, "TOPLEFT", 8 + (i - 1) * 66, -6)
    tb:SetScript("OnClick", function(self)
        if self.targetChat then
            activeChat = self.targetChat
            if FCF_SelectDockFrame then FCF_SelectDockFrame(activeChat) end
            SilveryxdUI:RefreshChatBox()
        end
    end)
    tb:Hide()
    tabButtons[i] = tb
end

-- Left Tool Rail (Channel Menu + Scroll Up / Down / Bottom)
local rail = CreateFrame("Frame", nil, f)
rail:SetWidth(22); rail:SetHeight(96)
rail:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -28)

local function MakeRailBtn(label, yOff, tipText, fn)
    local b = SilveryxdUI:CreateButton(rail, 20, 20, label)
    b:SetPoint("TOPLEFT", rail, "TOPLEFT", 0, -yOff)
    b:SetScript("OnClick", fn)
    b:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(tipText)
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local chanBtn = MakeRailBtn("Ch", 0, "Select Message Channel", function(self)
    if chanMenu:IsShown() then
        chanMenu:Hide()
    else
        chanMenu:ClearAllPoints()
        chanMenu:SetPoint("TOPLEFT", self, "TOPRIGHT", 4, 0)
        chanMenu:Show()
    end
end)

MakeRailBtn("^", 24, "Scroll Up", function()
    local cf = activeChat or ChatFrame1
    if cf and cf.ScrollUp then cf:ScrollUp() end
end)

MakeRailBtn("v", 48, "Scroll Down", function()
    local cf = activeChat or ChatFrame1
    if cf and cf.ScrollDown then cf:ScrollDown() end
end)

MakeRailBtn("B", 72, "Jump to Bottom", function()
    local cf = activeChat or ChatFrame1
    if cf and cf.ScrollToBottom then cf:ScrollToBottom() end
end)

local editHolder = CreateFrame("Frame", nil, f)
editHolder:SetHeight(24)
editHolder:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 6, 6)
editHolder:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -22, 6)
editHolder:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 8, insets = { left = 2, right = 2, top = 2, bottom = 2 }
})
editHolder:SetBackdropColor(0.03, 0.03, 0.05, 0.92)
editHolder:Show()

local function DockEditBox(edit)
    if not edit then return end
    edit:SetParent(editHolder)
    edit:SetScale(1)
    edit:ClearAllPoints()
    edit:SetPoint("LEFT", editHolder, "LEFT", 6, 0)
    edit:SetPoint("RIGHT", editHolder, "RIGHT", -6, 0)
    edit:SetHeight(20)

    if not edit.suiFocusHooked and edit.HookScript then
        edit.suiFocusHooked = true
        edit:HookScript("OnEditFocusGained", function(self) self.suiFocused = true end)
        edit:HookScript("OnEditFocusLost", function(self) self.suiFocused = false end)
        edit:HookScript("OnHide", function(self) self.suiFocused = false end)
    end

    if edit.GetTextInsets and edit.SetTextInsets then
        local hdr = edit:GetName() and getglobal(edit:GetName() .. "Header")
        local hdrW = (hdr and hdr.GetWidth and hdr:GetWidth()) or 0
        local strW = (hdr and hdr.GetStringWidth and hdr:GetStringWidth()) or 0
        local curL = edit:GetTextInsets() or 0
        local minLeft = math.max(curL, hdrW + 14, strW + 16, 44)
        edit:SetTextInsets(minLeft, 4, 0, 0)
    end
    for _, reg in ipairs({ edit:GetRegions() }) do
        if reg and reg:GetObjectType() == "Texture" then
            reg:SetAlpha(0)
        end
    end
end

if type(ChatEdit_UpdateHeader) == "function" and type(hooksecurefunc) == "function" then
    hooksecurefunc("ChatEdit_UpdateHeader", DockEditBox)
end

local function EditHasFocus(eb)
    if not eb or not eb:IsShown() then return false end
    if eb.HasFocus and eb:HasFocus() then return true end
    return eb.suiFocused == true
end

local function IsAnyChatTyping()
    if EditHasFocus(getglobal("ChatFrameEditBox")) then return true end
    for i = 1, (NUM_CHAT_WINDOWS or 7) do
        if EditHasFocus(getglobal("ChatFrame" .. i .. "EditBox")) then return true end
    end
    return false
end

local function HideNativeChrome(id)
    local tab = getglobal("ChatFrame" .. id .. "Tab")
    if tab then tab:SetAlpha(0); tab:EnableMouse(false) end
    local parts = { "UpButton", "DownButton", "BottomButton", "ButtonFrame", "Background",
        "TopLeftTexture", "TopRightTexture", "BottomLeftTexture", "BottomRightTexture",
        "TopTexture", "BottomTexture", "LeftTexture", "RightTexture" }
    for i = 1, table.getn(parts) do
        local p = getglobal("ChatFrame" .. id .. parts[i])
        if p then p:Hide(); p:SetAlpha(0) end
    end
end

local function GetDockedChats()
    local out = {}
    for i = 1, (NUM_CHAT_WINDOWS or 7) do
        local cf = getglobal("ChatFrame" .. i)
        if cf and (i == 1 or cf.isDocked) then
            local name = GetChatWindowInfo and GetChatWindowInfo(i) or (i == 1 and "General" or ("Chat " .. i))
            table.insert(out, { frame = cf, id = i, name = name })
        end
    end
    return out
end

function SilveryxdUI:RefreshChatBox()
    local db = (SilveryxdUIDB and SilveryxdUIDB.chat) or { width = 380, height = 210, fontSize = 12, alwaysShow = false }
    local pCfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.chat
    if pCfg and pCfg.shown == false then
        f:Hide()
        return
    end
    f:Show()

    f.baseWidth = tonumber(db.width) or 380
    if not f.isResizingBox then
        f:SetWidth(f.baseWidth)
        f:SetHeight(tonumber(db.height) or 210)
    end

    for _, gName in ipairs({ "ChatFrameMenuButton", "FriendsMicroButton", "ChatFrameChannelButton" }) do
        local btn = getglobal(gName)
        if btn then btn:Hide(); btn:SetAlpha(0) end
    end

    local chats = GetDockedChats()
    local found = false
    for i = 1, table.getn(chats) do
        if chats[i].frame == activeChat then found = true; break end
    end
    if not found and chats[1] then activeChat = chats[1].frame end

    local fontSize = tonumber(db.fontSize) or 12
    local chatW = math.max(120, f:GetWidth() - 40)
    local chatH = math.max(60, f:GetHeight() - 62)

    for i = 1, table.getn(chats) do
        local entry = chats[i]
        local cf = entry.frame
        HookChatHistory(cf)
        HideNativeChrome(entry.id)

        cf:SetParent(f)
        cf:SetFrameStrata(f:GetFrameStrata())
        cf:SetFrameLevel(f:GetFrameLevel() + 2)
        cf:ClearAllPoints()
        cf:SetPoint("TOPLEFT", f, "TOPLEFT", 32, -28)
        cf:SetWidth(chatW)
        cf:SetHeight(chatH)

        local fontPath, _, fontFlags = cf:GetFont()
        cf:SetFont(fontPath or "Fonts\\FRIZQT__.TTF", fontSize, fontFlags or "")

        if not cf.suiWheelHooked then
            cf.suiWheelHooked = true
            cf:EnableMouseWheel(true)
            cf:SetScript("OnMouseWheel", function(self, delta)
                if delta > 0 then self:ScrollUp() else self:ScrollDown() end
            end)
        end

        if cf == activeChat then
            cf:Show()
            cf:SetAlpha(1)
        else
            cf:Hide()
        end

        DockEditBox(getglobal("ChatFrame" .. entry.id .. "EditBox"))

        local tb = tabButtons[i]
        if tb then
            tb.targetChat = cf
            tb:SetText(cf == activeChat and ("|cffffd100" .. entry.name .. "|r") or entry.name)
            tb:Show()
        end
    end
    for i = table.getn(chats) + 1, 5 do
        tabButtons[i]:Hide()
    end

    DockEditBox(getglobal("ChatFrameEditBox"))
end

if f.grip then
    f.grip:SetScript("OnMouseDown", function()
        if SilveryxdUIDB.locked then return end
        f.isResizingBox = true
        f:StartSizing("BOTTOMRIGHT")
    end)
    f.grip:SetScript("OnMouseUp", function()
        if f.isResizingBox then
            f.isResizingBox = false
            f:StopMovingOrSizing()
            SilveryxdUIDB.chat = SilveryxdUIDB.chat or {}
            SilveryxdUIDB.chat.width = math.floor(f:GetWidth() + 0.5)
            SilveryxdUIDB.chat.height = math.floor(f:GetHeight() + 0.5)
            f.baseWidth = SilveryxdUIDB.chat.width
            local pCfg = SilveryxdUIDB.panels and SilveryxdUIDB.panels.chat
            if pCfg then
                local p, _, rp, x, y = f:GetPoint()
                pCfg.point, pCfg.relPoint, pCfg.x, pCfg.y = p, rp, x, y
            end
            SilveryxdUI:RefreshChatBox()
        end
    end)
    f.grip:SetScript("OnUpdate", function()
        if f.isResizingBox then
            SilveryxdUI:RefreshChatBox()
        end
    end)
end

local chromeAlpha = 1
local syncTimer = 0

f:SetScript("OnUpdate", function(self, elapsed)
    local dt = elapsed or 0.03
    syncTimer = syncTimer + dt
    if syncTimer >= 0.40 then
        syncTimer = 0
        SilveryxdUI:RefreshChatBox()
    end

    local db = (SilveryxdUIDB and SilveryxdUIDB.chat) or {}
    local typing = IsAnyChatTyping()
    local hovered = MouseIsOver and MouseIsOver(f)
    local wantVisible = (db.alwaysShow == true) or (not SilveryxdUIDB.locked) or typing or hovered or chanMenu:IsShown() or f.isResizingBox

    if wantVisible then
        chromeAlpha = math.min(1, chromeAlpha + dt * 5)
    else
        chromeAlpha = math.max(0, chromeAlpha - dt * 2.5)
    end

    local bgAlpha = (SilveryxdUIDB.bgAlpha or 0.85) * chromeAlpha
    f:SetBackdropColor(0.05, 0.05, 0.08, bgAlpha)
    f:SetBackdropBorderColor(0.6, 0.6, 0.65, chromeAlpha)
    rail:SetAlpha(chromeAlpha)
    copyBtn:SetAlpha(chromeAlpha)
    for i = 1, 5 do
        if tabButtons[i]:IsShown() then tabButtons[i]:SetAlpha(chromeAlpha) end
    end

    editHolder:Show()
    if typing then
        editHolder:SetAlpha(1)
    else
        editHolder:SetAlpha(chromeAlpha * 0.6)
    end
end)



