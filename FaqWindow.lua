-- Addon Name: SilveryxdUI
-- File: FaqWindow.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.
--
-- FAQ — a short "what does this do?" reference for the core modules,
-- opened by the "?" button in the menu row. Static text, no state of its
-- own: click "?" again, the × button, or ESC to close it.

local f = SilveryxdUI:CreatePanel("faq", "FAQ", 470, 560, {
    shown = false, scale = 1.0, snapTo = nil, point = "CENTER", relPoint = "CENTER", x = -300, y = 0
})

-- ESC close: register under the exact global name the client's ESC handler
-- resolves (the same pattern the Current Talents panel uses).
_G["SilveryxdUIFaqWindow"] = f

-- Opaque body: this client's shared panel background texture is itself
-- semi-transparent, so backdrop alpha alone (even 100%) never makes the
-- fill solid — the game scene shows straight through behind the text.
-- A solid flat fill (the dark-panel house style) full-bleed to the panel
-- edge fixes that; the shared backdrop is then re-asserted AFTER the
-- fill (backdrop textures draw in creation order) so the border line
-- renders on top of the solid body and the two meet with no gap.
local bg = f:CreateTexture(nil, "BACKGROUND")
bg:SetAllPoints(f)
bg:SetColorTexture(0.02, 0.02, 0.03, 1.0)
f:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 }
})

-- Ask the shared style painter for the fullest fill it will give this
-- panel as well (sticky across layout passes) — and only when the user
-- has not chosen their own Op in /sui (an explicit value still wins).
local faqCfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.faq
if faqCfg and faqCfg.opacity == nil then
    faqCfg.opacity = 1.0
    if SilveryxdUI.RefreshAllLayouts then
        SilveryxdUI:RefreshAllLayouts()
    end
end

local FAQ_FONT = "Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf"
local EDGE     = 14   -- panel content inset

-- Static body text (the only content in this window).
local FAQ_TEXT = [[This is a quick reference for the core modules. The button next to this one opens the full Control Panel, where you can show / hide, move, scale and snap each panel.

|cffffd100Spell Tracker|r
One table with every spell active in this run, showing Cooldown, Duration, AoE, Range and Target count. Hover a row to preview that spell's AoE / range on the ground.

|cffffd100Jewelry Tracker|r
Shows the jewelry you currently have (up to 5 slots), icon colored by rarity with the bonus amount next to it. Hover an entry for the full details.

|cffffd100Store Level-Ups|r
Turns "store level-ups" ON or OFF. While ON, level-ups are held in reserve instead of being applied right away. Left-click the button to toggle; right-click to open the stored level-ups and spend them. The setting is remembered between sessions.

|cffffd100Skip Jewel Toggle|r
Automatically skips the jewelry-pick step when it appears. The "Off on new run" option switches it back OFF at the start of every new run. It stays in sync with the matching option in the ESC menu.

|cffffd100Card Assist|r
At each level-up it highlights the single best card out of the choices, using your checklist:
- Only CHECKED stats / skills take part.
- A lower priority number wins: P1 beats P2, P2 beats P3, and so on.
- Same priority on two entries? The higher-rarity card wins; same rarity, the entry listed higher in your list wins.
- New card names, spells and jewelry are added to your list automatically (unchecked, at the top) — the list keeps itself up to date when new content arrives.
Open the checklist by right-clicking the icon or /cap.

|cffffd100Racial Picker|r
At the start of each new run a picker is shown — choose which racial to use this run (on by default). It is then tracked on the last slot of your skill bar: bright = Ready, dimmed with a countdown = on cooldown, a timer shown = active. Your pick is remembered for the run, so it will not ask again (not even after a /reload). Turn the prompt off in /sui → General ("Racial Pick on New Run").

|cff888888Need anything else? Everything is tunable in /sui → Modules.|r]]

local text = f:CreateFontString(nil, "OVERLAY")
text:SetFont(FAQ_FONT, 11, "")
text:SetShadowOffset(1, -1)
text:SetShadowColor(0, 0, 0, 1)
text:SetJustifyH("LEFT")
text:SetJustifyV("TOP")
text:SetWordWrap(true)
text:SetPoint("TOPLEFT", f, "TOPLEFT", EDGE, -22)
text:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -EDGE, 20)
text:SetTextColor(0.85, 0.88, 0.95, 1)
text:SetText(FAQ_TEXT)

-- Close button (top-right, house pattern).
local closeBtn = SilveryxdUI:CreateButton(f, 16, 16, "×")
closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -5)
closeBtn:SetScript("OnClick", function()
    f:Hide()
end)

-- ------------------------------------------------------------ Toggle

function SilveryxdUI:ToggleFaqWindow()
    local cfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.faq
    if not cfg then
        return
    end
    cfg.shown = (cfg.shown == false) and true or false
    if SilveryxdUI.RefreshAllLayouts then
        SilveryxdUI:RefreshAllLayouts()
    end
end

-- ------------------------------------------------------------ Wiring

-- ESC close, state-synced: ESC's native CloseSpecialWindows only Hides the
-- frame, so sync cfg.shown = false whenever it goes hidden for any reason
-- (our own close paths set it first, so the guard makes them no-ops).
f:SetScript("OnHide", function(self)
    local cfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.faq
    if cfg and cfg.shown == true then
        cfg.shown = false
    end
    if SilveryxdUI.RefreshAllLayouts then
        SilveryxdUI:RefreshAllLayouts()
    end
end)

if type(UISpecialFrames) == "table" then
    table.insert(UISpecialFrames, "SilveryxdUIFaqWindow")
end
