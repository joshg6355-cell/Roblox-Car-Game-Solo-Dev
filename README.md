# JG Motorsports

An immersive open-world driving and roleplay experience featuring detailed vehicles, realistic driving mechanics, vehicle customization, dealerships, an interactive economy, and multiplayer gameplay.

> **Repository:** [`joshg6355-cell/Roblox-Car-Game`](https://github.com/joshg6355-cell/Roblox-Car-Game)  
> **Status:** Active development — 17 Luau scripts (`20,198` lines), Rojo-compatible (`default.project.json`).  
> **License:** [MIT](LICENSE)

---

## Table of Contents

- [Project Introduction](#project-introduction)
- [Detailed Game Description](#detailed-game-description)
- [Main Features](#main-features)
- [Vehicle Systems](#vehicle-systems)
- [Vehicle Customization](#vehicle-customization)
- [Dealership System](#dealership-system)
- [Economy and Money Systems](#economy-and-money-systems)
- [Multiplayer Functionality](#multiplayer-functionality)
- [Map and Environment](#map-and-environment)
- [Screenshot Gallery](#screenshot-gallery)
- [Technical Architecture](#technical-architecture)
- [Technologies Used](#technologies-used)
- [Installation Instructions](#installation-instructions)
- [How to Contribute](#how-to-contribute)
- [Development Roadmap](#development-roadmap)
- [Current Development Status](#current-development-status)

---

## Project Introduction

**JG Motorsports** is a Roblox Studio Luau car game organized for professional open-source collaboration, Rojo syncing, and direct manual installation. Every system described in this README reflects the actual scripts inside `src/`—no placeholder features or fabricated assets are claimed as finished.

> **Important note on Studio assets:** 3D car models (`ServerStorage > Vehicles`), custom wheel assets (`ReplicatedStorage > CustomWheels`), showroom preview models (`ReplicatedStorage > VehiclePreviews`), and core A-Chassis physics scripts are binary Roblox Studio assets and are **not** stored in this repository. See [Installation Instructions](#installation-instructions) and [PROJECT-REPORT.md](PROJECT-REPORT.md).

## Detailed Game Description

Players enter through a cinematic main menu and explore a procedurally built city with a consistent Obsidian & Crisp White UI. Starting with **$15,000**, players can select from five AFK jobs to earn paychecks and unlock higher job ranks, visit the dealership showroom to buy and manage cars inside a 3-column **MY GARAGE** interface, drive into the **3D Tuning Workshop** to customize paint, finishes, wheels, bodykits, stance, interior, and license plates, and save their progress automatically to Roblox DataStores.

## Main Features

| System | Scripts | Status |
| --- | --- | --- |
| **Main Menu & Opening Camera** | `MainMenuClient`, `MainMenuServer` | Implemented (uses `Workspace.Camera` `BasePart` when present) |
| **Dealership & Showroom** | `DealershipClient`, `DealershipServer`, `DealershipConfig` | Implemented (ProximityPrompt `E`, closes past 10 studs) |
| **3D Tuning Workshop** | `CustomizationClient`, `CustomizationServer`, `DealershipConfig` | Implemented (bottom-center `ENTER CUSTOMIZATION` prompt) |
| **AFK Job System** | `JobClient`, `JobServer`, `JobConfig` | Implemented (5 jobs, 6 ranks per job) |
| **Procedural City Builder** | `CityBuilder` | Implemented (generates runtime environment geometry) |
| **Shared Settings UI** | `SettingsClient`, `MainMenuClient` | Implemented (synced via `LocalPlayer` attributes) |
| **DataStore Persistence** | `PlayerDataManager`, `AdminServer` | Implemented (`DealershipPlayerData_v1`, `Version = 2`) |
| **A-Chassis Gauge & GPS Minimap** | `JGMotorsportsGauge` | Implemented (manual A-Chassis plugin) |
| **Owner-Gated Admin Panel** | `AdminClient`, `AdminServer`, `AdminConfig` | Implemented (`F2` / **ADMIN** button, hidden in focus modes) |

## Vehicle Systems

- **Configured Catalog (`src/Vehicles/Configurations/DealershipConfig.luau`):**
  - `porsche_911` — `911`
  - `supra_2024` — `Toyota Supra GR 2024`
  - `e63_2018` — `Mercedes AMG E63 2018`
  - `bmw_m3_2022` — `2022 Bmw M3 G80 Competition`
  - `mustang_gt500_2013` — `2013 Ford Mustang Shelby GT500`
  - `R8_2023` — `2023 Audi R8 GT`
- **Auto-Discovery:** Additional car `Model`s dropped into `ServerStorage > Vehicles` are automatically detected (2-second cache).
- **Spawning & Grounding (`DealershipServer`):**
  - One active spawned vehicle per player (`activeVehicles[player.UserId]`).
  - Bounding-box placement with 5-point raycast grounding (`RespectCanCollide = true`, `SPAWN_GROUND_CLEARANCE = 0.6`).
  - Auto-unanchoring (unless `KeepAnchored = true`), collision fallback (`ensureCarIsSolid`), and `watchForFalls` rescue checks.
- **A-Chassis Integration (`src/Vehicles/Handling/JGMotorsportsGauge.client.luau`):**
  - Custom gauge HUD and GPS minimap plugin intended for `[Car Model] > A-Chassis Tune > Plugins`.
  - Core A-Chassis physics/handling scripts are **not** included in this repo and must exist on your car models in Roblox Studio.

## Vehicle Customization

Accessible by driving onto the `CustomizationShop` pad and pressing `E` (or tapping / gamepad `X`) on the bottom-center `ENTER CUSTOMIZATION` prompt:

- **Paint & Finish:** 18 paint swatches plus gloss, metallic, and matte finishes.
- **Wheels:** `Stock OEM` plus auto-discovered models from `ReplicatedStorage > CustomWheels`, with wheel color selection.
- **Bodykits:** `Stock`, `StreetAero`, `TrackGT`, and `WidebodyPro`. Supports sibling `Bodykits` and `Replace Stock Parts` folders so stock parts are hidden non-destructively when a kit is equipped and restored on `Stock Body`.
- **Stance:** Suspension height, wheel offset, and camber adjustments.
- **Interior:** Color, material (`Leather`, `Alcantara`, `Carbon`), and ambient lighting (`Off`, `IceWhite`, `Cyan`, `Crimson`, and more).
- **License Plates:** Custom text (capped at 8 characters; server filters with `TextService:FilterStringAsync`), 6 styles (`ClassicWhite`, `ObsidianBlack`, `SunsetGold`, `JDMGreen`, `MidnightGold`, `CarbonRace`), X/Y/Z offsets, and tilt angle. Uses a built-in plate part if present, or mounts `AutoCustomLicensePlate` on the rear bumper via raycast.
- **Pricing:** Calculated server-side in `CustomizationServer`; players are only charged for changed options.

## Dealership System

- Opens via a `ProximityPrompt` (`E`) kiosk and automatically closes when walking more than 10 studs away.
- 3D showroom turntable preview with HUD focus mode (hides other HUDs, including `JGAdminGui`, while inside the Showroom or Workshop).
- Server-validated purchase, spawn, despawn, and sell actions (`DealershipRemotes`).
- **MY GARAGE** 3-column grid for managing owned vehicles.

## Economy and Money Systems

- **Starting Cash:** `$15,000` (`DealershipConfig.StartingCash`), tracked in `leaderstats.Cash`.
- **Vehicle Resale:** 80% refund on sold vehicles.
- **AFK Job Progression (`src/Shared/Config/JobConfig.luau`):** Five selectable jobs, each with 6 rank tiers unlocked from 0 to 40 saved minutes:

| Job | Starting Rank (0 min) | Top Rank (40 min) | Teleport Part |
| --- | --- | --- | --- |
| **Coffee House** (`CoffeeBarista`) | Dishwasher — `$350/min` | Cafe Owner — `$1,650/min` | `JobSpawn_CoffeeBarista` |
| **Pizza Place** (`PizzaPlace`) | Cashier — `$500/min` | Manager — `$2,300/min` | `JobSpawn_PizzaPlace` |
| **Luxury Valet** (`LuxuryValet`) | Lot Attendant — `$600/min` | Fleet Manager — `$2,750/min` | `JobSpawn_LuxuryValet` |
| **Auto Mechanic** (`AutoMechanic`) | Shop Apprentice — `$700/min` | Shop Director — `$3,100/min` | `JobSpawn_AutoMechanic` |
| **Police Department** (`PoliceDept`) | Cadet — `$850/min` | Chief of Police — `$3,600/min` | `JobSpawn_PoliceDept` |

- **Data Persistence:** Saved in Roblox DataStore `DealershipPlayerData_v1` (`Version = 2`) with retry loops, 60-second auto-save, wipe protection, and `BindToClose`. Admin access grants persist separately in `DealershipPlayerData_v1_AdminAccess_v1`.

## Multiplayer Functionality

- **Server-Authoritative Remotes:** Dedicated `RemoteEvent` / `RemoteFunction` folders (`DealershipRemotes`, `CustomizationRemotes`, `JobRemotes`, `AdminRemotes`, `MainMenuRemotes`) created at startup.
- **Text Filtering:** License plate text is filtered server-side via `TextService:FilterStringAsync`.
- **Moderation & Broadcasts:** Owner-gated admin panel supporting `Owner`, `Admin`, and `Mod` ranks, rate-limited actions, server announcements (`AdminAnnounce`), money grants, garage management, and time-of-day controls.
- **Per-Player Vehicle Ownership:** Enforces one active spawned vehicle per player (`activeVehicles[player.UserId]`).

## Map and Environment

- **`CityBuilder.server.luau`:** Procedurally builds city environment geometry at runtime inside `Workspace`.
- **Workspace Anchors (optional Studio parts):**
  - `Camera` (`BasePart`) — opening shot for the main menu.
  - `CustomizationShop` — drive-in pad for the 3D tuning workshop.
  - `JobSpawn_PizzaPlace`, `JobSpawn_AutoMechanic`, `JobSpawn_CoffeeBarista`, `JobSpawn_LuxuryValet`, `JobSpawn_PoliceDept` — job teleport targets.

## Screenshot Gallery

> **No screenshots have been added yet.** No fake or external images are included. Capture screenshots directly from Roblox Studio, save them inside `screenshots/`, and update the placeholders below.

### Map and Environment
- *Placeholder:* `screenshots/map-city-overview.png` — Overhead view of the generated city roads and buildings.
- *Placeholder:* `screenshots/map-main-menu.png` — Main menu opening camera shot.

### Vehicles
- *Placeholder:* `screenshots/vehicles-lineup.png` — Side-by-side view of the configured cars.
- *Placeholder:* `screenshots/vehicles-driving.png` — Vehicle on the road with the A-Chassis gauge HUD active.

### Dealership
- *Placeholder:* `screenshots/dealership-showroom.png` — Showroom turntable view with paint selector.
- *Placeholder:* `screenshots/dealership-garage.png` — 3-column **MY GARAGE** interface.

### Customization
- *Placeholder:* `screenshots/customization-workshop.png` — Car inside the black-floor 3D tuning workshop.
- *Placeholder:* `screenshots/customization-plates.png` — License plate text, style, offset, and tilt editor.

### Gameplay
- *Placeholder:* `screenshots/gameplay-jobs.png` — **JOB SELECTOR** and paycheck notification in-game.
- *Placeholder:* `screenshots/gameplay-multiplayer.png` — Multiple players driving together.

### User Interface
- *Placeholder:* `screenshots/ui-settings.png` — Shared settings panel (graphics, audio, FOV, camera motion).
- *Placeholder:* `screenshots/ui-admin.png` — Owner-gated admin panel (`F2`).

## Technical Architecture

Rojo (`default.project.json`) maps scripts flat into Roblox services so all existing `require()` and `WaitForChild()` calls work unchanged:

```text
Roblox-Car-Game/
├── README.md
├── LICENSE
├── PROJECT-REPORT.md
├── default.project.json
├── .gitignore
├── src/
│   ├── Client/
│   │   ├── Controllers/      # AdminClient
│   │   ├── UI/               # Dealership, Customization, Job, MainMenu, Settings UIs
│   │   ├── Camera/           # Reserved (.gitkeep)
│   │   └── Input/            # Reserved (.gitkeep)
│   ├── Server/
│   │   ├── Services/         # CityBuilder, MainMenuServer
│   │   ├── Data/             # PlayerDataManager
│   │   ├── Economy/          # DealershipServer, JobServer
│   │   ├── Vehicles/         # CustomizationServer
│   │   └── Player/           # AdminServer
│   ├── Shared/
│   │   ├── Modules/          # Reserved (.gitkeep)
│   │   ├── Config/           # AdminConfig, JobConfig
│   │   ├── Constants/        # Reserved (.gitkeep)
│   │   └── Utilities/        # Reserved (.gitkeep)
│   └── Vehicles/
│       ├── Handling/         # JGMotorsportsGauge (manual A-Chassis plugin)
│       ├── Suspension/       # Reserved (.gitkeep)
│       ├── Customization/    # Reserved (.gitkeep)
│       └── Configurations/   # DealershipConfig
├── docs/
│   ├── Features.md
│   ├── Development.md
│   ├── Installation.md
│   └── Systems.md
├── tests/                    # 8 offline Luau & Python test harnesses
└── screenshots/              # Add Roblox Studio screenshots here
```

See [docs/Systems.md](docs/Systems.md) for the complete remote endpoint table, DataStore schemas, and service mapping.

## Technologies Used

- **Language:** Luau (Roblox Studio)
- **Sync Tool:** [Rojo](https://rojo.space/) (`default.project.json`, compatible with Rojo 7.x)
- **Roblox Services:** `DataStoreService`, `TextService`, `Players`, `ReplicatedStorage`, `ServerStorage`, `ServerScriptService`, `StarterPlayer`, `Workspace`, `TweenService`, `ContextActionService`, `UserInputService`
- **Vehicle Framework:** A-Chassis (external Studio dependency; only the custom gauge plugin is included)
- **Offline Tooling:** Python 3 and Luau CLI test harnesses in `tests/`

## Installation Instructions

1. **Rojo Sync (Recommended):**
   ```bash
   cd Roblox-Car-Game
   rojo serve default.project.json
   ```
   Connect from the Rojo plugin in Roblox Studio. All 16 core scripts sync cleanly with `$ignoreUnknownInstances: true` so your Studio assets remain untouched.
2. **A-Chassis Gauge Plugin (Manual):** Copy `src/Vehicles/Handling/JGMotorsportsGauge.client.luau` into `[Car Model] > A-Chassis Tune > Plugins` as a `LocalScript`.
3. **Studio Setup:** Enable **Home > Game Settings > Security > Enable Studio Access to API Services**, add your A-Chassis cars under `ServerStorage > Vehicles`, and optionally add `ReplicatedStorage > CustomWheels` and `ReplicatedStorage > VehiclePreviews`.

Full step-by-step instructions (including manual copy-paste installation) are in [docs/Installation.md](docs/Installation.md).

## How to Contribute

1. Fork or clone this repository and create a feature branch.
2. Keep script names and Rojo service mappings aligned with `default.project.json` so `require()` and `WaitForChild()` references stay intact.
3. Avoid hardcoding secrets or adding fake/placeholder scripts to reserved folders.
4. Test gameplay changes directly in Roblox Studio (and run offline checks where applicable — see [docs/Development.md](docs/Development.md)).
5. Open a pull request describing what changed, how you verified it in Studio, and any remaining limitations.

## Development Roadmap

- [ ] Diagnose and confirm live **license plate persistence** in Roblox Studio (including `Motor6D`-welded built-in plates).
- [ ] Decide whether extra bodykit models inside each car's `Bodykits` folder (e.g., `LibertyWalk`) should be auto-discovered.
- [ ] Capture and commit real Roblox Studio screenshots for all six gallery categories.
- [ ] Verify driving physics, lighting, audio, and DataStore saves end-to-end in a live published place.
- [ ] Gradually modularize camera, input, and suspension helpers into the reserved `src/` folders when needed.

## Current Development Status

## Game Screenshots

### Vehicle Customization
[![Customization](Screenshots/Customization%20UI.png)](https://github.com/joshg6355-cell/Roblox-Car-Game-Solo-Dev/blob/main/Roblox-Car-Game/Screenshots/Customization%20UI.png)

### Dealership
[![Dealership](Screenshots/Dealership%20UI.png)](https://github.com/joshg6355-cell/Roblox-Car-Game-Solo-Dev/blob/main/Roblox-Car-Game/Screenshots/Dealership%20UI.png)

### Showroom
[![Showroom](Screenshots/Inside%20Dealer%20Showroom.png)](https://github.com/joshg6355-cell/Roblox-Car-Game-Solo-Dev/blob/main/Roblox-Car-Game/Screenshots/Inside%20Dealer%20Showroom.png)

### Vehicle Spawner
[![Spawner](Screenshots/Spawner%20UI.png)](https://github.com/joshg6355-cell/Roblox-Car-Game-Solo-Dev/blob/main/Roblox-Car-Game/Screenshots/Spawner%20UI.png)
**Active development.** All 17 Luau scripts are organized, free of duplicates, and free of deprecated `wait()`/`loadstring()`/`HttpService` calls. One verified bug (`#` stripped by client plate input filter in `CustomizationClient.client.luau`) and one offline test bug (`rawget` argument in `tests/plate_persistence_test.luau`) were fixed in this update. Visual layout, audio, driving physics, live DataStores, and `Motor6D` built-in license plates still require verification inside Roblox Studio. See [PROJECT-REPORT.md](PROJECT-REPORT.md) for the full audit.
