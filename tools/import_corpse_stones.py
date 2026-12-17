"""Reuse the actual CorpseWar path-stone assets, pinned to a source revision."""
from pathlib import Path
from urllib.request import urlopen, Request
import hashlib
from PIL import Image
root=Path(__file__).resolve().parents[1]
dest=root/"Assets/MainCity/SharedStone"
dest.mkdir(parents=True,exist_ok=True)
revision="609f117d184d982e8ada4ae5f13fa11f9e3c6145"
base=f"https://raw.githubusercontent.com/redfullmoon209-debug/CorpseWar/{revision}/AssetUploads/MainCity/"
files={
"PathRocks_Diffuse.png":"02bf5f5fdef2c7c0363b259254bb724284c24924",
"RockPath_Square_Small_1.gltf":"13903b9166efbbe6af1a76b0b7a0603caf0a70da",
"RockPath_Square_Small_1.bin":"e95e2137c275066e970c1e0dc88c4d595b19294d",
"RockPath_Square_Small_2.gltf":"4bfb9f10cb263586dc35b7841fe6d05288071fae",
"RockPath_Square_Small_2.bin":"83864d1fc082cbc97d8fd3933763274d9a3057c2",
"RockPath_Square_Wide.gltf":"0ec84790440029d9349fdd255201631e1d06a0a1",
"RockPath_Square_Wide.bin":"5efedd52a9ca244788fd8d01e8a4f0dc57ed3fdc",
"RockPath_Round_Wide.gltf":"4d6e6bd0c103008d43d960692db3098bc0b5c4fa",
"RockPath_Round_Wide.bin":"02e524ebbd346914d7dbf4b8d482478788f41ea9",
}
for name,sha in files.items():
    with urlopen(Request(base+name,headers={"User-Agent":"ThreeAges-build"}),timeout=60) as r:
        data=r.read()
    actual=hashlib.sha1(f"blob {len(data)}\0".encode()+data).hexdigest()
    if actual!=sha:
        raise RuntimeError(f"Source asset checksum mismatch: {name}")
    (dest/name).write_bytes(data)
with Image.open(dest/"PathRocks_Diffuse.png") as img:
    small=img.copy()
small.thumbnail((512,512),Image.Resampling.LANCZOS)
small.save(dest/"PathRocks_Diffuse.png")
print("CORPSEWAR_STONE_IMPORTED",len(files),"verified files at",revision)
