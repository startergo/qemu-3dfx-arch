#!/bin/bash
# Fail if a Windows guest wrapper imports a toolchain runtime DLL (libgcc, libstdc++, libwinpthread,
# libgomp, libssp). None of these ships on the wrapper disk, so the guest could not load the wrapper:
# this is the one property of a toolchain change that no build step reports.
#
# Usage (after the toolchain of wrappers-apt-packages.txt is installed):
#   .github/scripts/check_wrapper_imports.sh <PE file>...
# Prints the import list of each file, as i686-w64-mingw32-objdump reports it.
# Control: a C++ DLL (i686-w64-mingw32-g++ -shared) lists libstdc++-6.dll and fails this script;
# the same source built with gcc lists msvcrt.dll only and passes (docs/ci.md).
set -euo pipefail
bad=0
for f in "$@"; do
   [ -f "$f" ] || continue
   imports="$(i686-w64-mingw32-objdump -p "$f" | sed -n 's/^[[:space:]]*DLL Name:[[:space:]]*//p' | tr -d '\r' | tr '[:upper:]' '[:lower:]' | tr '\n' ' ')"
   if [ -z "$imports" ]; then
      echo "  FAIL: $f: i686-w64-mingw32-objdump listed no import at all (not a PE file, or objdump failed)" >&2
      bad=1
      continue
   fi
   echo "  $f: $imports"
   case "$imports" in
      *libgcc*|*libstdc*|*libwinpthread*|*libgomp*|*libssp*)
         echo "  FAIL: $f imports a toolchain runtime DLL" >&2
         bad=1 ;;
   esac
done
exit "$bad"
