#!/usr/bin/env python3
"""Pull a Docker Hub image without docker: fetch layers via registry v2 API.

Usage: pull_docker_image.py <tag>
Downloads all layers of midwan/aros-compiler:<tag> and extracts them into a
rootfs directory. Resumable: already-complete layers are skipped.
"""
import glob
import json
import os
import shutil
import subprocess
import sys

IMAGE = "midwan/aros-compiler"
TAG = sys.argv[1] if len(sys.argv) > 1 else "i386-aros"
OUT = f"/home/z/my-project/work/docker-{TAG}"
REG = "https://registry-1.docker.io"
ACCEPT = ("application/vnd.oci.image.index.v1+json,"
          "application/vnd.docker.distribution.manifest.list.v2+json,"
          "application/vnd.oci.image.manifest.v1+json,"
          "application/vnd.docker.distribution.manifest.v2+json")

os.makedirs(OUT, exist_ok=True)


def get_json(url, token):
    cmd = ["curl", "-s", url]
    if token:
        cmd += ["-H", f"Authorization: Bearer {token}"]
    cmd += ["-H", f"Accept: {ACCEPT}"]
    out = subprocess.run(cmd, capture_output=True, text=True, check=True)
    return json.loads(out.stdout)


# 1. anonymous token
tok_raw = subprocess.run(
    ["curl", "-s",
     f"https://auth.docker.io/token?service=registry.docker.io&scope=repository:{IMAGE}:pull"],
    capture_output=True, text=True, check=True).stdout
token = json.loads(tok_raw)["token"]

# 2. manifest (follow index -> amd64)
man = get_json(f"{REG}/v2/{IMAGE}/manifests/{TAG}", token)
if "manifests" in man:
    json.dump(man, open(f"{OUT}/index.json", "w"), indent=1)
    sel = None
    for m in man["manifests"]:
        p = m.get("platform", {})
        if p.get("os") == "linux" and p.get("architecture") in ("amd64", "x86_64"):
            sel = m
            break
    if sel is None:
        sel = man["manifests"][0]
    print("selected platform:", sel.get("platform"))
    man = get_json(f"{REG}/v2/{IMAGE}/manifests/{sel['digest']}", token)
json.dump(man, open(f"{OUT}/manifest.json", "w"), indent=1)

layers = man["layers"]
total = sum(l.get("size", 0) for l in layers)
print(f"layers: {len(layers)}, total compressed size: {total/1e6:.1f} MB")
for i, l in enumerate(layers):
    print(f"  layer {i}: {l['digest'][:20]} {l.get('size',0)/1e6:.1f} MB {l.get('mediaType')}")

os.makedirs(f"{OUT}/layers", exist_ok=True)
for i, l in enumerate(layers):
    d = l["digest"]
    short = d.split(":")[1][:12]
    fn = f"{OUT}/layers/{i:02d}-{short}.bin"
    if os.path.exists(fn) and os.path.getsize(fn) == l.get("size"):
        print("skip (already complete):", fn)
        continue
    print("downloading", d)
    with open(fn, "wb") as f:
        subprocess.run(["curl", "-sL", "-H", f"Authorization: Bearer {token}",
                        f"{REG}/v2/{IMAGE}/blobs/{d}"],
                       stdout=f, check=True)
    got = os.path.getsize(fn)
    if got != l.get("size"):
        print(f"  WARNING: size mismatch got {got} expected {l.get('size')}")
    else:
        print("  ok:", got)

# 3. extract in order
root = f"{OUT}/rootfs"
os.makedirs(root, exist_ok=True)
for i, l in enumerate(layers):
    d = l["digest"]
    short = d.split(":")[1][:12]
    fn = f"{OUT}/layers/{i:02d}-{short}.bin"
    print("extracting", fn)
    media = l.get("mediaType", "")
    base = fn[:-4] + ".tar"
    if "zstd" in media:
        subprocess.run(["zstd", "-d", "-f", "-o", base, fn], check=True)
    elif "gzip" in media:
        subprocess.run(["gzip", "-dc", fn], stdout=open(base, "wb"), check=True)
    else:
        shutil.copy(fn, base)
    subprocess.run(["tar", "-xf", base, "-C", root], check=True)
    # whiteout handling
    for wh in glob.glob(f"{root}/**/.wh.*", recursive=True):
        name = os.path.basename(wh)
        base_dir = os.path.dirname(wh)
        if name == ".wh..wh..opq":
            for entry in os.listdir(base_dir):
                if not entry.startswith(".wh."):
                    p = os.path.join(base_dir, entry)
                    if os.path.isdir(p) and not os.path.islink(p):
                        shutil.rmtree(p, ignore_errors=True)
                    else:
                        try:
                            os.remove(p)
                        except OSError:
                            pass
        else:
            target = os.path.join(base_dir, name[4:])
            if os.path.isdir(target) and not os.path.islink(target):
                shutil.rmtree(target, ignore_errors=True)
            elif os.path.exists(target) or os.path.islink(target):
                try:
                    os.remove(target)
                except OSError:
                    pass
        os.remove(wh)

print("extracted to", root)
