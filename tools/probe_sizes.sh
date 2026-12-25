#!/bin/bash
# Probe true C type sizes for an AROS cross target using compile-only tests
# (negative-array trick). Usage: probe_sizes.sh <gcc> <sysroot>
set -u
GCC="${1:?gcc path}"
SYSROOT="${2:?sysroot path}"

probe_size() {
    local type="$1" size="$2"
    printf '#include <stdio.h>\n#include <sys/types.h>\n#include <time.h>\n#include <pthread.h>\n#include <wchar.h>\nchar probe_%s[(sizeof(%s)==%d) ? 1 : -1];\n' \
        "$(echo "$type" | tr ' ' '_')" "$type" "$size" > /tmp/probe_size.c
    if "$GCC" --sysroot="$SYSROOT" -D__AROS__ -c /tmp/probe_size.c -o /tmp/probe_size.o 2>/dev/null; then
        return 0
    else
        return 1
    fi
}

for type in int long "void *" short float double "long long" "long double" _Bool fpos_t size_t pid_t off_t time_t pthread_t wchar_t uintptr_t ssize_t uid_t; do
    found=""
    for size in 1 2 4 8 12 16; do
        if probe_size "$type" "$size"; then
            found="$size"
            break
        fi
    done
    printf '%-14s = %s\n' "$type" "${found:-UNKNOWN}"
done
