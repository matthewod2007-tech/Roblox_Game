# 02 - Game Systems & Data Catalog

## Data Modules (DataCatalog)

### CarsData.luau
- **Total Cars**: 35 (includes 5 Pink-Slip Boss Cars + 1 Admin-Only `porsche_911_admin`)
- **Classes**: D → X (8 tiers: D, C, B, A, S, S+, SS, X)
- **Drivetrains**: FWD, RWD, AWD
- **Body Styles**: 11 (`Hatch`, `Coupe`, `Muscle`, `Supercar`, `Wagon`, `Truck`, `Roadster`, `JDM_Widebody`, `ProMod`, `Euro_GT`, `Porsche911`)
- **Iconic Cars**: 
  - `eclipse_gsx_99` — Fast & Furious livery
  - `skyline_r34_2f` — 2F2F R34
  - `rx7_veilside_06` — Tokyo Drift Fortune  
  - `jesko_apex_24` — Koenigsegg Jesko Absolut
  - `m3_gtr_05` — BMW M3 GTR '05
- **Sound Profiles**: 7 engine voices (I4, I6, Boxer, Rotary, V8, V10, ProMod)

### UpgradesData.luau
- **8 Categories**, 43 total parts:
  - Engine (turbo, supercharger, ECU tune)
  - Intake (air filter, supercharger)
  - Exhaust (manifold, cat-back, straight-pipe)
  - Turbo (wastegate, intercooler, boost controller)
  - Fuel (injectors, pump, tune)
  - Transmission (clutch, gear ratios, 2-Step)
  - Suspension (dampers, springs, camber)
  - Tires ( slicks, drag radials, underglow)

### CosmeticsData.luau
- **Paint Types**: Metallic, Pearl, Matte, Chrome
- **Rims**: 300+ designs with colorable faces/treads
- **Liveries**: 11 iconic designs including 5 famous real cars above
- **Special Effects**: RGB underglow bars, tire smoke color, exhaust flame color

### TracksData.luau  
6 Biome Tracks (up to 1 mile / 5,280 studs):
| Track | Biome | Distance | Weather |
|-------|-------|----------|---------|
| Alpine Highway | Mountain | 1 mile | Snow, fog |
| Harbor Docks | Industrial | Custom | Rain |
| Tokyo Express | City | 0.75 mile | Clear |
| Coastal Bridge | Coastal | 0.6 mile | Clear |
| Pro Dragway | Desert | 0.8 mile | Clear |
| Salt Flats | Desert | 1 mile | Dust |

---

## Core Systems

### ProfileService.luau — DataStore Persistence
- **Schema v2** → **Schema v3** with per-car `GarageSlot` array
- Lossless `v1→v2` migration
- Atomic `UpdateAsync` saving with dirty flag tracking
- Background autosave every 30 seconds

### ShopService.luau — Dealership & Inventory
- `BuyUpgrade` — Server-authoritative inventory addition only
- `EquipUpgrade` — Installs parts onto owned car
- `SellCar` — 60% car + 50% parts refund (with boss trophy guard)
- **Boss Exclusive Lock Guard** — Pink-Slip cars cannot be sold

### PvPService.luau — Real-Time Online PvP (Implemented)
- **Quick Play Matchmaking**: Expanding Car Rating & ELO windows, wager-tier matching, track/distance preference resolution, plus Solo/Studio Practice Rival fallback
- **Roblox Friend List**: In-Server Friends (instant Challenge), Other-Server Friends (`TeleportToPlaceInstance` Join Server), Online Roblox Friends (`SocialService:PromptGameInvite`), and Offline roster
- **Direct & Friend Challenges**: 30s expiration, global incoming challenge banner, atomic escrowed cash wagers (refunded on early cancel/draw)
- **Synced Race & 20Hz Telemetry**: `workspace:GetServerTimeNow()` synchronized Burnout & Christmas Tree, validated 20Hz opponent telemetry relay with 60fps client interpolation, anti-cheat ET validation, K=32 ELO with hourly pair cap, and rage-quit forfeit protection

### TournamentService.luau — 8-Car Bracket
- 3-round knockout (QF → SF → Finals)
- Entry fee deduction
- AI-vs-AI heat simulation
- Prize pool & bonus crate payouts

### StoryService.luau — Story Mode
- 5 chapters, 32 events ("Street to Apex")
- Prestige challenge type validations
- Best-of-3 Boss battles
- Reputation & track unlocks
- One-time Pink-Slip car grants

### RetentionService.luau — Growth Systems
| System | Description |
|--------|-------------|
| Onboarding | Fast-start 3-screen tutorial |
| Playtime Gifts | Scheduled rewards |
| 7-Day Streak | Calendar login bonus |
| Daily Contracts | 3x3 task cards, 3-free-key bonus |
| Promo Codes | Redeemable currency |
| Friend Co-Play | +15% bonus |
| Season Pass | 20-tier Apex Pass |
| Win Streaks | Consecutive race bonus |

### MonetizationService.luau — Fair Robux Economy
- **3 Gamepasses**: XP Boost, VIP Perks, Creator Support
- **10 Dev Products**: Crate packs, upgrade bundles, season tiers
- **Mystery Crate System**: 100% transparent drop odds
- **Studio Test Mode**: Safe QA without live transactions
- `ProcessReceipt` with idempotent deduplication
- Regional `PolicyService` compliance

### LeaderboardService.luau — Global Rankings (Phase 5)
- `OrderedDataStore` for live ELO rankings
- Community ghost replay integration
- Server Flex broadcasts for top10 updates

---

## Client Systems

### PixelWorld2D.luau — 2D Canvas Engine
Renders:
- Pixel Garage & Dyno Bay (animated rollers, `DYNOJET 2D` monitor)
- 6 Biome Drag Strips with parallax
- Pixel Christmas Tree, milestones, finish gantry
- 2D Pixel Car Shop Showroom (night-city backdrop)
- Main Menu 2-Car Attract Race

### InputResponsive.luau — Adaptive Controls
- Safe-area/notch insets for mobile
- Live detection: Keyboard / Touch / Gamepad  
- Xbox/PlayStation glyph badges
- HapticService rumble with adaptive strength

### SoundController.luau — Dynamic Audio
- 7 engine voice profiles with pitch scaling
- Menu attract music, shop silence
- Click SFX, rev limiter pops, 2-step antilag
- Turbo BOV flutter, tire screech, NOS loop
- Christmas tree tones, cash register SFX
- `[M]` mute toggle, `L3` global mute