# Pixel Drag Racer — Full Game Roadmap & Implementation Plan

> [!IMPORTANT]
> ## Agent Auto-Execution & Logging Instructions
> **Whenever you (the AI agent) read this file:**
> 1. **Automatically Start Working:** Immediately locate the first unchecked (`- [ ]`) step in the **Master Task Checklist** below (respecting strict phase order: **Phase 0 → 1 → 2 → 3 → 4 → 5 → 6**) and begin implementing it without pausing to ask for permission, unless genuinely blocked by missing credentials, external sign-in, or an unresolvable ambiguity.
> 2. **Follow Confirmed Decisions:** Honor every rule in **Confirmed Architecture Decisions** below (existing GitHub repo `Roblox_Game`, auto-discovery `build_rbxlx.ps1` + `default.project.json`, **per-car** upgrade ownership, strict phase order).
> 3. **Verify Every Step:** After modifying any `.luau` file under `src/`, rebuild the Roblox place file with:
>    ```powershell
>    powershell -ExecutionPolicy Bypass -File C:\Users\matth\PixelDragRacer\build_rbxlx.ps1
>    ```
>    Run `scripts/verify.ps1` once created. Confirm XML validity and zero broken references before marking a step complete.
> 4. **Update Checkboxes & Log Every Step Here:** After completing each step (or pausing at a milestone):
>    - Mark the finished checklist item `- [x]` in this file.
>    - Append a timestamped entry to the **Execution Log** at the bottom of this file detailing: **Date/Time**, **Step ID**, **What Was Done**, **Files Changed**, and **Verification Result**.
>    - Also update `PROJECT_STATUS.md` after completing meaningful milestones or phases (per `AGENTS.md`).
> 5. **Version Control Discipline:** When Git CLI is available in the shell, commit logical milestones using Conventional Commits (`feat:`, `fix:`, `refactor:`, `chore:`) on feature/dev branches and never commit untracked build junk (`.rbxlx` stays ignored once `.gitignore` is in place, or follow repo policy).

---

## Confirmed Architecture Decisions

| # | Topic | Decision |
| :- | :--- | :--- |
| 1 | **Git / Version Control** | Repository is already initialized in `C:\Users\matth\PixelDragRacer` with remote `origin` → `https://github.com/matthewod2007-tech/Roblox_Game.git` (`main`). Add `.gitignore`, `.gitattributes`, verification script, and clean branching/tagging workflow. |
| 2 | **Build Pipeline** | Keep [build_rbxlx.ps1](build_rbxlx.ps1) as the primary `.rbxlx` packager (upgraded to auto-discover all folders/scripts/remotes under `src/`) **and** add `default.project.json` so Rojo live-sync can be used optionally. |
| 3 | **Parts Ownership Model** | **Per-Car Ownership** (classic *Pixel Car Racer* economy): each owned car in `profile.GarageSlots[carId]` maintains its own `OwnedUpgrades`, `Equipped`, `Cosmetics`, `Tuning`, and `BestET` records. |
| 4 | **Phase Execution Order** | Strict order: **Phase 0 (VC & Refactor) → Phase 1 (Tracks) → Phase 2 (Cars) → Phase 3 (Opponents & Tournaments) → Phase 4 (Story Mode) → Phase 5 (Multiplayer PvP & Leaderboards) → Phase 6 (Polish & Live-Ops)**. |

---

## Overview & Target Architecture

This plan transforms the current v1 vertical slice ([PixelDragRacer.rbxlx](PixelDragRacer.rbxlx)) into a complete, scalable Roblox drag-racing game featuring **proper version control**, **20+ cars**, **6 dynamic tracks**, **25+ opponents & tournaments**, a **5-chapter Story Mode**, and **real-time Multiplayer PvP**.

```mermaid
flowchart TD
    subgraph VC["Version Control & Build Pipeline"]
        GIT["Git + GitHub (Roblox_Game)"]
        ROJO["Auto-Discovery Build + Rojo Manifest"]
        CI["XML + Data Integrity Checks"]
    end

    subgraph DATA["ReplicatedStorage/Modules/Data"]
        CARS["CarsData (20+ Cars)"]
        UPG["UpgradesData (8 Categories)"]
        TRK["TracksData (6 Biomes)"]
        OPP["OpponentsData (25+ AI)"]
        STY["StoryData (5 Chapters)"]
    end

    subgraph SHARED["Shared Core Modules"]
        PHYS["CarPhysics (Track Mods + Burnout + Drivetrain)"]
        BUILD["CarBuilder (9 Body Styles + Liveries)"]
        TBUILD["TrackBuilder (Client Biome Renderer)"]
    end

    subgraph SERVER["ServerScriptService"]
        PROF["ProfileService (Schema v2 + Migration)"]
        ECON["ShopService (Per-Car Builds)"]
        STORYSRV["StoryService (Campaign Validator)"]
        PVP["PvPService (Matchmaking + Sync)"]
        LDB["LeaderboardService (OrderedDataStore)"]
    end

    subgraph CLIENT["StarterPlayerScripts"]
        CTRL["PixelCarClient (State Machine)"]
        HUD["RaceHUD + DialogueUI"]
        GAR["GarageUI (Story / Race / PvP / Shop / Ranks)"]
        SFX["SoundController (Engine Voices + Ambience)"]
    end

    DATA --> SHARED
    SHARED --> SERVER
    SHARED --> CLIENT
    PVP <--> CTRL
    PROF --> ECON
    PROF --> STORYSRV
    PVP --> LDB
```

---

## Master Task Checklist

### Phase 0 — Version Control & Modular Engineering Foundation
- [x] **0.1** Add `.gitignore` (ignoring `*.rbxl`, `*.rbxlx`, `*.rbxl.lock`, Studio autosaves, OS temp files) and `.gitattributes` (enforcing LF on `.luau`/`.json`/`.md`, CRLF on `.ps1`) + `CHANGELOG.md`.
- [x] **0.2** Add `default.project.json` for optional Rojo live-sync mirroring the exact Roblox hierarchy (`ReplicatedStorage`, `ServerScriptService`, `StarterPlayer`).
- [x] **0.3** Upgrade [build_rbxlx.ps1](build_rbxlx.ps1) to recursively auto-discover nested `Folder`s and `.luau` scripts (`ModuleScript`, `Script`, `LocalScript`) under `src/` and support both `RemoteFunction` and `RemoteEvent` definitions cleanly.
- [x] **0.4** Create `scripts/verify.ps1` to run the build, validate XML well-formedness, check for duplicate config IDs, and verify cross-references (opponents → valid cars, story events → valid tracks/opponents).
- [x] **0.5** Split [GameConfig.luau](src/ReplicatedStorage/Modules/GameConfig.luau) into `src/ReplicatedStorage/Modules/Data/` (`CarsData`, `UpgradesData`, `CosmeticsData`, `TracksData`, `OpponentsData`, `StoryData`, `AudioData`), keeping `GameConfig.luau` as a backwards-compatible facade.
- [x] **0.6** Refactor server persistence into `ProfileService.luau` (Schema v2 with **per-car** `GarageSlots[carId]` containing `OwnedUpgrades`, `Equipped`, `Cosmetics`, `Tuning`, `BestQuarterET`, `BestEighthET`, plus `Story` and `PvP` sub-tables) with lossless v1→v2 migration and `DataStoreService:UpdateAsync` saving.
- [x] **0.7** Update [GameServer.luau](src/ServerScriptService/GameServer.luau) (and extract `ShopService.luau`), [CarPhysics.luau](src/ReplicatedStorage/Modules/CarPhysics.luau), [PixelCarClient.luau](src/StarterPlayer/StarterPlayerScripts/PixelCarClient.luau), and [GarageUI.luau](src/StarterPlayer/StarterPlayerScripts/GarageUI.luau) to read/write per-car builds cleanly. Rebuild & verify v1 parity.

### Phase 1 — Dynamic Multi-Track System (6 Tracks + Weather & Physics)
- [x] **1.1** Populate `TracksData.luau` with 6 distinct tracks (`alpine_highway`, `harbor_docks`, `tokyo_express`, `coastal_bridge`, `pro_dragway`, `salt_flats`), including distances (`1/8`, `1/4`, `1/2`, `1 Mile`), lighting/atmosphere presets, weather types, and physics modifiers (`GripMult`, `AirDensity`, `AeroMult`).
- [x] **1.2** Create `src/ReplicatedStorage/Modules/TrackBuilder.luau` to procedurally build each track's asphalt/lanes, guardrails, biome landmarks, parallax backdrops, finish gantries (up to `5280` studs for 1 Mile), garage bay, lighting, and weather particles (`Snow`, `Rain`, `Dust`, `Clear`) on the client.
- [x] **1.3** Remove server-global static scenery from [GameServer.luau](src/ServerScriptService/GameServer.luau) (keeping only the player holding pad and Studio preview folder in `build_rbxlx.ps1` which clients hide/replace via `TrackBuilder`).
- [x] **1.4** Add **Pre-Stage Burnout Box** mechanic (tire temperature gauge `0–100%`, optimal `85–100%` launch grip bonus, burnout tire smoke & audio) and wire track physics modifiers into [CarPhysics.luau](src/ReplicatedStorage/Modules/CarPhysics.luau) (including server `EstimateMinValidET` validation).
- [x] **1.5** Add Track & Distance selector (`1/8`, `1/4`, `1/2`, `1 Mile` filtered per track) in [GarageUI.luau](src/StarterPlayer/StarterPlayerScripts/GarageUI.luau) and wire track loading into [PixelCarClient.luau](src/StarterPlayer/StarterPlayerScripts/PixelCarClient.luau). Rebuild & verify all 6 tracks.

### Phase 2 — Massive Car, Upgrade & Customization Expansion (20+ Cars)
- [x] **2.1** Expand `BODY_PRESETS` in [CarBuilder.luau](src/ReplicatedStorage/Modules/CarBuilder.luau) from 4 → 9 body styles (`Hatch`, `Coupe`, `Muscle`, `Supercar`, `Wagon`, `Truck`, `Roadster`, `JDM_Widebody`, `ProMod`) with style-specific details (pickup bed, open cockpit, widebody flares, dragster chassis/chute).
- [x] **2.2** Populate `CarsData.luau` with 20+ balanced cars across classes `D`, `C`, `B`, `A`, `S`, `R1`, `R2`, `X` (including `Drivetrain`: `FWD`, `RWD`, `AWD` and engine sound profile).
- [x] **2.3** Add `Drivetrain` launch/grip physics & **2-Step Launch Control RPM** (unlocked at ECU Stage 2+) to [CarPhysics.luau](src/ReplicatedStorage/Modules/CarPhysics.luau) and the Gear Tuner UI.
- [x] **2.4** Expand `UpgradesData.luau` from 6 → 8 categories by adding **Suspension** (improves launch weight transfer & unlocks wider stance range) and **Exhaust** (HP + audio pitch/flame size), plus higher-tier parts for `R1`/`R2`/`X` builds.
- [x] **2.5** Expand `CosmeticsData.luau` & [CarBuilder.luau](src/ReplicatedStorage/Modules/CarBuilder.luau) with **Liveries/Stripes**, **Underglow Neon** (RGB toggle), **Tire Lettering**, and **Garage Carousel** (view/switch/sell owned cars with per-car stats & best ETs). Rebuild & verify.

### Phase 3 — Expanded Opponents, Rival Crews & Bracket Tournaments
- [x] **3.1** Populate `OpponentsData.luau` with 25+ named opponents across 6 Racing Leagues (`Street Amateur`, `Midnight Tuners`, `Muscle Heavyweights`, `Pro Street`, `Outlaw Radial`, `Apex Unlimited`) with distinct car builds, cosmetics, and AI driving profiles (`LaunchSkill`, `ShiftConsistency`, `NosTiming`, `ReactionRange`).
- [x] **3.2** Upgrade AI race simulation in [CarPhysics.luau](src/ReplicatedStorage/Modules/CarPhysics.luau) to use realistic AI driving profiles (varying reaction times, launch torque vs. top-end pull, NOS surge) and add **Class-Matched Quick Race** generator (`±30` rating).
- [x] **3.3** Implement **8-Car Bracket Tournaments** (server-validated 3-round knockout ladder: Quarterfinals → Semifinals → Finals, entry fee, prize pool + bonus reward crates) and Bracket Modal UI in [GarageUI.luau](src/StarterPlayer/StarterPlayerScripts/GarageUI.luau). Rebuild & verify.

### Phase 4 — Story Mode ("Street to Apex" Campaign)
- [x] **4.1** Populate `StoryData.luau` with 5 chapters (~32 events total):
  - **Ch 1: Cold Start** (`Alpine Frost Highway` — Boss: *Frostbite Crew*)
  - **Ch 2: Harbor Heat** (`Midnight Rain Docks` — Boss: *Dockside Syndicate*)
  - **Ch 3: Neon Midnight** (`Neon Bay Expressway` — Boss: *Wangan Phantoms*)
  - **Ch 4: Coastline Thunder** (`Sunset Pacific Bridge` — Boss: *Iron Horse V8 Club*)
  - **Ch 5: The Apex Crown** (`Apex Pro Dragway` & `Mirage Salt Flats` — Boss: *Sovereign Apex*)
  - Include Crew Showdowns, Specialty Challenges (*Reaction Trial*, *Dial-In Bracket*, *Wet Launch*, *Top-Speed Trap*, *Sleeper Spec*), Best-of-3 Chapter Bosses, Track Unlocks, and optional **Pink-Slip Boss Car** rematches.
- [x] **4.2** Create `src/ServerScriptService/StoryService.luau` to validate chapter/event prerequisites, specialty challenge rules, Best-of-3 series state, Reputation gain, Track unlocks, and one-time Boss Car grants.
- [x] **4.3** Create `src/StarterPlayer/StarterPlayerScripts/DialogueUI.luau` for skippable pixel-styled pre-race & post-race character dialogue banners (*Wrench*, *Mina*, rival crew bosses).
- [x] **4.4** Add the **STORY** Chapter Map tab in [GarageUI.luau](src/StarterPlayer/StarterPlayerScripts/GarageUI.luau) and wire Story Race execution (including specialty win-condition HUD indicators) into [PixelCarClient.luau](src/StarterPlayer/StarterPlayerScripts/PixelCarClient.luau) & [RaceHUD.luau](src/StarterPlayer/StarterPlayerScripts/RaceHUD.luau). Rebuild & verify.

### Phase 5 — Real-Time Multiplayer PvP, Ghosts & Global Leaderboards
- [ ] **5.1** Add PvP & Leaderboard `RemoteEvent`s / `RemoteFunction`s to `build_rbxlx.ps1` and `default.project.json`.
- [ ] **5.2** Create `src/ServerScriptService/PvPService.luau`:
  - In-server **Class-Matched Quick Match** queue and **Direct Challenge** invites with server-escrowed Cash Wagers (disconnect mid-race forfeits wager).
  - Synchronized Christmas tree start using `Workspace:GetServerTimeNow()`.
  - 20Hz telemetry relay (`DistFt`, `SpeedFtSec`, `RPM`, `Gear`, `NosActive`, `Wheelspin`) between matched players.
  - Server-authoritative finish validation (physics bounds + split checkpoints `60ft/330ft/660ft/1320ft` + wall-clock sanity check) and ELO rating update.
- [ ] **5.3** Implement **Client PvP Race Mode** in [PixelCarClient.luau](src/StarterPlayer/StarterPlayerScripts/PixelCarClient.luau) & [RaceHUD.luau](src/StarterPlayer/StarterPlayerScripts/RaceHUD.luau): spawn opponent's real 3D `CarRig`, smoothly interpolate incoming 20Hz telemetry at 60 FPS, display live split delta & opponent nametag, and show PvP Time Slip + ELO change.
- [ ] **5.4** Add **Server Tournament Lobbies & Spectate Mode** (4-car / 8-car live PvP brackets where eliminated players spectate active heats on the 2.5D camera).
- [ ] **5.5** Create `src/ServerScriptService/LeaderboardService.luau` (`OrderedDataStore` for Global Fastest `1/4 Mile ET` overall & per-class, `1 Mile Trap MPH`, `PvP ELO`, `Career Wins`) + **Async Community Ghost Replays** (compact split splines saved for record runs so players always have real human ghosts to race).
- [ ] **5.6** Add **MULTIPLAYER (PvP)** lobby tab and **RANKINGS** leaderboard tab to [GarageUI.luau](src/StarterPlayer/StarterPlayerScripts/GarageUI.luau). Rebuild & test via Studio 2-player Local Server.

### Phase 6 — Polish, Audio Depth, Live-Ops & Balance Verification
- [ ] **6.1** Expand [SoundController.luau](src/StarterPlayer/StarterPlayerScripts/SoundController.luau) with distinct engine voices (Rotary, Boxer, Muscle V8, Supercar V10, Pro-Mod Blower), track ambient audio beds (wind, rain, city hum, crowd cheer), and burnout tire howl.
- [ ] **6.2** Add **Daily Contracts & Login Streaks** (3 rotating daily missions for cash & bonus parts/cosmetics).
- [ ] **6.3** Polish **Mobile & Gamepad Controls** (`RT` Gas, `RB`/`LB` Shift, `B` NOS, responsive touch layout scaling) and optimize `TrackBuilder` part reuse/pooling.
- [ ] **6.4** Write & run an automated balance verification script (`scripts/balance_sim.py` or `.ps1`) simulating all 20+ cars (stock & maxed) across tracks to verify class ratings, progression curve, and Story Boss pacing. Final release tag `v1.0.0`.

---

## Detailed Design Reference

### Track Roster (Phase 1)
| Track ID | Name | Visual Theme & Lighting | Physics Modifiers | Distances | Unlock |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `alpine_highway` | **Alpine Frost Highway** | Bright snowy 4-lane highway, pines, snowdrifts, drifting snow | Grip `0.94x`, Air `1.04x` | 1/8, 1/4 | Starter |
| `harbor_docks` | **Midnight Rain Docks** | Wet asphalt, cranes, sodium floodlights, rain | Grip `0.85x`, Air `1.00x` | 1/8, 1/4 | Ch. 1 |
| `tokyo_express` | **Neon Bay Expressway** | Night elevated highway, neon billboards, skyline | Grip `1.00x`, Air `1.00x` | 1/8, 1/4, 1/2 | Ch. 2 |
| `coastal_bridge` | **Sunset Pacific Bridge** | Golden-hour suspension bridge, ocean vista | Grip `1.02x`, Air `0.99x` | 1/4, 1/2 | Ch. 3 |
| `pro_dragway` | **Apex Pro Dragway** | Prepped VHT strip, grandstands, Jumbotron, stadium lights | Grip `1.15x`, Air `1.00x` | 1/8, 1/4 | Ch. 4 |
| `salt_flats` | **Mirage Salt Flats** | White desert horizon, haze, mile markers | Grip `0.90x`, Air `0.96x` | 1/2, 1 Mile | Ch. 5 |

### Car Roster Overview (Phase 2)
| Class | Cars (20+ Total) | Drivetrain / Trait |
| :--- | :--- | :--- |
| **D** | Civic Hatch '92, Miata Roadster '91, Kei Mini-Truck '89 | FWD / RWD lightweight starters |
| **C** | Civic Type-R '99, 240SX Fastback '94, Golf GTI Mk4 | Balanced revvers & sleepers |
| **B** | Skyline GT-95, RX-7 Rotary '95, WRX Rally Wagon '04 | AWD launch & high-rev rotary |
| **A** | Charger R/T '70, Supra MK4 '97, Mustang Cobra '03, Syclone Drag Truck | Muscle torque & twin-turbo icons |
| **S** | Apex V10 GT, R35 Godzilla, Viper ACR, 911 Turbo S | Modern supercar grip & aero |
| **R1 / R2** | Huracán Twin-Turbo, Venom Hypercar, Carbon Track Prototype | 1,200–2,500 HP monster builds |
| **X** | Pro-Mod Rail Dragster + 5 Chapter Boss Pink-Slip Specials | Sub-5.8s 1/4 mile endgame legends |

### Story Mode Flow (Phase 4)
```mermaid
flowchart LR
    CH1["Ch 1: Cold Start\n(Alpine Highway)\nBoss: Frostbite Crew"] --> CH2["Ch 2: Harbor Heat\n(Rain Docks)\nBoss: Dockside Syndicate"]
    CH2 --> CH3["Ch 3: Neon Midnight\n(Tokyo Expressway)\nBoss: Wangan Phantoms"]
    CH3 --> CH4["Ch 4: Coastline Thunder\n(Sunset Bridge)\nBoss: Iron Horse V8 Club"]
    CH4 --> CH5["Ch 5: The Apex Crown\n(Pro Dragway & Salt Flats)\nBoss: Sovereign Apex"]
```

### Multiplayer PvP Sync Flow (Phase 5)
```mermaid
sequenceDiagram
    participant P1 as Player 1 Client
    participant SRV as PvPService (Server)
    participant P2 as Player 2 Client

    P1->>SRV: JoinQueue / ChallengePlayer (Class, Track, Wager)
    P2->>SRV: AcceptChallenge / Matched
    SRV->>P1: MatchFound (OpponentVisuals, Track, Distance)
    SRV->>P2: MatchFound (OpponentVisuals, Track, Distance)
    P1->>SRV: ReadyToStage
    P2->>SRV: ReadyToStage
    SRV->>P1: StartTree (Synced Workspace:GetServerTimeNow() + 3.5s)
    SRV->>P2: StartTree (Synced Workspace:GetServerTimeNow() + 3.5s)
    loop Every 50ms (20Hz) during Race
        P1-->>SRV: Telemetry (DistFt, Speed, RPM, Gear, Nos, Wheelspin)
        SRV-->>P2: Relay Opponent Telemetry (60 FPS interpolation)
        P2-->>SRV: Telemetry
        SRV-->>P1: Relay Opponent Telemetry
    end
    P1->>SRV: FinishReport (ET, RT, TrapMPH, Splits)
    P2->>SRV: FinishReport (ET, RT, TrapMPH, Splits)
    SRV->>SRV: Validate physics bounds & declare Winner
    SRV->>P1: MatchResult (Time Slip, ELO Delta, Wager Payout)
    SRV->>P2: MatchResult (Time Slip, ELO Delta, Wager Payout)
```

---

## Execution Log

> **Agent Rule:** Append a new row to this table after every completed step. Never delete prior log entries.

| Timestamp (Local) | Step | Action Summary | Files Changed | Verification |
| :--- | :--- | :--- | :--- | :--- |
| 2026-11-30 01:57 | Init | Created `IMPLEMENTATION_PLAN.md` in repo root with locked decisions (existing GitHub repo `Roblox_Game`, auto-discovery `build_rbxlx.ps1` + Rojo manifest, per-car part ownership, strict Phase 0→6 order), granular checklists, and auto-start/step-logging directive. | `IMPLEMENTATION_PLAN.md` | Verified `.git/config` remote (`Roblox_Game.git`). Ready for Step **0.1**. |
| 2026-11-30 13:40 | 0.1 | Added `.gitignore`, `.gitattributes`, and `CHANGELOG.md` for clean version control and line-ending hygiene. | `.gitignore`, `.gitattributes`, `CHANGELOG.md` | Files created and formatted cleanly. |
| 2026-11-30 13:41 | 0.2 | Created `default.project.json` mirroring `ReplicatedStorage`, `ServerScriptService`, and `StarterPlayer`, plus Rojo/build-compatible `Bootstrap.server.luau` and `Bootstrap.client.luau` entry points. | `default.project.json`, `src/ServerScriptService/Bootstrap.server.luau`, `src/StarterPlayer/StarterPlayerScripts/Bootstrap.client.luau` | Valid JSON; `GameServer.luau` & `PixelCarClient.luau` updated to return cleanly as ModuleScripts. |
| 2026-11-30 13:42 | 0.3 | Upgraded `build_rbxlx.ps1` with recursive folder/script auto-discovery (`*.server.luau`, `*.client.luau`, `*.luau`, `init.*.luau`) and typed `RemoteFunction`/`RemoteEvent` definitions. | `build_rbxlx.ps1` | Built `.rbxlx` cleanly with XML validation (193 instances, 10 scripts). |
| 2026-11-30 13:43 | 0.4 | Created `scripts/verify.ps1` to run the build, validate XML referents & `ModuleScript` returns, check Rojo `Remotes` parity, audit `Remotes:WaitForChild` calls, and validate config ID uniqueness & cross-references. | `scripts/verify.ps1` | `verify.ps1` passed with 0 errors and 0 warnings. |
| 2026-11-30 13:44 | 0.5 | Split `GameConfig.luau` into 7 modular files under `src/ReplicatedStorage/Modules/Data/` (`CarsData`, `UpgradesData`, `CosmeticsData`, `TracksData`, `OpponentsData`, `StoryData`, `AudioData`), keeping `GameConfig.luau` as a backwards-compatible facade with Schema v2 `GarageSlot` helpers. | `src/ReplicatedStorage/Modules/Data/*.luau`, `src/ReplicatedStorage/Modules/GameConfig.luau` | `verify.ps1` passed (17 scripts, 1 subfolder, 4 cars, 26 upgrades, 1 track, 4 opponents). |
| 2026-11-30 13:45 | 0.6 | Created `ProfileService.luau` implementing Schema v2 persistence with per-car `GarageSlots[carId]`, `Story` & `PvP` sub-tables, lossless v1→v2 migration, atomic `DataStoreService:UpdateAsync` saving, background dirty autosave, and `leaderstats` sync. | `src/ServerScriptService/ProfileService.luau` | Built & validated via `verify.ps1`. |
| 2026-11-30 13:48 | 0.7 | Extracted `ShopService.luau` and updated `GameServer.luau`, `CarPhysics.luau`, `PixelCarClient.luau`, and `GarageUI.luau` to read/write per-car `GarageSlots` cleanly (with per-car parts, cosmetics, tuning, built stats, and per-car best ETs). Audited zero leftover flat v1 profile reads. | `src/ServerScriptService/ShopService.luau`, `src/ServerScriptService/GameServer.luau`, `src/ReplicatedStorage/Modules/CarPhysics.luau`, `src/StarterPlayer/StarterPlayerScripts/PixelCarClient.luau`, `src/StarterPlayer/StarterPlayerScripts/GarageUI.luau` | `verify.ps1` passed (203 instances, 19 scripts, 1 subfolder, 0 errors, 0 warnings). Phase 0 complete! |
| 2026-11-30 13:54 | 1.1 | Populated `TracksData.luau` with 6 distinct tracks (`alpine_highway`, `harbor_docks`, `tokyo_express`, `coastal_bridge`, `pro_dragway`, `salt_flats`), 4 distances (`1/8` to `1 Mile`), lighting/atmosphere presets, weather types, and physics modifiers (`GripMult`, `AirDensity`, `AeroMult`). | `src/ReplicatedStorage/Modules/Data/TracksData.luau`, `src/ReplicatedStorage/Modules/GameConfig.luau` | Verified track IDs and helper lookups. |
| 2026-11-30 13:56 | 1.2 | Created client-side procedural `TrackBuilder.luau` rendering all 6 biomes with safely tiled spans up to 5,280+ studs, Burnout Box pad, finish gantries, garage bay, dynamic Lighting/Atmosphere/Bloom/ColorCorrection, and Snow/Rain/Dust/Clear weather emitters. | `src/ReplicatedStorage/Modules/TrackBuilder.luau` | Verified XML packaging & module return. |
| 2026-11-30 13:57 | 1.3 | Removed 238 lines of server-global static scenery from `GameServer.luau` (keeping only `PlayerHoldingPad` and static Studio preview folder in `build_rbxlx.ps1` replaced by client `TrackBuilder`). | `src/ServerScriptService/GameServer.luau` | Verified clean server bootstrap. |
| 2026-11-30 13:58 | 1.4 | Added Pre-Stage Burnout Box mechanic (tire temp `0–100%`, optimal `85–100%` `+14%` launch grip bonus, burnout tire smoke & audio howl) and wired `TrackModifiers` (`GripMult`, `AirDensity`, `AeroMult`) into `CarPhysics.luau`, `GameServer.luau`, `SoundController.luau`, and `RaceHUD.luau`. | `src/ReplicatedStorage/Modules/CarPhysics.luau`, `src/ServerScriptService/GameServer.luau`, `src/StarterPlayer/StarterPlayerScripts/SoundController.luau`, `src/StarterPlayer/StarterPlayerScripts/RaceHUD.luau` | Verified anti-cheat `EstimateMinValidET` and multi-distance AI curves. |
| 2026-11-30 14:00 | 1.5 | Added live 6-track Biome selector & per-track Distance selector (`1/8`, `1/4`, `1/2`, `1 Mile`) in `GarageUI.luau` and wired `TrackBuilder` + `BURNOUT` → `STAGING` → `RACING` flow in `PixelCarClient.luau`. | `src/StarterPlayer/StarterPlayerScripts/GarageUI.luau`, `src/StarterPlayer/StarterPlayerScripts/PixelCarClient.luau` | `verify.ps1` passed (204 instances, 20 scripts, 6 tracks, 0 errors, 0 warnings). Phase 1 complete! |
| 2026-11-30 14:02 | 2.1 | Expanded `CarBuilder.luau` from 4 → 9 body styles (`Hatch`, `Coupe`, `Muscle`, `Supercar`, `Wagon`, `Truck`, `Roadster`, `JDM_Widebody`, `ProMod`) with pickup bed, open-top roadster cockpit, wagon roof rails, widebody flares/diffuser, Pro-Mod nose/zoomies/chutes, liveries, neon underglow, tire lettering, and exhaust flame scaling. | `src/ReplicatedStorage/Modules/CarBuilder.luau` | Verified all 9 body style presets cleanly. |
| 2026-11-30 14:03 | 2.2 | Populated `CarsData.luau` with 24 balanced cars spanning classes `D` → `X`, all 9 body styles, `FWD`/`RWD`/`AWD` drivetrains, and 7 engine `SoundProfile` voices (`I4`, `I6`, `Boxer`, `Rotary`, `V8`, `V10`, `ProMod`). | `src/ReplicatedStorage/Modules/Data/CarsData.luau`, `src/StarterPlayer/StarterPlayerScripts/SoundController.luau` | Audited all 9 styles and 7 sound profiles match 100%. |
| 2026-11-30 14:04 | 2.3 | Implemented `Drivetrain` launch/grip/top-end physics (`FWD`/`RWD`/`AWD`) and **2-Step Launch Control RPM** (unlocked at ECU Stage 2+ with antilag turbo spool & launch boost) in `CarPhysics.luau`, `ProfileService.luau`, `ShopService.luau`, `PixelCarClient.luau`, and Gear Tuner UI. | `src/ReplicatedStorage/Modules/CarPhysics.luau`, `src/ServerScriptService/ProfileService.luau`, `src/ServerScriptService/ShopService.luau`, `src/StarterPlayer/StarterPlayerScripts/PixelCarClient.luau`, `src/StarterPlayer/StarterPlayerScripts/GarageUI.luau` | Verified 2-Step clamping, launch boost, and ECU gating. |
| 2026-11-30 14:05 | 2.4 | Expanded `UpgradesData.luau` from 6 → 8 categories (43 parts total) adding **Suspension** (launch weight transfer + wider stance bounds) and **Exhaust** (HP + pitch mod + flame size), plus `R1`/`R2`/`X` high-tier upgrades across all categories. | `src/ReplicatedStorage/Modules/Data/UpgradesData.luau`, `src/ReplicatedStorage/Modules/GameConfig.luau`, `src/StarterPlayer/StarterPlayerScripts/GarageUI.luau` | Verified 43 unique upgrade IDs and dynamic stance bounds. |
| 2026-11-30 14:08 | 2.5 | Expanded `CosmeticsData.luau` (6 liveries, 6 RGB underglow colors + toggle, 4 tire lettering styles), added `SellCar` `RemoteFunction` (60% car + 50% parts refund with last-car guard), added **My Garage Carousel** & Class filter bar (`ALL`–`X`) in `GarageUI.luau`, and audited `TrackBuilder.makeTiledSpan` & `GameServer` 1/2 & 1 Mile record tracking. | `src/ReplicatedStorage/Modules/Data/CosmeticsData.luau`, `src/ReplicatedStorage/Modules/TrackBuilder.luau`, `src/ServerScriptService/ShopService.luau`, `src/ServerScriptService/GameServer.luau`, `src/StarterPlayer/StarterPlayerScripts/GarageUI.luau`, `src/StarterPlayer/StarterPlayerScripts/PixelCarClient.luau`, `build_rbxlx.ps1`, `default.project.json` | `verify.ps1` passed (205 instances, 20 scripts, 9 remotes, 24 cars, 43 upgrades, 6 tracks, 0 errors, 0 warnings). Phase 2 complete! |
| 2026-11-30 14:24 | 3.1 | Populated `OpponentsData.luau` with 30 named opponents across 6 Racing Leagues (`Street Amateur`, `Midnight Tuners`, `Muscle Heavyweights`, `Pro Street`, `Outlaw Radial`, `Apex Unlimited`), full Phase 2 cosmetics, `AIProfile` driving traits, and 6 8-Car Bracket Tournament tiers with Bonus Reward Crates. | `src/ReplicatedStorage/Modules/Data/OpponentsData.luau`, `src/ReplicatedStorage/Modules/GameConfig.luau` | Verified 30 opponents, 6 liveries, 4 tire letterings, and 6 tournament tracks. |
| 2026-11-30 14:25 | 3.2 | Upgraded AI simulation in `CarPhysics.luau` with `CreateAIRacePlan` & `EvaluateAIAtTime` (sampled `ReactionRange`, launch vs. top-end curve exponent, shift consistency ripple, visible mid-run NOS surge) and added `GenerateQuickRaceOpponent` (`±30` rating class-matched rival generator). | `src/ReplicatedStorage/Modules/CarPhysics.luau` | Verified deterministic AI finish ET matching and Quick Race class balancing. |
| 2026-11-30 14:30 | 3.3 | Created server-authoritative `TournamentService.luau` (8-car 3-round QF→SF→Finals knockout bracket, entry fee, AI-vs-AI heat simulation, prize pool + jackpot reward crates), added `StartTournament`/`GetTournamentState`/`AbandonTournament` remotes, upgraded `GarageUI.luau` with `LEAGUES`/`QUICK RACE`/`TOURNAMENTS` tabs + full **8-Car Bracket Modal**, and wired AI cosmetics, NOS flame bursts, Quick Race, & Tournament flow in `PixelCarClient.luau`, `RaceHUD.luau`, and `GameServer.luau`. | `src/ServerScriptService/TournamentService.luau`, `src/ServerScriptService/GameServer.luau`, `src/StarterPlayer/StarterPlayerScripts/GarageUI.luau`, `src/StarterPlayer/StarterPlayerScripts/PixelCarClient.luau`, `src/StarterPlayer/StarterPlayerScripts/RaceHUD.luau`, `build_rbxlx.ps1`, `default.project.json` | `verify.ps1` passed (209 instances, 21 scripts, 12 remotes, 24 cars, 43 upgrades, 6 tracks, 30 opponents, 6 tournaments, 0 errors, 0 warnings). Phase 3 complete! |
| 2026-11-30 14:43 | 4.1 | Added 5 exclusive Pink-Slip Boss Trophy cars (`boss_frostbite_wrx`, `boss_dockside_s15`, `boss_wangan_gtr`, `boss_ironhorse_hemi`, `boss_sovereign_x`) to `CarsData.luau` (29 cars total) and populated `StoryData.luau` with 5 chapters / 32 events ("Street to Apex" campaign), 7 speakers, 5 specialty challenge types, Best-of-3 Bosses, Track unlocks, and Pink-Slip rematches. | `src/ReplicatedStorage/Modules/Data/CarsData.luau`, `src/ReplicatedStorage/Modules/Data/StoryData.luau`, `src/ReplicatedStorage/Modules/GameConfig.luau` | Audited all 32 event prereqs, 7 speakers, track unlocks, and reward car IDs. |
| 2026-11-30 14:44 | 4.2 | Created server-authoritative `StoryService.luau` validating chapter/event prerequisites, all 5 specialty challenge rules (`REACTION_TRIAL`, `DIAL_IN`, `WET_LAUNCH`, `TOP_SPEED_TRAP`, `SLEEPER_SPEC`), Best-of-3 Boss series tracking, Reputation gain, Track unlocks, and one-time Pink-Slip Boss Car grants (with `BossExclusive` buy/sell guards in `ShopService.luau`), plus `StartStoryEvent` & `GetStorySeriesState` remotes. | `src/ServerScriptService/StoryService.luau`, `src/ServerScriptService/ShopService.luau`, `src/ServerScriptService/GameServer.luau`, `build_rbxlx.ps1`, `default.project.json` | Verified remote parity & server validation flow. |
| 2026-11-30 14:45 | 4.3 | Created `DialogueUI.luau` for skippable pixel-styled pre-race & post-race character dialogue banners (*Wrench*, *Mina*, *Sven*, *Kenji*, *Sara*, *Big Vic*, *Rex*) with speaker portraits, click/Space/Enter advance, and `SKIP >>` button. | `src/StarterPlayer/StarterPlayerScripts/DialogueUI.luau` | Verified ModuleScript packaging & input gating. |
| 2026-11-30 14:49 | 4.4 | Added **STORY** Chapter Map tab (7-button bottom dock, 5 chapter selector pills, Rep/progress tracker, event rule badges) in `GarageUI.luau`, added live Specialty Challenge Objective Pill & Story bonus rows in `RaceHUD.luau`, and wired full Story Mode execution (pre/post dialogue, live objective feedback, BO3 series chaining) into `PixelCarClient.luau`. | `src/StarterPlayer/StarterPlayerScripts/GarageUI.luau`, `src/StarterPlayer/StarterPlayerScripts/RaceHUD.luau`, `src/StarterPlayer/StarterPlayerScripts/PixelCarClient.luau` | `verify.ps1` passed (213 instances, 23 scripts, 14 remotes, 29 cars, 43 upgrades, 6 tracks, 30 opponents, 32 story events, 0 errors, 0 warnings). Phase 4 complete! |
