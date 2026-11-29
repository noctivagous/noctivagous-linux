#!/bin/sh
# Build the lexbor spike: static lexbor + the LexborMirror
# GDExtension, then leave the test project ready to run.
#
#   bash build.sh
#
# Fetches (both gitignored, neither is committed):
#   lexbor/        lexbor/lexbor @ b2ca101 (3.1.0), built static
#   ext/godot-cpp  godot-cpp @ godot-4.5-stable (the same clone
#                  the NCTXML grid extension builds against;
#                  GDExtension libraries are forward-compatible
#                  onto the pinned 4.7 runtime)
# The built .so IS committed (project/bin/), per the grid
# extension's precedent, so the proof can be re-run without a
# C++ toolchain.
set -e
cd "$(dirname "$0")"

if [ ! -d lexbor ]; then
  git clone https://github.com/lexbor/lexbor.git lexbor
  git -C lexbor checkout b2ca101decbc38d0fd2d02383d23ac0cb5f22384
fi
if [ ! -f lexbor/build/liblexbor_static.a ]; then
  cmake -S lexbor -B lexbor/build -DCMAKE_BUILD_TYPE=Release
  cmake --build lexbor/build -j2
fi

if [ ! -d ext/godot-cpp ]; then
  git clone --depth 1 -b godot-4.5-stable \
    https://github.com/godotengine/godot-cpp.git ext/godot-cpp
fi

SCONS="scons"
command -v scons >/dev/null 2>&1 || \
  SCONS="$HOME/workspace/.nct-tools/gdext-venv/bin/scons"

mkdir -p project/bin
(cd ext && "$SCONS" platform=linux target=template_release arch=x86_64 -j2)
echo "built: project/bin/libnctlexbor.linux.x86_64.so"
echo "run:   godot --headless --editor --path project --quit   (once, registers the extension)"
echo "       godot --headless --path project --script res://spike_test.gd"
