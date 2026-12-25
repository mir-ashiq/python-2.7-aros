# Python 2.7 core ported to AROS (i386 & x86_64 native)

This repository contains a port of the CPython **2.7.18 core to AROS**
for the native **i386 (ABIv0)** and **x86_64 (ABIv11)** targets, prepared
for the Power2People bounty *“Port Python 2.7 core to AROS”*.

## What this is

- `python-2.7.18/` — the full Python 2.7.18 source tree with the AROS
  port patches applied (all AROS-specific code is guarded with
  `#ifdef __AROS__`; see `AROS-PORT/PATCHES.md`).
- `patches/` — the cumulative patch against the pristine
  `Python-2.7.18.tgz` tarball, for people who prefer patching the
  upstream source themselves.
- `AROS-PORT/` — everything the port adds around the source tree:
  static module list (`build/Setup.aros`), per-target cross-compilation
  seeds (`build/config.site.aros-*`), verified generated
  configurations (`pyconfig.h.aros-*`, `config.c`) and the AROS
  build-system integration (`contrib-integration/mmakefile.src`).
- `tools/aros-build.sh` — one-command reproducible cross build
  (see `AROS-PORT/BUILD.md`).
- `AROS-PORT/TEST_REPORT.md` — verification results, the test-suite run
  protocol and the complete skip catalog.
- `AROS-PORT/BINARIES/` — ready-built interpreter binaries for both
  targets.

## Status (verified)

| Item | Result |
| --- | --- |
| Cross build for `i386-aros` (ABIv0, GCC 6.5.0) | **done, clean link, 0 undefined symbols** |
| Cross build for `x86_64-aros` (ABIv11, GCC 10.5.0) | **done, clean link, 0 undefined symbols** |
| Builtin/extension modules linked | 61 modules (see `AROS-PORT/build/Setup.aros`) |
| `sys.platform` / MACHDEP | `aros` |
| Threading (`thread`, GIL via AROSC pthreads) | built in |
| Sockets (`_socket` via bsdsocket, `select.select`) | built in (`-lnet`) |
| zlib, bz2, expat/`pyexpat`/`_elementtree` | built in |
| Test-suite execution inside AROS | **not executed in the preparation environment** — see `AROS-PORT/TEST_REPORT.md` for the run protocol and the exact state |

## Documentation

- `AROS-PORT/BUILD.md` — step-by-step build instructions (Docker-image
  cross toolchain route, native-on-AROS route, contrib-integration route).
- `AROS-PORT/PATCHES.md` — every source change vs upstream 2.7.18 and why.
- `AROS-PORT/TEST_REPORT.md` — verification record + test protocol + skip catalog.
- `AROS-PORT/SUBMISSION.md` — draft submission texts (AROS-Exec forum post and
  Power2People submission summary).

## Credits and references

- Upstream: CPython 2.7.18 (PSF license — the Python license terms apply
  to `python-2.7.18/` unchanged).
- Predecessor: the AROS Python 2.5.2 port by Stanislaw Szymczyk
  (`Python-2.5.2-aros.diff` in the AROS contrib mirror) — its
  `vfork`/`-nix`/`*static*` groundwork is carried forward here.
- MorphOS CPython port (yomgui) — referenced for Amiga-family porting
  patterns.
- Toolchains: the `BlitterStudio/aros-compiler` docker images
  (`midwan/aros-compiler:i386-aros`, `:x86_64-aros`).
