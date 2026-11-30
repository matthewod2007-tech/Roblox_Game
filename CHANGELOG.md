# Changelog

All notable changes to **Pixel Drag Racer** are documented in this file.
Format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and Conventional Commits.

## [Unreleased]

### Added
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
