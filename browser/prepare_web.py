"""Mobile-first Web export: versioned self-contained city preview."""
import json, math, sys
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
    # Stable mobile preview: bundle all selected city scenes in the primary PCK.
    # The original remote-pack implementation remains in git history.
    for r in selected:
        r.pop("pack",None)
    index.write_text(json.dumps(selected))
    files=["res://scenes/main.tscn","res://Assets/MainCity/SharedStone/RockPath_Square_Small_1.gltf","res://Assets/MainCity/SharedStone/RockPath_Square_Small_2.gltf","res://Assets/MainCity/SharedStone/PathRocks_Diffuse.png"]
    for folder,pattern in (("scripts","*.gd"),("shaders","*.gdshader")):
        files.extend("res://"+f.relative_to(root).as_posix() for f in sorted((root/folder).rglob(pattern)))
    files.extend(r["path"] for r in selected)
    config.write_text(preset("Web Preview",files,"Assets/MainCity/Chunks/index.json"))
    print("MOBILE_BUNDLED_CITY_CHUNKS",len(selected))

else:
    raise SystemExit("Use pre or post")
