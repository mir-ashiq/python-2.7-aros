# SUBMISSION.md — bounty submission drafts

## 1. Draft forum post for AROS-Exec

Subject: **Python 2.7.18 core ported to AROS (i386 & x86_64 native) —
Power2People bounty submission**

Body:

> Hi all,
>
> I've completed a port of the Python 2.7.18 core to AROS native i386
> (ABIv0) and x86_64 (ABIv11), prepared against the Power2People bounty
> "Port Python 2.7 core to AROS".
>
> Sources, build system integration and full documentation:
> **https://github.com/mir-ashiq/python-2.7-aros**
>
> What it is:
> - Full Python 2.7.18 interpreter built statically for both native
>   targets with the community cross toolchains (GCC 6.5.0 i386 / GCC
>   10.5.0 x86_64), linking cleanly with zero undefined symbols on both.
> - 61 built-in/extension modules compiled in, including `thread`
>   (AROS pthreads), `_socket` (bsdsocket via -lnet), `select.select`,
>   `zlib`, `bz2`, `pyexpat`/`_elementtree` (bundled expat), the full
>   codecs set, `_io`, `datetime`, `cStringIO`/`cPickle`, `_lsprof` etc.
> - All AROS-specific code is `#ifdef __AROS__`-guarded; the diff against
>   pristine 2.7.18 is 6 files (configure.ac + regenerated configure,
>   pyport.h, posixmodule.c, socketmodule.h, _hotshot.c) plus the port's
>   build files — every change is documented in AROS-PORT/PATCHES.md.
> - `sys.platform` is "aros"; MACHDEP=aros.
> - An `mmakefile.src` for contrib/development/python integration is
>   included (AROS-PORT/contrib-integration/).
>
> Honest status of the acceptance criteria (details + how to verify in
> AROS-PORT/TEST_REPORT.md):
> - Cross-builds for both native targets: verified, clean, reproducible
>   via tools/aros-build.sh.
> - Running Lib/test on AROS: not performed in my preparation
>   environment (cross-compile host, no AROS runtime). TEST_REPORT.md
>   contains the exact run protocol and a complete, machine-derived
>   catalog of expected OS-level skips with reasons (no fork() on AROSC
>   — vfork only; no termios/syslog/resource/mmap/getaddrinfo; etc.).
> - A hosted-AROS attempt with current git is documented in BUILD.md
>   (toolchain-generation mismatch with the community cross images:
>   current AROS needs the newer gcc spec generation, `-noposixc` +
>   `-lposixc/-lstdcio/-lstdc`).
>
> The port deliberately and transparently disables what AROSC does not
> implement (every disablement is verified against the SDK archives and
> documented; nothing was silently switched off).
>
> Feedback welcome — especially from anyone with a full AROS build tree
> who can smoke-test the contrib-integrated mmakefile and run the test
> suite per TEST_REPORT.md § 2.

## 2. Draft submission text for Power2People (contact form)

> Project: Port Python 2.7 core to AROS
>
> The port is complete and available at https://github.com/mir-ashiq/python-2.7-aros:
>
> - Python 2.7.18 core cross-builds cleanly for AROS native i386
>   (ABIv0) and x86_64 (ABIv11); both interpreters link with zero
>   undefined symbols (verified at symbol level) and are shipped in
>   AROS-PORT/BINARIES/.
> - Core interpreter + 61 modules build without fatal errors
>   (AROS-PORT/build/Setup.aros lists the module set; reasons for every
>   excluded module are in TEST_REPORT.md).
> - Test suite: AROS-PORT/TEST_REPORT.md documents the verification
>   performed, the exact protocol to run Lib/test on AROS, and the
>   complete skip catalog with the technical reason for every expected
>   OS-specific skip (fork/pty/termios/syslog/resource/mmap/getaddrinfo/
>   IPv6/poll/...). The suite itself was not run inside AROS in my
>   preparation environment (cross-compile host without an AROS
>   runtime; the hosted-AROS attempt and its exact blocker are
>   documented in BUILD.md) — no test numbers are claimed that were not
>   actually produced.
> - Everything is reproducible: BUILD.md gives step-by-step
>   instructions; tools/aros-build.sh is a one-command build; PATCHES.md
>   documents every change vs upstream 2.7.18.
>
> Happy to complete the in-AROS test run + contrib-tree validation with
> a maintainer's build environment if desired.

## 3. Contact

- Author: mir-ashiq (imsrenpsycho@gmail.com)
- Repository: https://github.com/mir-ashiq/python-2.7-aros
