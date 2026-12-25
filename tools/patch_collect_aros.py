#!/usr/bin/env python3
"""Binary-patch hardcoded /opt/aros-toolchain paths inside collect-aros.

The docker image toolchain has absolute paths baked into the stripped
collect-aros linker wrapper. We redirect them to /home/z/my-project/... by
in-place byte replacement (new path is shorter, padded with NULs).

Usage: patch_collect_aros.py <collect-aros-file> <new-prefix>
Default new-prefix: /home/z/my-project/
"""
import sys

fn = sys.argv[1]
prefix = sys.argv[2] if len(sys.argv) > 2 else "/home/z/my-project/"
target = sys.argv[3] if len(sys.argv) > 3 else "i386-aros"
OLD_PREFIX = "/opt/aros-toolchain/"

data = bytearray(open(fn, "rb").read())
count = 0
for tool in ("ld", "strip", "objdump", "nm"):
    old = (OLD_PREFIX + f"{target}-{tool}").encode()
    new = (prefix + f"{target}-{tool}").encode()
    if len(new) >= len(old):
        raise SystemExit(f"replacement too long for {tool}: {len(new)} >= {len(old)}")
    i = bytes(data).find(old)
    if i < 0:
        print(f"NOT FOUND (already patched?): {old.decode()}")
        continue
    # replace string + trailing NUL region
    region = len(old) + 1
    replacement = new + b"\x00" * (region - len(new))
    data[i:i + region] = replacement
    count += 1
    print(f"patched {old.decode()} -> {new.decode()} at offset {i}")
open(fn, "wb").write(bytes(data))
print(f"done, {count} paths patched")
