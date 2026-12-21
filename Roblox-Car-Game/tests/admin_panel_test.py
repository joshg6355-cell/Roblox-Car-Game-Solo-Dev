#!/usr/bin/env python3
"""Admin panel checks — permissions, action parity and HUD geometry.

Parses the real Luau sources, so a new admin action that forgets a permission
check, or a button moved into the SETTINGS button, fails here.

Run: python3 tools/admin_panel_test.py
"""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPTS = ROOT / "roblox/StarterPlayer/StarterPlayerScripts"
SERVER = ROOT / "roblox/ServerScriptService/AdminServer.server.luau"
CLIENT = SCRIPTS / "AdminClient.client.luau"
CONFIG = ROOT / "roblox/ReplicatedStorage/AdminConfig.luau"
SETTINGS = SCRIPTS / "SettingsClient.client.luau"

failures = []


def check(label, condition, detail=""):
    if condition:
        print(f"PASS  {label}")
    else:
        failures.append(label)
        print(f"FAIL  {label}")
        if detail:
            print(f"      {detail}")


def read(path):
    return path.read_text()


server_src = read(SERVER)
client_src = read(CLIENT)
config_src = read(CONFIG)
settings_src = read(SETTINGS)

# ============================================================================
# 1. PERMISSION MATRIX
# ============================================================================
features_block = re.search(r"AdminConfig\.Features = \{(.*?)\n\}", config_src, re.S)
check("AdminConfig declares a Features matrix", features_block is not None)

matrix = {}
if features_block:
    for name, owner, admin, mod in re.findall(
        r"(\w+) = \{ Owner = (true|false), Admin = (true|false), Mod = (true|false) \}",
        features_block.group(1),
    ):
        matrix[name] = {
            "Owner": owner == "true",
            "Admin": admin == "true",
            "Mod": mod == "true",
        }

check("matrix lists Money / Garage / Player / Access / Server",
      set(matrix) == {"Money", "Garage", "Player", "Access", "Server"}, str(sorted(matrix)))
check("Owner can use every tab", all(row["Owner"] for row in matrix.values()))
check("Access is Owner-only", matrix["Access"]["Admin"] is False
      and matrix["Access"]["Mod"] is False)
check("Mod gets Player tools only",
      matrix["Player"]["Mod"] is True
      and not matrix["Money"]["Mod"]
      and not matrix["Garage"]["Mod"]
      and not matrix["Server"]["Mod"])
check("Admin cannot manage access but can use money/cars",
      matrix["Money"]["Admin"] and matrix["Garage"]["Admin"]
      and not matrix["Access"]["Admin"])

# ============================================================================
# 2. ACTIONS: client and server agree
# ============================================================================
server_handlers = set()
server_handlers.update(re.findall(r"handlers\.(\w+) = function", server_src))
server_handlers.update(re.findall(r"function handlers\.(\w+)\(", server_src))
check("server registers handlers", len(server_handlers) >= 12, str(sorted(server_handlers)))

client_actions = set(re.findall(r'(?:runAction|InvokeServer)\("(\w+)"', client_src))
unknown = client_actions - server_handlers
check("every action the client sends exists on the server", not unknown, f"missing: {sorted(unknown)}")
check("client asks for state after actions", "refreshState" in client_src)

# ============================================================================
# 3. EVERY ACTION IS GUARDED
# ============================================================================
feature_for = re.search(r"local function featureFor\(action: string\): string(.*?)\nend", server_src, re.S)
check("server maps actions to features", feature_for is not None)
if feature_for:
    body = feature_for.group(1)
    mapped = set(re.findall(r'action == "(\w+)"', body))
    # Anything not named explicitly falls through to this default feature
    default_match = re.search(r'-- default ring\n\s*return "(\w+)"', body)
    default_match = default_match or re.search(r'\n\s*return "(\w+)"\s*$', body)
    default_feature = default_match.group(1) if default_match else None
    check("unmapped actions fall back to a real feature",
          default_feature in matrix, f"default {default_feature}")
    # Actions that only read data are allowed for any admin
    read_only = {"GetState"}
    unguarded = server_handlers - mapped - read_only
    check("no action bypasses a feature check",
          not unguarded or default_feature in matrix,
          f"unguarded: {sorted(unguarded)}")

check("dispatch checks canUse before running", 
      re.search(r"if not canUse\(caller, feature\) then", server_src) is not None)
check("dispatch rate-limits actions", "withinRateLimit(caller)" in server_src)
check("dispatch wraps handlers in pcall", re.search(r"pcall\(handlers\[action\], caller, payload\)", server_src) is not None)

# ============================================================================
# 4. AUTHORITY DETAILS
# ============================================================================
check("owner comes from the place creator", "game.CreatorType == Enum.CreatorType.User and game.CreatorId == player.UserId" in server_src)
check("owner can be pinned by UserId", "table.find(AdminConfig.OwnerUserIds, player.UserId)" in server_src)
check("Studio testing flag exists", "AdminConfig.StudioFullAccess and RunService:IsStudio()" in server_src)
check("a lower rank cannot act on a higher one",
      re.search(r"return callerLevel > AdminConfig\.rankLevel\(targetRank\)", server_src) is not None)
check("kick goes through canActOn",
      re.search(r"function handlers\.Kick.*?canActOn\(caller, target\)", server_src, re.S) is not None)
check("money is clamped to MaxCash", "amount > AdminConfig.MaxCash" in server_src)
# Regression guards for two Studio runtime bugs:
#  - makeChip/makeButton must receive UDim2 sizes, never UDim
#  - resolveTarget must take a UserId, never a Player object
check("resolveTarget takes a UserId",
      "local function resolveTarget(userId: any)" in server_src)
target_calls = [c.strip() for c in re.findall(r"resolveTarget\(([^)]*)\)", server_src)]
bad_targets = [c for c in target_calls if "payload.Target" not in c and "userId" not in c]
check("every handler resolves targets from payload.Target", not bad_targets, str(bad_targets))
check("access grants are validated to Admin/Mod", 'rank ~= "Admin" and rank ~= "Mod"' in server_src)
check("stored grants can never be Owner", 'if entry.Rank ~= "Owner" then' in server_src)
check("grants persist to a DataStore", "SetAsync(\"Grants\"" in server_src)
check("client never writes cash itself", "AddCash" not in client_src)
check("client trusts the server rank, not its own attribute",
      "InvokeServer()" in client_src and 'result.Rank or ""' in client_src)

# ============================================================================
# 5. UI GEOMETRY
# ============================================================================
def offset_size(src, name):
    m = re.search(rf"{name}\.Size = UDim2\.fromOffset\(([\d.]+), ([\d.]+)\)", src)
    return (float(m.group(1)), float(m.group(2))) if m else (None, None)


def position(src, name):
    """UDim2.new(xScale, xOffset, yScale, yOffset) -> (xScale, yScale, xOffset, yOffset)."""
    m = re.search(
        rf"{name}\.Position = UDim2\.new\((-?[\d.]+), (-?[\d.]+), (-?[\d.]+), (-?[\d.]+)\)", src
    )
    if not m:
        return (None,) * 4
    xs, xo, ys, yo = (float(g) for g in m.groups())
    return xs, ys, xo, yo


def rect(src, name):
    w, h = offset_size(src, name)
    ax, ay, ox, oy = position(src, name)
    if w is None or ax is None:
        raise SystemExit(f"{name} not found in source")
    return dict(name=name, ax=ax, ay=ay, ox=ox, oy=oy, w=w, h=h)


def pixels(r, width, height):
    return dict(name=r["name"], x=r["ax"] * width + r["ox"], y=r["ay"] * height + r["oy"],
                w=r["w"], h=r["h"])


def overlaps(a, b, gap=0.0):
    return (a["x"] < b["x"] + b["w"] + gap and b["x"] < a["x"] + a["w"] + gap
            and a["y"] < b["y"] + b["h"] + gap and b["y"] < a["y"] + a["h"] + gap)


def describe(r):
    return f"{r['name']} [x {r['x']:.0f}..{r['x'] + r['w']:.0f}, y {r['y']:.0f}..{r['y'] + r['h']:.0f}]"


launcher = rect(client_src, "launcher")
settings = rect(settings_src, "settingsButton")
garage = rect(read(SCRIPTS / "DealershipClient.client.luau"), "spawnCarsToggle")

check("ADMIN button is hidden until the server grants a rank",
      "launcher.Visible = false" in client_src and "launcher.Visible = allowed" in client_src)
check("ADMIN matches the SETTINGS button width", launcher["w"] == settings["w"])
check("ADMIN shares the SETTINGS left margin", launcher["ox"] == settings["ox"])
check("ADMIN sits below SETTINGS",
      launcher["oy"] >= settings["oy"] + settings["h"],
      f"admin y={launcher['oy']:+.0f}, settings bottom={settings['oy'] + settings['h']:+.0f}")

for tag, width, height in [("phone", 375, 667), ("desktop", 1280, 720), ("short laptop", 1024, 600)]:
    l, s, g = (pixels(x, width, height) for x in (launcher, settings, garage))
    check(f"{tag}: ADMIN clears SETTINGS", not overlaps(l, s, 4), f"{describe(l)} vs {describe(s)}")
    check(f"{tag}: ADMIN clears MY GARAGE", not overlaps(l, g, 4), f"{describe(l)} vs {describe(g)}")
    check(f"{tag}: ADMIN stays on screen", l["y"] + l["h"] <= height)

m = re.search(r"cardConstraint\.MinSize = Vector2\.new\((\d+), (\d+)\)", client_src)
check("panel declares a minimum size", m is not None)
if m:
    check("panel fits a 375pt phone", int(m.group(1)) <= 360, f"min width {m.group(1)}")

check("panel is above the tuning workshop HUD", "GuiDisplayOrder = 130" in config_src)
check("panel closes on Escape and its keybind",
      "Enum.KeyCode.Escape" in client_src and "AdminConfig.PanelKey" in client_src)

# ============================================================================
# 6. ANNOUNCEMENTS REACH EVERYONE
# ============================================================================
check("announcement is broadcast to all clients", "announceRemote:FireAllClients" in server_src)
check("client shows the banner without needing admin",
      re.search(r"announceRemote\.OnClientEvent:Connect", client_src) is not None)
check("announcement is length-capped", "#message > 140" in server_src)

# ============================================================================
# 7. LIFECYCLE
# ============================================================================
check("rank attribute is published for the client", 'player:SetAttribute("JGAdminRank"' in server_src)
check("invisibility is restored when someone leaves", re.search(r"PlayerRemoving:Connect\(function\(player\)\s*restoreVisibility", server_src) is not None)
check("access list survives a rename", "entry.Name = player.Name" in server_src)
# The panel must HIDE inside the showroom / workshop focus modes: JGAdminGui
# must not be in either PROTECTED_FOCUS_GUIS table, and focus mode must skip
# only protected GUIs (so everything else, admin included, gets disabled).
for script_name in ("DealershipClient.client.luau", "CustomizationClient.client.luau"):
    focus_src = read(SCRIPTS / script_name)
    table_match = re.search(r"PROTECTED_FOCUS_GUIS = \{([^}]*)\}", focus_src)
    check(f"{script_name}: has a PROTECTED_FOCUS_GUIS table", table_match is not None)
    if table_match:
        protected_names = set(re.findall(r"^\s*(\w+) = true", table_match.group(1), re.M))
        check(f"{script_name}: JGAdminGui is NOT protected (hidden in focus mode)",
              "JGAdminGui" not in protected_names, str(sorted(protected_names)))
        check(f"{script_name}: expected HUDs stay protected",
              "JGMainMenuGui" in protected_names)
    check(f"{script_name}: focus mode disables unprotected ScreenGuis",
          "and not PROTECTED_FOCUS_GUIS[child.Name]" in focus_src)

check("AdminClient closes the panel when its ScreenGui is disabled",
      re.search(r'GetPropertyChangedSignal\("Enabled"\):Connect', client_src) is not None
      and "if not screenGui.Enabled and isOpen then" in client_src)
check("AdminClient refuses to open while the ScreenGui is hidden",
      "if open and not screenGui.Enabled then" in client_src)
check("AdminClient does not set Enabled = false on itself", "screenGui.Enabled = false" not in client_src)

print("ALL ADMIN PANEL CHECKS PASS" if not failures else f"{len(failures)} FAILURES")
sys.exit(0 if not failures else 1)
