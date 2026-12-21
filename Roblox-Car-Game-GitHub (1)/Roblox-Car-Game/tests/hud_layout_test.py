#!/usr/bin/env python3
"""HUD layout check for the in-game SETTINGS button.

Parses the real Luau scripts, so it fails if a button is moved into overlap.
Run: python3 tools/hud_layout_test.py
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPTS = ROOT / "roblox/StarterPlayer/StarterPlayerScripts"

failures = []


def check(label, condition, detail=""):
    if condition:
        print(f"PASS  {label}")
    else:
        failures.append(label)
        print(f"FAIL  {label}")
        if detail:
            print(f"      {detail}")


def read(name):
    return (SCRIPTS / name).read_text()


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
    return dict(
        name=r["name"],
        x=r["ax"] * width + r["ox"],
        y=r["ay"] * height + r["oy"],
        w=r["w"],
        h=r["h"],
    )


def overlaps(a, b, gap=0.0):
    return (
        a["x"] < b["x"] + b["w"] + gap
        and b["x"] < a["x"] + a["w"] + gap
        and a["y"] < b["y"] + b["h"] + gap
        and b["y"] < a["y"] + a["h"] + gap
    )


def describe(r):
    return f"{r['name']} [x {r['x']:.0f}..{r['x'] + r['w']:.0f}, y {r['y']:.0f}..{r['y'] + r['h']:.0f}]"


job_src = read("JobClient.client.luau")
dealership_src = read("DealershipClient.client.luau")
settings_src = read("SettingsClient.client.luau")
custom_src = read("CustomizationClient.client.luau")
menu_src = read("MainMenuClient.client.luau")

job = rect(job_src, "jobToggleButton")
garage = rect(dealership_src, "spawnCarsToggle")
settings = rect(settings_src, "settingsButton")
cash = rect(dealership_src, "hudCashFrame")
prompt = rect(custom_src, "entryPrompt")

check("SETTINGS matches the JOB SELECTOR width", settings["w"] == job["w"], f"{settings['w']} vs {job['w']}")
check("SETTINGS shares the JOB SELECTOR left margin", settings["ox"] == job["ox"])
check(
    "SETTINGS starts directly under the JOB SELECTOR",
    settings["oy"] >= job["oy"] + job["h"],
    f"settings y={settings['oy']:+.0f}, job bottom={job['oy'] + job['h']:+.0f}",
)
check("the gap under JOB SELECTOR is tight (<= 12px)", settings["oy"] - (job["oy"] + job["h"]) <= 12,
      f"gap {settings['oy'] - (job['oy'] + job['h']):.0f}px")

for tag, width, height in [("phone", 375, 667), ("desktop", 1280, 720), ("short laptop", 1024, 600)]:
    j, g, s, c, p = (pixels(x, width, height) for x in (job, garage, settings, cash, prompt))
    check(f"{tag}: SETTINGS clears MY GARAGE", not overlaps(s, g, 4), f"{describe(s)} vs {describe(g)}")
    check(f"{tag}: SETTINGS clears CASH BALANCE", not overlaps(s, c, 4), f"{describe(s)} vs {describe(c)}")
    check(f"{tag}: SETTINGS clears the workshop prompt", not overlaps(s, p, 6), f"{describe(s)} vs {describe(p)}")
    check(f"{tag}: SETTINGS stays on screen", s["x"] + s["w"] <= width and s["y"] + s["h"] <= height)
    check(f"{tag}: JOB SELECTOR sits above SETTINGS", j["y"] + j["h"] <= s["y"])

m = re.search(r"cardConstraint\.MinSize = Vector2\.new\((\d+), (\d+)\)", settings_src)
check("settings card declares a minimum size", m is not None)
if m:
    check("settings card fits a 375pt phone", int(m.group(1)) <= 360, f"min width {m.group(1)}")

shared = ["MenuGraphicsQuality", "MenuMusicVolume", "MenuSoundVolume", "MenuCameraFOV", "MenuCameraMotion"]
menu_attrs = set(re.findall(r'SetAttribute\("([\w]+)"', menu_src))
game_attrs = set(re.findall(r'SetAttribute\("([\w]+)"', settings_src))
for name in shared:
    check(f"menu writes {name}", name in menu_attrs)
    check(f"in-game settings writes {name}", name in game_attrs)

# The menu tour must honour the FIELD OF VIEW choice, and the in-game card must
# offer the same MOTION STYLE options.
check(
    "menu camera uses the chosen FOV",
    'shot.Fov or currentCameraFov' in menu_src,
)
check(
    "menu camera honours MOTION STYLE",
    'currentCameraMotion == "DYNAMIC"' in menu_src,
)
check(
    "in-game card offers MOTION STYLE",
    'addOptionRow("MOTION STYLE", { "SMOOTH", "DYNAMIC" }' in settings_src,
)
check(
    "in-game motion changes the speed FOV kick",
    'if currentCameraMotion == "DYNAMIC" then 16 else 7' in settings_src,
)

print("ALL HUD LAYOUT CHECKS PASS" if not failures else f"{len(failures)} FAILURES")
sys.exit(0 if not failures else 1)
