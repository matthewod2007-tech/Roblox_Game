# 03 - Workflows & Build Scripts

## Build Pipeline

### Primary Build
```powershell
powershell -ExecutionPolicy Bypass -File .\build_rbxlx.ps1
```

### Verification Build  
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\verify.ps1
```

## Rojo Configuration

`.rojo.json` or `default.project.json` defines the Roblox place manifest:
```json
{
  "name": "PixelDragRacer",
  "tree": {
    "$className": "DataModel",
    "ReplicatedStorage": { "$path": "src/ReplicatedStorage" },
    "ServerScriptService": { "$path": "src/ServerScriptService" },
    "StarterPlayer": { "$path": "src/StarterPlayer" }
  }
}
```

## Project Script Locations

| Script | Purpose | Path |
|--------|---------|------|
| `build_rbxlx.ps1` | Auto-discover .luau → build .rbxlx | Root |
| `verify.ps1` | Build + verify zero errors | `scripts/verify.ps1` |
| `default.project.json` | Rojo manifest for live-sync | Root |
| `Bootstrap.server.luau` | Avatar pad, player lifecycle | ServerScriptService |
| `Bootstrap.client.luau` | Entry point, load screens | StarterPlayerScripts |

## Development Cycle

1. Edit `.luau` files under `src/`
2. Run **verification** (build + lint)
3. Open `PixelDragRacer.rbxlx` in Roblox Studio
4. Test in Play Mode
5. Push to git when stable

## Git Status Files
```
M PROJECT_STATUS.md      # Keep updated after significant changes
M CHANGELOG.md           # Change log with timestamps
?? MonetizationData.luau # Newly added, not yet tracked
?? LeaderboardService.luau # Phase 5 addition
?? LiveOpsUI.luau        # Retail UI changes
```

## Common Tasks

### Add New Car
1. Edit `CarsData.luau` → add entry with stats
2. Add livery/paint to `CosmeticsData.luau` if needed  
3. Update `PixelCar2D.luau` with sprite frame if new body style
4. Rebuild and test in Studio

### Add New Track
1. Edit `TracksData.luau` → biome/weather/config
2. Update `TrackBuilder.luau` if procedural elements needed
3. Add parallax layers to `PixelWorld2D.luau`
4. Rebuild and test races

### Add Remote Function
1. Add to `GameServer.luau` (server)
2. Add to `GameConfig.luau` facade if data needed
3. Add client call site in `PixelCarClient.luau`
4. Rebuild and verify remote registration