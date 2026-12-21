# Features — JG Motorsports

This document summarizes the verified gameplay and UI features implemented in the 17 Luau scripts in this repository.

## 1. Main Menu & Cinematic Camera Tour
- **Scripts:** `MainMenuClient.client.luau`, `MainMenuServer.server.luau`
- **Opening Shot:** Uses any `BasePart` named `Camera` in `Workspace` as the menu camera anchor when present.
- **Play Flow:** Fires `MainMenuRemotes.PlayGame` to the server when the player enters the game.
- **UI & Theme:** Obsidian and crisp white palette matching the rest of the game UI.
- **Live Settings:** Includes graphics quality, music volume, sound volume, camera FOV, and camera motion toggles synchronized via `LocalPlayer` attributes (`MenuGraphicsQuality`, `MenuMusicVolume`, `MenuSoundVolume`, `MenuCameraFOV`, `MenuCameraMotion`).

## 2. Dealership & Showroom
- **Scripts:** `DealershipClient.client.luau`, `DealershipServer.server.luau`, `DealershipConfig.luau`
- **Kiosk Access:** ProximityPrompt (`E`) opens the showroom and automatically closes if the player moves more than 10 studs away.
- **Showroom Display:** 3D turntable preview with 18 paint swatches and gloss, metallic, and matte finishes.
- **Vehicle Catalog:** 6 configured vehicles in `DealershipConfig.Vehicles`:
  - `porsche_911` — `911`
  - `supra_2024` — `Toyota Supra GR 2024`
  - `e63_2018` — `Mercedes AMG E63 2018`
  - `bmw_m3_2022` — `2022 Bmw M3 G80 Competition`
  - `mustang_gt500_2013` — `2013 Ford Mustang Shelby GT500`
  - `R8_2023` — `2023 Audi R8 GT`
  - Additional `Model` instances added to `ServerStorage > Vehicles` are auto-discovered (2-second cache).
- **Garage Management:** 3-column **MY GARAGE** grid for spawning, despawning, and selling owned vehicles (80% refund per `README.md`).
- **HUD Focus Mode:** Hides other HUD elements (including `JGAdminGui`) while inside the Showroom.

## 3. 3D Tuning Workshop
- **Scripts:** `CustomizationClient.client.luau`, `CustomizationServer.server.luau`, `DealershipConfig.luau`
- **Entry:** Drive-in `CustomizationShop` pad with a bottom-center `ENTER CUSTOMIZATION` prompt (`E`, tap, or gamepad `X`).
- **Environment:** Darkened black workshop floor and focused camera angles.
- **Customization Categories:**
  - **Paint & Finish:** Color swatches and finish options.
  - **Wheels:** `Stock OEM` plus auto-discovered custom wheel models from `ReplicatedStorage > CustomWheels`, with wheel color selection.
  - **Bodykits:** `Stock`, `StreetAero`, `TrackGT`, and `WidebodyPro`. Supports sibling `Bodykits` and `Replace Stock Parts` folders so stock parts are hidden non-destructively when a kit is equipped.
  - **Stance:** Suspension height, wheel offset, and camber.
  - **Interior:** Color, material (`Leather`, `Alcantara`, `Carbon`), and ambient lighting (`Off`, `IceWhite`, `Cyan`, `Crimson`, and others).
  - **License Plates:** Custom text (capped at 8 characters), style (`ClassicWhite`, `ObsidianBlack`, `SunsetGold`, `JDMGreen`, `MidnightGold`, `CarbonRace`), X/Y/Z position offsets, and tilt angle. Server filters text with `TextService:FilterStringAsync`.
- **Pricing:** Calculated and validated server-side; players are only charged for changed options.
- **HUD Focus Mode:** Hides other HUD elements (including `JGAdminGui`) while inside the Workshop.

## 4. AFK Job System
- **Scripts:** `JobClient.client.luau`, `JobServer.server.luau`, `JobConfig.luau`
- **Selectable Jobs (5):**
  - `PizzaPlace` — Pizza Place
  - `AutoMechanic` — Auto Mechanic
  - `CoffeeBarista` — Coffee House
  - `LuxuryValet` — Luxury Valet
  - `PoliceDept` — Police Department
- **Progression:** Delivers periodic paychecks via `JobPaycheckEvent` and tracks saved minutes per job (`JobMinutes`).
- **HUD Access:** Accessible via the **JOB SELECTOR** button.

## 5. Shared Settings UI
- **Script:** `SettingsClient.client.luau`
- Shares live state with `MainMenuClient` through `LocalPlayer` attributes so changes made in the main menu persist into gameplay and vice versa.

## 6. Procedural City Builder
- **Script:** `CityBuilder.server.luau`
- Generates runtime city environment geometry inside `Workspace`.

## 7. A-Chassis Gauge HUD & GPS Minimap
- **Script:** `JGMotorsportsGauge.client.luau` (placed in `src/Vehicles/Handling/`)
- Designed as an A-Chassis plugin under `[Car Model] > A-Chassis Tune > Plugins` rather than `StarterPlayerScripts`.
- Provides a custom gauge HUD and GPS minimap when driving equipped vehicles.

## 8. Owner-Gated Admin Panel
- **Scripts:** `AdminClient.client.luau`, `AdminServer.server.luau`, `AdminConfig.luau`
- Opens with `F2` or the **ADMIN** button (auto-hidden in Showroom/Workshop focus modes).
- Supports `Owner`, `Admin`, and `Mod` ranks with DataStore-persisted grants (`<DataStoreName>_AdminAccess_v1`).
- Includes money grants, garage management, player moderation tools, server broadcasts (`AdminAnnounce`), and time-of-day controls.
- All actions are rate-limited and permission-checked on the server.
