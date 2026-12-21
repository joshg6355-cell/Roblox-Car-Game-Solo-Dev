# Development Guide — JG Motorsports

Guidelines for extending, testing, and verifying changes in this repository.

## Repository Layout

- `src/Client/`, `src/Server/`, `src/Shared/`, `src/Vehicles/` — All 17 Luau scripts, grouped by responsibility.
- Reserved empty folders (holding `.gitkeep` only): `src/Client/Camera`, `src/Client/Input`, `src/Shared/Modules`, `src/Shared/Constants`, `src/Shared/Utilities`, `src/Vehicles/Suspension`, `src/Vehicles/Customization`, and `screenshots/`. No stub scripts are placed there until needed.
- `tests/` — Offline Luau and Python verification harnesses copied from the workspace `tools/` directory.
- `default.project.json` — Rojo 7.x configuration mapping scripts flat into Roblox services.

## Adding a New Vehicle

1. Place the A-Chassis car `Model` inside `ServerStorage > Vehicles` in Roblox Studio.
2. Add an entry to `DealershipConfig.Vehicles` in `src/Vehicles/Configurations/DealershipConfig.luau` with a unique `Id` and exact `ModelName`.
   - Alternatively, models placed in `ServerStorage > Vehicles` without a config entry are auto-discovered (2-second cache).
3. Copy `src/Vehicles/Handling/JGMotorsportsGauge.client.luau` into `[Car Model] > A-Chassis Tune > Plugins` as a `LocalScript`.

## Adding a New Job

1. Add an entry to `src/Shared/Config/JobConfig.luau` with its `Id`, `Name`, `TeleportPartName`, and rank table (`Title`, `PayPerMinute`, `MinMinutes`).
2. `JobServer` and `JobClient` consume `JobConfig` automatically.

## Offline Verification

1. **Validate Rojo config JSON:**
   ```bash
   python3 -m json.tool default.project.json > /dev/null
   ```
2. **Compile check (requires standalone `luau-compile`):**
   ```bash
   find src -name '*.luau' -print0 | xargs -0 -n1 luau-compile --binary -o /dev/null
   ```
3. **Run offline plate persistence test (requires standalone `luau`):**
   ```bash
   python3 tests/run_plate_persistence_test.py
   ```

## Fixes Applied & Remaining Open Items

### Applied in This Update
- **`src/Client/UI/CustomizationClient.client.luau`:** Updated the plate input filter from `[^A-Z0-9 %-]` to `[^A-Z0-9 %-#]` so it matches `DealershipConfig.SanitizePlateText` and no longer strips `#`.
- **`tests/plate_persistence_test.luau`:** Fixed `rawget(node._props).Value = 0` to `rawget(node, "_props").Value = 0` (missing second argument in `createLeaderstats` mock).

### Still Open
1. **Live license plate persistence (awaiting Studio logs):** Studio Output lines starting with `[Dealership] Plate saved=`, `[Dealership] Restored plate on`, and `Loaded saved data for` are still needed to pinpoint why plates did not save in Studio.
2. **`Motor6D`-welded built-in plates:** The offline mock runtime does not simulate `Motor6D` joint physics, so that scenario is not verified offline.
3. **Bodykit auto-discovery:** Open design question on whether extra bodykit models (e.g., `LibertyWalk`) inside each car's `Bodykits` folder should be auto-discovered automatically.
4. **Studio-only verification:** Visual layout, lighting, audio, driving physics, and live DataStore behavior can only be verified inside Roblox Studio.
