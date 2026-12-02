# 04 - Implementation Roadmap

## Phase Status Overview

```mermaid
gantt
    title Pixel Drag Racer Implementation Phases
    dateFormat  YYYY-MM-DD
    section Phase 0
    Core Infrastructure     :done, phase0, 2026-11-29, 1d
    section Phase 1
    6 Tracks + Burnout Box  :done, phase1, 2026-11-29, 1d
    section Phase 2
    24 Cars + Upgrades      :done, phase2, 2026-11-29, 1d
    section Phase 3
    30 Opponents + Tournament :done, phase3, 2026-11-29, 1d
    section Phase 4
    5-Chapter Story Mode    :done, phase4, 2026-11-29, 1d
    section Phase 5
    Real-Time PvP           :active, phase5, 2026-11-30, 2d
```

## Phase Completion

```mermaid
pie
    title Phase Completion Status
    "Complete" : 100
    "In Progress" : 0
    "Not Started" : 0
```

---

## Phase 5 — Real-Time Multiplayer PvP, Ghosts & Global Leaderboards

### Step 5.1 — Core PvP Infrastructure
- [x] `LeaderboardService.luau` — OrderedDataStore setup (incl. `PDR_PvpELO_v1`)
- [x] ELO rating system (`PvPData.luau` + `PvPService.luau`)
- [x] PvP Remote functions & events (11 remotes synced across `build_rbxlx.ps1` & `default.project.json`)
- [x] Quick Play matchmaking (expanding Rating & ELO windows + Solo/Studio Practice Rival fallback)
- [x] Friend List & Direct Challenges w/ escrowed cash wagers (`PvPUI.luau` + `PvPService.luau`)

### Step 5.2 — Race Sync & Ghosts
- [x] 20Hz client telemetry relay & 60fps smooth client interpolation
- [x] Server-synced Burnout/Christmas Tree & anti-cheat ET validation
- [ ] Ghost replay serialization
- [ ] Community ghost playback

### Step 5.3 — Lobby & Spectate
- [x] Server Lobby & Friend List UI (`PvPUI.luau`) + Global Incoming Challenge Banner
- [x] Leaderboard PvP ELO UI tab (`LiveOpsUI.luau`)
- [ ] PvP Tournament lobby server
- [ ] Spectate mode (join existing races)
- [ ] Ghosts UI tab

### Step 5.4 — Polish & Monetization
- [x] Bet amounts (escrowed cash wager presets `$0`–`$50,000`)
- [x] Anti-cheat telemetry clamping & ET/wall-clock validation
- [ ] PvP Crate reward pool
- [ ] Live multiplayer stress testing

---

## Phase 6 — Planned (Future)

### Social & LiveOps
- Friend Racing (Invite friends)
- Crew/Teams system
- Clan tournaments
- Global chat (filtered)

### Content Expansion
- More tracks and biomes
- Additional car classes (XX, XXX)
- New game modes (Time Attack, Drift)

### Quality of Life
- Photo mode
- Replay viewer
- Community car sharing