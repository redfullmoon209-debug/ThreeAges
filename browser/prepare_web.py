"""Mobile-first Web export: small boot pack plus downloadable map resource packs."""
import json, math, os, subprocess, sys
from pathlib import Path
from PIL import Image
root=Path(__file__).resolve().parents[1]
assets=root/"Assets/MainCity"
out=root/"build/web"
config=root/"export_presets.cfg"
mode=sys.argv[1]
def preset(name,files,include=""):
    selection=", ".join(json.dumps(x) for x in files)
    return f'''[preset.0]
name="{name}"
platform="Web"
runnable=true
dedicated_server=false
custom_features=""
export_filter="resources"
export_files=PackedStringArray({selection})
include_filter="{include}"
exclude_filter="SourceAssets/*,Assets/MainCity/Placement/*"
export_path="build/web/index.html"
script_export_mode=0

[preset.0.options]
variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=true
html/export_icon=false
html/custom_html_shell=""
html/head_include=""
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
progressive_web_app/enabled=false
'''
def distance(r):
    return math.hypot(max(r["min"][0],-r["max"][0],0),max(r["min"][1],-r["max"][1],0))
if mode=="pre":
    p=root/"project.godot"
    s=p.read_text().replace('"Forward Plus"','"GL Compatibility"').replace('renderer/rendering_method="forward_plus"','renderer/rendering_method="gl_compatibility"')
    if "textures/vram_compression/import_etc2_astc" not in s:
        s+='\ntextures/vram_compression/import_etc2_astc=true\n'
    p.write_text(s)
    count=0
    for image in (assets/"Textures").rglob("*"):
        if image.suffix.lower() not in (".png",".jpg",".jpeg",".webp"):
            continue
        with Image.open(image) as im:
            if max(im.size)<=256:
                continue
            result=im.copy()
        result.thumbnail((256,256),Image.Resampling.LANCZOS)
        result.save(image)
        count+=1
    print("MOBILE resized textures:",count)
elif mode=="post":
    index=assets/"Chunks/index.json"
    records=json.loads(index.read_text())
    selected=[r for r in records if distance(r)<=110]
    if not selected:
        raise SystemExit("No central-city chunks found")
    version=os.environ.get("GITHUB_SHA","local")[:12]
    # Nearby chunks share a pack; cap at two scenes per pack to limit stalls.
    selected.sort(key=lambda r:(distance(r),r["origin"][0],r["origin"][2]))
    pending=selected[:]
    packs=[]
    while pending:
        first=pending.pop(0)
        group=[first]
        if pending:
            nearest=min(pending,key=lambda r:math.hypot(r["origin"][0]-first["origin"][0],r["origin"][2]-first["origin"][2]))
            if math.hypot(nearest["origin"][0]-first["origin"][0],nearest["origin"][2]-first["origin"][2])<=75:
                pending.remove(nearest)
                group.append(nearest)
        filename=f"packs/{version}_{len(packs):03}.pck"
        for r in group:
            r["pack"]=filename
        packs.append({"file":filename,"scenes":[r["path"] for r in group]})
    index.write_text(json.dumps(selected))
    (root/".godot/mobile_packs.json").write_text(json.dumps(packs))
    files=["res://scenes/main.tscn","res://Assets/MainCity/SharedStone/RockPath_Square_Small_1.gltf","res://Assets/MainCity/SharedStone/RockPath_Square_Small_2.gltf","res://Assets/MainCity/SharedStone/PathRocks_Diffuse.png"]
    for folder,pattern in (("scripts","*.gd"),("shaders","*.gdshader")):
        files.extend("res://"+f.relative_to(root).as_posix() for f in sorted((root/folder).rglob(pattern)))
    config.write_text(preset("Web Preview",files,"Assets/MainCity/Chunks/index.json"))
    print("MOBILE boot resources:",files,"chunks:",len(selected),"remote packs:",len(packs))
elif mode=="packs":
    packs=json.loads((root/".godot/mobile_packs.json").read_text())
    original=config.read_text()
    (out/"packs").mkdir(parents=True,exist_ok=True)
    total=0
    try:
        for item in packs:
            config.write_text(preset("Mobile Map Pack",item["scenes"]))
            path=out/item["file"]
            subprocess.run(["godot","--headless","--path",str(root),"--export-pack","Mobile Map Pack",str(path)],check=True)
            size=path.stat().st_size
            total+=size
            print("REMOTE_PACK",item["file"],size,flush=True)
    finally:
        config.write_text(original)
    boot=(out/"index.pck").stat().st_size
    print("MOBILE_BOOT_PCK_BYTES",boot,"REMOTE_TOTAL_BYTES",total)
    if boot>20*1024*1024:
        raise SystemExit("Boot pack exceeds 20 MiB budget")
    if sum(p.stat().st_size for p in out.rglob("*") if p.is_file())>900*1024*1024:
        raise SystemExit("Website exceeds 900 MiB deployment budget")
else:
    raise SystemExit("Use pre, post or packs")
