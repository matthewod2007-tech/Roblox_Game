# 01 - Architecture & Overview

## Project Architecture
The game is built as a pure 2D pixel-art side-scrolling drag racing & car tuning title in Luau for Roblox.

### Primary Directories & Key Files
```
Roblox_Game/
├── src/
│   ├── ReplicatedStorage/
│   │   └── Modules/
│   │       ├── GameConfig.luau          # Central facade & default state schemas
│   │       ├── PixelCar2D.luau          # Pure 2D car sprite renderer (10 body styles)
│   │       ├── CarPhysics.luau          # Stat calculation & 60 FPS simulation engine
│   │       └── Data/                    # Modular catalog data modules
│   │           ├── CarsData.luau        # 34 cars, 10 body styles, classes D->X
│   │           ├── UpgradesData.luau    # 8 categories, 43 parts
│   │           ├── CosmeticsData.luau   # Paints, liveries, underglow, smoke/flames
│   │           ├── TracksData.luau      # 6 biome drag strip configurations
│   │           ├── OpponentsData.luau   # 30 league rivals + 8-car bracket profiles
│   │           ├── StoryData.luau       # 5 chapters, 32 story events
│   │           ├── RetentionData.luau   # Onboarding, streak, contracts, season pass
│   │           ├── MonetizationData.luau # Gamepasses, Dev Products, Crate drop table
│   │           └── PvPData.luau         # ELO ranks, wager tiers, Quick Play & ELO math
│   ├── ServerScriptService/
│   │   ├── Bootstrap.server.luau
│   │   ├── GameServer.luau              # Lifecycle & 36 RemoteFunction handlers
│   │   ├── ProfileService.luau          # Schema v3 DataStore persistence & migration
│   │   ├── ShopService.luau             # Dealership, parts inventory, sell/equip
│   │   ├── TournamentService.luau       # 8-Car Bracket Tournaments & payouts
│   │   ├── StoryService.luau            # Story validator & pink-slip car grants
│   │   ├── RetentionService.luau        # Login streaks, contracts, season pass
│   │   ├── MonetizationService.luau     # ProcessReceipt, passes, crates, test mode
│   │   ├── LeaderboardService.luau      # OrderedDataStores (ET, MPH, Wins, PvP ELO) & flex
│   │   └── PvPService.luau              # Quick Play, Friend List, Challenges, Wagers, 20Hz Telemetry
│   └── StarterPlayer/
│       └── StarterPlayerScripts/
│           ├── Bootstrap.client.luau
│           ├── PixelCarClient.luau      # Main game loop, screen controller & live 2D PvP racing
│           ├── PixelWorld2D.luau        # 2D rendering canvas, garage, shop, tracks
│           ├── InputResponsive.luau     # Notch/safe-area, multi-touch, Gamepad support
│           ├── MainMenuUI.luau          # Main Menu & Play Menu UI (live PvP entry)
│           ├── TopBarUI.luau            # Auto-hiding header status bar
│           ├── DialogueUI.luau          # Pixel character story dialog banners
│           ├── RaceHUD.luau             # Racing dashboard, tachometer, pedals, tree, PvP slips
│           ├── GarageUI.luau            # Garage carousel, dealership, shop, brackets
│           ├── LiveOpsUI.luau           # Daily rewards, contracts, season pass, store, ranks
│           ├── PvPUI.luau               # Online PvP Hub (Quick Play, Friends, Lobby, Challenge Banner)
│           └── SoundController.luau     # Client dynamic 2D audio engine
```
