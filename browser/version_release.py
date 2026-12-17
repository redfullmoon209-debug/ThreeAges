"""Publish a versioned, self-contained web build; the root link remains stable."""
from pathlib import Path
import os, shutil, re
out=Path("build/web")
release="v"+os.environ["GITHUB_SHA"][:12]
if not re.fullmatch(r"v[0-9a-f]{12}",release):
    raise RuntimeError("Invalid build revision")
for name in ("index.html","index.pck","index.wasm"):
    if not (out/name).is_file() or (out/name).stat().st_size==0:
        raise RuntimeError("Missing web asset: "+name)
dest=out/release
dest.mkdir()
for f in list(out.iterdir()):
    if f!=dest:
        shutil.move(str(f),str(dest/f.name))
(dest/"version.txt").write_text(os.environ["GITHUB_SHA"]+"\n")
(out/"version.txt").write_text(os.environ["GITHUB_SHA"]+"\n")
(out/"index.html").write_text(f'<!doctype html><html lang="th"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><meta http-equiv="refresh" content="0;url=./{release}/"><title>ThreeAges</title></head><body><a href="./{release}/">เข้าเกมสามวัยพิชิตอสูร</a></body></html>',encoding="utf-8")
(out/".nojekyll").touch()
print("MOBILE_VERSIONED_RELEASE",release,"PCK_BYTES",(dest/"index.pck").stat().st_size)
