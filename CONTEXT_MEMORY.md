# Context Memory

Persistent project facts cached across AI sessions to avoid re-scanning the repo.

## Game State
- **Game**: 2D Pixel-Art Side-Scrolling Drag Racer (`PixelDragRacer.rbxlx`)
- **Build**: `powershell -ExecutionPolicy Bypass -File .\build_rbxlx.ps1`
- **Verify**: `powershell -ExecutionPolicy Bypass -File .\scripts\verify.ps1`
- **Status**: Core Phases 0–5 Online PvP + **ALL 11 Master Plan Phases (Schema v4 through Ghosts, Live Spectate & PvP Tournament Lobby)** COMPLETE!

## Source Map (`src/`)
```text
ReplicatedStorage/Modules/
  GameConfig.luau           # Central facade + Schema v4 defaults + ECONOMY rules ($0 loss, $200 fine, farm taper, base cap)
  PixelCar2D.luau           # 2D sprite renderer (11 body styles incl. Porsche911, 80x34 grid)
  CarPhysics.luau           # 60 FPS simulation, AI profiles, SimulateIdealSplits multi-split anti-cheat floor
  CarBuilder.luau           # Legacy 3D builder
  TrackBuilder.luau         # Legacy 3D track builder
  Data/
    CarsData.luau           # 35 cars (incl. 5 Pink-Slip bosses, 4 customs, 1 Admin 911 GT2 RS)
    UpgradesData.luau       # 8 categories, 43 parts
    CosmeticsData.luau      # Paints, rims, spoilers, 11 liveries, underglow, smoke/flames
    TracksData.luau         # 6 biome tracks + dynamic WeatherOverride resolver (Default/Clear/Rain -15% grip/Night)
    OpponentsData.luau      # 30 league rivals + 6 8-car bracket tournaments
    StoryData.luau          # 5 chapters, 32 events, 7 speakers, 10 branching choices, 12 hidden collectibles
    AudioData.luau          # 7 engine voice profiles + SFX IDs
    RetentionData.luau      # Onboarding, 7-day streak, contracts, season pass
    MonetizationData.luau   # 3 Gamepasses, 10 Dev Products, mystery crates
    PvPData.luau            # ELO ranks, wager tiers, Quick Play windows, Provisional ELO (K=64, -10 cap), wait estimator
    AdminData.luau          # Server-authoritative Admin UserId whitelist & Admin-Only 911 config
    SchemaV4.luau           # Strict Schema v4 types, ValidateAndRepair, FNV-1a checksum, PackForStorage/UnpackFromStorage

ServerScriptService/
  Bootstrap.server.luau     # Entry point
  GameServer.luau           # 48 RemoteFunction handlers (incl. Ghosts, Spectate, PvP Tourney), Anti-Cheat v2, Economy rules & lifecycle
  ProfileService.luau       # Schema v4 DataStore (in-place repair, checksums, retry backoff, JobId lock, Offline Safe-Mode)
  ProfileMigration.luau     # Lossless v1->v2->v3->v4 migration + DryRunValidate
  ShopService.luau          # Dealership, parts store (buy/equip split), sell, tuning
  TournamentService.luau    # 8-Car Double-Elimination brackets, Dynamic 1-8 Seeding, Last-3 Finals Replays, SelfTestDoubleElim
  StoryService.luau         # Story progression, BO3 bosses, pink slips, branching choices, hidden collectibles, SeenCutscenes & 25% replay payout
  RetentionService.luau     # Streaks, playtime gifts, contracts, promos, season pass
  MonetizationService.luau  # ProcessReceipt, Gamepasses, crates, Studio test mode
  LeaderboardService.luau   # OrderedDataStore rankings (ET, MPH, Wins, PvP ELO) + flex
  PvPService.luau           # Quick Play, Provisional guard, 15s Rematch, Friends, Escrowed Wagers, 20Hz Telemetry, Live Spectate & 4P/8P PvP Tourney Lobby
  GhostService.luau         # Community Ghost Replays (PDR_Ghosts_v1 DataStore, validated <4KB 10Hz telemetry, Top-12 per Track+Distance)
  AntiCheatService.luau     # Anti-Cheat v2 (dynamic CarPhysics splits, telemetry curve verify, 24h DataStore log, Admin dry-run)

StarterPlayer/StarterPlayerScripts/
  Bootstrap.client.luau     # Client entry point
  PixelCarClient.luau       # Main loop, screen routing, controls, live 2D PvP racing
  PixelWorld2D.luau         # 2D canvas engine (Garage, Shop, 6 Strips, Attract, 80-seg pooled skid marks, rain spray/puddles, mist/night tint)
  InputResponsive.luau      # Safe-area layout, MIN_TOUCH_TARGET=44, custom KB/Gamepad remapping, haptic presets + toggle
  MainMenuUI.luau           # Main & Play menus (live Online PvP button, >=44px touch targets)
  TopBarUI.luau             # Auto-hiding status bar + DataStore status pill + CFG Controls & Haptics Settings modal
  GarageUI.luau             # GARAGE, SHOP, STORY, RACEHUB + bracket modal
  RaceHUD.luau              # Burnout box, Christmas tree, tach, pedals, time slip (PvP, Draws, $0 Loss, -$200 Fine)
  DialogueUI.luau           # Story dialogue banners + 12x12 pixel portraits + branching choice buttons + SeenCutscenes SKIP
  LiveOpsUI.luau            # Onboarding, gifts, streaks, contracts, shop, rankings (incl. PvP ELO)
  PvPUI.luau                # Online PvP Hub (Quick Play, Friends, Lobby, Live Spectate, Multiplayer PvP Tourney, Challenge Banner)
  DevProfilerUI.luau        # Studio/Admin-only FPS, frame-time (ms), Luau heap & instance profiler (F8 / [DEV] pill)
  SoundController.luau      # Dynamic engine audio + SFX + mute
```

## Current Work (All 11 Master Plan Phases Complete!)
- Ready for Studio manual QA & production publishing.
- Legacy 3D `CarBuilder.luau` / `TrackBuilder.luau` intentionally left untouched per design boundary.

## Rules
1. After editing any `.luau` file: rebuild with `.\build_rbxlx.ps1` (or `.\scripts\verify.ps1`).
2. Prefer reading the targeted Obsidian note (`01`–`06`) instead of `PROJECT_STATUS.md` or `WHAT_WE_BUILT.txt`.
3. Update this note when adding/renaming files or finishing a phase.