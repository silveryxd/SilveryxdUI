-- ═══════════════════════════════════════════════════════════════════
--  TooltipMove.lua — SilveryxdUI (2026-12-18, REVERTED to clean)
--
--  Standard GameTooltip with a simple on/off toggle:
--    * ENABLED  -> fully native: follows the cursor, content-sized
--                  (no anchoring, no moving, no mouse handling here).
--    * DISABLED -> hidden.
--
--  SilveryxdUIDB.tooltip.enabled drives it (default ON).
--
--  NOTE (2026-12-18): the earlier "pinned position + arranging ghost"
--  experiment was REMOVED at the user's request — it left the live
--  tooltip stretched into a full-height box stuck top-left. We keep the
--  tooltip NON-INTERACTIVE and let the client position it natively.
--
--  Client notes (proven patterns only — do not "modernize"):
--   * Core.lua:146 ALREADY chains a GameTooltip:HookScript("OnShow")
--     (hides tooltips while windows are UNLOCKED). Chained OnShow hooks
--     work in this client — this module chains onto the same event and
--     does NOT fight that lock-based hiding.
--   * Everything below is pcall/type-guarded; the client UI source is
--     NOT readable from disk.
-- ═══════════════════════════════════════════════════════════════════

local function TipEnabled()
    local db = SilveryxdUIDB
    if type(db) == "table" then
        if type(db.tooltip) ~= "table" then
            db.tooltip = { enabled = true }
        end
        if db.tooltip.enabled ~= nil then
            return db.tooltip.enabled ~= false
        end
    end
    return true
end

-- Called from the chained OnShow hook. Idempotent (safe to fire more
-- than once per show). DISABLED -> hide. ENABLED -> do nothing, so the
-- tooltip stays exactly as native (cursor-following, content-sized).
local function OnTipShow(self)
    if not TipEnabled() then
        pcall(function() self:Hide() end)
    end
end

local hooked = false
local function ApplyHooks()
    if hooked then return end
    local tt = getglobal("GameTooltip")
    if type(tt) ~= "table" then return end -- retry on next ADDON_LOADED

    hooked = true

    -- Primary: chained OnShow (Core.lua:146 proves this fires here).
    if type(tt.HookScript) == "function" then
        pcall(function() tt:HookScript("OnShow", OnTipShow) end)
    end

    -- Backup: direct Show hook (no-op in this client if Show is not a
    -- plain table field — hooksecurefunc silently skips missing funcs).
    if type(hooksecurefunc) == "function" then
        pcall(function() hooksecurefunc(tt, "Show", OnTipShow) end)
    end
end

-- Retry hooking once the UI is fully up (same event pattern as the
-- other modules; ApplyHooks is idempotent via `hooked`).
local evFrame = CreateFrame("Frame")
evFrame:RegisterEvent("ADDON_LOADED")
evFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
evFrame:SetScript("OnEvent", function(self, event, arg1)
    if (event == "ADDON_LOADED" and arg1 == "SilveryxdUI") or event == "PLAYER_ENTERING_WORLD" then
        pcall(function()
            ApplyHooks()
            local tt = getglobal("GameTooltip")
            if type(tt) == "table" and not TipEnabled() then
                pcall(function() tt:Hide() end)
            end
        end)
    end
end)
ApplyHooks()

-- ═══════════════════════════════════════════════════════════════════
--  Public API (called from /sui config window)
-- ═══════════════════════════════════════════════════════════════════

-- Re-assert hooks + apply the enabled/disabled state. When enabled this
-- is effectively a no-op: the tooltip is native (cursor-following).
function SilveryxdUI:ApplyTooltipMove()
    ApplyHooks()
    local tt = getglobal("GameTooltip")
    if type(tt) == "table" and not TipEnabled() then
        pcall(function() tt:Hide() end)
    end
end

-- Kept only for safety with old saved-var / old-Config references.
-- Positioning no longer exists (native tooltip), so this is a no-op.
function SilveryxdUI:ResetTooltipPos()
end
