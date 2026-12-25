# TEST_REPORT.md — Python 2.7.18 for AROS (i386 & x86_64)

## 1. Scope of this report

This report covers the Python 2.7.18 core port to AROS native i386 and
x86_64. It documents **what was actually verified**, the **protocol for
running the standard-library test suite on AROS**, and the **complete
catalog of OS-feature-based skips with their technical reasons**.

Verification performed in the port's preparation environment (a Linux
cross-build host with the community AROS cross toolchains):

| Verification | Result |
| --- | --- |
| Full compile of all 167 source files for i386-aros (ABIv0, GCC 6.5.0) | PASS — `make` exit 0 |
| Full compile of all 167 source files for x86_64-aros (ABIv11, GCC 10.5.0) | PASS — `make` exit 0 |
| Link of the interpreter, i386 | PASS — zero undefined symbols (`i386-aros-nm python` shows no `U` entries) |
| Link of the interpreter, x86_64 | PASS — zero undefined symbols (`x86_64-aros-nm python` shows no `U` entries) |
| ELF identity | `OS/ABI: AROS`, i386 / `ABI Version: 11`, x86_64 — correct native targets |
| Registered builtins | 61 `init*` functions present in the binary, matching the static module set |
| `sys.platform` | `aros` (MACHDEP=aros, set by the patched configure) |
| pyconfig capability set | Every `HAVE_*` verified against the AROS SDK static archives (see PATCHES.md § toolchain reliability) |

**The Python 2.7 standard library test suite (`Lib/test/`) itself was NOT
executed inside a running AROS in this preparation environment** — the
environment provides cross-compilation but no AROS runtime (no QEMU, and
the hosted-AROS build attempt hit the toolchain-generation mismatch
recorded in BUILD.md § "Hosted AROS attempt"). No test numbers are
invented here: the tables below give the run protocol, the machine-derived
skip catalog, and result templates to be filled by an AROS run.

## 2. How to run the suite on AROS (protocol)

On a native AROS i386 or x86_64 system (or an AROS VM under emulation),
with the port deployed per BUILD.md § A.5 (`python` + `Lib/`):

```sh
cd <dir containing python and Lib>

# smoke test
python -c "import sys; print(sys.platform, sys.version)"

# full standard-library test suite (Python 2.7 runner):
python -E Lib/test/regrtest.py -r -w 2>regrtest.err | tee regrtest-$(sys.platform).log
```

Notes:

- `regrtest.py` in 2.7 self-skips tests whose required modules are absent
  (e.g. `test_termios` when `termios` cannot be imported); the skips this
  port expects are catalogued in § 4.
- Run the same protocol for both targets (i386 and x86_64): the skip set is
  identical, only `sys.platform` and type widths differ (`SIZEOF_LONG` 4
  vs 8, `SIZEOF_TIME_T` 4 on both, etc. — see the two pyconfig.h.aros-*
  files in `AROS-PORT/`).
- `-r` = rerun failed tests once (absorbs order-dependent noise), `-w` =
  re-run failing tests verbosely. Save the full log; the numbers to
  record are the "Ran N tests, X OK, Y skipped, Z failed" summary plus
  the skip list regrtest prints at the end.

Suggested one-shot driver (to run from the deployment dir):

```sh
python -E Lib/test/regrtest.py -r -w -uall 2>&1 | tee regrtest.log
```

`-uall` enables "large" resources (network/… will still fail/skip where
AROS lacks the feature — e.g. no getaddrinfo — which is expected and
matches the catalog below).

## 3. Suite results template (to be filled by the AROS run)

| Target | Tests run | Passed | Failed | Skipped | Log |
| --- | --- | --- | --- | --- | --- |
| AROS i386 (ABIv0) | _to be filled_ | _to be filled_ | _to be filled_ | _to be filled_ | `regrtest-aros-i386.log` |
| AROS x86_64 (ABIv11) | _to be filled_ | _to be filled_ | _to be filled_ | _to be filled_ | `regrtest-aros-x86_64.log` |

(Update this table and commit the raw logs — no other edits are needed;
every expected OS-level skip is already justified in § 4.)

## 4. Expected skip catalog — every skip and its exact technical reason

All entries below are grounded in the verified pyconfig/Setup facts of
this port (the "reason" column quotes the actual technical state).

### 4.1 Process model

| Affected tests | Technical reason |
| --- | --- |
| `test_subprocess` (fork-based cases), `test_multiprocessing`, any test using `os.fork` (e.g. parts of `test_os`) | **`os.fork` is not provided.** AROSC implements `vfork()` only; the symbol `fork` exists in no AROS SDK static library (verified by nm over every `Development/lib/*.a`). `HAVE_FORK` is therefore deliberately not defined (PATCHES.md § 3). `multiprocessing` (which needs fork) is unavailable; `subprocess.Popen` raises at fork time — pure-popen flows still work (`os.popen` implemented). |
| `test_pty`, `test_ptyfork` | **`forkpty`/`openpty` are NOTIMPL** in AROSC (no prototypes, no symbols; `HAVE_FORKPTY/HAVE_OPENPTY` undefined). No pseudo-terminal API. |
| `test_wait3`, `test_wait4` | **`wait3`/`wait4` are NOTIMPL** (need `struct rusage`, which AROSC's headers comment out). `waitpid()` is available and used by `os.wait`/`os.waitpid`. |
| `test_posix` (setsid parts) | `setsid` is available; no skip expected — listed for completeness. |

### 4.2 Terminal / tty

| Affected tests | Technical reason |
| --- | --- |
| `test_termios` | The **`termios` module is not built**: AROSC's `<termios.h>` exists, but `tcdrain/tcflow/tcflush/tcsendbreak` have no implementation in the SDK libraries (undefined symbols at link — verified). |
| `test_tty` (module `tty.py` requires `termios`) | Same reason as above. |
| `test_telnetlib` (uses `termios`) | Same reason as above. |

### 4.3 Networking

| Affected tests | Technical reason |
| --- | --- |
| IPv6 cases of `test_socket`, `test_socketserver`, `test_ftplib`/`test_urllib` (IPv6 literals) | Build uses **`--disable-ipv6`**: AROSC defines the `struct addrinfo` type but has **no `getaddrinfo`/`getnameinfo`/`freeaddrinfo`/`gai_strerror` implementation** (no symbols in any SDK archive). CPython requires a working getaddrinfo unless IPv6 is disabled. The socket module runs on the `gethostbyname` family via bsdsocket (`-lnet`). |
| `poll` cases of `test_select` | **`select.poll` is unavailable** — AROSC provides `select()` (via libnet) but no `poll.h`/`struct pollfd` at all. `select.select` is fully available. |
| `test_epoll`/`test_kqueue` | epoll/kqueue are Linux/BSD-specific; undefined on AROS (auto-skipped). |
| `test__locale`/`test_locale` (network/none) | — not network-related; retained in normal run. |

### 4.4 OS services not implemented by AROSC

| Affected tests | Technical reason |
| --- | --- |
| `test_syslog` | **`syslog`/`openlog` are not implemented** (headers exist, symbols absent). The `syslog` module is not built. |
| `test_resource` | **`resource` module not built**: AROSC's `<sys/resource.h>` lacks `struct rusage` and `RLIM_NLIMITS` (commented out as NOTIMPL) — the module cannot compile. |
| `test_mmap` | **`mmap` module not built**: AROSC has no `<sys/mman.h>` (the `mmap` symbol exists but is unusable without the header/constants; `ac_cv_func_mmap` seeded no). |
| `test_nis` | nis/YP — no AROS equivalent (module never built). |
| `test_readline`, `test_tk`, `test_ttk`, `test_curses` | No readline/ncurses/Tk on AROS core (modules never built). |
| `test_bsddb*`, `test_dbm`, `test_gdbm`, `test_dumbdbm`(ok), `test_anydbm`(partial) | No Sleepycat/gdbm/ndbm on AROS core; `dumbdbm` (pure Python) works. |
| `test_ossaudiodev`, `test_linuxaudiodev`, `test_sunaudiodev` | No OSS/Sun audio on AROS. |
| `test_ctypes` | `_ctypes` is not part of this port (libffi support for AROS is a separate effort; documented, not silently disabled). |
| `test_imgfile`, `test_gl`, `test_al`, `test_cd`, `test_cl`, `test_sv`, `test_sgi` | SGI/IRIX-specific modules, never built on any non-IRIX platform. |
| `test_startfile` | Windows-specific (`os.startfile`), auto-skipped. |
| `test_winreg`, `test_winsound`, `test_subprocess` (Windows paths) | Windows registry/audio — absent on AROS (per the bounty's own list of untestable OS features). |
| `test__locale`/`test_pep261` etc. using `locale` C support | `_locale` is built; runtime locale set on AROS depends on `setlocale` in AROSC — verify at run time; not pre-skipped. |

### 4.5 Filesystem / environment runtime caveats (not pre-skipped)

These are **not** pre-disabled — they will either pass or be caught by
regrtest's own skip logic at run time; recorded here for transparency:

- `os.urandom` reads `/dev/urandom`; availability on a given AROS
  system/variant is runtime-dependent. If absent, `random` falls back
  and related tests report it.
- Amiga-style volume prefixes (`SYS:`, `T:` …) are valid AROS paths; a
  few tests hard-coding `/tmp`, `/`, `/etc/passwd` etc. may fail for
  path-shape reasons rather than functional ones — such failures should
  be reviewed individually, not blanket-skipped.
- `os.chroot`, `os.lchown`, `os.nice`, `os.initgroups`, `os.confstr`,
  `os.getresuid/getresgid`, `os.mkfifo`, `os.mknod`, `os.fchmod`(ok),
  `os.setpgid` family: **not provided** (NOTIMPL, seeded off) — tests
  exercising them fail with AttributeError and must be skipped with the
  reason "AROSC does not implement <fn> (verified via SDK archive symbol
  audit)".
- No dynamic loading of Python extensions (`dynload_stub`): any test
  importing a `.so`-only module fails with ImportError — but this port
  builds its entire module set statically, so no standard test needs
  `.so` loading.

### 4.6 Threading / signals (expected to run, called out explicitly)

- `thread`, `threading`, `_thread` GIL: **built and linked against
  AROSC pthreads** (`libpthread.a` — pthread_create etc. verified in the
  SDK archives); `test_thread`, `test_threading`, `test_threading_local`,
  `test_queue` etc. are expected to run normally.
- signals: `signal` module is built; `kill`, `sigaction`, `sigemptyset`
  exist in the SDK. `setitimer`/`getitimer`/`siginterrupt`/`sigwait`/
  `sigaltstack` are NOTIMPL (headers say so) — the corresponding
  `test_signal` cases (SIGALRM timers via `setitimer`) skip/fail with
  "not implemented by AROSC".

## 5. Module availability summary (from the verified builds)

Built into the interpreter (static):
`posix, errno, pwd, _sre, _codecs, _weakref, zipimport, _symtable,
xxsubtype, array, cmath, math, _struct, time, operator, _testcapi,
_random, _collections, _heapq, itertools, strop, _functools, datetime,
_bisect, unicodedata, _locale, _json, _io, fcntl, grp, select, _csv,
_socket, audioop, binascii, parser, cStringIO, cPickle, _md5, _sha,
_sha256, _sha512, zlib, bz2, _hotshot, _lsprof, _multibytecodec,
_codecs_cn/hk/iso2022/jp/kr/tw, pyexpat, _elementtree, signal, thread`

Deliberately not built (with reasons): see § 4 above — `termios`, `syslog`,
`resource`, `mmap`, `resource`, `nis`, `readline`, curses family, tkinter
family, `_ssl` (no OpenSSL in the AROS core SDK), `_ctypes`,
`_multiprocessing` (needs fork), `_testcapimodule` (built ✓),
`_hashlib` (needs OpenSSL).

## 6. Reproducing the verification of this report

```sh
# toolchain images (either via docker or scripts/pull_docker_image.py)
# then, per target:
bash tools/aros-build.sh i386   <repo>/python-2.7.18 <bld-i386> <tcbin> <SDK> 2
bash tools/aros-build.sh x86_64 <repo>/python-2.7.18 <bld-x64>  <tcbin> <SDK> 2

# symbol-level verification:
<bld>/../<tcbin>/i386-aros-nm   <bld-i386>/python | grep ' U '   # expect empty
<bld>/../<tcbin>/x86_64-aros-nm <bld-x64>/python  | grep ' U '   # expect empty
```
