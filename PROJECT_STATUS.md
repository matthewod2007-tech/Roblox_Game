# Pixel Drag Racer — Project Status & Working Context

**Last Updated:** 2026-11-30 00:30  
**Workspace:** `C:\Users\matth\PixelDragRacer`  
**Main Place File:** `PixelDragRacer.rbxlx` (Roblox Studio)

---

## 1. What This Project Is
A **2.5D side-view drag racing & car-tuning Roblox game** inspired by *Pixel Car Racer*. All Luau source scripts live under `src/` and compile into `PixelDragRacer.rbxlx` via PowerShell (`build_rbxlx.ps1`).

## 2. Architecture & Key Files
- `src/ReplicatedStorage/Modules/GameConfig.luau` — Track distances (`1/8 Mile` = 660 ft, `1/4 Mile` = 1320 ft), gear ratios (`G1`–`G6`, `FinalDrive`), 4 cars (`civic_92`, `skyline_95`, `charger_70`, `apex_gt`), 6 upgrade categories (`Engine`, `Turbo`, `Tires`, `ECU`, `Weight`, `NOS`), paints/rims/spoilers, 4 AI opponents, default profile (`$3,500`), and verified `SOUND_IDS` with fallbacks.
- `src/ReplicatedStorage/Modules/CarPhysics.luau` — `ComputeStats`, RPM power curve, 60 FPS `Step` simulation (neutral revving, turbo PSI spool, wheelspin/traction, aero drag, NOS, shift boost), shift evaluation (`PERFECT`/`GOOD`/`EARLY`/`OVERREV`), AI distance curve, and server ET anti-cheat check.
- `src/ReplicatedStorage/Modules/CarBuilder.luau` — Procedural 3D voxel car rigs (`Hatch`, `Coupe`, `Muscle`, `Supercar`) with visible upgrades (intercooler, hood blower, wider rear slicks, spoilers + wheelie bar/parachute), spinning spoked wheels, launch squat, and tire smoke / exhaust flame / NOS particle emitters.
- `src/ServerScriptService/GameServer.luau` — Runtime winter highway scenery (highway green/blue milestone signs, steel guardrail posts & reflectors, silver streetlamps, snow-capped voxel pine trees, snowdrifts, alpine winter mountain silhouettes, checkered finish gantries, bright Garage bay with dyno rollers at `X = -120`), avatar holding pad (`Y = 200`), `leaderstats` (`Cash`, `Wins`, `Best 1/4`), `DataStoreService` (`PixelDragRacer_Profile_v1`), and 8 `RemoteFunction` handlers.
- `src/StarterPlayer/StarterPlayerScripts/SoundController.luau` — Client audio engine with RPM-pitched car engine loops (per-style & V8 swap voices), opponent proximity audio, rev-limiter/shift exhaust pops, turbo BOV flutter, wheelspin tire screech, NOS boost loop, Christmas tree light tones (3 amber stages, green GO, red false-start buzzer), cash register SFX, fallback preloading, and `[M]` mute toggle.
- `src/StarterPlayer/StarterPlayerScripts/PixelCarClient.luau` — Locked 2.5D winter highway camera (elevated side-scroll framing + lookahead + shake), drifting pixel snow particles, audio integration, keyboard/UI input handling, and 5 client modes (`GARAGE`, `DYNO`, `STAGING`, `RACING`, `FINISHED`).
- `src/StarterPlayer/StarterPlayerScripts/RaceHUD.luau` — Racing `ScreenGui` (`PixelRaceHUD`): timer, progress bar, Christmas tree lights, callouts, 24-LED tachometer, shift light, gear/MPH/PSI/NOS gauges, touch/mouse pedals, and Drag Time Slip modal.
- `src/StarterPlayer/StarterPlayerScripts/GarageUI.luau` — Garage `ScreenGui` (`PixelGarageUI`): stats/cash header, 6-button bottom dock, live Dyno overlay, and right-side slide-over panels.
- `build_rbxlx.ps1` / `build_rbxlx.py` — Packages `src/`, static 4-lane winter highway `Workspace` (medium-charcoal asphalt, white dashed lane lines, layered North/South snowbanks & steel guardrails), bright winter daylight `Lighting`, and `Remotes` into `PixelDragRacer.rbxlx` and validates XML.
- `WHAT_WE_BUILT.txt` — Full human-readable walkthrough & feature documentation.

## 3. Build Command
After editing any `.luau` file under `src/`, rebuild the Roblox place file:
```powershell
powershell -ExecutionPolicy Bypass -File C:\Users\matth\PixelDragRacer\build_rbxlx.ps1
```

## 4. Current Status & What We Are Doing
- **Current State:** Complete playable v1 vertical slice built and packaged into `PixelDragRacer.rbxlx` (all 7 Luau scripts, 4 cars, 6 upgrade categories, 4 AI opponents, Garage + live Dyno + 1/8 & 1/4 mile drag strip, DataStore saving).
- **Current Focus:** Workspace setup complete — `AGENTS.md` auto-loads this file on every session, and a recurring schedule keeps it updated.
- **Open / Next Ideas:**
  - Fine-tune or swap any custom Creator Store audio IDs in `GameConfig.SOUND_IDS` if desired.
  - Potential gameplay additions: burnout/tire-warming staging, multiplayer PvP races, additional cars/upgrades/paint liveries, or bug/balance tuning.

## 5. Recent Changes Log
- **2026-11-30 00:30:** Added full car & starting-lights audio (`SoundController.luau` + `GameConfig.SOUND_IDS`): dynamic RPM engine loops (distinct voices per car class + V8 swap), opponent proximity audio, launch/shift exhaust pops, turbo BOV flutter, tire screech, NOS boost, Christmas tree amber/green/red light sounds, shop cash register SFX, and `[M]` mute toggle.
- **2026-11-30 00:09:** Overhauled the environment to a bright *Pixel Car Racer*-style snowy 4-lane winter highway (visible immediately in Roblox Studio Edit Mode and Play Mode): crisp winter daylight lighting & atmosphere, medium-charcoal 4-lane asphalt with white dashed lane markings, layered white/ice-blue snowbanks & steel guardrails on both sides, snow-capped voxel pines, alpine mountain silhouettes, highway milestone signs, elevated 2.5D highway camera, and drifting snow particles.
- **2026-11-30 00:00:** Created `PROJECT_STATUS.md` and `AGENTS.md` for automatic session context and periodic status updates.
