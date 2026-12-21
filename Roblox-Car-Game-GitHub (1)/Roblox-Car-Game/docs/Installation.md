# Installation Guide — JG Motorsports

This project supports both **Rojo** syncing and **manual** copy-paste installation in Roblox Studio.

## Option A: Sync with Rojo (Recommended)

1. Install [Rojo 7.x](https://rojo.space/) (CLI and Roblox Studio plugin).
2. From the `Roblox-Car-Game/` folder, start the Rojo server:
   ```bash
   rojo serve default.project.json
   ```
3. Open your place in **Roblox Studio**, open the **Rojo** plugin, and click **Connect**.
4. Rojo syncs all 16 core scripts into:
   - `ReplicatedStorage` (`AdminConfig`, `JobConfig`, `DealershipConfig`)
   - `ServerScriptService` (`PlayerDataManager`, `DealershipServer`, `JobServer`, `CustomizationServer`, `CityBuilder`, `MainMenuServer`, `AdminServer`)
   - `StarterPlayer > StarterPlayerScripts` (`AdminClient`, `DealershipClient`, `CustomizationClient`, `JobClient`, `MainMenuClient`, `SettingsClient`)
   - `$ignoreUnknownInstances: true` is enabled on all services so your existing maps, car models, and Studio assets are **not** deleted.

## Option B: Manual Studio Installation

Copy each `.luau` file into its matching Roblox Studio service and script type:

| File | Studio Service | Script Type | Instance Name |
| --- | --- | --- | --- |
| `src/Shared/Config/AdminConfig.luau` | `ReplicatedStorage` | `ModuleScript` | `AdminConfig` |
| `src/Shared/Config/JobConfig.luau` | `ReplicatedStorage` | `ModuleScript` | `JobConfig` |
| `src/Vehicles/Configurations/DealershipConfig.luau` | `ReplicatedStorage` | `ModuleScript` | `DealershipConfig` |
| `src/Server/Data/PlayerDataManager.luau` | `ServerScriptService` | `ModuleScript` | `PlayerDataManager` |
| `src/Server/Economy/DealershipServer.server.luau` | `ServerScriptService` | `Script` | `DealershipServer` |
| `src/Server/Economy/JobServer.server.luau` | `ServerScriptService` | `Script` | `JobServer` |
| `src/Server/Vehicles/CustomizationServer.server.luau` | `ServerScriptService` | `Script` | `CustomizationServer` |
| `src/Server/Services/CityBuilder.server.luau` | `ServerScriptService` | `Script` | `CityBuilder` |
| `src/Server/Services/MainMenuServer.server.luau` | `ServerScriptService` | `Script` | `MainMenuServer` |
| `src/Server/Player/AdminServer.server.luau` | `ServerScriptService` | `Script` | `AdminServer` |
| `src/Client/Controllers/AdminClient.client.luau` | `StarterPlayer > StarterPlayerScripts` | `LocalScript` | `AdminClient` |
| `src/Client/UI/DealershipClient.client.luau` | `StarterPlayer > StarterPlayerScripts` | `LocalScript` | `DealershipClient` |
| `src/Client/UI/CustomizationClient.client.luau` | `StarterPlayer > StarterPlayerScripts` | `LocalScript` | `CustomizationClient` |
| `src/Client/UI/JobClient.client.luau` | `StarterPlayer > StarterPlayerScripts` | `LocalScript` | `JobClient` |
| `src/Client/UI/MainMenuClient.client.luau` | `StarterPlayer > StarterPlayerScripts` | `LocalScript` | `MainMenuClient` |
| `src/Client/UI/SettingsClient.client.luau` | `StarterPlayer > StarterPlayerScripts` | `LocalScript` | `SettingsClient` |

## A-Chassis Gauge Plugin (Manual Step for Both Options)

`src/Vehicles/Handling/JGMotorsportsGauge.client.luau` is **not** synced by Rojo.
1. For each A-Chassis car model in `ServerStorage > Vehicles`, expand `A-Chassis Tune > Plugins`.
2. Insert a `LocalScript` named `JGMotorsportsGauge` and paste the contents of `src/Vehicles/Handling/JGMotorsportsGauge.client.luau`.

## Required Studio Assets & Settings

1. **Enable API Services for DataStores:**
   - In Roblox Studio: **Home > Game Settings > Security > Enable Studio Access to API Services**.
   - Publish the place at least once for live DataStore persistence.
2. **Vehicles Folder:**
   - Create `ServerStorage > Vehicles` and add your A-Chassis car `Model`s.
   - Match the `ModelName` values in `DealershipConfig.luau` (`911`, `Toyota Supra GR 2024`, `Mercedes AMG E63 2018`, `2022 Bmw M3 G80 Competition`, `2013 Ford Mustang Shelby GT500`, `2023 Audi R8 GT`).
3. **Optional Folders:**
   - `ReplicatedStorage > CustomWheels` for custom rim/wheel models (`Stock OEM` works without this folder).
   - `ReplicatedStorage > VehiclePreviews` for dedicated showroom preview models.
4. **Optional Workspace Anchors:**
   - A `BasePart` named `Camera` in `Workspace` sets the opening main menu camera shot.
   - A `CustomizationShop` pad in `Workspace` anchors the workshop entry trigger.
5. **Bodykit Folder Convention (Optional):**
   - Inside a car model, add `Bodykits` and `Replace Stock Parts` sibling folders so equipping a kit hides stock parts non-destructively and `Stock Body` restores them.
