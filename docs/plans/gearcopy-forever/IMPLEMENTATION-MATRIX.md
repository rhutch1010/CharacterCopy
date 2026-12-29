# GearCopy (WoW Forever) Implementation Matrix

- Requirements: [REQUIREMENTS.md](REQUIREMENTS.md)
- Integration owner: Antigravity
- Updated: 2026-12-21
- Evidence directory: `docs/plans/gearcopy-forever/`

## Implementation coverage

| Row | REQ IDs | Target(s) | Slice / observable result | Dependencies / order | Owner | Implementation files | Status | Validation IDs / remaining work |
|---|---|---|---|---|---|---|---|---|
| IMP-001 | REQ-001, REQ-008 | forever | S01: Addon TOC (`16001`, 11 files, `Version: 2.0.0`), localization catalogs (`enUS` 211 keys + `esES` 72 draft overrides), `Core.lua` namespace, `SavedVariables` v1→v2 schema migration, `ns.CollectExportData`, slash commands (`/gearcopy full|gear|markdown|compact|json|options|minimap|diag`) | none | Antigravity | `GearCopy.toc`, `Locales/Base.lua`, `Locales/esES.lua`, `Core.lua` | implemented | V-001 pass, V-002 pass; V-004 (in-game load/persistence) not run |
| IMP-002 | REQ-003, REQ-004 | forever | S02: Forever-safe gear/tooltip/set-bonus/character-stats collector with secret-value guards | IMP-001 | Antigravity | `GearCollector.lua` | implemented | V-001 pass, V-003 pass; V-004 (in-game tooltip & combat-lockdown check) not run |
| IMP-003 | REQ-002 | forever | S03: Draggable circular minimap button + Forever Addon Compartment global handlers | IMP-001 | Antigravity | `MinimapButton.lua` | implemented | V-001 pass; V-004 (minimap drag & compartment click) not run |
| IMP-004 | REQ-006, REQ-009 | forever | S04: Native Forever copy window (`GearCopyFrame`), scope switcher (`Full Character` / `Gear Only`), format switcher (`Markdown` / `Compact` / `JSON`), auto-select, `Ctrl+C` feedback, `Esc` close, controller focus/navigation & hints | IMP-001, IMP-002, IMP-006..IMP-008 | Antigravity | `CopyFrame.lua` | implemented | V-001 pass; V-004 (UI layout/copy) & V-005 (physical gamepad) not run |
| IMP-005 | REQ-007 | forever | S05: Built-in Settings category (`Settings.RegisterVerticalLayoutCategory`) with scope/format dropdowns, all section checkboxes, live callbacks, and combat-safe open helper | IMP-001, IMP-003, IMP-004 | Antigravity | `Options.lua` | implemented | V-001 pass; V-004 (Options discovery & persistence) not run |
| IMP-006 | REQ-010 | forever | S06: Class Skill / Talent Tree collector (`C_ClassTalents` / `C_SpecializationInfo.GetCombatConfigIDForSpecGroup` / `C_Traits` `CamelotCombat` + `GetGroupDisplayInfoByTreeID` + Classic `TalentTab` fallback) and Forever Legacy Trees (`1187`/`1188`/`1189`) & Renown (`2802`) | IMP-001 | Antigravity | `TalentCollector.lua` | implemented | V-001 pass, V-003 pass; V-004 (live Forever trait/Legacy traversal) not run |
| IMP-007 | REQ-011 | forever | S07: Quest collector — active quest log + objectives, zone storyline chapters (`C_QuestLog.GetZoneStoryInfo`), available map quests (`C_QuestLine.GetAvailableQuestLines`, `C_TaskQuest.GetQuestsOnMap`) with zone-change priming, and all completed quest IDs (`C_QuestLog.GetAllCompletedQuestIDs`) | IMP-001 | Antigravity | `QuestCollector.lua` | implemented | V-001 pass, V-003 pass; V-004 (live Forever quest/map query) not run |
| IMP-008 | REQ-004, REQ-012 | forever | S08: Progression context collector — location/map/hearthstone/XP/gold/guild, Professions & Skills (`C_SkillInfo`), Reputations (`C_Reputation`), Non-zero Currencies (`C_CurrencyInfo`), and Active Dungeon/Raid Lockouts (`GetNumSavedInstances`) | IMP-001 | Antigravity | `ProgressionCollector.lua` | implemented | V-001 pass, V-003 pass; V-004 (live Forever skills/reps/currencies) not run |
| IMP-009 | REQ-005 | forever | S09: Markdown, Compact, and JSON formatters updated for full character export (all sections + wrapped completed quest ID lists for responsive `EditBox` rendering) and Gear Only scope | IMP-002, IMP-006, IMP-007, IMP-008 | Antigravity | `Formatters.lua` | implemented | V-001 pass, V-003 pass; V-004 (in-game copy/output formatting) not run |

Statuses: `planned`, `in progress`, `implemented`, `verified`, `blocked`, `deferred`, `superseded`. `Implemented` does not mean acceptance passed; `verified` requires evidence for that row's criteria and selected targets.

## Validation evidence

| ID | REQ IDs / slice | Target and observed build | Mode | Exact addon revision / dirty-state reference | Procedure / fixture and expected result | Observed result / evidence path | Status |
|---|---|---|---|---|---|---|---|
| V-001 | REQ-001..REQ-012 / S01..S09 | forever (`1.60.1.71139` pinned, `16001`) | static | Working tree v2.0.0 (no git commit) | PowerShell static audit (`validate_v2.ps1`): TOC metadata (`Interface: 16001`), exact-case file resolution for all 11 entries, Lua 5.1 disallowed constructs (`//`, `goto`, `::label::`, `table.unpack`), `UIParent:SetScale` audit, global `AddonCompartmentFunc*` definitions, and exact character-by-character lexer delimiter/block balance (`()`, `{}`, `[]`, `function`/`if`/`do`/`repeat`/`end`/`until`). | 11/11 TOC files verified exact-case; 0 errors, 0 warnings; all 11 Lua files balanced (`parens=0 braces=0 brackets=0 blocks=0`). | pass |
| V-002 | REQ-008 / S01 | forever | static | Working tree v2.0.0 (no git commit) | Compare `Locales/Base.lua` (211 keys) and `Locales/esES.lua` (72 overrides) for unknown keys and `%` format placeholder parity; scan all consumer Lua files for undefined `L.*`, `labelKey`, `QUALITY_*`, and `REP_STANDING_*` references. | 0 unknown keys, 0 placeholder mismatches, 0 undefined locale references. (`esES` natural phrasing awaits native speaker review.) | pass |
| V-003 | REQ-003..REQ-005, REQ-010..REQ-012 | forever (`1.60.1.71139` pinned) | static | Working tree v2.0.0 (no git commit) | Source review of secret-value guards (`ns.IsReadableValue`/`ns.IsReadableTable`) on restricted APIs, verified Forever `C_Traits` / `C_SpecializationInfo` / `Constants.LegacyConsts` / `C_QuestLog` / `C_QuestLine` / `C_SkillInfo` / `C_Reputation` / `C_CurrencyInfo` schemas, nil/fallback guards, non-mutating reads, and JSON string/array escaping. | All APIs verified against pinned Forever `1.60.1.71139` catalog (`d9c22e32`); restricted reads guarded; safe fallbacks present. | pass |
| V-004 | REQ-001..REQ-012 | forever (runtime) | in-game | Working tree v2.0.0 (deployed via NTFS junction to `D:\World of Warcraft\_forever_\Interface\AddOns\GearCopy`) | Full Forever client restart (required for newly added TOC `.lua` files), then verify: `GetBuildInfo()` interface `16001`, minimap button & Addon Compartment clicks, Full Character vs Gear Only toggle, Class Talent Tree + Legacy Trees output, Active/Available/Completed quests output, Professions/Reputations/Currencies/Lockouts output, Markdown/Compact/JSON formats, `Ctrl+C` copy & `Esc` close, Settings menu discovery, combat-lockdown guard, and `/reload` + restart persistence. | Not run — manual in-game testing in user's WoW Forever client pending. | not run |
| V-005 | REQ-009 | forever (gamepad) | in-game | Working tree v2.0.0 (no git commit) | Exercise physical controller focus/navigation on `GearCopyFrame` (D-pad navigation across scope/format/preview/bottom buttons, preview scroll, Select activation, Back close, dynamic hints) and `/gearcopy` entry. | Not run — no physical gamepad connected in this environment. | not run |

## Blocked, deferred or replaced work

| REQ / row IDs | State | Cause or scope decision / source | Next action and owner | Effect on delivery |
|---|---|---|---|---|
| V-004 | pending | Live Forever client automation (Witchcraft MCP) not available in host environment; user chose manual in-game WoW Forever client testing (DEC-004). | User restarts WoW Forever once (to load new TOC files) and tests in-game; report `/gearcopy diag` or any Lua errors if encountered. | Static checks complete; runtime/visual acceptance remains explicitly not run. |
| V-005 | pending | Physical gamepad hardware not connected in this environment. | Test in WoW Forever with a physical controller and record results. | Controller navigation implemented; hardware acceptance remains not run. |

## Resume checkpoint

- Updated by / at: Antigravity, 2026-12-21
- Repository / branch: `e:\AntiGravity\GearCopy` (no git repository initialized; live NTFS junction at `D:\World of Warcraft\_forever_\Interface\AddOns\GearCopy`)
- Exact HEAD revision: no commit
- Working tree: v2.0.0 Full Character Export complete across 11 TOC Lua files + updated planning docs.
- Last completed slice: S01–S09 (`IMP-001`..`IMP-009`) implemented and statically validated (`V-001`..`V-003` pass).
- Last verified state: Static validation only (`V-001`, `V-002`, `V-003` pass); runtime/in-game checks (`V-004`, `V-005`) not run.
- Current slice and pending edits: None; ready for user's in-game WoW Forever client test.
- Next executable action: User exits and relaunches WoW Forever (required once so the 3 new `.lua` files in `GearCopy.toc` load), clicks the minimap button or runs `/gearcopy`, and optionally runs `/gearcopy diag` to confirm runtime talent/quest/progression detection.
- Decisions to retain: DEC-001 (implement directly), DEC-002 (Markdown default), DEC-003 (Character summary + Tooltip details on by default), DEC-004 (manual in-game Forever client testing), DEC-005 (v2.0.0 Full Character Export default with Gear Only toggle).
- Controller assessment: Focus ring, explicit navigation graph (including `scopeFull` & `scopeGear`), paired down/up gamepad handlers, `SmartNavigation_MarkFrameFocusable`/`Ignored`, and `/gearcopy` fallback implemented; hardware checks (`V-005`) not run.
- Options/localization: `Settings.RegisterVerticalLayoutCategory` updated with Scope dropdown + 7 new section toggles (`Options.lua`); `enUS` complete (211 keys), `esES` draft (72 keys, awaiting native speaker review).
- Read next: `REQUIREMENTS.md`, `GearCopy.toc`, `TalentCollector.lua`, `QuestCollector.lua`, `ProgressionCollector.lua`, `Formatters.lua`
- Drift since verification: none

## Coverage reconciliation

- Requirements missing matrix rows: none
- Implemented requirements awaiting acceptance: REQ-001..REQ-012 (awaiting in-game Forever verification `V-004` and hardware controller check `V-005`)
- Unresolved target-specific gaps: forever (`16001` live `GetBuildInfo()` confirmation, live `CamelotCombat` vs `TalentTab` & Legacy tree traversal, live `C_QuestLine.GetAvailableQuestLines` coverage, live `C_TooltipInfo.GetInventoryItem` parsing, combat secret-value runtime check, physical controller test)
- Remaining requested work: In-game WoW Forever verification by user after client restart.
