# SilveryxdUI

A custom HUD and quality-of-life addon for **Azeroth Survivors Reborn**.

It replaces most of the stock interface with cleaner, more informative panels — and adds a pile of run tools the stock UI doesn't have. Everything is optional: turn modules on and off in the in-game config (`/sui`), drag and scale any panel, and it all remembers your choices.

## Features

### Custom HUD
- **Player frame** — health bar with shield overlay, buff icons with timers, dash/sprint charge indicator, XP bar
- **Skill bar** — your 6 spells plus a 7th slot that tracks your **racial skill** (cooldown, active duration, ready state)
- **Target frame** with debuff tracking
- **Party frames** for co-op — works for the full 10-player warband, with overhead class badges
- **Nameplates** — bosses, guardians and elites get rich custom plates; regular trash plates are hidden so the screen stays readable
- **Run tracker** — replaces the built-in one with a cleaner live view of the run (zone, level, clock, schedule, next boss)
- **Chat box** — resizable, channel picker, tab switching
- **Minimap** with a three-button row: **?** (FAQ), **settings** (`/sui`), and **talents**

### Run tools
- **"This Run" stats** — survival time, level, kills (with live KPM), elites/guardians/bosses slain, damage dealt & taken, gold, caches
- **Damage meters** — up to 4 windows, solo or party scope, time windows (All / 15s / 30s / 60s), per-hero skill breakdown, per-window reset
- **Biggest Crits & Procs** — your largest single hits and biggest proc bursts, with spell icons
- **Character stats** — a full 16-row readout (HP, damage, crit, CDR, leech, luck, …)
- **Spell tracker** — your active spells with cooldowns, ranges, AoE and target counts, plus **ground AoE/range preview rings** on hover
- **Current talents** — a read-only view of the talent build this run started with
- **Loot tracker** — everything that dropped this run, plus a trophies & seals section
- **Gold & chest counter** — current gold and the next chest's price, always visible
- **Level-Up button** — appears while you have stored levels, opens them with one click
- **Auto-skip jewelry** and **store level-ups** helpers, synced with the ESC menu

### Helpers
- **Card Assist** (`/cap`) — highlights which upgrade cards to pick, with per-class skill/stat checklists and a live search filter
- **In-game FAQ** — the `?` button opens a written guide to everything in this addon
- **Racial picker** — a quick 13-racial picker at run start (can be turned off in settings)

## Installation

1. Make sure **Azeroth Survivors Reborn** is installed.
2. Get SilveryxdUI — download a ZIP from the [GitHub repo](https://github.com/silveryxd/SilveryxdUI) or clone it.
3. Put the `SilveryxdUI` folder into your game's `Interface\AddOns\` folder, so you have:

   ```
   <game folder>\Interface\AddOns\SilveryxdUI
   ```

4. Launch the game (or type `/reload` in chat if you're already in).
5. That's it — it's enabled with sensible defaults. Press `/sui` to make it yours.

## Configuring

- **`/sui`** — the full settings window: General, Nameplates, Player HUD, Party HUD, Spell Tracker, Damage Meter, Chat, and a Modules page to toggle any panel on/off, snap it to another panel, and scale it.
- **`/cap`** (or `/ph`) — open Card Assist during a card choice.
- **`?` button** under the minimap — in-game FAQ.
- Every panel is **draggable** (when windows are unlocked in `/sui → General`) and **scalable** via the grip in its corner; positions and sizes are saved automatically.

## Screenshots

*Adding soon.*

## License

MIT — see the [LICENSE](LICENSE) file. Free to use, modify, and share with attribution.
