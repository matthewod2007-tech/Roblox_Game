# Context Memory

Persistent project facts cached across AI sessions to avoid re-scanning the repo.

## Game State
- **Game**: 2D Pixel-Art Side-Scrolling Drag Racer (`PixelDragRacer.rbxlx`)
- **Build**: `powershell -ExecutionPolicy Bypass -File .\build_rbxlx.ps1`
- **Verify**: `powershell -ExecutionPolicy Bypass -File .\scripts\verify.ps1`
- **Status**: Phases 0–4 + LiveOps/Monetization complete; starting **Phase 5 (Real-Time PvP, Ghosts & Global Leaderboards)**

## Source Map (`src/`)
```text
ReplicatedStorage/Modules/
  GameConfig.luau           # Central facade + Schema v3 defaults
  PixelCar2D.luau           # 2D sprite renderer (10 body styles, 80x34 grid)
  CarPhysics.luau           # 60 FPS simulation, AI profiles, anti-cheat ET
  CarBuilder.luau           # Legacy 3D builder
  TrackBuilder.luau         # Legacy 3D track builder
  Data/
    CarsData.luau           # 34 cars (incl. 5 Pink-Slip bosses + 4 iconic customs)
    UpgradesData.luau       # 8 categories, 43 parts
    CosmeticsData.luau      # Paints, rims, spoilers, 11 liveries, underglow, smoke/flames
    TracksData.luau         # 6 biome tracks (up to 1 mile)
    OpponentsData.luau      # 30 league rivals + 6 8-car bracket tournaments
    StoryData.luau          # 5 chapters, 32 events, 7 speakers
    AudioData.luau          # 7 engine voice profiles + SFX IDs
    RetentionData.luau      # Onboarding, 7-day streak, contracts, season pass
    MonetizationData.luau   # 3 Gamepasses, 10 Dev Products, mystery crates

ServerScriptService/
  Bootstrap.server.luau     # Entry point
  GameServer.luau           # 28 RemoteFunction handlers + player lifecycle
  ProfileService.luau       # DataStore v3 persistence (UpdateAsync)
  ShopService.luau          # Dealership, parts store (buy/equip split), sell, tuning
  TournamentService.luau    # 8-Car knockout brackets
  StoryService.luau         # Story progression, Best-of-3 bosses, pink slips
  RetentionService.luau     # Streaks, playtime gifts, contracts, promos, season pass
  MonetizationService.luau  # ProcessReceipt, Gamepasses, crates, Studio test mode
  LeaderboardService.luau   # OrderedDataStore rankings + server flex broadcasts

StarterPlayer/StarterPlayerScripts/
  Bootstrap.client.luau     # Client entry point
  PixelCarClient.luau       # Main loop, screen routing, controls
  PixelWorld2D.luau         # 2D canvas engine (Garage, Shop, 6 Strips, Attract mode)
  InputResponsive.luau      # Safe-area layout, KB/Touch/Gamepad glyphs & haptics
  MainMenuUI.luau           # Main & Play menus
  TopBarUI.luau             # Auto-hiding status bar
  GarageUI.luau             # GARAGE, SHOP, STORY, RACEHUB + bracket modal
  RaceHUD.luau              # Burnout box, Christmas tree, tach, pedals, time slip
  DialogueUI.luau           # Story dialogue banners + 12x12 pixel portraits
  LiveOpsUI.luau            # Onboarding, gifts, streaks, contracts, shop, rankings
  SoundController.luau      # Dynamic engine audio + SFX + mute
```

## Current Work (Phase 5 Next)
- Create `PvPService.luau` (Quick Match, direct challenges with escrowed cash wagers, synced tree, 20Hz telemetry relay, ELO)
- Add community ghost replays to `LeaderboardService.luau`
- Wire `PVP` & `RANKINGS` UI tabs and live 2D PvP client racing

## Rules
1. After editing any `.luau` file: rebuild with `.\build_rbxlx.ps1` (or `.\scripts\verify.ps1`).
2. Prefer reading the targeted Obsidian note (`01`–`06`) instead of `PROJECT_STATUS.md` or `WHAT_WE_BUILT.txt`.
3. Update this note when adding/renaming files or finishing a phase.