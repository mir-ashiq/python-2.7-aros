#!/bin/bash
# Cross-build Python 2.7.18 (AROS port) for i386 or x86_64 native AROS.
#
# Usage:
#   aros-build.sh <i386|x86_64> <srcdir> <builddir> <toolchain-bin-dir> <aros-sysroot> [makejobs]
#
# Environment assumptions:
#   - toolchain-bin-dir contains <target>-aros-gcc / -ar / -ranlib
#     (e.g. the BlitterStudio/midwan aros-compiler toolchain)
#   - aros-sysroot points at the target's AROS "Development" directory
#     (the SDK produced by an AROS build).
#   - The linker wrapper (collect-aros) must be able to find
#     <target>-aros-ld/-strip/-objdump: they are expected under the
#     toolchain dir; see scripts/patch_collect_aros.py when unpacking a
#     docker image outside /opt (BUILD.md explains the details).
#
# The script:
#   1. copies AROS-PORT/build/Setup.aros into <builddir>/Modules/Setup
#      (static module set — no dynamic extensions on AROS),
#   2. runs configure with the AROS config.site seeds,
#   3. runs make.
set -eu

TARGET="${1:?usage: aros-build.sh <i386|x86_64> <srcdir> <builddir> <tcbin> <sysroot> [jobs]}"
SRCDIR="$(cd "${2:?srcdir}" && pwd)"
BUILDDIR="${3:?builddir}"
TCBIN="${4:?toolchain bin dir}"
SYSROOT="$(cd "${5:?aros sysroot (Development dir)}" && pwd)"
JOBS="${6:-2}"

case "$TARGET" in
    i386)    TRIPLET=i386-aros ;;
    x86_64)  TRIPLET=x86_64-aros ;;
    *) echo "unsupported target: $TARGET (expected i386 or x86_64)" >&2; exit 1 ;;
esac

GCC="$TCBIN/$TRIPLET-gcc --sysroot=$SYSROOT"
AR="$TCBIN/$TRIPLET-ar"
RANLIB="$TCBIN/$TRIPLET-ranlib"

PORTDIR="$(cd "$(dirname "$0")/.." && pwd)"   # repo root (AROS-PORT/../)
SITE="$PORTDIR/AROS-PORT/build/config.site.aros-$TARGET"
SETUP="$PORTDIR/AROS-PORT/build/Setup.aros"

mkdir -p "$BUILDDIR/Modules"
cd "$BUILDDIR"

echo "== AROS Python 2.7 cross build: target=$TRIPLET sysroot=$SYSROOT =="

export PATH="$TCBIN:$PATH"
export CONFIG_SITE="$SITE"
export PYTHON_FOR_BUILD=true          # static-only build; setup.py never runs
export PYTHON_FOR_REGEN=python3

CC="$GCC" \
AR="$AR" RANLIB="$RANLIB" \
CFLAGS="-D__AROS__ -O2" \
LDFLAGS="-nix" \
"$SRCDIR/configure" \
    --host="$TRIPLET" \
    --build="$(uname -m)-linux-gnu" \
    --prefix=/usr \
    --with-threads \
    --disable-ipv6 \
    --disable-shared

cp "$SETUP" Modules/Setup

make -j"$JOBS"

echo "== build finished: $BUILDDIR/python =="
