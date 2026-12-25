#!/usr/bin/env bash
# Audit AROSC function coverage: for every function that the cross
# configure run enabled in pyconfig.h, compile a tiny reference program
# with the SDK headers and -Werror=implicit-function-declaration to
# classify:
#   OK         - prototype visible, symbol links
#   NOLINK     - no such symbol in the SDK libraries
#   NOTIMPL    - symbol links but no prototype (AROCS "NOTIMPL" stub)
#
# Usage: arosc-audit.sh <pyconfig.h> <gcc> <sysroot>
set -u
PYCONFIG="${1:?pyconfig.h}"
GCC="${2:?gcc path}"
SYSROOT="${3:?sysroot}"

cat > /tmp/arosc_ref.c <<'EOF'
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <unistd.h>
#include <fcntl.h>
#include <signal.h>
#include <errno.h>
#include <time.h>
#include <sys/types.h>
#include <sys/stat.h>
#include <sys/time.h>
#include <sys/resource.h>
#include <sys/wait.h>
#include <sys/socket.h>
#include <sys/select.h>
#include <sys/ioctl.h>
#include <sys/utsname.h>
#include <dirent.h>
#include <utime.h>
#include <termios.h>
#include <grp.h>
#include <pwd.h>
#include <netdb.h>
#include <pthread.h>
#include <syslog.h>
int main(void) { return 0; }
EOF

ok=(); nolink=(); notimpl=()
for name in $(rg -o '^#define HAVE_[A-Za-z0-9_]+ 1' "$PYCONFIG" | sed 's/#define HAVE_//;s/ 1//' | tr 'A-Z' 'a-z' | sort -u); do
    printf '#include <stdio.h>\n#include <stdlib.h>\n#include <unistd.h>\n#include <signal.h>\n#include <time.h>\n#include <sys/time.h>\n#include <sys/resource.h>\n#include <sys/wait.h>\n#include <sys/types.h>\nextern int probe(void);\nint main(void){ %s(0,0,0,0,0); return 0; }\n' "$name" > /tmp/arosc_probe.c
    out=$("$GCC" --sysroot="$SYSROOT" -D__AROS__ -Werror=implicit-function-declaration -Werror=uninitialized -c /tmp/arosc_probe.c -o /tmp/arosc_probe.o 2>&1)
    if [ $? -eq 0 ]; then
        # compiled with prototype visible; now check the symbol exists
        printf 'extern void *%s(void);\nint main(void){ return 0; }\n' "$name" > /tmp/arosc_probe.c
        if "$GCC" --sysroot="$SYSROOT" -D__AROS__ /tmp/arosc_probe.c -o /tmp/arosc_probe 2>/dev/null; then
            ok+=("$name")
        else
            nolink+=("$name")
        fi
    else
        if echo "$out" | grep -q 'implicit-function-declaration'; then
            notimpl+=("$name")
        else
            # wrong arg count in probe call, not meaningful; assume ok if symbol links
            printf 'extern void *%s(void);\nint main(void){ return 0; }\n' "$name" > /tmp/arosc_probe.c
            if "$GCC" --sysroot="$SYSROOT" -D__AROS__ /tmp/arosc_probe.c -o /tmp/arosc_probe 2>/dev/null; then
                ok+=("$name")
            else
                nolink+=("$name")
            fi
        fi
    fi
done

echo "== NOTIMPL (symbol links, but no prototype in headers — must seed 'no') =="
printf '%s\n' "${notimpl[@]:-}" | sort -u | tr '\n' ' '; echo
echo "== NOLINK (symbol missing) =="
printf '%s\n' "${nolink[@]:-}" | sort -u | tr '\n' ' '; echo
echo "== OK count: ${#ok[@]}"
