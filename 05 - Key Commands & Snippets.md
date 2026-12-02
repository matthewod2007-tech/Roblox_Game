# 05 - Key Commands & Snippets

## Shell Commands

### Build Rbxlx (Primary)
```powershell
powershell -ExecutionPolicy Bypass -File .\build_rbxlx.ps1
```

### Build + Verify
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\verify.ps1
```

### Git Status
```bash
git status
git diff
```

### Git Commit
```bash
git add .
git commit -m "your message"
git push
```

### Open Studio (if installed)
```powershell
Start-Process "C:\Program Files (x86)\Roblox\rbxexe\RobloxStudioBeta.exe" -ArgumentList "C:\Users\matth\projects\Roblox_Game\PixelDragRacer.rbxlx"
```

---

## Common Luau Snippets

### RemoteFunction Handler Template
```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remote = Instance.new("RemoteFunction")
Remote.Name = "MyRemote"
Remote.Parent = ReplicatedStorage

local function onServerInvoke(player, ...)
    -- Server-authoritative logic
    return result
end

Remote.OnServerInvoke = onServerInvoke
```

### Player Service Callback Template
```lua
-- Server side
local Players = game:GetService("Players")

Players.PlayerAdded:Connect(function(player)
    -- Initialize player data
end)

-- Client side  
local Players = game:GetService("Players")
local player = Players.LocalPlayer
```

### DataStore Save Pattern
```lua
local DataStoreService = game:GetService("DataStoreService")
local success, err = pcall(function()
    dataStore:SetAsync(player.UserId, playerData)
end)

if not success then
    warn("Failed to save:", err)
end
```

### UI Tween Fade Template
```lua
local TweenService = game:GetService("TweenService")

local tweenInfo = TweenInfo.new(
    0.3,
    Enum.EasingStyle.Quad,
    Enum.EasingDirection.Out
)

local tween = TweenService:Create(frame, tweenInfo, {BackgroundTransparency = 1})
tween:Play()
```

---

## File Quick Reference

| Purpose | File | Line Count |
|---------|------|------------|
| Main build script | `build_rbxlx.ps1` | ~40 |
| DataStore persistence | `ProfileService.luau` | ~200 |
| Shop/Inventory | `ShopService.luau` | ~150 |
| 2D Car Renderer | `PixelCar2D.luau` | ~500 |
| Physics Engine | `CarPhysics.luau` | ~180 |
| Main Game Loop | `PixelCarClient.luau` | ~120 |
| Race UI | `RaceHUD.luau` | ~250 |
| Garage UI | `GarageUI.luau` | ~300 |

---

## Current Context Cache

To reduce token usage, keep these facts in mind:
- Game is **100% 2D pixel art** (80×34 pixel grid)
- Uses **per-car GarageSlot array** in Schema v3
- **Gamepasses**: 3, **Dev Products**: 10
- **Story Mode**: 5 chapters, 32 events, 5 bosses
- **Current Phase**: 5 starting — PvP & Leaderboards