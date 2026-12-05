#!/usr/bin/env bash
set -euo pipefail
version="${1:?usage: scripts/build.sh v<version>}"
root="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$root/dist"
python3 - "$root" "$version" <<'PY'
import os, sys, zipfile
root, version = sys.argv[1:3]
src = os.path.join(root, "mods", "SD-KranesBiggerBackpacks")
out = os.path.join(root, "dist", f"SD-KranesBiggerBackpacks-{version}.zip")
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for d, _, files in sorted(os.walk(src)):
        for f in sorted(files):
            if f == "selftest.lua":
                continue
            p = os.path.join(d, f)
            z.write(p, os.path.join("SD-KranesBiggerBackpacks", os.path.relpath(p, src)))
print(out)
PY
