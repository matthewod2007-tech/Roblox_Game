# Pixel Drag Racer — Project Status & Working Context

**Last Updated:** 2026-11-30 13:49  
**Workspace:** `C:\Users\matth\PixelDragRacer`  
**Main Place File:** `PixelDragRacer.rbxlx` (Roblox Studio)

---

## 1. What This Project Is
A **2.5D side-view drag racing & car-tuning Roblox game** inspired by *Pixel Car Racer*. All Luau source scripts live under `src/` and compile into `PixelDragRacer.rbxlx` via PowerShell (`build_rbxlx.ps1`), with optional Rojo live-sync via `default.project.json`.

## 2. Architecture & Key Files
- `src/ReplicatedStorage/Modules/Data/` — Modular data catalog: `CarsData`, `UpgradesData`, `CosmeticsData`, `TracksData`, `OpponentsData`, `StoryData`, `AudioData`.
- `src/ReplicatedStorage/Modules/GameConfig.luau` — Backwards-compatible central facade over `Modules/Data/*` plus Schema v2 per-car `GarageSlot` helpers (`CreateDefaultCarSlot`, `GetCarSlot`, `CreateDefaultProfile`).
- `src/ReplicatedStorage/Modules/CarPhysics.luau` — `ComputeStats` (per-car `GarageSlots` aware), RPM power curve, 60 FPS `Step` simulation (neutral revving, turbo PSI spool, wheelspin/traction, aero drag, NOS, shift boost), shift evaluation (`PERFECT`/`GOOD`/`EARLY`/`OVERREV`), AI distance curve, and server ET anti-cheat check.
- `src/ReplicatedStorage/Modules/CarBuilder.luau` — Procedural 3D voxel car rigs (`Hatch`, `Coupe`, `Muscle`, `Supercar`) with visible upgrades (intercooler, hood blower, wider rear slicks, spoilers + wheelie bar/parachute), spinning spoked wheels, launch squat, and tire smoke / exhaust flame / NOS particle emitters.
- `src/ServerScriptService/Bootstrap.server.luau` & `GameServer.luau` — Runtime winter highway scenery, avatar holding pad (`Y = 200`), player lifecycle, and `RemoteFunction` routing (including race result validation & per-car best ET tracking).
- `src/ServerScriptService/ProfileService.luau` — Schema v2 persistence (`GarageSlots[carId]`, `Story`, `PvP`) with lossless v1→v2 migration, atomic `DataStoreService:UpdateAsync` saving, background dirty autosave, and `leaderstats` sync.
- `src/ServerScriptService/ShopService.luau` — Server-authoritative per-car parts shop, dealership, cosmetics, and gearbox tuning handlers.
- `src/StarterPlayer/StarterPlayerScripts/Bootstrap.client.luau` & `PixelCarClient.luau` — Locked 2.5D winter highway camera, drifting pixel snow particles, audio integration, keyboard/UI input handling, per-car slot rendering, and 5 client modes (`GARAGE`, `DYNO`, `STAGING`, `RACING`, `FINISHED`).
- `src/StarterPlayer/StarterPlayerScripts/SoundController.luau` — Client audio engine with RPM-pitched car engine loops, opponent proximity audio, rev-limiter/shift exhaust pops, turbo BOV flutter, wheelspin tire screech, NOS boost loop, Christmas tree light tones, cash register SFX, fallback preloading, and `[M]` mute toggle.
- `src/StarterPlayer/StarterPlayerScripts/RaceHUD.luau` — Racing `ScreenGui` (`PixelRaceHUD`): timer, progress bar, Christmas tree lights, callouts, 24-LED tachometer, shift light, gear/MPH/PSI/NOS gauges, touch/mouse pedals, and Drag Time Slip modal.
- `src/StarterPlayer/StarterPlayerScripts/GarageUI.luau` — Garage `ScreenGui` (`PixelGarageUI`): stats/cash header, 6-button bottom dock, live Dyno overlay, and right-side slide-over panels (per-car Parts Shop, Paint & Stance, Dealership/Garage with built stats, Gear Tuner).
- `build_rbxlx.ps1` / `default.project.json` / `scripts/verify.ps1` — Auto-discovery `.rbxlx` packager, Rojo manifest, and automated build/XML/config verification script.
- `IMPLEMENTATION_PLAN.md` — Full Phase 0–6 roadmap, master checklist, and execution log.
- `WHAT_WE_BUILT.txt` — Full human-readable walkthrough & feature documentation.

## 3. Build & Verify Commands
After editing any `.luau` file under `src/`, rebuild and verify:
```powershell
powershell -ExecutionPolicy Bypass -File C:\Users\matth\PixelDragRacer\scripts\verify.ps1
```
Or build only:
```powershell
powershell -ExecutionPolicy Bypass -File C:\Users\matth\PixelDragRacer\build_rbxlx.ps1
```

## 4. Current Status & What We Are Doing
- **Current State:** **Phase 0 (Version Control & Modular Engineering Foundation) COMPLETE** (Steps 0.1–0.7 done & verified). All scripts modularized, Schema v2 per-car ownership live with lossless v1→v2 migration, Rojo manifest + auto-discovery builder + `scripts/verify.ps1` all passing with 0 errors.
- **Current Focus:** Ready to begin **Phase 1 — Dynamic Multi-Track System (6 Tracks + Weather & Physics)** starting at Step **1.1** in `IMPLEMENTATION_PLAN.md`.
- **Open / Next Ideas:**
  - Phase 1: 6 dynamic tracks (`alpine_highway`, `harbor_docks`, `tokyo_express`, `coastal_bridge`, `pro_dragway`, `salt_flats`), `TrackBuilder.luau`, Pre-Stage Burnout Box, and Track/Distance selector UI.

## 5. Recent Changes Log
- **2026-11-30 13:49:** Completed **Phase 0 (Steps 0.1–0.7)**: added `.gitignore`, `.gitattributes`, `CHANGELOG.md`, `default.project.json`, `Bootstrap.server.luau`/`Bootstrap.client.luau`, recursive auto-discovery `build_rbxlx.ps1`, `scripts/verify.ps1`, modular `ReplicatedStorage/Modules/Data/*` (7 modules), `ProfileService.luau` (Schema v2 per-car `GarageSlots` + lossless v1→v2 migration + `UpdateAsync`), and `ShopService.luau`; updated `GameServer`, `CarPhysics`, `PixelCarClient`, and `GarageUI` for per-car builds.
- **2026-11-30 00:30:** Added full car & starting-lights audio (`SoundController.luau` + `GameConfig.SOUND_IDS`): dynamic RPM engine loops (distinct voices per car class + V8 swap), opponent proximity audio, launch/shift exhaust pops, turbo BOV flutter, tire screech, NOS boost, Christmas tree amber/green/red light sounds, shop cash register SFX, and `[M]` mute toggle.
- **2026-11-30 00:09:** Overhauled the environment to a bright *Pixel Car Racer*-style snowy 4-lane winter highway (visible immediately in Roblox Studio Edit Mode and Play Mode): crisp winter daylight lighting & atmosphere, medium-charcoal 4-lane asphalt with white dashed lane markings, layered white/ice-blue snowbanks & steel guardrails on both sides, snow-capped voxel pines, alpine mountain silhouettes, highway milestone signs, elevated 2.5D highway camera, and drifting snow particles.
- **2026-11-30 00:00:** Created `PROJECT_STATUS.md` and `AGENTS.md` for automatic session context and periodic status updates.
