# 06 - Architecture Relationship Graph

```mermaid
graph TD
    Client[StarterPlayerScripts / PixelCarClient] --> World[PixelWorld2D (Canvas & Tracks)]
    Client --> UI[UI Systems: MainMenuUI, GarageUI, RaceHUD, DialogueUI, LiveOpsUI]
    Client --> Input[InputResponsive (Touch, Gamepad, KB)]
    Client --> Audio[SoundController (Engine voices, SFX)]

    World --> CarRenderer[PixelCar2D (34 cars, 10 body styles)]
    World --> Tracks[TracksData (6 biome tracks)]

    UI --> Shop[ShopService (Dealership & Parts)]
    UI --> Story[StoryService (Chapters & Bosses)]
    UI --> Tourney[TournamentService (8-Car Brackets)]
    UI --> Retention[RetentionService (Streaks & Contracts)]
    UI --> Monetization[MonetizationService (Passes & Crates)]

    Shop --> Profile[ProfileService (Schema v3 DataStore)]
    Story --> Profile
    Tourney --> Profile
    Retention --> Profile
    Monetization --> Profile

    Profile --> DataStore[(Roblox DataStoreService)]
```
