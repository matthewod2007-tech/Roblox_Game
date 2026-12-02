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
- [x] `LeaderboardService.luau` — OrderedDataStore setup
- [x] ELO rating system
- [ ] PvP Remote functions
- [ ] Quick Match matchmaking
- [ ] Direct Challenge w/ escrowed cash

### Step 5.2 — Race Sync & Ghosts
- [ ] 20Hz client telemetry relay
- [ ] Server-authoritative position validation
- [ ] Ghost replay serialization
- [ ] Community ghost playback

### Step 5.3 — Lobby & Spectate
- [ ] PvP Tournament lobby server
- [ ] Spectate mode (join existing races)
- [ ] Leaderboard UI tab
- [ ] Ghosts UI tab

### Step 5.4 — Polish & Monetization
- [ ] Bet amounts (wager system)
- [ ] PvP Crate reward pool
- [ ] Anti-cheat telemetry checks
- [ ] Phase 5 testing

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