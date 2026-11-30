# Windows CI (`.github/workflows/build.yaml`)

State of 2026-11-30. "Base" below is the workflow as inherited (commit b45009f), "new" the workflow in
this branch. The other two workflows are covered at the end.

## Why the base workflow failed

MSYS2 is retiring the MINGW64 environment (no new packages, leaf packages removed) and the 32-bit
environments (MINGW32, MSVCRT). Both MSYS2 jobs that fail do so in their "Setup MSYS2" step, before any
source is fetched: run 46427349380 (branch `merge-upstream-b94d988`, log `ci-46427349380-failed.log`)
and run 46434026717 (unmodified master 5d40e05: `X MINGW64-Windows in 54s (ID 141901088077)`, Wrappers X
in 29 s). The last green run of master was 2026-05-01 (run 25219930752).

| job | log line (UTC) | text | result |
|---|---|---|---|
| Wrappers | 2026-11-30T13:20:20 | `##[warning][msystem-mingw32] MINGW32 is deprecated because 32-bit environments are being phased out. There is no direct replacement.` | |
| Wrappers | 2026-11-30T13:20:42 | `error: target not found: mingw-w64-i686-tools` | job fails |
| MINGW64-Windows | 2026-11-30T13:20:17 | `##[warning][msystem-mingw64] MINGW64 is deprecated. Migrate to UCRT64 or CLANG64.` | |
| MINGW64-Windows | 2026-11-30T13:20:36 | 16 x `error: target not found: mingw-w64-x86_64-<name>` | job fails |
| UCRT64-Windows | - | - | green (25 min) |

The 16 names: `7zip dtc gst-libav gst-plugins-ugly gtk-vnc jack2 libnfs libslirp libusb msitools
pulseaudio spice spice-gtk spice-protocol tools usbredir`.

Checked against the package databases (`*.db`) of repo.msys2.org on 2026-11-30 17:01 UTC, by package
name only (not by group or provided name): Wrappers list 10 present, 1 absent (`mingw-w64-i686-tools`);
MINGW64 list 56 present, 20 absent (those 16, plus `toolchain`, `SDL2`, `SDL2_image`, `SDL2_sound`);
UCRT64 list 72 present, 4 absent (the same `toolchain`, `SDL2`, `SDL2_image`, `SDL2_sound`). The last four
are therefore names pacman resolves without them being package names, since the UCRT64 job installs
them and is green. The MINGW32 database is down to 83 package names while its directory listing still
holds 6693 package files (`mingw-w64-i686-tools-14.0.0.r98.g19f5121a2-1-any`, `mingw-w64-i686-gcc-16.2.0-7-any`):
the packages are being removed from the database first.

## What each job installs and builds

### Base

| job | runs on | installs | builds | artifact |
|---|---|---|---|---|
| MINGW64-Windows | `windows-latest` | MSYS2 `msystem: MINGW64`, 76 names (`mingw-w64-x86_64-*`) | QEMU v11.0.0, host openglide | `bin-windows-mingw64-qemu-11.0.0-artifact` = `./install_dir` |
| UCRT64-Windows | `windows-latest` | MSYS2 `msystem: UCRT64`, the same 76 names with the prefix `mingw-w64-ucrt-x86_64-` | the same | `bin-windows-ucrt64-qemu-11.0.0-artifact` = `./install_dir` |
| Wrappers | `windows-latest` | MSYS2 `msystem: MINGW32`, 11 names (`base-devel dos2unix git unzip vim wget xorriso mingw-w64-i686-autotools -binutils -gcc -tools`) | 3dfx, Mesa, openglide + g2xwrap wrappers; `wrappers.iso` | `wrappers-artifact` = `./wrappers` |
| Release | `ubuntu-latest` | - | 3 zips from the 3 artifacts | release `nightly-qemu-11.0.0` |

The two QEMU jobs are the same job twice: 183 non-blank lines each, and after normalising the package
prefix and the indentation they differ in exactly four lines (job name, `mspkg`, `msystem`, artifact name).
Their steps: Checkout repo; Setup MSYS2; Fetching QEMU source (`git clone --depth 1 --branch v11.0.0`,
`continue-on-error: true`); Patching build (`patches/`); Build local virglrenderer package
(`makepkg-mingw` in `virgil3d/MINGW-packages`, `VIRGL_EXPORT` rewritten to `__declspec(dllimport)`);
Pre-install Python dependencies (`pycotap sphinx sphinxcontrib-serializinghtml`); Configure build
(`configure --target-list="x86_64-softmmu,i386-softmmu" --disable-guest-agent-msi --disable-guest-agent
--disable-werror ...`, with `-flto=auto` removed from CFLAGS/CXXFLAGS/LDFLAGS and
`-Wl,--high-entropy-va` replaced by `-Wl,--disable-high-entropy-va` in QEMU's `meson.build`); Compile
build; Compile Host Openglide; Installing build (`make install`, `scripts/dll_extract`,
`scripts/sign_binary`, `version.txt`); Uploading build.

The Wrappers steps: Checkout repo; Setup MSYS2; Adding optional support (`git submodule update --init
--recursive`, Watcom `ow-snapshot.tar.xz` 2025-01-03-Build, DJGPP `djgpp-mingw-gcc1220.zip` v3.4);
Compile wrappers (3dfx: `scripts/conf_wrapper`, `make`, `make clean`; Mesa: `scripts/conf_wrapper`,
`make all+`, `make clean`; `extra/openglide`: `./bootstrap`, `configure --disable-sdl`, `make`;
`g2xwrap`: `make`); Installing wrappers (`wrappers/iso`: `wrapfx`, `wrapgl`, `wrapgl/icd`,
`g2xwrap`, `scripts/sign_binary`, `unix2dos`, `xorriso -as mkisofs -JR -V VMWRAPPER-<hash> -o
wrappers.iso iso`); Uploading wrappers.

Release runs only for `workflow_dispatch` with `publish_release: true`, `needs` all three build jobs,
zips the three artifact directories and publishes them with `softprops/action-gh-release@v3` to the
prerelease tag `nightly-qemu-11.0.0`.


### New

| job | runs on | installs | builds | artifact |
|---|---|---|---|---|
| UCRT64-Windows | `windows-2022` | unchanged: MSYS2 `msystem: UCRT64`, the same 76 names | unchanged: QEMU v11.0.0, host openglide | unchanged: `bin-windows-ucrt64-qemu-11.0.0-artifact` = `./install_dir` |
| Wrappers | `ubuntu-latest`, container `ubuntu:24.04` pinned by digest | apt `git ca-certificates`; then the 19 names of `.github/scripts/wrappers-apt-packages.txt` | the same wrappers, by `bash .github/scripts/build_wrappers_linux.sh` | unchanged name and path: `wrappers-artifact` = `./wrappers` |

Both container jobs set `defaults.run.shell: bash` (a container job's `run:` steps run with `sh -e {0}`
when the job sets none, and the steps start with `set -euxo pipefail`) and have one step more than the
others: "Trust the workspace for git" (`git config --global --add safe.directory "$GITHUB_WORKSPACE"`,
then `git rev-parse --short HEAD`, which fails the step if git still refuses the repository). It comes
after the checkout because the checkout belongs to the runner's user while the container's steps run as
root; without it git refuses the repository and the `git rev-parse` stamps of the Makefiles come out
empty. The steps of Wrappers, in order: Checkout repo; Trust the workspace for git; Install the
toolchain (two `apt-get install` lines); Build the wrappers; Uploading build. The canary job
(`ubuntu-latest`, container `ubuntu:latest`, the same installs, build and steps, artifact
`wrappers-artifact-canary` = `./wrappers`) is described under the table.

| Wrappers-canary | `ubuntu-latest`, container `ubuntu:latest` | the same | the same | `wrappers-artifact-canary` = `./wrappers` |
| Release | `ubuntu-latest` | - | 2 zips from the 2 artifacts | release `nightly-qemu-11.0.0` |

1. **QEMU on UCRT64 only.** The MINGW64-Windows job is removed; it built QEMU with the
   MSVCRT runtime where UCRT64 builds it with the Universal CRT, from an identical job (four
   differing lines, above). What is no longer produced: the artifact and the release zip
   `bin-windows-mingw64-qemu-11.0.0-artifact[.zip]`. Nothing else in this repository reads that
   name (`git grep`, 2026-11-30), and the wrapper DLLs do not depend on it. The job's runner is
   pinned to `windows-2022`; it was `windows-latest`. The step list is unchanged.
2. **Wrappers as a Linux cross build.** Same steps as before in the same order (submodules, the
   Watcom and DJGPP archives of the old job, 3dfx, Mesa, openglide, g2xwrap, `wrappers/iso`,
   `xorriso -as mkisofs -JR -V VMWRAPPER-<commit>`), run from one script. Toolchain:
   `i686-w64-mingw32-gcc` 13-win32 with GNU ld 2.41.90 (Ubuntu 24.04) and `gendef`;
   `scripts/conf_wrapper` rewrites the Makefiles for `CROSS=i686-w64-mingw32-`. A shim directory
   of symlinks (`gcc`, `g++`, `dlltool`, `windres`, `strip`, `objdump`, `as`) to the cross tools is
   put first in `PATH`, because the Makefiles call the MinGW tools unprefixed. The two DOS-side
   pieces are cross-built from Linux with the same archives: `glide2x.ovl` with Open Watcom
   (`wasm wcc386 wdis wlib wlink`, `binl`), `glide2x.dxe` / `glide3x.dxe` with DJGPP
   (`djgpp-linux64-gcc1220.tar.bz2`). Nothing of this job needs Windows. This fork's i686
   CFLAGS are set in the repository (`scripts/conf_wrapper`, the wrapper Makefiles) and are not
   touched.
3. **Wrappers-canary** is the same job in `ubuntu:latest`. It runs on the weekly schedule
   (`17 3 * * 1`) and on `workflow_dispatch`, never on a push, and is `continue-on-error: true`:
   a newer toolchain that breaks the build is seen there before the pinned image is moved.
4. **Release** needs UCRT64-Windows and Wrappers and zips their two artifacts; the trigger
   (`workflow_dispatch` with `publish_release: true`) and the tag are unchanged.

**Pins, and why.** The Linux build runs in `ubuntu:24.04@sha256:562111b88caa79c71391c0c4d3c2114a7d5c35915c20561fd893cb1e07929e6b`:
the digest, not the tag, so that the compiler cannot change under a green workflow; it is the digest
the local Docker daemon resolved for `ubuntu:24.04` on 2026-11-30 (`docker image inspect`), so the
local build below ran the identical image. That image is 24.04.5 with gcc 13.2.0 and binutils
2.41.90. `ubuntu:latest` resolved to `sha256:d66b366dac61b575bee2aef07e9c26e8070096fbe84a3d4d3eb0da069b5d76db`
(26.04.1, ld 2.45.90) on the same day: the toolchain a year of drift brings, and the canary's.
`windows-2022` for UCRT64 replaces the moving `windows-latest`, for the same reason. Which image
the green run of 2026-11-30 actually used is not recorded in the logs available here (the job log
carries no runner version line), so `windows-2022` is not known to be that image: the first run
of this branch confirms or refutes the pin, and if UCRT64 turns red there, the fix is the runner,
not the package list.
## Local reproduction (red first)

**Red: the MSYS2 steps cannot be reproduced.** The failure needs no local run: the package
databases of repo.msys2.org, fetched 2026-11-30 17:01 UTC, hold none of the names the old jobs
install. The Wrappers job's `mingw-w64-i686-tools` and the MINGW64 job's 16 names are absent from
them (table above), and the install step is the first thing after the checkout, so neither job
reaches its build. Dispatching the unchanged workflow is what runs 46427349380 (branch
`merge-upstream-b94d988`) and 46434026717 (master, by hand) did: both jobs fail in "Setup MSYS2"
with the same deprecation warnings. The `target not found` lines are quoted from the log of
46427349380; the log of 46434026717 available here is the run summary, without step output.

**Green: the Wrappers job's own steps, replayed in the workflow's container, as the runner runs them.**
The job text is read with a YAML parser (PyYAML) and every `run:` step is executed with the shell the
workflow gives it (`defaults.run.shell` of the job: `bash -e {0}` since the job sets `shell: bash`,
which it does because GitHub runs a container job's `run:` steps with `sh -e {0}` — dash, which has no
`pipefail` — when the job sets none), in order, inside the
image the workflow names, `ubuntu:24.04@sha256:562111b88caa79c71391c0c4d3c2114a7d5c35915c20561fd893cb1e07929e6b`
(`Ubuntu 24.04.5 LTS`, `i686-w64-mingw32-gcc (GCC) 13-win32`,
`GNU ld (GNU Binutils) 2.41.90.20240122`, `autoconf (GNU Autoconf) 2.71`,
`automake (GNU automake) 1.16.5`, `xorriso 1.5.6`), as root on a checkout that belongs to another
uid (uid 1001), as in a container job. Two steps are substituted, and nothing else:
`actions/checkout@v4` (`submodules: recursive`) by a read-only copy of the working tree, then a
local snapshot commit (so the hashes in `__REV__` and in the ISO volume id are local ones);
`actions/upload-artifact@v4` (`path: ./wrappers`) by an md5 list of exactly that path and a copy
of the tree. The container receives only what the job's own steps install.

    docker run --rm --platform linux/amd64 \
      -v "$PWD/.agent/out/src:/src:ro" -v "$PWD/.agent/out/steps:/steps:ro" \
      -v "$PWD/.agent/out:/out" -v "$PWD/.agent/wl:/wl:ro" \
      ubuntu:24.04@sha256:562111b88caa79c71391c0c4d3c2114a7d5c35915c20561fd893cb1e07929e6b \
      bash /wl/job_wrappers.sh wrappers-job-G1-80b73df-2404.log

The harness and the step files are not part of the repository; the commands it runs are the
workflow's, unchanged.

**Result.** Two replays of the job text after the first commit of this branch (workflow md5
`30871ebf876dab2d4d1837b8e4350549` at 2de6d95; run with `bash -e`, as the repository's owner: the replay
as it was written before the two CI failures below), on two
revisions of the `wrappers/extra` submodule:

| run | `wrappers/extra` at | start (UTC) | `ALL DONE` (UTC) | files in `./wrappers` | PE files checked |
|---|---|---|---|---|---|
| G1 | `80b73df` (the gitlink of this branch) | 20:27:21 | 20:30:54 | 417 | 13 |
| G2 | `da79153` (its next revision) | 20:27:23 | 20:30:58 | 418 | 13 |

Both: 0 `FAIL:` lines, `ARTIFACT TREE clean: no wrappers/.linux-build`, exit 0. The build itself ends
with `Finished build at Mon Nov 30 20:30:53 UTC 2026` (G1), i.e. 3 min 32 s on 12 cores, two containers
running at the same time. xorriso prints two warnings, both from the unchanged volume id
(`-V "VMWRAPPER-$(git log --format=%h -n 1)"`: `-volid text is too long for Joliet (17 > 16)`,
`-volid text does not comply to ISO 9660 / ECMA 119 rules`).

`check_wrapper_imports.sh` (new) was tested both ways: the wrong form exits 127 (a DLL importing a
toolchain runtime DLL is not reported), the fixed form exits 0 on the 13 wrappers and exits 1 with
`FAIL: neg.dll imports a toolchain runtime DLL` on a control C++ DLL that imports `libstdc++-6.dll`; a C
control and a non-PE file pass.

**Against the last published artifact** (the `wrappers-artifact` of the last green run, zip dated
2026-04-24, built by the MSYS2 MINGW32 job from `Commit r1.a53b275`; 332 files). G1 contains all 332
paths; 167 have the same md5, 165 differ, 85 are only local. Of the 85: 46 under `.libs/`, 35 under
`build/` (object files and intermediate libraries), 4 under `extra/.github/`. Of the 165: the 29 PE
files, `.o`/`.lo`/`.la`, `wrappers.iso`, `commit.txt`, `config.log`, and 23 sources. The 23 sources
are tree changes, not toolchain or line-ending effects: 0 of the 23 become equal when CR is stripped;
10 are in the main tree and are byte-equal to `a53b275`'s versions; 13 are in `wrappers/extra`, not
checked against `a53b275` (its gitlink `c902b31` is not in the local clone of the submodule).

The PE files (29) have the same bits, machine, subsystem, characteristics and imported DLL names as
the published ones, and the same exported names: 7 DLLs, 6,343 names, 0 present in only one tree
(the comparator reports a name changed in one copy: `only-A=1 only-B=1`). Two files are byte-identical: `fxmemmap.vxd`
(7584 bytes) and `fxptl.sys` (3836 bytes). The three DOS binaries have the same size and differ in
25, 25 and 17 bytes (`glide2x.dxe`, `glide3x.dxe`, `glide2x.ovl`; published against G1).

**The first push of this branch failed twice, in the new job.** The replays above ran each step with
`bash -e` and as the owner of the checkout; GitHub's runner does neither for a container job. Both
faults are fixed in this branch (`eb94f8c`, `53bbddd`), and both are reproduced offline below by a
second harness (`.agent/wl/job_wrappers_ci.sh`, not part of the repository) that runs the steps the
way the runner does: with the shell the workflow gives the job (`sh -e {0}` when the job sets none,
`bash -e {0}` with `defaults.run.shell: bash`), as root, on a checkout that belongs to uid 1001, in
the same pinned image.

| run | job text at | step shell | result |
|---|---|---|---|
| CI 46509752842 | 2de6d95 | `sh -e {0}` | Wrappers stops at its first step: `set: Illegal option -o pipefail` |
| R1 (offline) | 2de6d95 | `sh -e` | `00_install-git.run: 1: set: Illegal option -o pipefail`, exit 2 |
| CI 46510345760 | eb94f8c | `bash -e {0}` | Open Watcom stops at `szgrdata.h(15): "Symbol '__REV__' has not been declared"` |
| H1 (offline) | eb94f8c | `bash -e` | exit 1: `fatal: detected dubious ownership in repository at '/work'` (19 lines), the Makefiles' stamp empty (`-D__REV__=""`), then `szgrdata.h(15): Error! E1011: Symbol '__REV__' has not been declared` |
| H2 (offline) | 44ffd54 (the job text of 53bbddd) | `bash -e` | exit 0: `ALL DONE 2026-11-30 21:02:52 UTC`, job start 20:59:54 (2 min 58 s including the two apt steps), stamp `-D__REV__="84a0203-"` (the id of the harness's source snapshot, not a commit of this repository), 0 `dubious ownership` lines, 417 files, 13 PE files checked |

The CI messages are quoted from the commit messages of `eb94f8c` and `53bbddd`; the logs of the two
runs are not in the records available here. H2's artifact has the same 417 file names as G1; 39 of
its md5s differ, all in files that carry a revision stamp or a timestamp (`glide.dll`,
`glide2x.dll`, `glide3x.dll`, `instdrv.exe`, the `.ovl` and `.dxe` files, `config.log`,
`wrappers.iso`, `commit.txt`), as between G1 and G2.

**Not reproduced here.** The local runs still substitute `actions/checkout` and
`actions/upload-artifact`, and they run on a Docker daemon, not on a GitHub runner: the checkout of
the real action (a clone with submodules, owned by the runner's user, with `GITHUB_WORKSPACE` set by
the runner) and the upload are what only a CI run exercises.


## Source changes outside the workflow

Two files of the wrappers needed a change to build with the Linux cross toolchain; neither changes what
the MSYS2 job built.

| file | change | why (compiler message, Linux cross build) |
|---|---|---|
| `wrappers/mesa/demos/Makefile` | `STRIP=$(CROSS)strip`; the two demo link rules link without `-s`, then `@$(STRIP) $@` | with `-s` at link: `i686-w64-mingw32-ld: error: pbuffer.exe(.rsrc) is too large (0xa00 bytes)` (run 6, log line 154; run 8). GNU ld 2.41 strips at link and then loses the resource section |
| `wrappers/mesa/src/wrapgl32.c` | `int i, v = 0;` (was `int i, v;`) | gcc 13: `../src/wrapgl32.c:17526:47: error: 'v' may be used uninitialized [-Werror=maybe-uninitialized]`, `v` is read at line 17526 in the branch without an ini file (run 5, log lines 135-136) |

The Mesa CFLAGS of this fork are kept as they are (`-msse2 -mcrc32`, no `-flto`, `-Wno-stringop-truncation`):
`scripts/conf_wrapper` rewrites `CROSS`, nothing else.

## The other workflows

**`build-kht.yaml` ("Build Stable branch (local)", for kharovtobi's patches, marked "not supported" in its
own header): affected, left unchanged.** It runs on `workflow_dispatch` only (`push` and `pull_request`
are commented out). Three jobs on `windows-2019`: `MINGW64-Windows` and `UCRT64-Windows` (QEMU
`pkgver: '10.2.2'`) and `Wrappers` (`msystem: MINGW32`, 11 names as in the old job of `build.yaml`).
Against the package databases of 2026-11-30 its MINGW64 list has the same 20 absent names as the MINGW64
job of `build.yaml` (identical set), and its Wrappers list lacks `mingw-w64-i686-tools`; a dispatch
would fail in "Setup MSYS2" as runs 46427349380 and 46434026717 did (inferred from the index, not run).
Its three `runs-on: windows-2019` are flagged by actionlint as unknown labels (below); what GitHub does
with that label is visible only in a run. Repairing it means the same two changes applied to another
QEMU version, or deleting it; neither is done here, because the file is marked unsupported and nothing
triggers it.

**`docker-build.yaml`: not affected, left unchanged.** It has no MSYS2 step: it builds `./Dockerfile`
on `ubuntu-latest`, whose `dnf install` list (39 names, `mingw64-*`) resolved completely in the Fedora 45
repositories on 2026-11-30 17:06 UTC (offline check: `dnf` proposed the transaction; the image was not
built).

**Validation of the YAML.** With PyYAML 6.0.1, `build.yaml` parses and has the four jobs above; run
again on the final file (md5 `89be120bfb77d6588805211b6713a0a3`, 2026-11-30 21:05 UTC): same result. With
actionlint 1.7.12, `build.yaml` and `docker-build.yaml` give no finding; `build-kht.yaml` gives three
(`label "windows-2019" is unknown`, lines 14, 208 and 404). The three files of the base commit give the
identical findings. actionlint does not know that a container job's `run:` steps run under `sh`: it
raised nothing on 2de6d95, where the first step of the job fails on the runner.

## What only the real CI can confirm

1. What the two runs after the first push showed (known here only from the commit messages of eb94f8c
   and 53bbddd; the job logs of runs 46509752842 and 46510345760 are not in `wt/_ref`): the container
   started and the steps ran. Run 46509752842 stopped at the job's first step ("set: Illegal option
   -o pipefail"); run 46510345760 got as far as the Open Watcom compile of `glide2x.ovl` ("Symbol
   '__REV__' has not been declared"), which means the toolchain install had succeeded there. No green
   run of this branch is on record yet.
2. The runner image of the UCRT64 job: `windows-2022` is a pin, not a record of what the green run of
   2026-11-30 used.
3. The duration of the Wrappers job on a CI runner (3 min 33 s and 3 min 35 s here, on 12 cores) and
   of the upload: 418 files, 22.5 MiB.
4. That `upload-artifact@v4` carries the tree unchanged (file modes, symlinks) and that the Release
   step's two zips contain what they name; that step runs only on `workflow_dispatch` with
   `publish_release: true`.
5. The canary: in CI, `ubuntu:latest` may be newer than the digest it had here, and the final script
   was not replayed on that image (the local run on it, which ended `ALL DONE`, used an earlier
   revision of the script). The job is `continue-on-error: true` by design.
6. Downstream readers of the removed `bin-windows-mingw64-qemu-11.0.0-artifact`: this repository has
   none (`git grep`); whether `startergo/qemu-3dfx-macos`, which consumes this repository as a
   submodule, refers to it is not checked here.
7. That the wrappers built in CI run in the guests they are made for: nothing here executes them. The
   checks are structural (PE headers, imported DLL names, exported names).

Byte equality with the artifact published in April is not a criterion: it came from the MSYS2 MINGW32
toolchain. What is compared is the structure: the same files, the same PE properties and exported names.
