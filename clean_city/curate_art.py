"""Select individual original art assets, NOT old placements or map scenes."""
from pathlib import Path
from urllib.parse import unquote
import json, shutil
from PIL import Image
root=Path(__file__).resolve().parents[1]
src=root/"Assets/MainCity"
dst=root/"clean_city/art"
dst.mkdir(parents=True,exist_ok=True)
# Use only these original families. No generic/ancient village trees or buildings.
groups={
 "house_a":["grassland_house01_","grassland_house01b_"],
 "house_b":["grassland_house02_","grassland_house02b_"],
 "gate":["mountainvillage_gate_01"],
 "tree_a":["sm_clifftop_birch_01","sm_pine_a"],
 "tree_b":["sm_pine_b","sm_pine_a"],
 "bush":["sm_bush_01a","sm_fern_01"],
 "rock":["sm_med_rock_02","sm_rock_02"],
 "flower":["sm_wildflowers1"],
 "wall":["castle_wall_4"],
 "tower":["castle_tower_5","castle_tower_2"],
 "shrine":["shrine_tower_02"],
 "lamp":["marshland_lamppost"],
 "brazier":["mountainvillage_brazier"],
 "crate":["crate_barrel_merged"],
 "well":["bb_well"],
 "cliff":["sm_starter_cliff_a","sm_starter_cliff_b"],
}
models=sorted((src/"Models").glob("*/mesh.gltf"))
stats={}
def local(model,uri):
    p=(model.parent/unquote(uri)).resolve()
    if not p.is_relative_to(src.resolve()) or not p.is_file():
        raise ValueError("missing or invalid file "+uri)
    return p
def texture(doc,model,slot):
    tex=doc["textures"][slot["index"]]
    idx=tex["source"]
    p=local(model,doc["images"][idx]["uri"])
    if p not in stats:
        with Image.open(p) as im:
            im=im.convert("RGBA"); im.thumbnail((80,80))
            pix=[(r,g,b) for r,g,b,a in im.getdata() if a>32]
        n=max(1,len(pix))
        pink=sum(r>165 and b>155 and g<85 and min(r,b)>g*1.7 for r,g,b in pix)/n
        stats[p]=(pink,len(pix))
    pink,visible=stats[p]
    if pink>0.12 or visible==0:
        raise ValueError("broken base color "+p.name)
    return idx,p
def inspect(model,role):
    doc=json.loads(model.read_text())
    if not doc.get("meshes"):
        raise ValueError("no mesh")
    if doc.get("extensionsRequired"):
        raise ValueError("required glTF extension")
    total=0
    for mesh in doc["meshes"]:
        for prim in mesh.get("primitives",[]):
            acc=doc["accessors"][prim["attributes"]["POSITION"]]
            total+=acc["count"]
            prim["attributes"].pop("COLOR_0",None)
    if total<50 or total>350000:
        raise ValueError("geometry outside budget")
    textures={}
    textured=0
    for mat in doc.get("materials",[]):
        pbr=mat.get("pbrMetallicRoughness",{})
        factor=pbr.get("baseColorFactor",[1,1,1,1])
        if factor[0]>0.65 and factor[2]>0.65 and factor[1]<0.25:
            raise ValueError("magenta base color")
        if role.startswith("house") and any(k in mat.get("name","").lower() for k in ("roof","tile","shingle")):
            factor=[min(1.0,factor[0]*1.13),factor[1]*0.80,factor[2]*0.70,factor[3]]
        clean={"name":mat.get("name","Stone"),"doubleSided":mat.get("doubleSided",False),"pbrMetallicRoughness":{"baseColorFactor":factor,"metallicFactor":0.0,"roughnessFactor":0.86}}
        if "baseColorTexture" in pbr:
            idx,path=texture(doc,model,pbr["baseColorTexture"])
            textures[idx]=path
            clean["pbrMetallicRoughness"]["baseColorTexture"]=pbr["baseColorTexture"]
            textured+=1
        elif role.startswith("house") and min(factor[:3])>0.95:
            raise ValueError("untextured white house surface")
        if mat.get("alphaMode","OPAQUE")!="OPAQUE":
            clean["alphaMode"]="MASK"
            clean["alphaCutoff"]=0.45
            clean["doubleSided"]=True
        mat.clear();mat.update(clean)
    if textured==0:
        raise ValueError("no real color texture")
    return doc,textures,total
manifest={}
for role,patterns in groups.items():
    candidates=[p for pat in patterns for p in models if pat in p.parent.name.lower()]
    errors=[]
    for model in candidates:
        try:
            doc,images,vertices=inspect(model,role)
            folder=dst/role
            folder.mkdir(exist_ok=True)
            for i,buf in enumerate(doc.get("buffers",[])):
                path=local(model,buf["uri"])
                name=f"geometry_{i}.bin"
                shutil.copyfile(path,folder/name);buf["uri"]=name
            # Rebuild the texture array so unused broken normal/emission images are not imported.
            keep=[]
            mapping={}
            for mat in doc.get("materials",[]):
                slot=mat["pbrMetallicRoughness"].get("baseColorTexture")
                if not slot: continue
                old=slot["index"]
                if old not in mapping:
                    t=doc["textures"][old]
                    idx=t["source"]
                    path=images[idx]
                    name=f"base_{len(keep)}.png"
                    with Image.open(path) as im:
                        im=im.convert("RGBA")
                        im.thumbnail((1024 if role.startswith("house") or role=="gate" else 512,)*2,Image.Resampling.LANCZOS)
                        im.save(folder/name)
                    mapping[old]=len(keep)
                    keep.append({"uri":name})
                slot["index"]=mapping[old]
            doc["images"]=keep
            doc["textures"]=[{"source":i} for i in range(len(keep))]
            doc.pop("extensionsUsed",None)
            doc.pop("extensions",None)
            (folder/"mesh.gltf").write_text(json.dumps(doc,separators=(",",":")))
            manifest[role]={"source":model.relative_to(src).as_posix(),"vertices":vertices}
            break
        except (ValueError,KeyError,IndexError,OSError,TypeError) as e:
            errors.append(str(e))
    if role not in manifest:
        print("ART_UNAVAILABLE",role,errors[:4])
for mandatory in ("house_a","house_b","gate","tree_a","tree_b"):
    if mandatory not in manifest:
        raise SystemExit("No quality-approved asset for "+mandatory)
(dst/"manifest.json").write_text(json.dumps(manifest,indent=2))
print("CURATED_ART",json.dumps(manifest))
# The original archive remains untouched; remove only the extracted temporary copy
# from the runner before importing Godot. Never remove any repository asset.
shutil.rmtree(src)
