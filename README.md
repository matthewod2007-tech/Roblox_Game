# Pixel Drag Racer (Roblox Studio)

A **2.5D side-view drag racing & car tuning Roblox game** inspired by *Pixel Car Racer*.

## Quick Start
1. Double-click **`PixelDragRacer.rbxlx`** to open it directly in **Roblox Studio**.
2. Press **Play (F5)** in Roblox Studio!
3. You'll start in the **Pixel Tuning Garage** with `$3,500` cash and your starter **Civic Hatch '92**.

## Controls
| Action | Keyboard | On-Screen / Mobile |
|---|---|---|
| **Gas / Rev Engine** | Hold `W` or `Up Arrow` | Hold **GAS** pedal |
| **Launch / Shift Up** | `E`, `Right Arrow`, or `Left Shift` | Tap **SHIFT +** |
| **Shift Down** | `Q` or `Left Arrow` | Tap **SHIFT -** |
| **Nitrous (NOS)** | Hold `F` or `Space` | Hold **NOS** button |

> **Tip:** In **Manual (PCR)** mode, hold `W` during the amber countdown to build RPM and spool your turbo, then tap **`E`** right as the **GREEN** light turns on! Prefer casual racing? Click **TRANS: MANUAL (PCR)** inside the Race Setup panel to switch to **Easy Auto**.

## Features Included
- **2.5D Locked Side Camera** with speed lookahead, launch squat, wheelspin tire smoke, exhaust backfire pops, and blue NOS flames.
- **Drag Racing** on both **1/8 Mile (660 ft)** and **1/4 Mile (1320 ft)** strips with a working Christmas tree countdown, false-start detection, Reaction Time (`R/T`), `60 ft` split, Trap MPH, and Drag Time Slip.
- **4 Unlockable Cars**: *Civic Hatch '92*, *Skyline GT-95*, *Charger R/T '70*, and *Apex V10 GT*.
- **6 Upgrade Categories**: Engine Swaps (up to F1X Billet V10), Turbos & Roots Supercharger (adds visible intercooler or hood blower!), Drag Slicks (widens rear tires!), Race ECU, Weight Reduction, and Nitrous Oxide.
- **Paint, Rims, Spoilers & Stance**: Free body paint, rim finishes, rear wings (including Pro Drag Wing with wheelie bar & parachute), and ride height adjustment.
- **Gearbox Ratio Tuning**: Customize 1st–6th gear ratios & Final Drive.
- **Live Garage Dyno Pull**: Spin your wheels on the dyno rollers to measure live WHP, peak torque, and estimated 1/4-mile ET.
- **DataStore Saving & Leaderboard**: Saves cash, cars, upgrades, cosmetics, gear tunes, wins, and best 1/4-mile time automatically (enable *Game Settings → Security → Enable Studio Access to API Services* to persist saves inside Studio).

## Editing & Rebuilding
All Luau source scripts are also organized cleanly under `src/`. After editing any `.luau` file, run:
```powershell
powershell -ExecutionPolicy Bypass -File .\build_rbxlx.ps1
```
to regenerate `PixelDragRacer.rbxlx` (no extra tools required on Windows).

---

## ⚠️ VIBECODED DISCLAIMER

> **This project was 100% VIBECODED.**  
> It was created through an iterative, experimental process using AI-assisted development tools. While every feature was intentionally built and tested, the codebase represents a fluid collaboration between human creativity and AI assistance.

**What this means:**
- Features were conceived, refined, and implemented through an organic development flow
- Code architecture emerged from experimentation rather than formal upfront planning
- Bug fixes and improvements came through iterative feedback loops
- The final product is fully functional and polished, but born from a vibe-driven process

**No plagiarism intended:** This is an original creation inspired by the spirit of pixel art racing games, not a copy of any existing commercial product.

---

## Development Notes

### Project Structure
```
.
├── src/                    # All Luau source scripts
│   ├── Client/             # Client-side scripts (UI, effects, networking)
│   ├── Server/             # Server-side scripts (game logic, DataStore)
│   └── Shared/             # Shared modules and utilities
├── assets/                 # GUI assets, icons, and visual resources
├── build_rbxlx.ps1         # Build script to compile .rbxlx
├── PixelDragRacer.rbxlx    # Main game file (open in Roblox Studio)
└── README.md               # This file
```

### Key Systems
- **Engine/Turbo Physics**: Custom torque curves, boost pressure, and RPM simulation
- **Gear Shifting Logic**: Manual and automatic transmission with redline safety
- **Visual Feedback**: Exhaust smoke, tire marks, NOS flames, and dyno visualization
- **Save System**: Player data persistence with DataStore integration
- **Mobile/Controller Support**: Full gamepad and touch interface compatibility

🤖 Generated with [Claude Code](https://claude.com/claude-code)