#!/usr/bin/env python3
"""Run tools/plate_persistence_test.luau against the REAL shipped modules.

The Luau CLI gives every script its own sandboxed globals, so a test script
cannot `require` a module that relies on mocks installed by the test. This
runner wraps the real DealershipConfig and PlayerDataManager sources as
functions and injects them into the harness at the `-- @@INJECT_MODULES@@`
marker, then runs the result with the pinned luau binary.

Usage: python3 tools/run_plate_persistence_test.py
"""

import os
import stat
import subprocess
import sys
import urllib.request
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEPS = os.path.expanduser("~/.cache/freecode-deps")
LUAU = os.path.join(DEPS, "luau")
LUAU_VERSION = "0.673"
OUT = os.path.join(DEPS, "jg_plate_persistence_test.luau")

MODULES = [
    ("DealershipConfig", os.path.join(ROOT, "roblox", "ReplicatedStorage", "DealershipConfig.luau")),
    ("PlayerDataManager", os.path.join(ROOT, "roblox", "ServerScriptService", "PlayerDataManager.luau")),
]


def ensure_luau() -> None:
    if os.path.isfile(LUAU) and os.access(LUAU, os.X_OK):
        return
    os.makedirs(DEPS, exist_ok=True)
    url = f"https://github.com/luau-lang/luau/releases/download/{LUAU_VERSION}/luau-ubuntu.zip"
    archive = os.path.join(DEPS, f"luau-{LUAU_VERSION}.zip")
    print(f"Fetching pinned Luau {LUAU_VERSION} into {DEPS} ...")
    urllib.request.urlretrieve(url, archive)
    with zipfile.ZipFile(archive) as zf:
        zf.extractall(DEPS)
    for name in ("luau", "luau-compile", "luau-analyze"):
        path = os.path.join(DEPS, name)
        if os.path.isfile(path):
            os.chmod(path, os.stat(path).st_mode | stat.S_IXUSR)


def main() -> int:
    ensure_luau()
    harness_path = os.path.join(ROOT, "tools", "plate_persistence_test.luau")
    with open(harness_path, "r", encoding="utf-8") as fh:
        harness = fh.read()
    marker = "-- @@INJECT_MODULES@@"
    if marker not in harness:
        print("marker missing from harness", file=sys.stderr)
        return 2

    injected = []
    for name, path in MODULES:
        with open(path, "r", encoding="utf-8") as fh:
            source = fh.read()
        if not source.rstrip().endswith(f"return {name}"):
            print(f"{path} no longer ends with 'return {name}'", file=sys.stderr)
            return 2
        injected.append(f"{name} = (function()\n{source}\nend)()\n")
        if name == "DealershipConfig":
            injected.append('service("ReplicatedStorage")._children["DealershipConfig"] = DealershipConfig\n')
    combined = harness.replace(marker, "\n".join(injected), 1)

    os.makedirs(DEPS, exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as fh:
        fh.write(combined)

    proc = subprocess.run([LUAU, OUT], cwd=ROOT)
    return proc.returncode


if __name__ == "__main__":
    sys.exit(main())
