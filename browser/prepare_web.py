"""Prepare a lightweight private Chrome preview, never modify the PC build checkout."""
import json, math, sys
from pathlib import Path
from PIL import Image
root=Path(__file__).resolve().parents[1]
assets=root/"Assets/MainCity"
if sys.argv[1]=="pre":
    p=root/"project.godot"
    s=p.read_text().replace('"Forward Plus"','"GL Compatibility"').replace('renderer/rendering_method="forward_plus"','renderer/rendering_method="gl_compatibility"')
    p.write_text(s+'\ntextures/vram_compression/import_etc2_astc=true\n')
    count=0
    for image in (assets/"Textures").rglob("*"):
        if image.suffix.lower() not in (".png",".jpg",".jpeg",".webp"):
            continue
        with Image.open(image) as im:
            if max(im.size)<=512:
                continue
            result=im.copy()
        result.thumbnail((512,512),Image.Resampling.LANCZOS)
        result.save(image)
        count+=1
    print("WEB resized textures:",count)
elif sys.argv[1]=="post":
    index=assets/"Chunks/index.json"
    records=json.loads(index.read_text())
    def distance(r):
        return math.hypot(max(r["min"][0],-r["max"][0],0),max(r["min"][1],-r["max"][1],0))
    selected=[r for r in records if distance(r)<=110]
    if not selected:
        raise SystemExit("No city chunks found")
    index.write_text(json.dumps(selected))
    files=["res://scenes/main.tscn"]+[r["path"] for r in selected]
    # Godot's scene-only export did not include transitive GDScript preloads.
    for folder, pattern in (("scripts","*.gd"),("shaders","*.gdshader")):
        files.extend("res://"+f.relative_to(root).as_posix() for f in sorted((root/folder).rglob(pattern)))
    print("WEB explicitly selected scripts:",[f for f in files if f.endswith(".gd")])
    selected_config=", ".join(json.dumps(x) for x in files)
    preset=f'''[preset.0]

name="Web Preview"
platform="Web"
runnable=true
dedicated_server=false
custom_features=""
export_filter="resources"
export_files=PackedStringArray({selected_config})
include_filter="Assets/MainCity/Chunks/index.json"
exclude_filter="SourceAssets/*,Assets/MainCity/Placement/*"
export_path="build/web/index.html"
script_export_mode=2

[preset.0.options]

variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/export_icon=false
html/custom_html_shell=""
html/head_include=""
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
progressive_web_app/enabled=false
'''
    (root/"export_presets.cfg").write_text(preset)
    print("WEB central playtest chunks:",len(selected),"of",len(records))
else:
    raise SystemExit("Use pre or post")
