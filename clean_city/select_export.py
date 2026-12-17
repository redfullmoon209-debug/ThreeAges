from pathlib import Path
import json
root=Path(__file__).resolve().parents[1]
base=(root/"clean_city/web_presets.cfg").read_text().replace("res://clean_city/main.tscn","res://scenes/MainCity.tscn")
paths=sorted((root/"clean_city/art").glob("*/mesh.gltf"))
assert len(paths)>=5
paths+=sorted(p for p in (root/"assets/characters").rglob("*") if p.is_file() and p.suffix.lower() in (".tscn",".glb",".gltf",".fbx",".tres",".res"))
extra=', "res://scripts/corpse_avatar.gd", '+", ".join(json.dumps("res://"+p.relative_to(root).as_posix()) for p in paths)
base=base.replace('"res://scripts/mobile_controls.gd")','"res://scripts/mobile_controls.gd"'+extra+')')
(root/"export_presets.cfg").write_text(base)
