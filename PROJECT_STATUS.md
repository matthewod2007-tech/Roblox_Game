# Pixel Drag Racer — Project Status & Working Context

**Last Updated:** 2026-11-30 14:30  
**Workspace:** `C:\Users\matth\PixelDragRacer`  
**Main Place File:** `PixelDragRacer.rbxlx` (Roblox Studio)

---

## 1. What This Project Is
A **2.5D side-view drag racing & car-tuning Roblox game** inspired by *Pixel Car Racer*. All Luau source scripts live under `src/` and compile into `PixelDragRacer.rbxlx` via PowerShell (`build_rbxlx.ps1`), with optional Rojo live-sync via `default.project.json`.

## 2. Architecture & Key Files
- `src/ReplicatedStorage/Modules/Data/` — Modular data catalog: `CarsData` (24 cars, Classes `D`→`X`, `FWD`/`RWD`/`AWD`, 9 body styles), `UpgradesData` (8 categories, 43 parts incl. `Suspension` & `Exhaust`), `CosmeticsData` (paints, rims, spoilers, 6 liveries, RGB underglow, tire lettering), `TracksData` (6 biome tracks, 4 distances `1/8`–`1 Mile`), `OpponentsData` (30 named opponents across 6 Racing Leagues + 6 8-Car Bracket Tournament tiers with Bonus Crates), `StoryData`, `AudioData`.
- `src/ReplicatedStorage/Modules/GameConfig.luau` — Backwards-compatible central facade over `Modules/Data/*` plus Schema v2 per-car `GarageSlot` helpers (`CreateDefaultCarSlot`, `GetCarSlot`, `CreateDefaultProfile`).
- `src/ReplicatedStorage/Modules/TrackBuilder.luau` — Client procedural 6-biome track renderer (`Alpine`, `Harbor`, `Expressway`, `Bridge`, `Dragway`, `SaltFlats`) with safely tiled roadbeds up to 5,280+ studs (1 Mile), Burnout Box pad, finish gantries, garage bay, dynamic Lighting/Atmosphere presets, and Snow/Rain/Dust/Clear weather emitters.
- `src/ReplicatedStorage/Modules/CarPhysics.luau` — `ComputeStats` (per-car `GarageSlots`, 8 upgrade categories, Drivetrain, 2-Step, Suspension stance range, Exhaust flame/pitch), RPM power curve, 60 FPS `Step` simulation (track surface/air/aero modifiers, Burnout launch grip bonus, Drivetrain launch physics, 2-Step Launch Control antilag, turbo PSI spool, wheelspin, NOS, shift boost), realistic `AIProfile` kinematics (`CreateAIRacePlan` / `EvaluateAIAtTime`), Class-Matched Quick Race (`±30` rating), and server ET anti-cheat check.
- `src/ReplicatedStorage/Modules/CarBuilder.luau` — Procedural 3D voxel car rigs across **9 body styles** (`Hatch`, `Coupe`, `Muscle`, `Supercar`, `Wagon`, `Truck`, `Roadster`, `JDM_Widebody`, `ProMod`) with visible upgrades (intercooler, hood blower, wider rear slicks, spoilers, scaled exhaust flames), liveries/stripes, RGB underglow neon, race tire lettering, spinning spoked wheels, launch squat, and tire smoke / exhaust / NOS emitters.
- `src/ServerScriptService/Bootstrap.server.luau` & `GameServer.luau` — Avatar holding pad (`Y = 200`), player lifecycle, and 12 `RemoteFunction` handlers (including Standard, Quick Race, and Tournament heat validation + per-car best ET tracking).
- `src/ServerScriptService/ProfileService.luau` — Schema v2 persistence (`GarageSlots[carId]`, `Story`, `PvP`) with lossless v1→v2 migration, atomic `DataStoreService:UpdateAsync` saving, background dirty autosave, and `leaderstats` sync.
- `src/ServerScriptService/ShopService.luau` — Server-authoritative per-car parts shop, dealership, `SellCar` (60% car + 50% parts refund), cosmetics (liveries, underglow, tire lettering, Suspension stance bounds), and gearbox + 2-Step RPM tuning.
- `src/ServerScriptService/TournamentService.luau` — Server-authoritative 8-Car Bracket Tournaments (3-round QF→SF→Finals knockout ladder, entry fee deduction, AI-vs-AI heat simulation, Prize Pool payouts, and Bonus Reward Crates with Jackpot rolls).
- `src/StarterPlayer/StarterPlayerScripts/Bootstrap.client.luau` & `PixelCarClient.luau` — Locked 2.5D side-scrolling camera, `TrackBuilder` biome/weather integration, full rival cosmetics & AI NOS flame rendering, Quick Race & Tournament flow, audio integration, keyboard/UI input handling, and 6 client modes (`GARAGE`, `DYNO`, `BURNOUT`, `STAGING`, `RACING`, `FINISHED`).
- `src/StarterPlayer/StarterPlayerScripts/SoundController.luau` — Client audio engine with 7 engine voice profiles (`I4`, `I6`, `Boxer`, `Rotary`, `V8`, `V10`, `ProMod`) + exhaust pitch scaling, opponent proximity audio, rev-limiter/2-step/shift exhaust pops, turbo BOV flutter, burnout & wheelspin tire screech, NOS boost loop, Christmas tree tones, cash register SFX, and `[M]` mute toggle.
- `src/StarterPlayer/StarterPlayerScripts/RaceHUD.luau` — Racing `ScreenGui` (`PixelRaceHUD`): track/distance/round header, timer, progress bar, Pre-Stage Burnout Box gauge (`0–100%` temp + optimal zone), Christmas tree lights, callouts, 24-LED tachometer, shift light, gear/MPH/PSI/NOS gauges, touch/mouse pedals, and Drag Time Slip modal (with Tournament status & Crate bonus rows).
- `src/StarterPlayer/StarterPlayerScripts/GarageUI.luau` — Garage `ScreenGui` (`PixelGarageUI`): stats/cups/drivetrain/cash header, 6-button bottom dock, live Dyno overlay, **8-Car Bracket Modal**, and slide-over panels (Race Hub with `LEAGUES (30)`, `QUICK RACE`, `TOURNAMENTS`, 6-Track & Distance selector; 8-Category Parts Shop; Paint/Liveries/Underglow/Tire Lettering/Stance; My Garage Carousel with Sell Car + 24-Car Class-Filtered Dealership; Gearbox + 2-Step Launch Control Tuner).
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
- **Current State:** **Phases 0, 1, 2, and 3 COMPLETE** (Steps 0.1–0.7, 1.1–1.5, 2.1–2.5, 3.1–3.3 done & verified with 0 errors). 6 dynamic tracks, Burnout Box, 9 body styles, 24 cars (`D`→`X`), 8 upgrade categories (43 parts), 30 named league rivals with realistic AI profiles, Class-Matched Quick Race (`±30` rating), and server-validated 8-Car Bracket Tournaments with Bonus Reward Crates are all live and packaged into `PixelDragRacer.rbxlx`.
- **Current Focus:** Ready to begin **Phase 4 — Story Mode ("Street to Apex" Campaign)** starting at Step **4.1** in `IMPLEMENTATION_PLAN.md`.
- **Open / Next Ideas:**
  - Phase 4: 5-chapter Story Mode (`StoryData.luau`), `StoryService.luau`, `DialogueUI.luau`, Specialty Challenges, Best-of-3 Bosses, and Pink-Slip Boss Cars.

## 5. Recent Changes Log
- **2026-11-30 14:30:** Completed **Phase 3 (Steps 3.1–3.3)**: populated `OpponentsData` with 30 named rivals across 6 Racing Leagues + 6 8-Car Bracket Tournament tiers; upgraded `CarPhysics` with `AIProfile` kinematics (`ReactionRange`, launch vs. top-end pull, shift consistency, visible mid-run NOS surge) + Class-Matched Quick Race (`±30` rating); created server-authoritative `TournamentService.luau` + 3 tournament remotes + full **8-Car Bracket Modal** & Race Hub tabs in `GarageUI`/`PixelCarClient`/`RaceHUD`.
- **2026-11-30 14:09:** Completed **Phase 2 (Steps 2.1–2.5)**: expanded `CarBuilder` to 9 body styles + liveries + RGB underglow + tire lettering + exhaust flame scaling; populated `CarsData` with 24 cars (`D`→`X`, `FWD`/`RWD`/`AWD`, 7 sound profiles); added Drivetrain launch/grip physics & ECU Stage 2+ 2-Step Launch Control RPM; expanded `UpgradesData` to 8 categories / 43 parts (`Suspension`, `Exhaust`, `R1`/`R2`/`X` tiers); added `SellCar` remote & **My Garage Carousel** + class-filtered dealership in `GarageUI`.
- **2026-11-30 14:00:** Completed **Phase 1 (Steps 1.1–1.5)**: populated `TracksData` with 6 dynamic biome tracks (`alpine_highway`, `harbor_docks`, `tokyo_express`, `coastal_bridge`, `pro_dragway`, `salt_flats`) up to 1 Mile (`5,280` studs), built client procedural `TrackBuilder.luau` with weather emitters & dynamic lighting, removed server scenery from `GameServer.luau`, added Pre-Stage Burnout Box & track physics modifiers in `CarPhysics`/`RaceHUD`/`SoundController`, and wired live Track & Distance selection in `GarageUI`/`PixelCarClient`.
- **2026-11-30 13:49:** Completed **Phase 0 (Steps 0.1–0.7)**: added `.gitignore`, `.gitattributes`, `CHANGELOG.md`, `default.project.json`, `Bootstrap.server.luau`/`Bootstrap.client.luau`, recursive auto-discovery `build_rbxlx.ps1`, `scripts/verify.ps1`, modular `ReplicatedStorage/Modules/Data/*` (7 modules), `ProfileService.luau` (Schema v2 per-car `GarageSlots` + lossless v1→v2 migration + `UpdateAsync`), and `ShopService.luau`; updated `GameServer`, `CarPhysics`, `PixelCarClient`, and `GarageUI` for per-car builds.
- **2026-11-30 00:30:** Added full car & starting-lights audio (`SoundController.luau` + `GameConfig.SOUND_IDS`): dynamic RPM engine loops (distinct voices per car class + V8 swap), opponent proximity audio, launch/shift exhaust pops, turbo BOV flutter, tire screech, NOS boost, Christmas tree amber/green/red light sounds, shop cash register SFX, and `[M]` mute toggle.
- **2026-11-30 00:09:** Overhauled the environment to a bright *Pixel Car Racer*-style snowy 4-lane winter highway (visible immediately in Roblox Studio Edit Mode and Play Mode): crisp winter daylight lighting & atmosphere, medium-charcoal 4-lane asphalt with white dashed lane markings, layered white/ice-blue snowbanks & steel guardrails on both sides, snow-capped voxel pines, alpine mountain silhouettes, highway milestone signs, elevated 2.5D highway camera, and drifting snow particles.
- **2026-11-30 00:00:** Created `PROJECT_STATUS.md` and `AGENTS.md` for automatic session context and periodic status updates.
