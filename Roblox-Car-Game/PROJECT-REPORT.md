# Project Report — JG Motorsports (`Roblox-Car-Game`)

Comprehensive audit of the upgraded, GitHub-ready, Rojo-compatible repository for **JG Motorsports** (`https://github.com/joshg6355-cell/Roblox-Car-Game`).

## 1. Script Inventory & Counts

- **Total Luau scripts:** **17** (`20,198` total lines)
- **Rojo auto-synced scripts:** **16** (mapped flat into Roblox services in `default.project.json`)
- **Manual A-Chassis plugin scripts:** **1** (`JGMotorsportsGauge.client.luau`, intentionally excluded from `StarterPlayerScripts`)
- **Offline test harnesses in `tests/`:** **8** (`admin_panel_test.py`, `admin_ui_test.py`, `bodykit_stock_replace_test.luau`, `hud_layout_test.py`, `menu_camera_test.luau`, `plate_persistence_test.luau`, `run_plate_persistence_test.py`, `workshop_prompt_test.luau`)
- **Duplicate script names:** **0**

| Script | Type | Lines | Repository Path | Rojo Target |
| --- | --- | ---: | --- | --- |
| `AdminConfig.luau` | ModuleScript | 97 | `src/Shared/Config/AdminConfig.luau` | `ReplicatedStorage.AdminConfig` |
| `JobConfig.luau` | ModuleScript | 139 | `src/Shared/Config/JobConfig.luau` | `ReplicatedStorage.JobConfig` |
| `DealershipConfig.luau` | ModuleScript | 3,645 | `src/Vehicles/Configurations/DealershipConfig.luau` | `ReplicatedStorage.DealershipConfig` |
| `PlayerDataManager.luau` | ModuleScript | 748 | `src/Server/Data/PlayerDataManager.luau` | `ServerScriptService.PlayerDataManager` |
| `DealershipServer.server.luau` | Script | 1,082 | `src/Server/Economy/DealershipServer.server.luau` | `ServerScriptService.DealershipServer` |
| `JobServer.server.luau` | Script | 235 | `src/Server/Economy/JobServer.server.luau` | `ServerScriptService.JobServer` |
| `CustomizationServer.server.luau` | Script | 705 | `src/Server/Vehicles/CustomizationServer.server.luau` | `ServerScriptService.CustomizationServer` |
| `CityBuilder.server.luau` | Script | 691 | `src/Server/Services/CityBuilder.server.luau` | `ServerScriptService.CityBuilder` |
| `MainMenuServer.server.luau` | Script | 81 | `src/Server/Services/MainMenuServer.server.luau` | `ServerScriptService.MainMenuServer` |
| `AdminServer.server.luau` | Script | 789 | `src/Server/Player/AdminServer.server.luau` | `ServerScriptService.AdminServer` |
| `AdminClient.client.luau` | LocalScript | 1,475 | `src/Client/Controllers/AdminClient.client.luau` | `StarterPlayer.StarterPlayerScripts.AdminClient` |
| `DealershipClient.client.luau` | LocalScript | 2,729 | `src/Client/UI/DealershipClient.client.luau` | `StarterPlayer.StarterPlayerScripts.DealershipClient` |
| `CustomizationClient.client.luau` | LocalScript | 2,955 | `src/Client/UI/CustomizationClient.client.luau` | `StarterPlayer.StarterPlayerScripts.CustomizationClient` |
| `JobClient.client.luau` | LocalScript | 895 | `src/Client/UI/JobClient.client.luau` | `StarterPlayer.StarterPlayerScripts.JobClient` |
| `MainMenuClient.client.luau` | LocalScript | 1,613 | `src/Client/UI/MainMenuClient.client.luau` | `StarterPlayer.StarterPlayerScripts.MainMenuClient` |
| `SettingsClient.client.luau` | LocalScript | 937 | `src/Client/UI/SettingsClient.client.luau` | `StarterPlayer.StarterPlayerScripts.SettingsClient` |
| `JGMotorsportsGauge.client.luau` | LocalScript (Plugin) | 1,382 | `src/Vehicles/Handling/JGMotorsportsGauge.client.luau` | Manual: `[Car Model] > A-Chassis Tune > Plugins` |

## 2. Project Folder Structure

```text
Roblox-Car-Game/
├── README.md
├── LICENSE
├── PROJECT-REPORT.md
├── default.project.json
├── .gitignore
├── src/
│   ├── Client/{Controllers,UI,Camera,Input}
│   ├── Server/{Services,Data,Economy,Vehicles,Player}
│   ├── Shared/{Modules,Config,Constants,Utilities}
│   └── Vehicles/{Handling,Suspension,Customization,Configurations}
├── docs/{Features.md,Development.md,Installation.md,Systems.md}
├── tests/
└── screenshots/
```

## 3. Systems Identified

- **Main Menu & Opening Camera** (`MainMenuClient`, `MainMenuServer`, `MainMenuRemotes.PlayGame`)
- **Dealership & Showroom** (`DealershipClient`, `DealershipServer`, `DealershipConfig`, `DealershipRemotes`) — 6 configured vehicles + auto-discovery from `ServerStorage > Vehicles`
- **3D Tuning Workshop** (`CustomizationClient`, `CustomizationServer`, `DealershipConfig`, `CustomizationRemotes`) — paint, finishes, wheels, bodykits, stance, interior, license plates
- **AFK Job System** (`JobClient`, `JobServer`, `JobConfig`, `JobRemotes`) — 5 jobs (`CoffeeBarista`, `PizzaPlace`, `LuxuryValet`, `AutoMechanic`, `PoliceDept`), 6 ranks each (`0`–`40` min)
- **Procedural City Builder** (`CityBuilder`)
- **Shared Settings UI** (`SettingsClient`, synced with `MainMenuClient` via `LocalPlayer` attributes)
- **DataStore Persistence** (`PlayerDataManager` → `DealershipPlayerData_v1`, `Version = 2`; `AdminServer` → `DealershipPlayerData_v1_AdminAccess_v1`)
- **Owner-Gated Admin Panel** (`AdminClient`, `AdminServer`, `AdminConfig`, `AdminRemotes`)
- **A-Chassis Gauge HUD & GPS Minimap Plugin** (`JGMotorsportsGauge`)

## 4. Systems Verified (Static Checks)

- **Rojo JSON validity:** `default.project.json` parses cleanly (`python3 -m json.tool`).
- **Rojo path resolution:** All **16 / 16** `$path` entries exist.
- **`require()` target resolution:** `AdminConfig`, `DealershipConfig`, `JobConfig`, and `PlayerDataManager` all map directly to Rojo instances.
- **Duplicate check:** **0** duplicate `.luau` filenames across `src/`.
- **Security & hygiene scan across all 17 scripts:**
  - `loadstring(` calls: **0**
  - `HttpService` calls: **0**
  - Deprecated `wait(` calls: **0**
  - `TODO` / `FIXME` / `HACK` / `XXX` markers: **0**
  - `pcall(` usage present on DataStore/server scripts (`PlayerDataManager`: 3, `DealershipServer`: 11, `AdminServer`: 8, `CustomizationServer`: 7, `JobServer`: 1).
- **Bug fixes applied in this update:**
  1. `src/Client/UI/CustomizationClient.client.luau` line 2119 — changed plate input filter from `[^A-Z0-9 %-]` to `[^A-Z0-9 %-#]` to match `DealershipConfig.SanitizePlateText`.
  2. `tests/plate_persistence_test.luau` line 1058 — fixed `rawget(node._props).Value = 0` to `rawget(node, "_props").Value = 0`.
- **Parity note:** **16 / 17** scripts remain byte-identical (SHA-256) to `roblox/`; the 1 intentional diff is the `#` plate input filter fix in `Roblox-Car-Game/src/Client/UI/CustomizationClient.client.luau`.

## 5. Systems Requiring Additional Work & Reserved Folders

Reserved folders containing only `.gitkeep` (no fake placeholder scripts created):
- `src/Client/Camera/`
- `src/Client/Input/`
- `src/Shared/Modules/`
- `src/Shared/Constants/`
- `src/Shared/Utilities/`
- `src/Vehicles/Suspension/`
- `src/Vehicles/Customization/`
- `screenshots/`

## 6. Missing Assets & External Dependencies

These binary assets must exist in the Roblox Studio place file and are not tracked in Git:
- `ServerStorage > Vehicles` (car `Model`s matching `DealershipConfig.Vehicles[*].ModelName`)
- `ReplicatedStorage > CustomWheels` (optional custom rims/wheels)
- `ReplicatedStorage > VehiclePreviews` (optional showroom preview models)
- **A-Chassis core scripts** (`A-Chassis Tune`, `Initialize`, etc.) inside each car model
- Optional `Workspace` parts: `Camera` (`BasePart`), `CustomizationShop`, and job teleport parts (`JobSpawn_PizzaPlace`, `JobSpawn_AutoMechanic`, `JobSpawn_CoffeeBarista`, `JobSpawn_LuxuryValet`, `JobSpawn_PoliceDept`)

## 7. Known Bugs & Open Items

1. **Live license plate saving (unresolved):** Studio Output lines starting with `[Dealership] Plate saved=`, `[Dealership] Restored plate on`, and `Loaded saved data for` are still needed to pinpoint the live symptom.
2. **`Motor6D`-welded built-in plates (unverified offline):** The offline mock runtime in `tests/plate_persistence_test.luau` does not simulate `Motor6D` joint physics.
3. **Bodykit auto-discovery:** Open decision on whether extra bodykit models inside each car's `Bodykits` folder (e.g., `LibertyWalk`) should be auto-discovered automatically.
4. **No real screenshots yet:** `screenshots/` contains only `.gitkeep`; capture real Studio screenshots for the 6 README gallery categories.

## 8. Testing Status

| Check | Result |
| --- | --- |
| Static audit (17 scripts, remotes, DataStores, hygiene) | **PASS** |
| `default.project.json` JSON validation | **PASS** |
| Rojo `$path` & `require()` target checks | **PASS** (16 / 16 mapped, 0 missing) |
| Duplicate filename check | **PASS** (0 duplicates) |
| Offline `luau-compile` / `run_plate_persistence_test.py` | **NOT RE-RUN** — standalone Luau binary not present in `~/.cache/freecode-deps/` during this check |
| Live Roblox Studio test (physics, UI, audio, DataStores, Rojo sync) | **NOT RUN** — Roblox Studio is not available in this cloud workspace |

## 9. GitHub About Description & Upload Steps

**Recommended GitHub About Description (paste into GitHub → About → gear icon):**
> An immersive open-world driving and roleplay experience featuring detailed vehicles, realistic driving mechanics, vehicle customization, dealerships, an interactive economy, and multiplayer gameplay.

**Uploading the updated files to GitHub:**
1. Download `Roblox-Car-Game-GitHub.zip` from this workspace and extract it locally.
2. Open the extracted `Roblox-Car-Game/` folder and push its contents to `https://github.com/joshg6355-cell/Roblox-Car-Game` (via GitHub Desktop, `git add . && git commit && git push`, or GitHub web upload).
3. Update the repository's **About** description on GitHub with the text above.
