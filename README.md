# GearCopy (WoW Forever)

**GearCopy** is a lightweight, standalone **World of Warcraft Forever** addon (no external framework dependencies) that lets you copy your full character state — equipped gear, stats, class skill/talent tree, Forever Legacy trees & Renown, quests, professions, reputations, currencies, and lockouts — in an AI-ready format from a single minimap button click.

## Features

- **One-Click Minimap Button & Addon Compartment:** Draggable circular minimap button, Addon Compartment integration, and `/gearcopy` (`/gc`) slash commands.
- **Full Character Export or Gear Only:** Switch instantly between **Full Character** (default) and **Gear Only** inside the export window.
- **Three AI-Friendly Formats:** **Structured Markdown** (default), **Compact Plain Text**, and **JSON**.
- **Comprehensive Character Context:**
  - Character summary, location/subzone, Hearthstone bind, XP/rested XP, gold, guild, and combat stats (with Forever secret-value guards).
  - Class Skill / Talent Tree distribution, chosen ranks, unspent points, and Forever Legacy Trees (`Progression`, `Adventure`, `Professions`) + Legacy Renown.
  - Equipped gear with item level, quality, stats, enchants, gems, Equip/Use effects, and deduplicated set bonuses.
  - Professions & skills, faction reputations, non-zero currencies, and active dungeon/raid lockouts.
  - Active Quest Log with objective progress, current zone storyline chapters, client-known available map quests, and complete sorted list of completed Quest IDs.
- **Native Forever UI & Settings:** Built-in **Options → AddOns → GearCopy** settings panel, `Esc` close, `Ctrl+C` copy confirmation, and gamepad focus/navigation hints.

## Usage

- **Left-click** the minimap button (or type `/gearcopy`) to open the export window with text pre-highlighted — press `Ctrl+C` and paste directly into your AI chat.
- **Right-click** the minimap button (or type `/gearcopy options`) to configure sections, default format, and scope.
- **Slash commands:**
  - `/gearcopy` — Open export window
  - `/gearcopy full` | `/gearcopy gear` — Open in Full Character or Gear Only mode
  - `/gearcopy markdown` | `/gearcopy compact` | `/gearcopy json` — Open in a specific format
  - `/gearcopy options` — Open Settings
  - `/gearcopy minimap` — Toggle minimap button visibility
  - `/gearcopy diag` — Print Forever client & collector diagnostics

## Installation

Extract the `GearCopy` folder into:
```text
<WoW Install>\_forever_\Interface\AddOns\GearCopy
```
Ensure `GearCopy.toc` sits directly inside `Interface\AddOns\GearCopy\GearCopy.toc`.
