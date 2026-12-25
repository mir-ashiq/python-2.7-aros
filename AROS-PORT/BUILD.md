# BUILD.md — building Python 2.7.18 for AROS (i386 & x86_64)

Three build routes are supported/documented:

1. **Route A — cross build with the community toolchain image**
   (verified end-to-end in this port's preparation; produces the
   `python` interpreter for both targets).
2. **Route B — native build on AROS itself** (abc-shell + configure,
   following the original AROS Python 2.5.2 port process).
3. **Route C — integrated AROS build-system build** (contrib/
   development/python + mmakefile.src).

Route A was fully verified; the resulting binaries are also shipped in
`AROS-PORT/BINARIES/`.

---

## Route A — cross build with the community AROS toolchain

The AROS cross compilers used by the community are published as docker
images: `midwan/aros-compiler:i386-aros` (GCC 6.5.0, i386 ABIv0) and
`midwan/aros-compiler:x86_64-aros` (GCC 10.5.0, x86_64 ABIv11)
(repository: `BlitterStudio/aros-compiler-docker`). Each image contains
`/opt/aros-toolchain/` and the target's AROS SDK under
`/opt/aros-build/bin/<target>/AROS/Development`.

### A.1 Without docker (as done for this port)

The images can be unpacked without docker by pulling the layers through
the Docker Registry v2 API (`scripts/pull_docker_image.py` in the port's
tooling). The only fixups needed outside a container:

- The `collect-aros` linker wrapper inside
  `/opt/aros-toolchain/<target>-aros/bin/collect-aros` embeds absolute
  paths `/opt/aros-toolchain/<target>-aros-{ld,strip,objdump,nm}`. When
  the image is extracted anywhere else, re-point those four strings
  (same-length, NUL-padded in-place rewrite — see
  `scripts/patch_collect_aros.py`) and create matching symlinks, e.g.:

  ```sh
  ROOT=<path-to-extracted-image-rootfs>
  python3 scripts/patch_collect_aros.py \
      $ROOT/opt/aros-toolchain/i386-aros/bin/collect-aros \
      /home/<you>/ i386-aros
  ln -s $ROOT/opt/aros-toolchain/i386-aros-ld  /home/<you>/i386-aros-ld
  ln -s $ROOT/opt/aros-toolchain/i386-aros-strip /home/<you>/i386-aros-strip
  ln -s $ROOT/opt/aros-toolchain/i386-aros-objdump /home/<you>/i386-aros-objdump
  ln -s $ROOT/opt/aros-toolchain/i386-aros-nm /home/<you>/i386-aros-nm
  ```

- Inside docker these steps are not needed (paths already match).

### A.2 The build

```sh
cd aros-python-repo
# i386:
bash tools/aros-build.sh i386    \
    <repo>/python-2.7.18 <builddir-i386> \
    $ROOT/opt/aros-toolchain \
    $ROOT/opt/aros-build/bin/linux-i386/AROS/Development 2

# x86_64:
bash tools/aros-build.sh x86_64  \
    <repo>/python-2.7.18 <builddir-x86_64> \
    $ROOT64/opt/aros-toolchain \
    $ROOT64/opt/aros-build/bin/linux-x86_64/AROS/Development 2
```

`aros-build.sh` does exactly this (equivalently, by hand):

```sh
export CONFIG_SITE=<repo>/AROS-PORT/build/config.site.aros-i386
export PYTHON_FOR_BUILD=true          # static-only build; setup.py never runs
export PYTHON_FOR_REGEN=python3

CC="i386-aros-gcc --sysroot=<SDK>" \
AR=i386-aros-ar RANLIB=i386-aros-ranlib \
CFLAGS="-D__AROS__ -O2" \
LDFLAGS="-nix" \
./configure \
    --host=i386-aros --build=$(uname -m)-linux-gnu \
    --prefix=/usr \
    --with-threads \
    --disable-ipv6 \
    --disable-shared

cp <repo>/AROS-PORT/build/Setup.aros Modules/Setup
make -j2
```

Key parameters and their reasons:

| Parameter | Reason |
| --- | --- |
| `--host=<t>-aros` | AROS cross target (requires the configure.ac patch in this port). |
| `--with-threads` | AROSC provides pthreads (`libpthread.a`, pthread.h); the `thread` module and GIL are built in. |
| `--disable-ipv6` | AROSC has no `getaddrinfo()` (type exists, implementation does not — see PATCHES.md). The socket module uses `gethostbyname()` from bsdsocket. |
| `--disable-shared` + `Setup.aros` | All extension modules are linked statically into the interpreter (`*static*`); AROS dynamic loading of Python extensions is out of scope of this port, exactly as in the 2.5.2-era port and the MorphOS port. |
| `LDFLAGS=-nix` | AROS unix-style program startup (`nixmain.o`, `environ`, argv handling) — same choice as the 2.5.2-era AROS port. |
| `CFLAGS="-D__AROS__"` | Defines the guard used by all port patches. |
| `CONFIG_SITE=...` | Seeds every cross-undeterminable test with a value verified against the AROS SDK; all seeds are documented inline. |

### A.3 What the build produces

- `<builddir>/python` — the interpreter (AROS ELF, `OS/ABI: AROS`).
- The Python standard library to ship next to it is `python-2.7.18/Lib`
  (pure Python; no site-specific changes are required).

### A.4 Verification performed on the builds

- `make` completes with exit status 0 for both targets.
- `<target>-aros-nm python | grep ' U '` lists **no undefined symbols**
  for either target (the linker wrapper's own check is authoritative on
  i386; the x86_64 wrapper's check is silent, so it was verified manually).
- 61 built-in/extension modules are registered (init functions in the
  binary), matching `Modules/Setup.aros` + `Setup.config` entries.
- `file python` reports `ELF 32-bit LSB relocatable, Intel i386, version 1
  (AROS Research Operating System)` / `ELF 64-bit LSB relocatable, x86-64,
  version 1 (AROS Research Operating System), ABI Version 11`
  respectively.

### A.5 Deploying to an AROS system

Copy `python` plus `Lib/` to the target (e.g. `Python:` volume):

```
Python:
├── python
└── Lib/          (contents of python-2.7.18/Lib)
```

Run with `PYTHONHOME=<volume-path-of-python>` if the interpreter is not
started from its own directory. On AROS the interpreter is a static ELF
with no external shared-library dependencies; all AROS libraries
(dos.library, arosc.library, bsdsocket.library, pthreads, ...) are opened
by the AROS runtime at load time.

---

## Route B — native build on AROS itself

Follows the process of the original AROS Python 2.5.2 port (abc-shell on
the target). On an AROS system with the development tools installed
(gcc, collect-aros, abc-shell, make, coreutils, sed, grep, diffutils):

```sh
# in abc-shell (SYS:Development/bin/sh), inside the patched source tree:
./configure --prefix=/usr --with-threads --disable-ipv6 --disable-shared \
    LDFLAGS=-nix
cp ../AROS-PORT/build/Setup.aros Modules/Setup   # if not already copied
make
make install
```

Note: the config.site seeds are cross-build aids; on a native build
configure's tests run against the running system and produce the
platform-truthful pyconfig.h directly.

## Route C — AROS build-system integration (contrib/development/python)

Repository layout for the AROS tree:

```
contrib/development/python/
├── mmakefile.src                        <- from AROS-PORT/contrib-integration/
├── python-2.7.18/                       <- full patched tree (this repo)
│   └── AROS-PORT/
│       ├── pyconfig.h.aros-i386
│       ├── pyconfig.h.aros-x86_64
│       └── config.c
```

The mmakefile builds the interpreter for the target the AROS tree is
configured for (i386 or x86_64; it selects the matching pyconfig.h), with
the module set from the verified cross builds. The `FILES` list was
generated from the object lists of the verified cross builds.

**Status note (transparent):** the mmakefile follows current AROS
`%build_prog` conventions (modeled on workbench/tools mmakefiles) and
reuses the verified pyconfig/config.c/module file set, but it could not
be exercised inside a complete AROS build tree in the port's preparation
environment (see TEST_REPORT.md § "Hosted AROS attempt" for the exact
toolchain-generation mismatch encountered). It should be reviewed /
smoke-built in a working contrib tree before relying on it.

---

## Hosted AROS attempt (for the record)

Building AROS-hosted (`--target=linux-x86_64`) to run the test suite
natively was attempted with current AROS git: configure succeeds with
bison/flex/gawk/netpbm/mako available; ROM-level compilation then failed
because current AROS build passes the `-noposixc` compiler flag and links
against the current-generation linklibs (`-lposixc/-lstdcio/-lstdc`),
which the community cross-toolchain images' GCC 10.5 (older spec
generation: `-lstdlib/-lcrtprog/-lcrt`) does not accept/provide. A
matching-generation toolchain (built from the same AROS git) is required
for an in-tree hosted run; that exceeded this port's preparation
environment. Details preserved here so the next person with a full AROS
build tree can complete the in-tree validation quickly.
