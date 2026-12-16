"""Extract complete multi-volume source archive and generate placement index."""
from pathlib import Path
import json, shutil, subprocess, tempfile
root = Path(__file__).resolve().parents[1]
source = root / "SourceAssets/Maps/MainCity_Lv001_044"
first = source / "MainCity_Split.7z.001"
if not first.is_file():
    raise SystemExit("Missing archive .001")
parts = sorted(source.glob("MainCity_Split.7z.*"))
nums = [int(p.suffix[1:]) for p in parts]
if nums != list(range(1, len(nums)+1)):
    raise SystemExit("Archive parts have gaps")
exe = shutil.which("7z") or shutil.which("7zz")
if not exe:
    raise SystemExit("7-Zip CLI required")
subprocess.run([exe, "t", str(first)], check=True)
with tempfile.TemporaryDirectory() as tmp:
    subprocess.run([exe, "x", "-y", "-o"+tmp, str(first)], check=True)
    reports = list(Path(tmp).rglob("Split_Report.json"))
    if len(reports) != 1:
        raise SystemExit("Expected one Split_Report.json")
    src = reports[0].parent
    for folder in ("Models", "Textures", "Placement"):
        if not (src/folder).is_dir():
            raise SystemExit("Missing "+folder)
    cells = sorted(p.name for p in (src/"Placement").glob("cell_*.json"))
    if not cells:
        raise SystemExit("No placement cells")
    target = root/"Assets/MainCity"
    if target.exists():
        shutil.rmtree(target)
    shutil.copytree(src, target)
    (target/"Placement/index.json").write_text(json.dumps(cells), encoding="utf-8")
    print("Prepared", len(cells), "cells from", len(parts), "volumes")
