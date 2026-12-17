"""Copy the original CorpseWar starter assets into the ThreeAges build workspace."""
from pathlib import Path
from urllib.request import urlopen,Request
from urllib.parse import quote
import hashlib,json
root=Path(__file__).resolve().parents[1]
manifest=json.loads((root/"assets/characters/corpsewar_manifest.json").read_text())
base="https://raw.githubusercontent.com/redfullmoon209-debug/CorpseWar/"+manifest["revision"]+"/"
for item in manifest["files"]:
    dst=root/"assets/characters/corpsewar"/item["dest"]
    dst.parent.mkdir(parents=True,exist_ok=True)
    with urlopen(Request(base+quote(item["source"]),headers={"User-Agent":"ThreeAges-build"}),timeout=90) as r:
        data=r.read()
    sha=hashlib.sha1(f"blob {len(data)}\0".encode()+data).hexdigest()
    if len(data)!=item["size"] or sha!=item["sha"]:raise RuntimeError("Asset checksum mismatch: "+item["source"])
    dst.write_bytes(data)
print("CORPSEWAR_AVATAR_FILES",len(manifest["files"]),flush=True)
