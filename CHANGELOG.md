# Changelog

All notable changes to **Pixel Drag Racer** are documented in this file.
Format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and Conventional Commits.

## [Unreleased]

### Added
- **Front-End Main Menu, Play Menu, 2D Car Shop & Auto-Hiding Top Bar:**
  - `MainMenuUI.luau`: front-end Main Menu (`PLAY`, `GARAGE`, `CAR SHOP`) with animated tire skid marks & pixel smoke burst emerging from the **PIXEL DRAG RACER** title, plus Play Menu (`STORY`, `RACE NOW`, and `PVP` with `COMING SOON` badge).
  - `TopBarUI.luau`: slim auto-hiding pixel status bar positioned inside the Roblox topbar strip to the right of Roblox menu/chat buttons (auto-hides after 4s idle; returns on PC hover, mobile pull-tab tap, Gamepad Select, or cash change).
  - New 2D Pixel **Car Shop Showroom** scene (`SHOP` mode: night-city skyline window, neon `"PIXEL MOTORS"` sign, stocked parts counter, checker floor, sweeping spotlights, rotating turntable) and looping **2-Car Attract Race** (`MENU` mode: random catalog cars racing on random biomes) in `PixelWorld2D.luau`.
  - Buy-in-Shop / Install-in-Garage parts flow: `ShopService.BuyUpgrade` now adds purchased parts to inventory (supporting any owned car via `◀ CAR ▶` switcher in Parts Store), and `ShopService.EquipUpgrade` installs them from the Garage's **Install Parts** inventory.
  - Scene-aware `GarageUI.luau` (`GARAGE`, `SHOP`, `STORY`, `RACEHUB`) replacing the single 7-button dock, plus `CONTINUE` & `MAIN MENU` actions on the `RaceHUD.luau` Time Slip.
- **Phase 4 — Story Mode ("Street to Apex" Campaign):**
  - 5-chapter, 32-event Story Campaign in `StoryData.luau` (`Cold Start`, `Harbor Heat`, `Neon Midnight`, `Coastline Thunder`, `The Apex Crown`) with 5 Specialty Challenges (`Reaction Trial`, `Dial-In Bracket`, `Wet Launch`, `Top-Speed Trap`, `Sleeper Spec`), Best-of-3 Chapter Bosses, Track Unlocks, and Pink-Slip Boss Car rematches.
  - 5 exclusive **Pink-Slip Boss Trophy Cars** in `CarsData.luau` (`boss_frostbite_wrx`, `boss_dockside_s15`, `boss_wangan_gtr`, `boss_ironhorse_hemi`, `boss_sovereign_x`, 29 total cars) with custom Boss cosmetics and buy/sell protection.
  - Server-authoritative `StoryService.luau` (`StartStoryEvent`, `GetStorySeriesState` remotes) validating chapter/event prerequisites, specialty rules, Best-of-3 series state, Reputation, Track unlocks, and one-time Boss Car grants.
  - Skippable pixel-styled `DialogueUI.luau` pre-race & post-race character dialogue banners (*Wrench*, *Mina*, and all 5 crew bosses).
  - **STORY** Chapter Map tab in `GarageUI.luau` (7-button dock) and live Specialty Objective HUD indicators in `RaceHUD.luau` / `PixelCarClient.luau`.
- **Phase 3 — Expanded Opponents, Rival Crews & Bracket Tournaments:**
  - 30 named AI opponents across 6 Racing Leagues (`Street Amateur`, `Midnight Tuners`, `Muscle Heavyweights`, `Pro Street`, `Outlaw Radial`, `Apex Unlimited`) in `OpponentsData.luau` with full cosmetics and `AIProfile` driving profiles.
  - Realistic AI race kinematics (`CreateAIRacePlan` / `EvaluateAIAtTime`) with sampled reaction times, launch torque vs. top-end pull curves, shift consistency variance, and visible mid-run NOS flame bursts, plus Class-Matched Quick Race (`±30` rating) in `CarPhysics.luau`.
  - Server-authoritative 8-Car Bracket Tournaments (`TournamentService.luau`, `StartTournament`/`GetTournamentState`/`AbandonTournament` remotes) across 6 Cup tiers with Quarterfinals → Semifinals → Finals ladders, entry fees, prize pools, Bonus Reward Crates (with Jackpot rolls), and a visual **8-Car Bracket Modal** in `GarageUI.luau`.
- **Phase 1 — Dynamic Multi-Track System:**
  - 6 biome tracks in `TracksData.luau` (`alpine_highway`, `harbor_docks`, `tokyo_express`, `coastal_bridge`, `pro_dragway`, `salt_flats`) supporting `1/8`, `1/4`, `1/2`, and `1 Mile` distances with unique lighting, weather, and surface/air/aero physics modifiers.
  - Client-side procedural `TrackBuilder.luau` with safely tiled roadbeds up to 5,280+ studs, Burnout Box pad, finish gantries, dynamic Lighting/Atmosphere/Bloom/ColorCorrection, and Snow/Rain/Dust/Clear weather emitters.
  - Pre-Stage Burnout Box mechanic (`0–100%` tire temperature gauge, optimal `85–100%` `+14%` launch grip bonus, burnout tire smoke & audio).
  - Live Track Biome & per-track Distance selector in `GarageUI.luau`.
- **Phase 2 — Cars, Upgrades & Customization Expansion:**
  - 9 procedural voxel body styles in `CarBuilder.luau` (`Hatch`, `Coupe`, `Muscle`, `Supercar`, `Wagon`, `Truck`, `Roadster`, `JDM_Widebody`, `ProMod`).
  - 24 balanced cars in `CarsData.luau` spanning classes `D` → `X` with `FWD`/`RWD`/`AWD` drivetrains and 7 engine sound profiles (`I4`, `I6`, `Boxer`, `Rotary`, `V8`, `V10`, `ProMod`).
  - Drivetrain launch/grip/top-end physics and **2-Step Launch Control RPM** (unlocked at ECU Stage 2+) in `CarPhysics.luau` and Gear Tuner UI.
  - 8 upgrade categories (43 parts total) in `UpgradesData.luau` adding **Suspension** (launch transfer + expanded stance bounds) and **Exhaust** (HP + pitch mod + flame scaling), plus `R1`/`R2`/`X` high-tier upgrades.
  - 6 Liveries/Stripes, RGB Underglow Neon toggle, 4 Race Tire Lettering options, `SellCar` remote, and **My Garage Carousel** + Class-filtered Dealership in `GarageUI.luau`.
- Repository version control hygiene (`.gitignore`, `.gitattributes`, `CHANGELOG.md`).
- `default.project.json` for optional Rojo live-sync with `Bootstrap.server.luau` and `Bootstrap.client.luau` entry points.
- `scripts/verify.ps1` automated verification suite (build, XML referent checks, `ModuleScript` return validation, Rojo remote parity, and Data ID/cross-reference integrity).
- Modular data catalog under `src/ReplicatedStorage/Modules/Data/` (`CarsData`, `UpgradesData`, `CosmeticsData`, `TracksData`, `OpponentsData`, `StoryData`, `AudioData`).
- `ProfileService.luau` with Schema v2 per-car `GarageSlots[carId]`, `Story`/`PvP` sub-tables, lossless v1→v2 migration, and `DataStoreService:UpdateAsync` atomic saves.
- `ShopService.luau` server-authoritative per-car shop, dealership, cosmetics, and gearbox tuning handler.

### Changed
- Upgraded `build_rbxlx.ps1` to recursively auto-discover nested `Folder`s and Luau scripts (`*.server.luau`, `*.client.luau`, `*.luau`) and support both `RemoteFunction` and `RemoteEvent` definitions.
- Updated `GameConfig.luau` into a backwards-compatible facade over `Modules/Data/*`.
- Updated `GameServer.luau`, `CarPhysics.luau`, `PixelCarClient.luau`, and `GarageUI.luau` for per-car build ownership and per-car best ET tracking.

## [0.1.0] - 2026-11-30

### Added
- Playable v1 vertical slice of **Pixel Drag Racer** (2.5D side-view drag racing & tuning game).
- 4 cars (`civic_92`, `skyline_95`, `charger_70`, `apex_gt`), 6 upgrade categories (`Engine`, `Turbo`, `Tires`, `ECU`, `Weight`, `NOS`), paints, rims, spoilers, and ride height stance.
- Bright snowy 4-lane winter highway drag strip (`1/8 Mile` & `1/4 Mile`) and tuning garage bay with live Dyno pull.
- Dynamic RPM-driven audio engine (`SoundController.luau`) with engine loops, turbo BOV flutter, shift exhaust pops, tire screech, NOS boost, Christmas tree tones, and `[M]` mute toggle.
- `DataStoreService` persistence (`PixelDragRacer_Profile_v1`) and server-validated shop/race economy.
