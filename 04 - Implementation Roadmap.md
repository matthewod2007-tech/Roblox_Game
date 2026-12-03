# 04 - Implementation Roadmap

## Master Plan Progress (Phases 1–11)

| Phase | Area | Status | Key Deliverables |
|-------|------|--------|------------------|
| **1** | Profile & Data Architecture (Schema v4) | ✅ Done | `SchemaV4.luau`, `ProfileMigration.luau` (v1→v4 + `DryRunValidate`), in-place field repair (no wipe-to-default), FNV-1a critical checksum |
| **2** | DataStore Reliability & Offline Safe-Mode | ✅ Done | Exponential backoff retries (fast shutdown vs 30s autosave), Offline Safe-Mode (`ReadOnlyOffline`) + `DataStoreStatus` HUD pill in `TopBarUI`, `JobId` session lock + revision conflict auto-merge |
| **3** | Anti-Cheat System v2 | ✅ Done | `CarPhysics.SimulateIdealSplits` (30/60/100ft/Finish/MaxTrapMPH), replaced hardcoded `BENCHMARK_ET`, run rejection (`$0`, excluded from leaderboards), persistent 24h DataStore suspicion log, 20Hz PvP telemetry curve check, Admin dry-run bypass |
| **4** | PvP Matchmaking Enhancements | ✅ Done | Provisional ELO (first 10 matches: `K=64`, `-10` loss cap, veteran guard), 15s one-tap Quick Rematch (`PvPRequestRematch`), live estimated wait time & class match info in `PvPUI` / Time Slip |
| **5** | Economy Balancing | ✅ Done | `$0` cash on losses (Solo & PvP), `$200` jump-start fine (clamped `>= $0`), diminishing returns on repeated weak-rival farming, softer Quick Race curve, `$25,000` base cap applied **before** Gamepass/Boost multipliers |
| **6** | Double-Elimination Tournaments & Replays | ✅ Done | Winners/Losers/Grand Finals (+ Bracket Reset), dynamic 1–8 seeding (`BestQuarterET`), last 3 Finals 10Hz replays (`GetTournamentReplays`) + 2D Strip Replay Viewer |
| **7** | UI/UX Mobile, Portrait & Controller Polish | ✅ Done | `MIN_TOUCH_TARGET=44`, Portrait Menus/Garage/Shop + `"ROTATE FOR WIDER VIEW"` RaceHUD pill, `UpdateSettings` + CFG Controls & Haptics modal, custom KB/Gamepad remapping, haptic presets |
| **8** | Story Branching, Collectibles & Skip/Replay | ✅ Done | 10 chapter choices (Cash/Rep/Collectible/Risky +50% Stakes), 12 secret feat & choice collectibles + Garage Collection Log, `SeenCutscenes` SKIP, 25% replay cash with strict no-duplicate guard |
| **9** | Dynamic Weather & 2D Physics Visuals | ✅ Done | Dynamic weather presets (`Default`/`Clear`/`Rain` -15% grip/`Night`, no double-penalty on Harbor Docks), 80-seg pooled skid marks, wet puddles/mist/spray, turbo spool glow & purge puff, temp-scaled smoke |
| **10** | Performance Optimizations & Dev Profiler | ✅ Done | `SchemaV4.PackForStorage`/`UnpackFromStorage` (float rounding, tuple replays, v1–v4 compat), lean `GetSnapshot` on-demand telemetry, `DevProfilerUI.luau` (Studio/Admin-only FPS/ms/heap/instances) |
| **11** | Ghost Replays, Live Spectate & PvP Tourneys | ✅ Done | `GhostService.luau` (`PDR_Ghosts_v1`, validated `<4KB` 10Hz ghosts), translucent Ghost car + RaceHub Ghosts tab, Live Spectate (`PvPGetActiveMatches`/`Join`/`Leave` + 20Hz fan-out + HUD), 4P/8P PvP Tournament Lobby (`PvPTourneyAction`) |

---

## Completed Foundation (Original Phases 0–5)
- [x] **Phase 0:** Core Infrastructure (`GameConfig`, `CarPhysics`, `PixelWorld2D`, `PixelCar2D`, `build_rbxlx.ps1`, `verify.ps1`)
- [x] **Phase 1:** 6 Biome Tracks + Burnout Box + Christmas Tree + Manual/Auto Shifting
- [x] **Phase 2:** 35 Cars + 43 Upgrades + Cosmetics + Gear Tuning + 2-Step Launch Control
- [x] **Phase 3:** 30 League Rivals + 8-Car Bracket Tournaments
- [x] **Phase 4:** 5-Chapter Story Mode (32 Events, 5 Specialty Challenge Rules, BO3 Bosses, Pink-Slip Cars) + LiveOps/Monetization
- [x] **Phase 5:** Real-Time Online PvP (Quick Play, Friend List, Direct Challenges, Escrowed Wagers, 20Hz Telemetry, OrderedDataStore ELO Leaderboard)

---

## Master Plan Phase 1–5 Checklist ✅ COMPLETE
- [x] **Phase 1:** `SchemaV4.luau`, `ProfileMigration.luau`, `GameConfig.PROFILE_SCHEMA_VERSION = 4`, safe field-level repair, FNV-1a checksum
- [x] **Phase 2:** `ProfileService.luau` backoff retries, Offline Safe-Mode, `JobId` session lock + conflict merge, parallel `SaveAll`, `DataStoreStatus` RemoteEvent + `TopBarUI` pill
- [x] **Phase 3:** `CarPhysics.SimulateIdealSplits`, `AntiCheatService.luau` v2 (persistent 24h DataStore log, Admin dry-run, PvP telemetry curve verification), `GameServer.luau` & `PvPService.luau` run rejection
- [x] **Phase 4:** `PvPData.luau` provisional ELO + `EstimateWaitSec`, `PvPService.luau` provisional guard + 15s `PvPRequestRematch`, `PvPUI.luau` & `PixelCarClient.luau` rematch/queue UI
- [x] **Phase 5:** `GameConfig.ECONOMY` (`JUMP_START_FINE = 200`, `MAX_BASE_RACE_REWARD = 25000`, `ComputeQuickRaceBaseReward`, `ComputeFarmScale`), `$0` loss payout & `-$200` fine in `GameServer.luau` & `PvPService.luau`, Time Slip display in `RaceHUD.luau`

- [x] **Phase 6:** `TournamentService.luau` full 8-car Double-Elimination (Winners/Losers/Grand Finals + Reset), dynamic 1–8 seeding, Last-3 Finals replays (`GetTournamentReplays`), `GarageUI.luau` 3-tab bracket modal + Saved Replays list, `PixelCarClient.luau` 10Hz sampler + 2D Strip Replay playback

- [x] **Phase 7:** `InputResponsive.luau` (`MIN_TOUCH_TARGET=44`, `ApplySettings`, `MatchesAction`, `TriggerHapticPreset`), `UpdateSettings` remote, `TopBarUI.luau` CFG Controls & Haptics modal, `RaceHUD.luau` portrait rotate hint + 44px touch buttons across `GarageUI`/`MainMenuUI`/`RaceHUD`

- [x] **Phase 8:** `StoryData.luau` (10 choices, 12 collectibles), `StoryService.luau` (`SubmitChoice`, collectible evaluator, `SeenCutscenes`, 25% replay payout), `DialogueUI.luau` (choice buttons + Seen SKIP), `GarageUI.luau` Collection Log, `SubmitStoryChoice` remote

- [x] **Phase 9:** `TracksData.luau` (`ResolveWithWeather`), server-authoritative weather in `GameServer.luau`, `PixelWorld2D.luau` (80-seg pooled skid marks, puddle reflections, rain mist/night overlay, rain spray, RPM vibration, BOV purge puff, temp-scaled smoke), `PixelCar2D.luau` turbo spool glow, `GarageUI.luau` Weather selector pill

- [x] **Phase 10:** `SchemaV4.luau` (`PackForStorage`/`UnpackFromStorage`), `ProfileService.luau` packed saves + lean `GetSnapshot`, `DevProfilerUI.luau` (strictly gated to `IsStudio` / `IsAdmin`)

- [x] **Phase 11:** `GhostService.luau` (`PDR_Ghosts_v1`, `<4KB` validated 10Hz telemetry), translucent ghost car in `PixelWorld2D.luau` + Ghosts tab in `GarageUI.luau`, Live Spectate (`PvPGetActiveMatches`/`PvPJoinSpectate`/`PvPLeaveSpectate` + 20Hz fan-out + Spectate overlay), 4P/8P PvP Tournament Lobby (`PvPTourneyAction` with AI backfill & escrowed prize pool) in `PvPService.luau` & `PvPUI.luau`

---

## 🎉 All 11 Master Plan Phases Complete!
Verified via `.\scripts\verify.ps1` with **0 errors and 0 warnings** (`126` Roblox instances, `55` scripts, `53` ModuleScripts, `51` synced Remotes). Ready for Roblox Studio playtesting & release!
