"""Choose mobile texture resolution from actual placement and material usage.
Only up to 12 million extra source pixels above the old 256px policy.
Never upscale and never edit the source archive.
"""
import json, math
from pathlib import Path
from urllib.parse import unquote
from PIL import Image
from collections import Counter

def prepare_textures(assets):
    assets=assets.resolve()
    report=json.loads((assets/"Placement/material_repair.json").read_text())
    excluded=set(report.get("quarantined",{}))
    priority={}
    near={}
    for cell in (assets/"Placement").glob("cell_*.json"):
        for row in json.loads(cell.read_text()):
            name=row.get("asset","")
            m=row.get("matrix_column_major",[])
            if name in excluded or len(m)!=16:
                continue
            d=math.hypot(m[12],m[14])
            if d<=85:
                near[name]=min(d,near.get(name,float("inf")))
    for name,d in near.items():
        model=assets/name
        if not model.is_file():
            continue
        doc=json.loads(model.read_text())
        label=name.lower()
        if any(x in label for x in ("landscapecomponent","plazawater")):
            continue
        architecture=any(x in label for x in ("house","building","wall","gate","tower","temple","roof","bridge","pavilion","arch","fountain","statue","stair"))
        hero=d<=36 and architecture
        cap=1024 if hero else 512
        for mat in doc.get("materials",[]):
            pbr=mat.get("pbrMetallicRoughness",{})
            slot=pbr.get("baseColorTexture",{})
            try:
                tex=doc["textures"][slot["index"]]
                uri=doc["images"][tex["source"]]["uri"]
                p=(model.parent/unquote(uri)).resolve()
            except (KeyError,IndexError,TypeError):
                continue
            if not p.is_relative_to(assets/"Textures") or not p.is_file():
                continue
            rank=(0 if hero else 1 if architecture else 2,d)
            if p not in priority or rank<priority[p][0]:
                priority[p]=(rank,cap)
    all_images=sorted(p for p in (assets/"Textures").rglob("*") if p.suffix.lower() in (".png",".jpg",".jpeg",".webp"))
    caps={}
    extra=0
    budget=12_000_000
    def pixels(w,h,cap):
        s=min(1.0,cap/max(w,h))
        return max(1,round(w*s))*max(1,round(h*s))
    for p,(rank,cap) in sorted(priority.items(),key=lambda i:(i[1][0],str(i[0]))):
        with Image.open(p) as im:
            w,h=im.size
        for tier in ([1024,512] if cap==1024 else [512]):
            cost=pixels(w,h,tier)-pixels(w,h,256)
            if cost>0 and extra+cost<=budget:
                caps[p]=tier
                extra+=cost
                break
    counts=Counter()
    resized=0
    for p in all_images:
        cap=caps.get(p,256)
        with Image.open(p) as im:
            if max(im.size)>cap:
                result=im.copy()
            else:
                result=None
        if result is not None:
            result.thumbnail((cap,cap),Image.Resampling.LANCZOS)
            result.save(p)
            resized+=1
        counts[str(cap)]+=1
    summary={"tier_counts":dict(counts),"resized":resized,"extra_source_pixels":extra,"budget":budget,"prioritized_city_textures":len(caps)}
    (assets/"Placement/texture_quality.json").write_text(json.dumps(summary,indent=2))
    print("MOBILE_TEXTURE_QUALITY",json.dumps(summary),flush=True)
