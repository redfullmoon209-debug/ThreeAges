"""Repair clearly broken exported material inputs; leave original 7z untouched."""
from pathlib import Path
from urllib.parse import unquote
import json
from PIL import Image
root=Path(__file__).resolve().parents[1]/"Assets/MainCity"
report={"terrain_fallback":[],"pink_repairs":[],"terrain_materials":[]}
cache={}
def image_stats(path):
    if path in cache:
        return cache[path]
    try:
        with Image.open(path) as src:
            im=src.convert("RGBA")
            im.thumbnail((96,96))
            pixels=[(r,g,b) for r,g,b,a in im.getdata() if a>32]
        n=max(1,len(pixels))
        colored=sum(max(p)-min(p)>18 for p in pixels)/n
        pink=sum(r>160 and b>150 and g<100 and min(r,b)>g*1.6 for r,g,b in pixels)/n
        spread=max((sum(p)/3 for p in pixels),default=0)-min((sum(p)/3 for p in pixels),default=0)
        value=(colored,pink,spread)
    except Exception:
        value=(0,0,0)
    cache[path]=value
    return value
def texpath(doc,mat,model):
    try:
        tex=doc["textures"][mat["pbrMetallicRoughness"]["baseColorTexture"]["index"]]
        uri=doc["images"][tex["source"]]["uri"]
        return (model.parent/unquote(uri)).resolve()
    except (KeyError,IndexError,TypeError):
        return None
# Rebuild imported vegetation materials as simple glTF PBR inputs.
# Remove unsupported emissive/extension paths and vertex tint on plants only.
def rebuild_vegetation(doc,model,rel):
    plants=("tree","birch","pine","bush","fern","foliage","leaves")
    if not any(x in rel.lower() for x in plants):
        return False
    for mesh in doc.get("meshes",[]):
        for prim in mesh.get("primitives",[]):
            prim.get("attributes",{}).pop("COLOR_0",None)
    for mat in doc.get("materials",[]):
        name=mat.get("name","")
        lower=name.lower()
        pbr=mat.get("pbrMetallicRoughness",{})
        factor=pbr.get("baseColorFactor",[1,1,1,1])
        path=texpath(doc,mat,model)
        stats=image_stats(path) if path and path.is_file() else (0,0,0)
        bark=any(x in lower for x in ("bark","trunk","wood","branch"))
        leaf=not bark and (any(x in lower for x in ("leaf","leaves","foliage","needle","canopy","bush","fern","grass")) or mat.get("alphaMode","OPAQUE")!="OPAQUE")
        valid=bool(path and path.is_file() and stats[1]<0.08)
        if valid:
            try:
                with Image.open(path) as im:
                    im.verify()
            except Exception:
                valid=False
        pink_factor=factor[0]>0.45 and factor[2]>0.45 and factor[1]<min(factor[0],factor[2])*0.65
        clean={"name":name,"doubleSided":leaf,"pbrMetallicRoughness":{"metallicFactor":0.0,"roughnessFactor":0.92}}
        if valid:
            clean["pbrMetallicRoughness"]["baseColorTexture"]=pbr["baseColorTexture"]
            if pink_factor:
                factor=[1,1,1,1]
            clean["pbrMetallicRoughness"]["baseColorFactor"]=factor
            # Preserve alpha cutouts for foliage with an actual transparent source.
            if leaf:
                clean["alphaMode"]="MASK"
                clean["alphaCutoff"]=0.38
        else:
            clean["pbrMetallicRoughness"]["baseColorFactor"]=[0.25,0.14,0.065,1] if bark else [0.15,0.38,0.075,1]
            if leaf and path and path.is_file():
                # Preserve original leaf silhouette even if its RGB is unusable.
                try:
                    import os
                    from PIL import ImageOps
                    with Image.open(path) as src:
                        im=src.convert("RGBA")
                        alpha=im.getchannel("A")
                        gray=ImageOps.grayscale(im)
                        colored=ImageOps.colorize(gray,"#294716","#a6c65b").convert("RGBA")
                        colored.putalpha(alpha)
                        dst=path.with_name(path.stem+"_mobile_leaf.png")
                        colored.save(dst)
                    idx=len(doc.setdefault("images",[]))
                    doc["images"].append({"uri":os.path.relpath(dst,model.parent).replace(chr(92),"/")})
                    tx=len(doc.setdefault("textures",[]))
                    doc["textures"].append({"source":idx})
                    clean["pbrMetallicRoughness"]["baseColorTexture"]={"index":tx}
                    clean["pbrMetallicRoughness"]["baseColorFactor"]=[1,1,1,1]
                    clean["alphaMode"]="MASK"
                    clean["alphaCutoff"]=0.38
                except Exception:
                    pass
        mat.clear()
        mat.update(clean)
        report.setdefault("mobile_vegetation",[]).append({"asset":rel,"material":name,"original_texture":valid})
    return True

# Quarantine models in the generated playtest, never delete source archives.
# Generic/ancient village trees have repeatedly failed the visual repair pass.
def quarantine_reasons(doc,model,rel):
    low=rel.lower()
    if any(x in low for x in ("landscapecomponent","plazawater","fountain","waterjet","waterfall","waterstream")):
        return []
    reasons=[]
    if any(x in low for x in ("generic_tree","ancientvillage_tree")):
        reasons.append("suspect tree family: remove from preview instead of another tint repair")
    if "ancientvillage_building" in low:
        reasons.append("suspect village building family: quarantine until visual review")
    building=any(x in low for x in ("house","building","gazebo","pavilion","shelter","hut","market"))
    for mat in doc.get("materials",[]):
        name=mat.get("name","unnamed")
        pbr=mat.get("pbrMetallicRoughness",{})
        factor=pbr.get("baseColorFactor",[1,1,1,1])
        em=mat.get("emissiveFactor",[0,0,0])
        def pink(v):
            return len(v)>=3 and v[0]>0.65 and v[2]>0.65 and v[1]<0.25
        if pink(factor) or pink(em):
            reasons.append("magenta material: "+name)
        if "baseColorTexture" in pbr:
            path=texpath(doc,mat,model)
            if not path or not path.is_file():
                reasons.append("missing base texture: "+name)
                continue
            try:
                # Image statistics also inspect the actual pixel color, not only the filename.
                with Image.open(path) as im:
                    im.verify()
                colored,magenta,spread=image_stats(path)
                if magenta>0.18:
                    reasons.append("magenta base texture: "+name)
                if building and spread<3 and min(factor[:3])>0.85 and "alphaMode" not in mat:
                    reasons.append("suspect blank building texture: "+name)
            except Exception:
                reasons.append("unreadable base texture: "+name)
        elif building and min(factor[:3])>0.93 and not any(x in name.lower() for x in ("glass","metal","snow","plaster","white")):
            reasons.append("untextured white building material: "+name)
    return sorted(set(reasons))

repaired={}
for model in sorted((root/"Models").rglob("*.gltf")):
    doc=json.loads(model.read_text(encoding="utf-8"))
    rel=model.relative_to(root).as_posix()
    reasons=quarantine_reasons(doc,model,rel)
    if reasons:
        report.setdefault("quarantined",{})[rel]=reasons
        continue
    terrain="landscapecomponent" in rel.lower()
    vegetation=any(x in rel.lower() for x in ("tree","birch","pine","bush","fern","foliage"))
    valid_ground=False
    changed=False
    for mat in doc.get("materials",[]):
        pbr=mat.setdefault("pbrMetallicRoughness",{})
        factor=pbr.get("baseColorFactor",[1,1,1,1])
        path=texpath(doc,mat,model)
        color,pink,spread=image_stats(path) if path and path.is_file() else (0,0,0)
        if terrain:
            report["terrain_materials"].append({"asset":rel,"material":mat.get("name",""),"base_texture":str(path.relative_to(root)) if path and path.is_relative_to(root) else None,"colored_fraction":round(color,3),"spread":round(spread,1)})
            if color>0.06 and spread>12 and pink<0.4:
                valid_ground=True
        if not vegetation:
            continue
        bad_factor=factor[0]>0.6 and factor[2]>0.6 and factor[1]<0.3
        if bad_factor:
            pbr["baseColorFactor"]=[1,1,1,factor[3]] if path and color>0.05 and pink<0.4 else [0.30,0.52,0.16,factor[3]]
            changed=True
            report["pink_repairs"].append({"asset":rel,"material":mat.get("name",""),"kind":"factor"})
        if path and path.is_file() and pink>0.4 and path.is_relative_to(root):
            if path not in repaired:
                with Image.open(path) as src:
                    im=src.convert("RGBA")
                    px=im.load()
                    for y in range(im.height):
                        for x in range(im.width):
                            r,g,b,a=px[x,y]
                            if r>160 and b>150 and g<100 and min(r,b)>g*1.6:
                                v=(r+b)/510
                                px[x,y]=(int(65*v),int(135*v),int(40*v),a)
                    im.save(path.with_name(path.stem+"_repaired.png"))
                repaired[path]=path.with_name(path.stem+"_repaired.png")
            import os
            tex=doc["textures"][pbr["baseColorTexture"]["index"]]
            image_index=tex["source"]
            doc["images"][image_index]["uri"]=os.path.relpath(repaired[path],model.parent).replace(chr(92),"/")
            pbr["baseColorFactor"]=[1,1,1,factor[3]]
            changed=True
            report["pink_repairs"].append({"asset":rel,"material":mat.get("name",""),"kind":"texture"})
    if rebuild_vegetation(doc,model,rel):
        changed=True
    if terrain and not valid_ground:
        report["terrain_fallback"].append(rel)
    if changed:
        model.write_text(json.dumps(doc,separators=(",",":")),encoding="utf-8")
(root/"Placement/material_repair.json").write_text(json.dumps(report,indent=2),encoding="utf-8")
print("MATERIAL_REPAIR terrain_fallback=",len(report["terrain_fallback"])," pink=",len(report["pink_repairs"]))
print("Terrain material sample:",json.dumps(report["terrain_materials"][:5]))

print("MOBILE_VEGETATION_REBUILT",len(report.get("mobile_vegetation",[])))

print("CITY_QUARANTINED_ASSETS",len(report.get("quarantined",{})))
for asset,reasons in report.get("quarantined",{}).items():
    print("QUARANTINED",asset,"; ".join(reasons))
