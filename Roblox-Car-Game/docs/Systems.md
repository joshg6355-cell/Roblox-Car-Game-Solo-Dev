# Systems Architecture — JG Motorsports

This document maps how scripts, services, remotes, and DataStores connect across the project.

## Service & Rojo Mapping

Rojo (`default.project.json`) maps scripts flat into their standard Roblox services so existing `require()` and `WaitForChild()` calls continue working without modification:

| Roblox Service | Mapped Instances | Repository Path |
| --- | --- | --- |
| `ReplicatedStorage` | `AdminConfig`, `JobConfig` | `src/Shared/Config/` |
| `ReplicatedStorage` | `DealershipConfig` | `src/Vehicles/Configurations/` |
| `ServerScriptService` | `PlayerDataManager` | `src/Server/Data/` |
| `ServerScriptService` | `DealershipServer`, `JobServer` | `src/Server/Economy/` |
| `ServerScriptService` | `CustomizationServer` | `src/Server/Vehicles/` |
| `ServerScriptService` | `CityBuilder`, `MainMenuServer` | `src/Server/Services/` |
| `ServerScriptService` | `AdminServer` | `src/Server/Player/` |
| `StarterPlayer.StarterPlayerScripts` | `AdminClient` | `src/Client/Controllers/` |
| `StarterPlayer.StarterPlayerScripts` | `DealershipClient`, `CustomizationClient`, `JobClient`, `MainMenuClient`, `SettingsClient` | `src/Client/UI/` |
| *(Manual A-Chassis Plugin)* | `JGMotorsportsGauge` | `src/Vehicles/Handling/` |

> `JGMotorsportsGauge.client.luau` is intentionally **excluded** from `StarterPlayerScripts` in `default.project.json`. It must be placed inside `[Car Model] > A-Chassis Tune > Plugins` in Roblox Studio.

## Remote Folders & Endpoints

Each server script creates its own folder under `ReplicatedStorage` at startup via `ensureRemote`:

| Folder | Remotes | Owner Script |
| --- | --- | --- |
| `DealershipRemotes` | `GetPlayerData`, `BuyVehicle`, `SellVehicle`, `SpawnVehicle`, `DespawnVehicle`, `OpenDealership` | `DealershipServer` |
| `CustomizationRemotes` | `EnterWorkshop`, `ExitWorkshop`, `WorkshopPrompt`, `EnterWorkshopRequest`, `ApplyCustomization` | `CustomizationServer` |
| `JobRemotes` | `GetJobData`, `SelectJob`, `JobPaycheckEvent` | `JobServer` |
| `AdminRemotes` | `AdminCheck`, `AdminAction`, `AdminEvent`, `AdminAnnounce` | `AdminServer` |
| `MainMenuRemotes` | `PlayGame` (`RemoteEvent`) | `MainMenuServer` |

## Data Persistence (DataStores)

- **Player Data (`PlayerDataManager.luau`)**
  - DataStore name: `DealershipPlayerData_v1`
  - Schema version: `Version = 2`
  - Stores cash (`leaderstats.Cash`, starting `$15,000`), owned vehicles, saved customizations, `VehiclePlates`, and `JobMinutes`.
  - Features: retry loops, 60-second auto-save, wipe protection, and `BindToClose` flush on server shutdown.
- **Admin Access (`AdminServer.server.luau`)**
  - DataStore name: `<DataStoreName>_AdminAccess_v1`
  - Persists granted ranks (`Owner`, `Admin`, `Mod`).

## Vehicle Spawn & Customization Pipeline

1. **Asset Lookup (`DealershipConfig`)**
   - Checks `ReplicatedStorage > VehiclePreviews` and `ServerStorage > Vehicles` for matching `ModelName` entries.
   - Looks up optional custom wheels in `ReplicatedStorage > CustomWheels`.
2. **Spawning (`DealershipServer`)**
   - Enforces one active vehicle per player (`activeVehicles[player.UserId]`).
   - Positions vehicles using bounding-box placement with 5-point raycast grounding (`RespectCanCollide = true`, `SPAWN_GROUND_CLEARANCE = 0.6`).
   - Unanchors vehicle parts unless opted out (`KeepAnchored = true`), runs collision fallback (`ensureCarIsSolid`), and attaches `watchForFalls` rescue checks.
   - Restores saved customizations and license plate settings after spawn.
3. **License Plates (`DealershipConfig.ApplyLicensePlate`)**
   - Uses a built-in plate part on the vehicle if found; otherwise mounts an `AutoCustomLicensePlate` on the rear bumper via raycast and welds it to `DriveSeat`.
   - Applies saved text, style color, X/Y/Z offsets, and tilt angle.
   - Uses `TextService:FilterStringAsync` on the server (`CustomizationServer`) before storing/broadcasting plate text.

## Client State Synchronization

- Main menu and in-game settings share state through `LocalPlayer` attributes:
  - `MenuGraphicsQuality`
  - `MenuMusicVolume`
  - `MenuSoundVolume`
  - `MenuCameraFOV`
  - `MenuCameraMotion`
- Showroom and Workshop focus modes hide overlapping HUD screens (including `JGAdminGui`) while active.

## Studio-Only Dependencies (Not in Repo)

The following binary assets are referenced by code and must exist in the Roblox Studio place file:
- `ServerStorage > Vehicles` — car `Model`s with matching names from `DealershipConfig.Vehicles`.
- `ReplicatedStorage > CustomWheels` — optional custom wheel models.
- `ReplicatedStorage > VehiclePreviews` — optional preview models for the showroom.
- **A-Chassis core scripts** (`A-Chassis Tune`, `Initialize`, etc.) inside each car model.
- Optional `Workspace` parts: a `BasePart` named `Camera` for the main menu shot, and a `CustomizationShop` pad for the workshop trigger.
