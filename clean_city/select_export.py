"""Generate the resource whitelist for the active Web scene.
Godot's selected-resources export needs explicit script preload dependencies.
"""
from pathlib import Path
import json,re
root=Path(__file__).resolve().parents[1]
base=(root/"clean_city/web_presets.cfg").read_text()
paths={"res://scenes/MainCity.tscn"}
for folder,extensions in [
    ("clean_city",{".gd",".gdshader",".gltf",".glb",".tscn",".tres",".res"}),
    ("assets/characters",{".tscn",".glb",".gltf",".fbx",".tres",".res"})
]:
    for p in (root/folder).rglob("*"):
        if p.is_file() and p.suffix.lower() in extensions:
            paths.add("res://"+p.relative_to(root).as_posix())
# Keep old map scene out of the active pack.
paths.discard("res://clean_city/main.tscn")
paths.update("res://scripts/"+name for name in ("player.gd","mobile_controls.gd","corpse_avatar.gd"))
assert len(list((root/"clean_city/art").glob("*/mesh.gltf")))>=5
# Recursively include literal resource preloads, even when nested inside a script.
pending=list(paths)
while pending:
    res=pending.pop()
    p=root/res.removeprefix("res://")
    if not p.is_file():raise RuntimeError("Missing selected resource: "+res)
    if p.suffix in (".gd",".tscn",".tres",".gdshader"):
        for dep in re.findall(r'(?:preload\s*\(\s*|path\s*=\s*)"(res://[^"]+)"',p.read_text(encoding="utf-8")):
            if dep not in paths:
                paths.add(dep)
                pending.append(dep)
required={"res://clean_city/river.gdshader","res://clean_city/cloud.gdshader","res://clean_city/ground.gdshader","res://clean_city/water.gdshader"}
assert required<=paths,required-paths
line="export_files=PackedStringArray("+", ".join(json.dumps(p) for p in sorted(paths))+")"
base,n=re.subn(r'^export_files=.*$',lambda _:line,base,count=1,flags=re.M)
assert n==1
(root/"export_presets.cfg").write_text(base,encoding="utf-8")
print("WEB_EXPORT_RESOURCES",len(paths),flush=True)
for p in sorted(paths):
    if p.endswith(".gdshader"):print("WEB_EXPORT_SHADER",p,flush=True)
