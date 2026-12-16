# Download Poly Haven assets (CC0). usage: ph_get.py model|texture <outdir> <res> id...
import json, os, sys, urllib.request
kind, out, res, ids = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
import subprocess
def get(url):
    return subprocess.run(["curl", "-sf", "--max-time", "180", url], check=True, capture_output=True).stdout
for aid in ids:
    files = json.loads(get(f"https://api.polyhaven.com/files/{aid}"))
    d = os.path.join(out, aid)
    os.makedirs(d, exist_ok=True)
    if kind == "model":
        g = files["gltf"][res]["gltf"]
        open(os.path.join(d, os.path.basename(g["url"])), "wb").write(get(g["url"]))
        for rel, inc in g["include"].items():
            p = os.path.join(d, rel)
            os.makedirs(os.path.dirname(p), exist_ok=True)
            open(p, "wb").write(get(inc["url"]))
    else:
        for key, name in (("Diffuse", "diff"), ("nor_gl", "nor_gl"), ("arm", "arm")):
            u = files[key][res]["jpg"]["url"]
            open(os.path.join(d, f"{aid}_{name}_{res}.jpg"), "wb").write(get(u))
    print("OK", aid, sum(os.path.getsize(os.path.join(r, f)) for r, _, fs in os.walk(d) for f in fs))
