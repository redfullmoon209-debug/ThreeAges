from pathlib import Path
import csv,json,struct
root=Path(__file__).resolve().parents[1]
out=root/"build/asset-audit"
out.mkdir(parents=True,exist_ok=True)
rows=[]
for p in sorted(root.rglob("*")):
    if not p.is_file() or p.suffix.lower() not in (".glb",".gltf",".fbx",".obj") or any(x in p.parts for x in (".git",".godot","build")):continue
    row={"path":p.relative_to(root).as_posix(),"bytes":p.stat().st_size,"skins":None,"joints":None,"animations":None,"status":"requires import inspection"}
    try:
        if p.suffix.lower()==".gltf":d=json.loads(p.read_text(encoding="utf-8"))
        elif p.suffix.lower()==".glb":
            with p.open("rb") as f:
                assert f.read(12)[:4]==b"glTF"
                length,typ=struct.unpack("<II",f.read(8))
                assert typ==0x4e4f534a
                d=json.loads(f.read(length))
        else:
            rows.append(row);continue
        skins=d.get("skins",[])
        row.update(skins=len(skins),joints=max((len(s.get("joints",[])) for s in skins),default=0),animations=len(d.get("animations",[])),status="parsed")
    except Exception as e:row["status"]=str(e)
    rows.append(row)
with (out/"models.csv").open("w",newline="",encoding="utf-8") as f:
    w=csv.DictWriter(f,fieldnames=["path","bytes","skins","joints","animations","status"]);w.writeheader();w.writerows(rows)
summary={"models":len(rows),"skinned":[r for r in rows if r["skins"]],"unverified":[r["path"] for r in rows if r["skins"] is None]}
(out/"summary.json").write_text(json.dumps(summary,indent=2))
print("MODEL_AUDIT",json.dumps(summary),flush=True)
