# Current Work: Pixel Drag Racer Implementation

## Status
- **Completed**: Original Phases 0–5 (Core, Tracks, Cars, Story, LiveOps, Online PvP) + **ALL 11 Master Plan Phases (1–11)**!
- **Next Up**: Roblox Studio Playtesting & Release QA

## Master Plan Summary (Phases 1–11 Complete)
1. **Phase 1 — Profile & Data Architecture (Schema v4):** `SchemaV4.luau`, `ProfileMigration.luau`, in-place field repair, FNV-1a critical checksums.
2. **Phase 2 — DataStore Reliability:** Exponential backoff retries, Offline Safe-Mode + `DataStoreStatus` pill in `TopBarUI.luau`, `JobId` session lock + revision conflict auto-merge.
3. **Phase 3 — Anti-Cheat v2:** Dynamic `CarPhysics.SimulateIdealSplits` (30/60/100ft/Finish/MaxTrapMPH), run rejection (`$0`), 24h DataStore suspicion log, 20Hz PvP telemetry verification, Admin dry-run bypass.
4. **Phase 4 — PvP Matchmaking:** Provisional ELO (first 10 matches: `K=64`, `-10` loss cap, veteran guard), 15s `PvPRequestRematch`, live estimated wait & class-match HUD.
5. **Phase 5 — Economy Balancing:** `$0` loss payout, `$200` jump-start fine, weaker-rival farming taper, softer Quick Race curve, `$25,000` base cap before Gamepass/Boost multipliers.
6. **Phase 6 — Double-Elimination Tournaments & Replays:** Full 8-car Double-Elimination (Winners/Losers/Grand Finals + Bracket Reset), dynamic 1–8 seeding, Last-3 Finals 10Hz replays (`GetTournamentReplays`) + 2D Strip Replay playback.
7. **Phase 7 — Mobile, Portrait & Controller Polish:** `MIN_TOUCH_TARGET = 44`, Portrait layouts + `"ROTATE FOR WIDER VIEW"` RaceHUD hint, `UpdateSettings` + `TopBarUI` CFG Controls & Haptics modal, remappable KB/Gamepad bindings & haptic presets.
8. **Phase 8 — Story Branching, Collectibles & Skip/Replay:** 10 chapter choice points (Cash/Rep/Collectible/Risky +50% stakes), 12 hidden collectibles + Collection Log, `SeenCutscenes` SKIP, 25% replay cash with strict no-duplicate guard.
9. **Phase 9 — Dynamic Weather & 2D Visuals:** Optional weather presets (`Default`/`Clear`/`Rain` -15% grip/`Night`), server-authoritative weather validation, 80-segment pooled skid marks, rain spray/puddles/mist, RPM vibration, turbo spool glow/purge puff, temp-scaled smoke.
10. **Phase 10 — Performance & Dev Profiler:** `SchemaV4.PackForStorage`/`UnpackFromStorage` compact serialization, lean `ProfileService.GetSnapshot` on-demand telemetry, `DevProfilerUI.luau` strictly gated to `IsStudio()` / `IsAdmin == true`.
11. **Phase 11 — Community Ghosts, Live Spectate & PvP Tournament Lobby:** `GhostService.luau` (`PDR_Ghosts_v1`, validated `<4KB` 10Hz telemetry) + translucent ghost car + Ghosts tab, Live Spectate (20Hz fan-out + Spectate HUD), and 4P/8P Multiplayer PvP Tournament Lobby (`PvPTourneyAction`).

## Build & Verify
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\verify.ps1
```
