-- Addon Name: SilveryxdUI
-- File: Minimap.lua
-- Author: Silveryxd
-- Copyright (c) 2026 Silveryxd. Licensed under the MIT License.
--
-- You may use, copy, modify, and redistribute this addon freely with
-- attribution. Full license text: see the LICENSE file in this folder.

-- ═══════════════════════════════════════════════════════════════════
--  MINIMAP — round map, clean chrome, badge + clock + FPS readout
-- ═══════════════════════════════════════════════════════════════════
-- Registered as the "minimap" module, so the /sui Modules page gives it
-- the standard row (show, snap, scale, Border) for free.
--
--   1. SQUARE MAP: this client clips the radar to its mask (the stock
--      mask is a circle). Swapping the mask ONCE to the fully-opaque
--      stock texture (Interface\Buttons\WHITE8X8) makes the clip
--      region the full rectangle — a real square, corners included.
--      One Hide/Show refresh, one-shot per world entry, NEVER in the
--      0.5s watch loop (repeated re-masking is what tore the camera
--      view — user-verified 2026-12-20). If the client rejects the
--      call the map simply stays round and everything else still
--      works.
--   2. Round chrome hidden: the vanilla round pieces (borders, compass,
--      zoom buttons, tracking / mail / world-map), the dark stone ring
--      (the 398px "minimap-border" texture owned by MinimapBackdrop),
--      the gold "N" compass (an anonymous child frame, found by its
--      .north fontstring), AzerothSurvivorsUI's badge ring (the 213x213
--      frame holding the 410x410 backdrop and both LibSpinBars) and the
--      round tracking-border ring around this addon's /sui button (the
--      button itself, with its icon, click and drag, stays).
--   3. The Horde badge (AzerothSurvivorsMinimapStatusButton) stays, with
--      its own scripts (kill counter, click, hover tooltip) untouched,
--      re-anchored to the square map's bottom edge (CENTER / BOTTOM
--      0,-4).
--   4. The run clock (AZSMapClock) stays, restyled to the UI Font
--      Standard, right below the badge. While the module is ON the
--      built-in "Show FPS" cvar is forced off and our own
--      "N fps · X.X ms · X.X cpu" readout renders centered above the map
--      (GetFramerate; ms = 1000/fps; cpu = the client's own script-CPU
--      accounting — GetAddOnCPUUsage summed over a ~1s window).
--   5. The standard panel border (the same UI-Tooltip-Border edge
--      texture every other module uses) on our own
--      SilveryxdUIMinimapBorder child frame (same stratum as the map —
--      "OVERLAY" is not a valid stratum here and throws). The border
--      frame is fitted live to enclose the VISIBLE map extent: the
--      game's 198px map square is a child that overflows the Minimap
--      frame bounds on this client (not clipped), so enclosing the
--      frame alone left the map poking outside the border. The map
--      itself is never resized. The /sui row's Border checkbox turns
--      it off and re-applies immediately via SilveryxdUI:ApplyMinimap().
--
-- Lua 5.0 safe: no `#`, no `%` operator, no string.match/gmatch, no
-- varargs; every hook is one-shot guarded; the watch is a 0.5s
-- throttled OnUpdate that pauses across loading screens.
-- NOTE for the .toc step: this file must load AFTER Core.lua and BEFORE
-- Config.lua (Config's Modules-page rows are built at ADDON_LOADED).


local MM_FONT = "Interface\\AddOns\\SilveryxdUI\\Fonts\\seguisb.ttf"
local FONT_SIZE = 11
local WATCH_EVERY = 0.5
-- Our own circular pieces (declared at the top so the ring-kill scan
-- higher up can exclude them as real upvalues).
local BACKING_TEX = "Interface\\AddOns\\AzerothSurvivors\\Menu\\ring-glow-round.tga"
local RING_TEX = "Interface\\AddOns\\AzerothSurvivors\\Menu\\ring-circle.tga"

local DB = SilveryxdUIDB

-- Default map size baseline (2026-12-20): the stock minimap is a touch
-- small, so 100% in the /sui Minimap row means 1.2x the game's base
-- size. Core multiplies f.baseScale into the applied panel scale; every
-- other panel leaves it nil (= 1.0) and is unaffected.
local MM_BASE_SCALE = 1.2
if type(Minimap) == "table" then Minimap.baseScale = MM_BASE_SCALE end

-- True while a zone transition is in flight (loading screen).
local loading = false

-- ─── Anchor claim ──────────────────────────────────────────────────
-- The module layout (Core:ApplyPanelLayout) anchors to UIParent, so the
-- map must live in screen space. If AzerothSurvivorsUI keeps it inside
-- its own cluster, re-parent it to UIParent at the same screen position
-- (Minimap:SetParent is proven to work on this client). Without
-- GetAbsPoint we leave the anchor parent alone and the position sync
-- below simply skips mirroring.
local function EnsureScreenAnchored()
    if type(Minimap) ~= "table" then return false end
    local parent = Minimap:GetParent()
    if not parent or parent == UIParent then return true end
    local ok, ax, ay = pcall(Minimap.GetAbsPoint, Minimap)
    if not (ok and type(ax) == "number") then
        return false
    end
    Minimap:SetParent(UIParent)
    Minimap:ClearAllPoints()
    Minimap:SetPoint("CENTER", UIParent, "CENTER", ax, ay)
    return true
end

-- ─── 2. Round chrome ───────────────────────────────────────────────
local CHROME_NAMES = {
    "MinimapBorder",
    "MinimapBorderTop",
    "MinimapCompassTexture",
    "MinimapZoomIn",
    "MinimapZoomOut",
    "MiniMapTracking",
    "MiniMapMailFrame",
    "MiniMapWorldMapButton",
}

-- Hide a region of `frame` whose texture path contains `needle`
-- (case-insensitive plain substring — string.find, no match patterns).
local function HideRegionMatching(frame, needle)
    if type(frame) ~= "table" or type(frame.GetRegions) ~= "function" then return end
    -- GetRegions() returns MULTIPLE values in this client (the game's own
    -- code proves it: NamePlatesClassic.lua:231 unpacks 9 regions,
    -- ChatFrames.lua:307 uses select(i, ...:GetRegions())) — a bare local
    -- would keep only region #1, so pack them all into a table.
    local regions = { frame:GetRegions() }
    if type(regions) ~= "table" then return end
    local count = table.getn(regions)
    for i = 1, count do
        local r = regions[i]
        local tex = nil
        if r and type(r.GetTexture) == "function" then
            tex = r:GetTexture()
        end
        if type(tex) == "string" and string.find(string.lower(tex), needle) then
            if r:IsShown() then
                r:Hide()
            end
        end
    end
end

-- The dark stone ring + the round disc behind the map: AzerothSurvivorsUI's
-- minimap module exports the exact object references in its Elements table —
-- Elements["Border"] is the 398px stone-ring texture (BORDER layer) and
-- Elements["Backdrop"] the 198px round disc. Hiding those two objects by
-- reference is surgical: no region hunt, no parent-chain checks, no string
-- matching. The 0.5s watch re-hides + re-alpha-0s them on every pass (a
-- re-theme can flash them back), and each object also gets a one-shot
-- OnShow re-hide so a plain Show() alone can never bring them back.
local function HideOneElement(x)
    if type(x) ~= "table" then return end
    if type(x.Hide) == "function" and x:IsShown() then x:Hide() end
    if type(x.SetVertexColor) == "function" then
        x:SetVertexColor(1, 1, 1, 0)
    end
    if not x.suiRingHooked and type(x.HookScript) == "function" then
        x.suiRingHooked = true
        x:HookScript("OnShow", function(self)
            self:Hide()
            if type(self.SetVertexColor) == "function" then
                self:SetVertexColor(1, 1, 1, 0)
            end
        end)
    end
end

-- Forward-declared: HideStoneRing below calls KillNorth, whose full
-- definition comes later in this file (Lua upvalues are bound at
-- definition time — without this line it would be a nil global).
local KillNorth

local function HideStoneRing()
    -- USER-PROVEN: AzerothSurvivorsUI is an AceAddon, not a plain global —
    -- getglobal("AzerothSurvivorsUI") comes back nil, so the addon must be
    -- acquired through LibStub/AceAddon first (getglobal stays as fallback).
    local ace = LibStub and LibStub("AceAddon-3.0", true)
    local ui
    if ace and type(ace.GetAddon) == "function" then
        ui = ace:GetAddon("AzerothSurvivorsUI", true)
    end
    if not ui then ui = getglobal("AzerothSurvivorsUI") end
    if not ui or type(ui.GetModule) ~= "function" then return end
    local okM, mod = pcall(ui.GetModule, ui, "Minimap", true)
    if not (okM and type(mod) == "table") then return end
    -- 1) The game's own 1/60s compass timer (UpdateCompass) honors this
    --    flag: with it ON the game itself calls compass:SetAlpha(0) on
    --    every tick, so even a re-anchored gold "N" stays invisible
    --    between our 0.5s passes.
    mod.supressCompass = true
    -- 2) Direct compass kill: the module holds the compass frame and its
    --    "N" fontstring as direct references (mod.compass /
    --    mod.compass.north). USER-PROVEN: these exist even on passes
    --    where mod.Elements comes back nil — so this is the primary
    --    kill, with the Elements entries below only as a bonus.
    local comp = mod.compass
    if type(comp) == "table" and type(comp.north) == "table" then
        KillNorth(comp.north)
    end
    if type(comp) == "table" and comp ~= Minimap then
        HideOneElement(comp)
    end
    -- 3) Elements bonus (Border = 398px stone-ring texture, Backdrop =
    --    round disc): re-hide by reference whenever the table is live.
    local els = mod.Elements
    if type(els) == "table" then
        HideOneElement(els["Border"])
        HideOneElement(els["Backdrop"])
    end
end

-- The gold "N": the game nests it somewhere under Minimap or
-- MinimapCluster — either a widget frame tagged by its custom `.north`
-- fontstring, or a bare fontstring/region whose text is exactly "N".
-- Scan both roots two levels deep (frames AND their regions), hide each
-- match, and give it a one-shot OnShow re-hide so the 1/60s compass
-- timer can never flash it back over our FPS readout.
-- PLAIN ASSIGNMENT (NOT "local function"): the forward-declared
-- `local KillNorth` above is the upvalue HideStoneRing captured — a
-- "local function" here would create a SECOND local and shadow it,
-- leaving HideStoneRing's upvalue nil (user-proven crash 2026-12-20:
-- "Minimap.lua:166: attempt to call upvalue 'KillNorth' (a nil value)").
KillNorth = function(fs)
    if type(fs) ~= "table" then return end
    if type(fs.SetText) == "function" then pcall(fs.SetText, fs, "") end
    if type(fs.SetAlpha) == "function" then pcall(fs.SetAlpha, fs, 0) end
    if type(fs.SetVertexColor) == "function" then
        pcall(fs.SetVertexColor, fs, 1, 1, 1, 0)
    end
    if type(fs.Hide) == "function" and fs:IsShown() then pcall(fs.Hide, fs) end
    -- And move it off-screen entirely so even a re-anchored, re-typed
    -- "N" can never land over the fps readout.
    if type(fs.ClearAllPoints) == "function" and type(fs.SetPoint) == "function" then
        pcall(fs.ClearAllPoints, fs)
        pcall(fs.SetPoint, fs, "TOP", UIParent, "TOP", 0, 5000)
    end
    if not fs.suiNorthHooked and type(fs.HookScript) == "function" then
        fs.suiNorthHooked = true
        local rekill = function(self)
            if type(self.SetText) == "function" then self:SetText("") end
            if type(self.SetAlpha) == "function" then self:SetAlpha(0) end
            if type(self.Hide) == "function" then self:Hide() end
            if type(self.ClearAllPoints) == "function"
                and type(self.SetPoint) == "function" then
                self:ClearAllPoints()
                self:SetPoint("TOP", UIParent, "TOP", 0, 5000)
            end
        end
        pcall(fs.HookScript, fs, "OnShow", function(self)
            rekill(self)
        end)
        if type(fs.SetText) == "function" and not fs.suiNorthTextHooked then
            local okH = pcall(fs.HookScript, fs, "SetText", function(self)
                if type(self.GetText) == "function" then
                    local ok, t = pcall(self.GetText, self)
                    if ok and t ~= "" then
                        rekill(self)
                    end
                end
            end)
            if okH then fs.suiNorthTextHooked = true end
        end
    end
end

-- The stone ring: the game's re-theme re-shows it on its own timers, so
-- hiding frames is not enough — we rip the texture OFF the region.
-- USER-PROVEN (image_ltBJIf vs image_wvp0CV): the Elements table
-- (AzerothSurvivorsUI Minimap module) returned nil in one session, so
-- the ring came back — but scanning Minimap:GetRegions() directly and
-- calling tex:SetTexture(nil) killed it 100%, every time. So the
-- direct region scan is the primary kill; a textureless region draws
-- nothing even if the game re-shows its frame. Re-asserted on every
-- 0.5s watch pass.
local function KillRingTexture(tex)
    if type(tex) ~= "table" or type(tex.GetTexture) ~= "function" then return end
    local ok, p = pcall(tex.GetTexture, tex)
    if not (ok and type(p) == "string") then return end
    -- never touch our own circular backing / ring textures
    if p == BACKING_TEX or p == RING_TEX then return end
    local low = string.lower(p)
    if string.find(low, "minimap-border", 1, true)
        or string.find(low, "minimap-mask", 1, true) then
        if type(tex.SetTexture) == "function" then
            local okN = pcall(tex.SetTexture, tex, nil)
            if not okN then
                pcall(tex.SetTexture, tex)
            end
        end
        if type(tex.Hide) == "function" then
            pcall(tex.Hide, tex)
        end
        -- The game's own UpdateCustomElements / theme pass re-Shows and
        -- re-textures this region on its own events (PLAYER_ENTERING_WORLD,
        -- CVAR_UPDATE, ...), which undoes a one-shot Hide(). Hook OnShow
        -- (guarded, one-time) so ANY re-Show is immediately re-hidden and
        -- the texture re-cleared — the same re-kill pattern KillNorth uses
        -- on the compass "N".
        if not tex.suiRingKilled and type(tex.HookScript) == "function" then
            tex.suiRingKilled = true
            pcall(tex.HookScript, tex, "OnShow", function(self)
                if type(self.SetTexture) == "function" then
                    pcall(self.SetTexture, self, nil)
                end
                if type(self.Hide) == "function" then
                    pcall(self.Hide, self)
                end
            end)
        end
    end
end

local function KillFrameAndRegions(f)
    if type(f) ~= "table" then return end
    -- the tagged compass keeps its "N" fontstring in .north
    if type(f.north) == "table" then KillNorth(f.north) end
    -- a frame whose own text is "N"
    if type(f.GetText) == "function" then
        local ok, t = pcall(f.GetText, f)
        if ok and t == "N" then KillNorth(f) end
    end
    -- this frame's regions: ring textures + bare "N" fontstrings
    if type(f.GetRegions) == "function" then
        -- GetRegions() returns MULTIPLE values here — pack all of them
        -- (a bare local would keep only region #1 and miss the ring).
        local regions = { f:GetRegions() }
        if type(regions) == "table" then
            local rn = table.getn(regions)
            for i = 1, rn do
                local r = regions[i]
                if type(r) ~= "table" then
                    -- not a region — skip
                else
                    KillRingTexture(r)
                    if type(r.GetText) == "function" then
                        local ok2, rt = pcall(r.GetText, r)
                        if ok2 and rt == "N" then KillNorth(r) end
                    end
                end
            end
        end
    end
end

local function KillMinimapChrome()
    local roots = {}
    if type(Minimap) == "table" then table.insert(roots, Minimap) end
    local cl = getglobal("MinimapCluster")
    if type(cl) == "table" and cl ~= Minimap then table.insert(roots, cl) end
    -- The stone ring's 398px "minimap-border" texture lives on
    -- MinimapBackdrop — include it as its own root so the direct
    -- GetRegions() scan always reaches it (the Elements table that used
    -- to point at it has come back nil in-session, so this is the kill).
    local mb = getglobal("MinimapBackdrop")
    if type(mb) == "table" and mb ~= Minimap and mb ~= cl then
        table.insert(roots, mb)
    end
    local rc = table.getn(roots)
    for i = 1, rc do
        local root = roots[i]
        KillFrameAndRegions(root)
        -- TWO levels deep: the game nests its compass as
        -- Minimap -> widgetFrame -> compass(.north) (CreateCustomElements
        -- L767-785). The old "levels" table only reached ONE level — at
        -- depth 2 `prev` was the child LIST (a plain table), so
        -- prev.GetChildren was nil and the compass was never reached.
        -- Now recurse explicitly: root's children, then THEIR children.
        if type(root.GetChildren) == "function" then
            local c1 = { root:GetChildren() }
            local n1 = table.getn(c1)
            for k = 1, n1 do
                local ch = c1[k]
                if type(ch) == "table" then
                    KillFrameAndRegions(ch)
                    if type(ch.GetChildren) == "function" then
                        local c2 = { ch:GetChildren() }
                        local n2 = table.getn(c2)
                        for j = 1, n2 do
                            local g = c2[j]
                            if type(g) == "table" then
                                KillFrameAndRegions(g)
                            end
                        end
                    end
                end
            end
        end
    end
end

-- The gold "N" escape hatch (user-confirmed): AzerothSurvivorsUI's
-- compass frame is parented to UIPARENT (not Minimap / MinimapCluster),
-- anchored to Minimap — which is why the map-root scan missed it.
-- Scan UIParent's direct children ONCE, cache each matched compass
-- piece, and re-kill the cached list on every watch pass.
local uiNorthCache = {}
local function KillUIParentNorth()
    if type(UIParent) ~= "table" then return end
    -- cache is empty → do the one-time scan
    if table.getn(uiNorthCache) == 0 and type(UIParent.GetChildren) == "function" then
        -- GetChildren() returns MULTIPLE values here — pack all
        local kids = { UIParent:GetChildren() }
        if type(kids) == "table" then
            local n = table.getn(kids)
            for i = 1, n do
                local c = kids[i]
                if type(c) ~= "table" then
                    -- skip
                else
                    -- tagged compass: .north fontstring
                    if type(c.north) == "table" then
                        KillNorth(c.north)
                        table.insert(uiNorthCache, c.north)
                    end
                    -- the compass frame itself: a small frame anchored to
                    -- Minimap (or a bare fontstring) whose text is "N"
                    if type(c.GetText) == "function" then
                        local ok, t = pcall(c.GetText, c)
                        if ok and t == "N" then
                            KillNorth(c)
                            table.insert(uiNorthCache, c)
                        end
                    end
                end
            end
        end
    end
    -- re-kill the cached compass pieces every pass (the game's 1/60s
    -- compass timer re-shows / re-types them)
    local cn = table.getn(uiNorthCache)
    for i = 1, cn do
        KillNorth(uiNorthCache[i])
    end
end

-- ─── The gold "N" — TEXTURE ART (PROVEN 2026-12-20 by NPROBE) ────────
-- NPROBE read: sh=0 al=0.00 tx=[nil] scan=0 arts=2|Interface\Minimap\
-- CompassNorthTag — every FONTSTRING kill succeeded (scan=0) yet the "N"
-- stays up, because it is a TEXTURE named CompassNorthTag (two
-- instances in the Minimap/MinimapBackdrop subtrees). No Lua in the
-- addon tree creates it (client core does), so a reference kill is
-- impossible — recurse the subtrees and kill by texture path instead.
-- Zeroing vertex alpha (1,1,1,0) makes even a re-Show fully
-- transparent, so the 0.5s re-assert can never flash the "N" back.
local function KillNorthTagArt(root, depth)
    if type(root) ~= "table" or depth > 5 then return end
    local okR, regs = pcall(function() return { root:GetRegions() } end)
    if okR and type(regs) == "table" then
        local n = table.getn(regs)
        for i = 1, n do
            local r = regs[i]
            if type(r) == "table" and type(r.GetTexture) == "function" then
                local ok, p = pcall(r.GetTexture, r)
                if ok and type(p) == "string"
                    and string.find(string.lower(p), "compassnorthtag", 1, true) then
                    if type(r.Hide) == "function" and r:IsShown() then
                        pcall(r.Hide, r)
                    end
                    if type(r.SetVertexColor) == "function" then
                        pcall(r.SetVertexColor, r, 1, 1, 1, 0)
                    end
                end
            end
        end
    end
    local okC, kids = pcall(function() return { root:GetChildren() } end)
    if okC and type(kids) == "table" then
        local n = table.getn(kids)
        for i = 1, n do
            KillNorthTagArt(kids[i], depth + 1)
        end
    end
end

local function KillNorthTag()
    if type(Minimap) ~= "table" then return end
    KillNorthTagArt(Minimap, 1)
    local mb = getglobal and getglobal("MinimapBackdrop")
    if type(mb) == "table" and mb ~= Minimap then
        KillNorthTagArt(mb, 1)
    end
end

-- While OUR minimap is ON, turn off the source itself: cleanly disable
-- AzerothSurvivorsUI's Minimap module — the same pattern as RunTracker.lua's
-- ForceBuiltinOff (act only while we are ON, never touch the built-in
-- while we are OFF) and the game's own options pages (Options\
-- OptionsPages\*.lua: db.profile.enabled = false + module:Disable()).
-- PROVEN SAFE: MovableModulePrototype has NO OnDisable, so the Minimap
-- frame, its anchor and our drag/wheel scripts all stay put — the module
-- just stops driving its stone ring + 1/60s compass on its own events.
-- Re-asserted on EVERY 0.5s pass: the module's DelayedEnable re-Enable()s
-- itself on PLAYER_ENTERING_WORLD (once per /reload), so a one-shot
-- disable would be undone within a second.
local function ForceBuiltinModOff()
    local cfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.minimap
    if not cfg or cfg.shown == false then return end
    local ace = LibStub and LibStub("AceAddon-3.0", true)
    local ui
    if ace and type(ace.GetAddon) == "function" then
        ui = ace:GetAddon("AzerothSurvivorsUI", true)
    end
    if not ui then ui = getglobal("AzerothSurvivorsUI") end
    if not ui or type(ui.GetModule) ~= "function" then return end
    local okM, mod = pcall(ui.GetModule, ui, "Minimap", true)
    if not (okM and type(mod) == "table") then return end
    if type(mod.IsEnabled) == "function" and mod:IsEnabled() then
        if mod.db and type(mod.db.profile) == "table" then
            mod.db.profile.enabled = false
        end
        pcall(mod.Disable, mod)
    end
end

local function HideChrome()
    local count = table.getn(CHROME_NAMES)
    for i = 1, count do
        local f = getglobal(CHROME_NAMES[i])
        if f and f:IsShown() then
            f:Hide()
        end
    end

    -- The /sui button (Config.lua's mmBtn) stays — icon, click and drag
    -- included — but its round tracking-border ring goes. That texture
    -- is file-local (no global name), so it is reached by region match.
    HideRegionMatching(getglobal("SilveryxdUIMinimapButton"), "minimap-trackingborder")

    -- AzerothSurvivorsUI's ring: the 213x213 frame around the badge holds
    -- the 410x410 backdrop texture and both LibSpinBars. Hiding the frame
    -- takes all of it; the badge keeps its own plate, % text and
    -- click / hover scripts.
    local badge = getglobal("AzerothSurvivorsMinimapStatusButton")
    local ring = badge and badge.Frame
    if ring and ring:IsShown() then
        ring:Hide()
    end

    HideStoneRing()
    KillMinimapChrome()
    KillUIParentNorth()
    KillNorthTag()
end

-- ─── 3. Badge (REMOVED: hide the Horde-tally button and keep it hidden) ─
-- The game re-shows this button when XP/level state changes, so a single
-- Hide() is not enough — hook OnShow (per-frame guard, never re-hooked in
-- the loop) to re-hide it on every show. Hiding the button takes its ring,
-- % text and tally with it (children inherit the hide).
local function KillBadge()
    local badge = getglobal("AzerothSurvivorsMinimapStatusButton")
    if not badge then return end
    if badge:IsShown() then pcall(badge.Hide, badge) end
    if not badge.suiKilled and type(badge.HookScript) == "function" then
        pcall(badge.HookScript, badge, "OnShow", function(self)
            if type(self.Hide) == "function" then pcall(self.Hide, self) end
        end)
        badge.suiKilled = true
    end
end

-- ─── Zone label + zone text button (RunTracker shows both already) ─
local hookedInfo = false
local hookedZone = false

local function HideZoneBits()
    local info = getglobal("AZSMapInfo")
    if info then
        if info:IsShown() then info:Hide() end
        if not hookedInfo then
            hookedInfo = true
            info:HookScript("OnShow", function(self)
                self:Hide()
            end)
        end
    end

    local zone = getglobal("MinimapZoneTextButton")
    if zone then
        if zone:IsShown() then zone:Hide() end
        if not hookedZone then
            hookedZone = true
            zone:HookScript("OnShow", function(self)
                self:Hide()
            end)
        end
    end
end

-- ─── 4. Clock restyle + our FPS readout ────────────────────────────
local clockStyled = false
local function StyleClock()
    if clockStyled then return end
    local clock = getglobal("AZSMapClock")
    if not clock or type(clock.GetNumChildren) ~= "function"
        or type(clock.GetChild) ~= "function" then return end
    local n = clock:GetNumChildren()
    for i = 1, n do
        local child = clock:GetChild(i)
        if child and type(child.SetFont) == "function" then
            child:SetFont(MM_FONT, FONT_SIZE, "")
            child:SetShadowOffset(1, -1)
            child:SetShadowColor(0, 0, 0, 1)
        end
    end
    clockStyled = true
end

-- ─── 3b. Clock: move up into the spot the badge used to occupy ──────
-- The game (Run.lua UpdateMapClock) anchors the clock to the badge's
-- BOTTOM once (its clockAnchor is set, then it only re-types the time).
-- The badge is gone, so re-anchor the clock to the minimap's BOTTOM on
-- every pass — cheap (ClearAllPoints + SetPoint) and always wins over the
-- game's one-time anchor, so the clock lands where the "1.5K" used to sit.
local function ReanchorClock()
    local clock = getglobal("AZSMapClock")
    if not clock or type(clock.ClearAllPoints) ~= "function"
        or type(clock.SetPoint) ~= "function" then return end
    pcall(clock.ClearAllPoints, clock)
    -- Anchor the clock's TOP (not CENTER) so the gap below the map matches
    -- the FPS meter's 4px gap above it — CENTER left the clock's top edge
    -- overlapping the map's bottom edge.
    pcall(clock.SetPoint, clock, "TOP", Minimap, "BOTTOM", 0, -4)
end

local fpsLabel = nil
local lastFpsText = ""
local fpsAcc = 0

-- ─── CPU % (the client's own script-CPU accounting, cf. AddonCost.lua) ──
-- GetAddOnCPUUsage(i) returns the ms an addon used since the last global
-- reset, so we sum every addon, keep a running total, and turn the delta
-- over each ~1s window into a percentage (ms used / 1s, as % of one core).
-- We deliberately do NOT call ResetCPUUsage ourselves (the game does its own
-- 5s reset via AddonCost.lua); a reset simply makes the total drop, which the
-- `total >= lastCpuSum` guard detects and skips as one sample — so we can't
-- fight the game's accounting.
local lastCpuSum = nil
local lastCpuTime = nil
local lastCpu = nil
local function ReadCpu()
    local ok, total = pcall(function()
        if type(UpdateAddOnCPUUsage) == "function" then UpdateAddOnCPUUsage() end
        local t = 0
        local n = (type(GetNumAddOns) == "function") and GetNumAddOns() or 0
        for i = 1, n do
            local ms = (type(GetAddOnCPUUsage) == "function") and GetAddOnCPUUsage(i) or nil
            if type(ms) == "number" then t = t + ms end
        end
        return t
    end)
    if not (ok and type(total) == "number") then return lastCpu end
    local now = GetTime()
    if type(lastCpuSum) == "number" and type(lastCpuTime) == "number" then
        local window = now - lastCpuTime
        if window > 0 and total >= lastCpuSum then
            local cpuPct = (total - lastCpuSum) / (window * 1000) * 100
            if cpuPct >= 0 and cpuPct < 10000 then lastCpu = cpuPct end
        end
    end
    lastCpuSum = total
    lastCpuTime = now
    return lastCpu
end

-- Driven by the 0.5s watch, so one pass per second refreshes the text
-- (GetFramerate itself only changes once or twice a second).
local function UpdateFps()
    if not fpsLabel then return end
    fpsAcc = fpsAcc + WATCH_EVERY
    if fpsAcc < 1 then return end
    fpsAcc = 0
    local fps = GetFramerate and GetFramerate() or nil
    if type(fps) ~= "number" or fps <= 0 then return end
    local cpu = ReadCpu()
    -- Frame generation (AMD FSR 3), math PROVEN 2026-12-20 by pill
    -- comparison (pill "352 fps (178 gen) 3.9 ms" vs our "175 (87) 5.7"):
    -- GetFramerate() returns the REAL rate (175); the pill's fps is the
    -- DISPLAYED total (real + gen), gen ≈ real (one generated frame per
    -- real one, Graphics.lua:1068), and its ms ≈ 1000 / displayed total.
    -- So: gen = floor(real), total = real + gen, ms = 1000 / total.
    local real = math.floor(fps)
    local gen = 0
    if type(GetCVar) == "function" then
        local okS, st = pcall(GetCVar, "azsFrameGenState")
        if okS and st == "on" then
            gen = real
        end
    end
    local total = real + gen
    local msPerFrame = 1000 / total
    local fpsPart
    if gen > 0 then
        fpsPart = string.format("%d fps (%d gen)", total, gen)
    else
        fpsPart = string.format("%d fps", total)
    end
    local text
    if type(cpu) == "number" then
        text = fpsPart .. " \194\183 "
            .. string.format("%.1f ms \194\183 %.1f cpu", msPerFrame, cpu)
    else
        text = fpsPart .. " \194\183 " .. string.format("%.1f ms", msPerFrame)
    end
    if text ~= lastFpsText then
        lastFpsText = text
        fpsLabel:SetText(text)
    end
end

local function BuildFpsReadout()
    if fpsLabel then return end
    local clock = getglobal("AZSMapClock")
    if not clock or type(Minimap) ~= "table" then return end
    -- Child of Minimap: follows its moves/scale and hides with it.
    local fpsFrame = CreateFrame("Frame", "SilveryxdUIMinimapFps", Minimap)
    -- 280: wide enough for the frame-gen readout "N fps (N gen) · X.X ms ·
    -- X.X cpu" (~36 chars) — 210 was the minimum for the gen-less form
    -- and would clip the new "(N gen)" part.
    fpsFrame:SetWidth(280)
    fpsFrame:SetHeight(18)
    -- Centered just above the top edge of the square map.
    fpsFrame:SetPoint("BOTTOM", Minimap, "TOP", 0, 4)
    fpsLabel = fpsFrame:CreateFontString(nil, "OVERLAY", nil)
    fpsLabel:SetAllPoints(fpsFrame)
    -- Text is centered (not left-justified) so it stays above the map's
    -- centre, and the frame is wide enough for the full
    -- "N fps · X.X ms · X.X cpu" — the old 104px clipped the cpu to "…".
    fpsLabel:SetJustifyH("CENTER")
    fpsLabel:SetFont(MM_FONT, FONT_SIZE, "")
    fpsLabel:SetShadowOffset(1, -1)
    fpsLabel:SetShadowColor(0, 0, 0, 1)
    fpsLabel:SetTextColor(0.85, 0.92, 1.0, 1.0)
    fpsLabel:SetText("")
    UpdateFps()
end

-- NOTE (2026-12-20): the built-in "Show FPS" pill is NO LONGER force-hidden
-- by us — the user toggles it in the game's video settings. (It used to be
-- pinned off here via the azsShowFps cvar; removed at the user's request
-- so the game setting is the single source of truth.)

-- ─── 5. Circular look: dark round backing + thin round ring ─────────
-- THIS CLIENT HARD-CLIPS THE RADAR TO A CIRCLE (user-verified 2026-12-20:
-- SetMaskTexture / GetMinimapShape("SQUARE") never fill the corners, and
-- the Hide/Show re-mask flicker tears the camera view) — so the native
-- round radar stays COMPLETELY UNTOUCHED (no mask calls at all, zero
-- tearing) and is framed by two circular pieces:
--   * a subtle dark round BACKING — ring-glow-round.tga tinted
--     (0.05, 0.05, 0.08, 0.55) on the map's own BACKGROUND layer, so the
--     radar stands out on bright grass;
--   * a thin round RING — ring-circle.tga on our own
--     SilveryxdUIMinimapBorder child frame (same stratum as the map —
--     NOTE: "OVERLAY" is NOT a valid stratum on this client and throws;
--     one frame level above it), in the standard white border color,
--     hidden when the /sui Border checkbox (panels.minimap.border) is off.
-- Everything re-asserts on every 0.5s watch pass;
-- SilveryxdUI:ApplyMinimap() (set at the bottom of this file) re-applies
-- the whole thing immediately on checkbox click.
-- In square mode (mask applied) the round ring/backing are superseded:
-- the ring hides, the backing zeros, and the standard panel border
-- edge on the same border frame carries the Border checkbox instead.
-- (BACKING_TEX / RING_TEX are declared at the top of this file.)

-- The standard panel border: white (1,1,1,1) — exactly what Core's
-- ApplyPanelLayout applies for every other module's border. (The old
-- blue theme tint was rejected 2026-12-20: "the standard border we
-- used across all other modules".)
local function BorderColor()
    return 1, 1, 1, 1
end

local borderFrame = nil
local ringTexture = nil
local bgTexture = nil
-- Square-mode state (declared before the functions that close over them).
local squareMaskActive = false
-- Square-mask re-assert budget. The game's theme system re-applies its ROUND
-- mask (MinimapMod.SetTheme, on load + theme change) AFTER our first apply, so
-- a single one-shot loses the race: the map renders round while our square
-- border strip still shows. We re-assert a bounded number of times per world
-- entry — enough to win that race, few enough to never re-mask continuously
-- (the old every-watch-pass loop tore the camera, user-verified 2026-12-20).
local SQUARE_MASK = "Interface\\Buttons\\WHITE8X8"
local SQUARE_MAX_REASSERT = 8
local squareReasserts = 0
local function EnsureBorderFrame()
    if borderFrame ~= nil then return borderFrame end
    if type(Minimap) ~= "table" then return nil end
    local ok, f = pcall(CreateFrame, "Frame", "SilveryxdUIMinimapBorder", Minimap)
    if not ok or type(f) ~= "table" then return nil end
    local okS, st = pcall(Minimap.GetFrameStratum, Minimap)
    if okS and type(st) == "string" then
        f:SetFrameStrata(st)
    else
        f:SetFrameStrata("MEDIUM")
    end
    local ok2, lvl = pcall(Minimap.GetFrameLevel, Minimap)
    if ok2 and type(lvl) == "number" then
        f:SetFrameLevel(lvl + 2)
    end
    f:SetAllPoints(Minimap)
    local okT, t = pcall(f.CreateTexture, f, nil, "OVERLAY")
    if okT and type(t) == "table" then
        t:SetTexture(RING_TEX)
        t:SetAllPoints(f)
        ringTexture = t
    end
    borderFrame = f
    return f
end

-- The dark round backing: a circular glow texture on the map's OWN
-- BACKGROUND layer, tinted (0.05, 0.05, 0.08, 0.55) — sits behind the
-- radar, so the round map edge reads clearly on bright grass.
local function EnsureBackdrop()
    if bgTexture ~= nil then return bgTexture end
    if type(Minimap) ~= "table" or type(Minimap.CreateTexture) ~= "function" then
        return nil
    end
    local ok, t = pcall(Minimap.CreateTexture, Minimap, nil, "BACKGROUND")
    if not ok or type(t) ~= "table" then return nil end
    t:SetAllPoints(Minimap)
    t:SetTexture(BACKING_TEX)
    t:SetVertexColor(0.05, 0.05, 0.08, 0.55)
    bgTexture = t
    return t
end

-- The standard panel border: the same UI-Tooltip-Border edge texture and
-- geometry every other module gets (Core:CreatePanel — edgeSize 12,
-- insets 3), applied to the shared border frame so it hugs the map's
-- square. No bgFile: a fill would paint over the radar (the border
-- frame sits above the map). Built lazily, once; the Border checkbox
-- then just toggles SetBackdropBorderColor, exactly like Core does.
local stdBorderOn = false
local function EnsureStandardBorder()
    local f = EnsureBorderFrame()
    if not f then return nil end
    if stdBorderOn then return f end
    local ok = pcall(f.SetBackdrop, f, {
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 }
    })
    if not ok then return nil end
    stdBorderOn = true
    return f
end

-- ─── 5a-fit. Fit the border around the visible map extent ──────────
-- The game's theme paints its dark map square (198px, CENTER-anchored)
-- as a child of the Minimap frame, and this client does NOT clip child
-- overflow to the frame bounds — the visible map extends past the
-- frame (user screenshot 2026-12-20: the map pokes outside the border,
-- top and right). So the border frame is fitted to the union of the
-- frame's own bounds and every visible non-chrome child's bounds,
-- measured live (the game re-sizes its elements on theme changes). The
-- margin (tight: the band's own 3px inset then puts the line right on
-- the map edge — a looser 5px left a visible background ring,
-- user-screenshot 2026-12-20). The map itself is never touched.
local FIT_MARGIN = 2
local FIT_CAP = 0.5
local function AnchorOff(name, w, h)
    -- Offset from the frame's CENTER to its anchor point (y up).
    if name == "TOPLEFT" then return -w / 2, h / 2 end
    if name == "TOPRIGHT" then return w / 2, h / 2 end
    if name == "BOTTOMLEFT" then return -w / 2, -h / 2 end
    if name == "BOTTOMRIGHT" then return w / 2, -h / 2 end
    return 0, 0
end
local function IsExcludedChild(c)
    if c == borderFrame then return true end
    local okN, nm = pcall(c.GetName, c)
    if okN and type(nm) == "string" and string.len(nm) > 0 then
        if string.find(nm, "SilveryxdUI", 1, true) == 1 then return true end
        if nm == "AzerothSurvivorsMinimapStatusButton"
            or nm == "AZSMapClock"
            or nm == "LFGMinimapFrame"
            or nm == "MiniMapBattlefieldFrame"
            or nm == "MiniMapLFGFrame"
            or nm == "QueueStatusButton"
            or nm == "MinimapBackdrop" then
            return true
        end
    end
    return false
end
local function FitBorderToMap()
    if type(Minimap) ~= "table" then return end
    local f = EnsureStandardBorder()
    if not f then return end
    local okS, W, H = pcall(Minimap.GetSize, Minimap)
    if not okS or type(W) ~= "number" or type(H) ~= "number"
        or W <= 0 or H <= 0 then return end
    local l, r, b, t = 0, W, 0, H
    local okN, cnt = pcall(Minimap.GetNumChildren, Minimap)
    if okN and type(cnt) == "number" then
        for i = 1, cnt do
            local c = nil
            local okC, cc = pcall(Minimap.GetChild, Minimap, i)
            if okC and type(cc) == "table" then c = cc end
            if c and not IsExcludedChild(c) then
                local okSh, sh = pcall(c.IsShown, c)
                if okSh and sh == true then
                    local okSz, cw, ch = pcall(c.GetSize, c)
                    if okSz and type(cw) == "number" and type(ch) == "number"
                        and cw > 0 and ch > 0 then
                        local pt, relTo, rp, x, y = c:GetPoint(1)
                        if type(pt) == "string" and type(rp) == "string"
                            and type(x) == "number" and type(y) == "number" then
                            local rx, ry = 0, 0
                            if rp == "TOPLEFT" then ry = H end
                            if rp == "TOPRIGHT" then rx, ry = W, H end
                            if rp == "BOTTOMRIGHT" then rx = W end
                            if rp == "CENTER" then rx, ry = W / 2, H / 2 end
                            local ox, oy = AnchorOff(pt, cw, ch)
                            local cx = rx + x - ox
                            local cy = ry + y - oy
                            -- Sanity cap: only the map's own overflow
                            -- (a bounded amount) may extend the union,
                            -- never large chrome parked far outside.
                            local lo = -W * FIT_CAP
                            local hi = W * (1 + FIT_CAP)
                            local lobo = -H * FIT_CAP
                            local hibo = H * (1 + FIT_CAP)
                            local L2 = math.max(lo, cx - cw / 2)
                            local R2 = math.min(hi, cx + cw / 2)
                            local B2 = math.max(lobo, cy - ch / 2)
                            local T2 = math.min(hibo, cy + ch / 2)
                            if L2 < l then l = L2 end
                            if R2 > r then r = R2 end
                            if B2 < b then b = B2 end
                            if T2 > t then t = T2 end
                        end
                    end
                end
            end
        end
    end
    local leftPad = math.max(0, -l) + FIT_MARGIN
    local rightPad = math.max(0, r - W) + FIT_MARGIN
    local bottomPad = math.max(0, -b) + FIT_MARGIN
    local topPad = math.max(0, t - H) + FIT_MARGIN
    pcall(f.ClearAllPoints, f)
    pcall(f.SetSize, f, W + leftPad + rightPad, H + topPad + bottomPad)
    pcall(f.SetPoint, f, "TOPLEFT", Minimap, "TOPLEFT", -leftPad, topPad)
end

-- ─── 5b. Square mode: solid mask (re-asserted) ─────────────────────
-- Swapping the mask to the fully-opaque stock texture makes the client's
-- clip region the full rectangle, so the radar renders as a real square —
-- corners included. The game's theme re-applies its ROUND mask after our
-- first apply (MinimapMod.SetTheme, on load + theme change), so a single
-- one-shot loses: we'd show a square border strip over a round map. We
-- therefore re-assert a bounded number of times per world entry (see
-- SQUARE_MAX_REASSERT) — enough to win that race, few enough to never
-- re-mask continuously (the old every-watch-pass loop tore the camera,
-- user-verified 2026-12-20). Once the mask is confirmed square we stop
-- touching it (cheap path), so we can't fight the renderer.
local function CurrentMaskPath()
    if type(Minimap) ~= "table" or type(Minimap.GetMaskTexture) ~= "function" then
        return nil
    end
    local ok, p = pcall(Minimap.GetMaskTexture, Minimap)
    if ok and type(p) == "string" and string.len(p) > 0 then
        return p
    end
    return nil
end

local function MaskIsSquare()
    local cur = CurrentMaskPath()
    if not cur then return nil end   -- unknown (GetMaskTexture absent)
    return string.lower(cur) == string.lower(SQUARE_MASK)
end

local function ApplySquareMask()
    if type(Minimap) ~= "table" or type(Minimap.SetMaskTexture) ~= "function" then
        return
    end
    local sq = MaskIsSquare()
    if sq == true then
        -- Confirmed square: just keep the round chrome suppressed. No re-mask,
        -- so once we hold the square we never fight the renderer.
        if ringTexture and ringTexture:IsShown() then ringTexture:Hide() end
        if bgTexture and bgTexture:GetAlpha() ~= 0 then bgTexture:SetAlpha(0) end
        squareReasserts = 0   -- holding square; refresh the re-assert budget
        return
    end
    -- Not square (the game reset it), or unreadable (unknown). Re-assert,
    -- but respect the budget so we can never re-mask continuously.
    if squareReasserts >= SQUARE_MAX_REASSERT then return end
    local ok = pcall(Minimap.SetMaskTexture, Minimap, SQUARE_MASK)
    if not ok then return end
    squareReasserts = squareReasserts + 1
    squareMaskActive = true
    if Minimap:IsShown() then
        Minimap:Hide()
        Minimap:Show()
    end
    -- Round chrome no longer fits a square map.
    if ringTexture and ringTexture:IsShown() then ringTexture:Hide() end
    if bgTexture and bgTexture:GetAlpha() ~= 0 then bgTexture:SetAlpha(0) end
end

local function ApplyBorder()
    if type(Minimap) ~= "table" then return end
    local r, g, b, a = BorderColor()
    local cfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.minimap
    local want = not (cfg and cfg.border == false)
    local f = EnsureStandardBorder()
    if squareMaskActive then
        -- Square mode: the standard border band carries the checkbox;
        -- round ring off.
        EnsureBackdrop()
        if bgTexture and bgTexture:GetAlpha() ~= 0 then bgTexture:SetAlpha(0) end
        if ringTexture and ringTexture:IsShown() then ringTexture:Hide() end
        if f then
            if want then
                f:SetBackdropBorderColor(1, 1, 1, 1)
            else
                f:SetBackdropBorderColor(0, 0, 0, 0)
            end
        end
    else
        -- Round fallback: the original ring behaviour, unchanged; the
        -- standard border band stays hidden.
        EnsureBackdrop()
        if f then f:SetBackdropBorderColor(0, 0, 0, 0) end
        if f and ringTexture ~= nil then
            if want then
                if not ringTexture:IsShown() then ringTexture:Show() end
                ringTexture:SetVertexColor(r, g, b, a)
            elseif ringTexture:IsShown() then
                ringTexture:Hide()
            end
        end
    end
    -- Keep the map's own background fill transparent (Core's layout pass
    -- re-asserts a dark fill for every exempt panel).
    Minimap:SetBackdropColor(0.05, 0.05, 0.08, 0.0)
end

-- ─── Module toggle + live sync ─────────────────────────────────────
local function EnforceShown()
    if type(Minimap) ~= "table" then return end
    local cfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.minimap
    if not cfg then return end
    if cfg.shown == false then
        if Minimap:IsShown() then Minimap:Hide() end
    elseif not Minimap:IsShown() then
        Minimap:Show()
    end
end

-- ─── Position: the saved layout is the single source of truth ───────
-- (2026-12-20) This slot used to mirror the game's live anchor back into
-- the module DB (old SyncFromLive) — but the game's minimap module
-- re-anchors Minimap to its own default on every world entry, so that
-- mirror silently overwrote the user's dragged position after /reload
-- (saved-vars kept the user's spot, the frame and the DB ended on the
-- game's). Now the saved position is RE-ASSERTED onto the frame on every
-- watch pass instead (the same 0.5s re-assert pattern as HideChrome and
-- ReanchorClock), which outlasts the game's one-shot re-anchor. A live
-- drag is never touched (isDragging guard) — dragging still saves through
-- its own OnDragStop, and this pass simply keeps holding that position.
-- ─── Drag-adopt vs. restore (2026-12-20) ───────────────────────────
-- The minimap's drag can be handled by OUR hook (lock-aware, saves
-- itself) or by the game's own handler — it re-installs its scripts on
-- world entry (proven 2026-12-20: after a reload the /sui lock stopped
-- applying and drags landed on the game's corner). We can't tell which
-- handler ran, so instead of fighting every position change we DETECT a
-- just-finished drag: cursor over the map with the button held on a
-- recent pass, now released. In that short window we ADOPT the live
-- position (plain numbers via GetAbsPoint — never GetPoint's userdata
-- slots); at all other times we RESTORE the saved one. Locked => always
-- restore, so a game-handler drag can never move the map while locked.
local lastDragPass = 0
local function MouseOverMap()
    local okC, cx, cy = pcall(GetCursorPosition)
    if not (okC and type(cx) == "number" and type(cy) == "number") then return false end
    local okR, l, r, t, b = pcall(Minimap.GetRect, Minimap)
    if not (okR and type(l) == "number" and type(r) == "number") then return false end
    return cx >= l and cx <= r and cy >= b and cy <= t
end
local function LeftHeld()
    if type(GetMouseButtonState) == "function" then
        local ok, d = pcall(GetMouseButtonState, "LeftButton")
        if ok then return d == true end
    end
    if type(IsMouseButtonDown) == "function" then
        local ok, d = pcall(IsMouseButtonDown)
        if ok then return d == true end
    end
    return false
end

local function RestorePosition()
    if type(Minimap) ~= "table" or Minimap.isDragging then
        return
    end
    -- Keep Core's SetWidth(baseWidth or 235) a no-op for the map.
    local w = Minimap:GetWidth()
    if type(w) == "number" and w > 0 then
        Minimap.baseWidth = w
    end
    local cfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.minimap
    if not cfg or type(cfg.point) ~= "string" then
        return
    end
    if type(Minimap.GetPoint) ~= "function"
        or type(Minimap.SetPoint) ~= "function"
        or type(Minimap.ClearAllPoints) ~= "function" then
        return
    end
    local now = GetTime()
    local over = MouseOverMap() and LeftHeld()
    local locked = SilveryxdUIDB and SilveryxdUIDB.locked == true
    if over then
        -- A drag is in progress RIGHT NOW (cursor over the map, button held)
        -- — whoever owns it, ours or the game's: leave the frame completely
        -- alone this pass and stamp the time so the adopt window opens the
        -- instant the button is released. (Before this, a live drag skipped
        -- the adopt branch but fell straight through to the restore below,
        -- re-anchoring the map to the saved corner every 0.5s — the "snaps
        -- back instantly" symptom.)
        lastDragPass = now
        return
    end
    if (not locked) and (now - lastDragPass) < 2.5 then
        -- The button was just released: adopt where the map landed, read
        -- via GetPoint(1) slots 1/3/4/5 (proven GP STSNN). Never slot 2
        -- (the relativeTo frame) and never the missing GetAbsPoint.
        local pt, relTo, rp, x, y = Minimap:GetPoint(1)
        if type(pt) == "string" and type(rp) == "string"
            and type(x) == "number" and type(y) == "number" then
            cfg.point = pt
            cfg.relPoint = rp
            cfg.x = x
            cfg.y = y
            return
        end
        return
    end
    -- Default: re-assert the saved position (cheap; wins the anchor race
    -- against the game's one-shot re-anchor, same pattern as ReanchorClock).
    local rel = cfg.relPoint
    if type(rel) ~= "string" then rel = cfg.point end
    local x = type(cfg.x) == "number" and cfg.x or 0
    local y = type(cfg.y) == "number" and cfg.y or 0
    pcall(Minimap.ClearAllPoints, Minimap)
    pcall(Minimap.SetPoint, Minimap, cfg.point, UIParent, rel, x, y)
    -- Re-assert our scale too: the game's own anchor pass re-scales the
    -- map to its saved 1.0 on its events; this 0.5s pass wins the race
    -- (same pattern as the SetPoint above). Skipped while snapped —
    -- Core's snap branch owns the scale then.
    if type(cfg.snapTo) ~= "string" then
        local sc = (type(cfg.scale) == "number" and cfg.scale or 1.0) * (Minimap.baseScale or 1.0)
        pcall(Minimap.SetScale, Minimap, sc)
    end
end

-- ─── DB self-heal (2026-12-20, PROVEN corruption) ──────────────────
-- The old drag save stored GetPoint's 2nd slot — a FRAME (userdata) on
-- this client — into relPoint and dropped x. The saved-vars file on
-- disk proves it (relPoint serialized as a frame table with "skipped
-- userdata", x missing), which is exactly what pinned the map to the
-- corner (x=0) on every restore. A non-string relPoint / non-numeric
-- x or y is snapped back to the last known-good TOPRIGHT placement so
-- a corrupt entry can never win again.
local function SanitizeSavedPos()
    local cfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.minimap
    if type(cfg) ~= "table" then return end
    if type(cfg.point) ~= "string" then cfg.point = "TOPRIGHT" end
    if type(cfg.relPoint) ~= "string" then cfg.relPoint = cfg.point end
    if type(cfg.x) ~= "number" then cfg.x = -109.51 end
    if type(cfg.y) ~= "number" then cfg.y = -85.33 end
end

-- ─── One-shot: rebase saved scale onto the new default (2026-12-20) ─
-- The +20% default now lives in Minimap.baseScale (Core multiplies it
-- into the applied scale), so 100% in the /sui Minimap row IS the new
-- default size. This re-expresses the saved scale exactly ONCE (flag in
-- the saved vars, survives /reload and restarts): the map's on-screen
-- size is preserved, profiles that never got the growth are bumped to
-- the new default first, and a custom /sui scale above the default is
-- only re-expressed relative to the baseline (its size never changes).
local function RebaseScaleToDefault()
    local gDB = SilveryxdUIDB
    if not gDB or gDB.minimapScaleRebased == true then return end
    if type(Minimap) ~= "table" then return end
    local live = Minimap:GetScale()
    if type(live) ~= "number" or live <= 0 then live = 1.0 end
    local cfg = gDB.panels and gDB.panels.minimap
    local cur = (cfg and type(cfg.scale) == "number") and cfg.scale or live
    local eff = MM_BASE_SCALE
    if cur > eff then eff = cur end
    if live > eff then eff = live end
    if type(cfg) == "table" then cfg.scale = eff / MM_BASE_SCALE end
    pcall(Minimap.SetScale, Minimap, eff)
    gDB.minimapScaleRebased = true
end

-- Forward declarations: Lua locals are not retroactive, so ApplyAll must
-- see these names as upvalues even though their bodies sit further
-- down the file (a call to a local defined later would be a nil global).
local EjectMinimapButton, ParkMinimapButton, HookMmDrag, EnableDrag, RaiseMinimapButton

-- ─── One full apply pass (idempotent, cheap) ───────────────────────
local function ApplyAll()
    if type(Minimap) ~= "table" then return end
    SanitizeSavedPos()
    RebaseScaleToDefault()
    ForceBuiltinModOff()
    EnsureScreenAnchored()
    EnforceShown()
    EnableDrag()
    EjectMinimapButton()
    ParkMinimapButton()
    RaiseMinimapButton()
    HookMmDrag()
    HideChrome()
    KillBadge()
    HideZoneBits()
    BuildFpsReadout()
    UpdateFps()
    StyleClock()
    ReanchorClock()
    ApplySquareMask()
    FitBorderToMap()
    ApplyBorder()
    RestorePosition()
end

-- ─── Watch: re-assert against the game's re-themes ────────────────
local watch = CreateFrame("Frame")
local watchAcc = 0
watch:SetScript("OnUpdate", function(self, dt)
    if loading then return end
    watchAcc = watchAcc + dt
    if watchAcc < WATCH_EVERY then return end
    watchAcc = 0
    ApplyAll()
end)

-- ─── Events ────────────────────────────────────────────────────────
local evFrame = CreateFrame("Frame")
evFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
evFrame:RegisterEvent("PLAYER_LEAVING_WORLD")
evFrame:RegisterEvent("VARIABLES_LOADED")
evFrame:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_LEAVING_WORLD" then
        loading = true
        -- New renderer on re-entry: the mask state resets so the square
        -- is re-applied (and re-asserted within budget) when we come back.
        squareMaskActive = false
        squareReasserts = 0
        return
    end
    loading = false
    ApplyAll()
end)

-- ─── Drag (the module row's move path) ─────────────────────────────
-- Left-drag moves the map; the game's own OnMouseUp only reacts to
-- right/middle, so a plain click stays its. The wheel zoom is the
-- game's untouched OnMouseWheel (it Click()s the zoom buttons
-- programmatically, which still works while they are hidden).
-- Re-run on EVERY watch pass (SetScript is a plain replace — idempotent,
-- no double-hook): the game's minimap module re-initializes Minimap on
-- world entry and replaced our one-shot drag hook (proven 2026-12-20 —
-- after a reload the /sui lock no longer applied and drags landed on
-- the game's corner). Re-asserting outlasts the game's re-init, the
-- same pattern as the chrome kills.
EnableDrag = function()
    if type(Minimap) ~= "table" then return end
    Minimap:SetMovable(true)
    Minimap:EnableMouse(true)
    Minimap:RegisterForDrag("LeftButton")
    Minimap:SetScript("OnDragStart", function(self)
        if SilveryxdUIDB and SilveryxdUIDB.locked then return end
        self.isDragging = true
        self:StartMoving()
    end)
    Minimap:SetScript("OnDragStop", function(self)
        self.isDragging = false
        self:StopMovingOrSizing()
        local cfg = SilveryxdUIDB and SilveryxdUIDB.panels and SilveryxdUIDB.panels.minimap
        if cfg then
            -- GetPoint(1) in THIS client returns 5 slots (proven live here):
            -- 1=point(string) 2=relativeTo(frame)
            -- 3=relPoint(string) 4=x(number) 5=y(number). Save slots
            -- 1/3/4/5 and IGNORE slot 2 (the frame — the old bug stored it
            -- as relPoint). GetAbsPoint does not exist here, so it must not
            -- be used for the save.
            local pt, relTo, rp, x, y = self:GetPoint(1)
            if type(pt) == "string" and type(rp) == "string"
                and type(x) == "number" and type(y) == "number" then
                cfg.point = pt
                cfg.relPoint = rp
                cfg.x = x
                cfg.y = y
            end
        end
        if SilveryxdUI and SilveryxdUI.RefreshAllLayouts then
            SilveryxdUI:RefreshAllLayouts()
        end
    end)
end

-- ─── /sui button: ejected to UIParent so it always survives ─────────
-- The button must stay visible when the module toggles Minimap off, but
-- a child of a hidden frame can never show — so it is re-parented to
-- UIParent at its current screen position and re-parked next to the
-- map's live position on every watch pass (a hidden frame keeps its
-- layout, so it holds its post while the map is off; dragging it just
-- moves the parked post).
local mmOffX, mmOffY = nil, nil   -- button offset in the map's unscaled space

EjectMinimapButton = function()
    local mm = getglobal("SilveryxdUIMinimapButton")
    if type(mm) ~= "table" or type(Minimap) ~= "table" then return end
    if mm:GetParent() == UIParent then return end
    local ok, bx, by = pcall(mm.GetAbsPoint, mm)
    if not (ok and type(bx) == "number") then return end
    local ok2, mx, my = pcall(Minimap.GetAbsPoint, Minimap)
    if ok2 and type(mx) == "number" then
        local s = Minimap:GetScale() or 1
        if s > 0 then
            mmOffX = (bx - mx) / s
            mmOffY = (by - my) / s
        end
    end
    mm:SetParent(UIParent)
    mm:ClearAllPoints()
    mm:SetScale(Minimap:GetScale() or 1)
    mm:SetPoint("CENTER", UIParent, "CENTER", bx, by)
    mm:Show()
end

ParkMinimapButton = function()
    local mm = getglobal("SilveryxdUIMinimapButton")
    if type(mm) ~= "table" or type(Minimap) ~= "table" then return end
    if mm:GetParent() ~= UIParent or mmOffX == nil then return end
    if mm.suiDragging then return end
    local ok, mx, my = pcall(Minimap.GetAbsPoint, Minimap)
    if ok and type(mx) == "number" then
        local s = Minimap:GetScale() or 1
        mm:SetScale(s)
        mm:SetPoint("CENTER", UIParent, "CENTER", mx + mmOffX * s, my + mmOffY * s)
    end
end

-- While ejected, the button's own OnDragStop (Config.lua) saves its point
-- relative to UIParent; track the drag so the park pass doesn't yank the
-- button back mid-drag, and refresh the parked offset from the result.
local hookedMmDrag = false
HookMmDrag = function()
    local mm = getglobal("SilveryxdUIMinimapButton")
    if type(mm) ~= "table" or hookedMmDrag or type(mm.HookScript) ~= "function" then return end
    hookedMmDrag = true
    mm:HookScript("OnDragStart", function(self)
        self.suiDragging = true
    end)
    mm:HookScript("OnDragStop", function(self)
        self.suiDragging = false
        if self:GetParent() ~= UIParent or type(Minimap) ~= "table" then return end
        local ok, bx, by = pcall(self.GetAbsPoint, self)
        local ok2, mx, my = pcall(Minimap.GetAbsPoint, Minimap)
        if not (ok and ok2 and type(bx) == "number" and type(mx) == "number") then return end
        local s = Minimap:GetScale() or 1
        if s <= 0 then return end
        mmOffX = (bx - mx) / s
        mmOffY = (by - my) / s
    end)
end

-- The /sui minimap button is a child of the map; the border frame sits at
-- the map's level + 2, so the button must clear it or the border band
-- paints over the button (user screenshot 2026-12-20). Re-asserted on
-- every pass (the game may re-level on its own events).
RaiseMinimapButton = function()
    local mm = getglobal("SilveryxdUIMinimapButton")
    if type(mm) ~= "table" then return end
    if type(Minimap) == "table" then
        local ok, lvl = pcall(Minimap.GetFrameLevel, Minimap)
        if ok and type(lvl) == "number" then
            mm:SetFrameLevel(lvl + 4)
            return
        end
    end
    pcall(mm.SetFrameLevel, mm, 500)
end

-- ─── Module registration ───────────────────────────────────────────
local function CaptureDefaultPos()
    EnsureScreenAnchored()
    if type(Minimap) == "table" then
        Minimap.baseWidth = Minimap:GetWidth()
        -- GetPoint(1) slots 1/3/4/5 (proven GP STSNN): point, relPoint, x, y.
        -- Ignore slot 2 (the relativeTo frame). GetAbsPoint is absent here.
        local pt, relTo, rp, x, y = Minimap:GetPoint(1)
        if type(pt) == "string" and type(rp) == "string"
            and type(x) == "number" and type(y) == "number" then
            return {
                shown = true,
                -- Fresh-profile default is 1.0: the +20% default size
                -- lives in Minimap.baseScale (Core multiplies it in), so
                -- the /sui row reads 100% for the new default size.
                scale = 1.0,
                snapTo = nil,
                snapSide = "BOTTOM",
                point = pt,
                relPoint = rp,
                x = x,
                y = y,
            }
        end
    end
    return {
        shown = true,
        scale = 1.0,
        snapTo = nil,
        snapSide = "BOTTOM",
        point = "TOPLEFT",
        relPoint = "TOPLEFT",
        x = 2,
        y = -2,
    }
end

if SilveryxdUI and type(SilveryxdUI.RegisterModule) == "function" then
    SilveryxdUI:RegisterModule("minimap", "Minimap", Minimap, CaptureDefaultPos())
    EnableDrag()
end

-- Exposed for the /sui → Modules → Minimap → Border checkbox: a full
-- apply pass on demand, so the border toggle is immediate instead of
-- waiting up to half a second for the watch pass.
if SilveryxdUI and type(SilveryxdUI) == "table" then
    SilveryxdUI.ApplyMinimap = function(self)
        ApplyAll()
    end
end

-- ─── First pass ────────────────────────────────────────────────────
ApplyAll()
