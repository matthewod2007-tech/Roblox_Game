# Context Memory

Persistent project facts cached across AI sessions to avoid re-scanning the repo.

## Game State
- **Game**: 2D Pixel-Art Side-Scrolling Drag Racer (`PixelDragRacer.rbxlx`)
- **Build**: `powershell -ExecutionPolicy Bypass -File .\build_rbxlx.ps1`
- **Verify**: `powershell -ExecutionPolicy Bypass -File .\scripts\verify.ps1`
- **Status**: Phases 0–4 + LiveOps/Monetization + **Phase 5 Online PvP (Quick Play, Friend List, Wagers, 20Hz Telemetry & PvP ELO)** complete; Ghost Replays & Spectate next

## Source Map (`src/`)
```text
ReplicatedStorage/Modules/
  GameConfig.luau           # Central facade + Schema v3 defaults
  PixelCar2D.luau           # 2D sprite renderer (11 body styles incl. Porsche911, 80x34 grid)
  CarPhysics.luau           # 60 FPS simulation, AI profiles, anti-cheat ET
  CarBuilder.luau           # Legacy 3D builder
  TrackBuilder.luau         # Legacy 3D track builder
  Data/
    CarsData.luau           # 35 cars (incl. 5 Pink-Slip bosses, 4 customs, 1 Admin 911 GT2 RS)
    UpgradesData.luau       # 8 categories, 43 parts
    CosmeticsData.luau      # Paints, rims, spoilers, 11 liveries, underglow, smoke/flames
    TracksData.luau         # 6 biome tracks (up to 1 mile)
    OpponentsData.luau      # 30 league rivals + 6 8-car bracket tournaments
    StoryData.luau          # 5 chapters, 32 events, 7 speakers
    AudioData.luau          # 7 engine voice profiles + SFX IDs
    RetentionData.luau      # Onboarding, 7-day streak, contracts, season pass
    MonetizationData.luau   # 3 Gamepasses, 10 Dev Products, mystery crates
    PvPData.luau            # ELO ranks, wager tiers, Quick Play windows, ELO math
    AdminData.luau          # Server-authoritative Admin UserId whitelist & Admin-Only 911 config

ServerScriptService/
  Bootstrap.server.luau     # Entry point
  GameServer.luau           # 36 RemoteFunction handlers + player lifecycle
  ProfileService.luau       # DataStore v3 persistence (UpdateAsync)
  ShopService.luau          # Dealership, parts store (buy/equip split), sell, tuning
  TournamentService.luau    # 8-Car knockout brackets
  StoryService.luau         # Story progression, Best-of-3 bosses, pink slips
  RetentionService.luau     # Streaks, playtime gifts, contracts, promos, season pass
  MonetizationService.luau  # ProcessReceipt, Gamepasses, crates, Studio test mode
  LeaderboardService.luau   # OrderedDataStore rankings (ET, MPH, Wins, PvP ELO) + flex
  PvPService.luau           # Quick Play, Roblox Friend List, Challenges, Escrowed Wagers, 20Hz Telemetry

StarterPlayer/StarterPlayerScripts/
  Bootstrap.client.luau     # Client entry point
  PixelCarClient.luau       # Main loop, screen routing, controls, live 2D PvP racing
  PixelWorld2D.luau         # 2D canvas engine (Garage, Shop, 6 Strips, Attract mode)
  InputResponsive.luau      # Safe-area layout, KB/Touch/Gamepad glyphs & haptics
  MainMenuUI.luau           # Main & Play menus (live Online PvP button)
  TopBarUI.luau             # Auto-hiding status bar
  GarageUI.luau             # GARAGE, SHOP, STORY, RACEHUB + bracket modal
  RaceHUD.luau              # Burnout box, Christmas tree, tach, pedals, time slip (PvP & Draws)
  DialogueUI.luau           # Story dialogue banners + 12x12 pixel portraits
  LiveOpsUI.luau            # Onboarding, gifts, streaks, contracts, shop, rankings (incl. PvP ELO)
  PvPUI.luau                # Online PvP Hub (Quick Play, Friends, Server Lobby, Incoming Challenge Banner)
  SoundController.luau      # Dynamic engine audio + SFX + mute
```

## Current Work (Phase 5 Remaining)
- Add community ghost replays & playback to `LeaderboardService.luau`
- Add PvP Tournament lobby & Spectate mode

## Rules
1. After editing any `.luau` file: rebuild with `.\build_rbxlx.ps1` (or `.\scripts\verify.ps1`).
2. Prefer reading the targeted Obsidian note (`01`–`06`) instead of `PROJECT_STATUS.md` or `WHAT_WE_BUILT.txt`.
3. Update this note when adding/renaming files or finishing a phase.