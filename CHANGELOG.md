# Changelog

## v2.0.0 (2026-12-21)

- Expanded GearCopy into a **Full Character Export** for WoW Forever (with a quick **Gear Only** toggle in the copy window and Settings).
- Added **Class Skill / Talent Tree** collector (`C_Traits` / `CamelotCombat` + `C_SpecializationInfo`, with Classic `TalentTab` fallback) including point split, chosen ranks, and unspent points.
- Added **WoW Forever Legacy Trees** (`Progression`, `Adventure`, `Professions`) and **Legacy Renown** export.
- Added **Quest Collector** covering the active quest log with objectives, current zone storyline chapter progress, client-known available map quests/tasks, and the full sorted list of completed Quest IDs.
- Added **Progression Context** covering location/map/hearthstone, XP/rested XP, gold, guild, professions & skills (`C_SkillInfo`), reputations (`C_Reputation`), non-zero currencies (`C_CurrencyInfo`), and active dungeon/raid lockouts.
- Updated Markdown, Compact, and JSON formatters, localization catalogs (`enUS` + draft `esES`), Settings checkboxes, controller navigation graph, and `/gearcopy diag`.

## v1.0.0 (2026-12-16)

- Initial WoW Forever (`Interface: 16001`) release.
- Draggable minimap button, Addon Compartment entry, and `/gearcopy` (`/gc`) slash commands.
- Equipped gear, tooltip parsing (enchants, gems, stats, effects, deduplicated set bonuses), and character combat stats with secret-value guards.
- Native Forever copy dialog with Structured Markdown, Compact Plain Text, and JSON formats, `Ctrl+C` confirmation, `Esc` close, built-in Settings integration, and gamepad navigation support.
