#!/bin/sh
# Builds the car physics core for macOS (one universal dylib, Apple Silicon + Intel) from Linux,
# with zig as the cross compiler (it carries the macOS headers + libSystem stubs, so no Xcode / SDK).
#   native/build_macos.sh [godot-cpp source checkout] [work dir]
# godot-cpp: a git checkout at the commit in native/README.md (sources, not the prebuilt tarball).
# Its bindings are generated and compiled here once per arch (a few minutes), then cached in the work dir.
# Needs: pip install ziglang, llvm-lipo (apt llvm). Output: addons/sbr_native/bin/sbr_native.macos.universal.dylib
# Same flags as build.sh (no fused multiply-add, no fast-math, no builtin pow); the game's boot
# self-test compares it with the scripts on every Mac anyway and falls back to them if it differs.
set -e
cpp="${1:-${GODOT_CPP_SRC:-godot-cpp}}"
W="${2:-$HOME/sbr-native-macos}"
here="$(cd "$(dirname "$0")" && pwd)"
out="$here/../addons/sbr_native/bin"
zig="python3 -m ziglang"
lipo="$(command -v llvm-lipo || command -v llvm-lipo-18 || command -v lipo)"
mkdir -p "$out" "$W"
cpp="$(cd "$cpp" && pwd)"
python3 "$here/gen_layout.py" >/dev/null
if [ ! -d "$cpp/gen/src" ]; then
	(cd "$cpp" && python3 -c "import binding_generator as b; b.generate_bindings('gdextension/extension_api-4-7.json', 'gdextension/gdextension_interface.json', True, '64', 'single', '.')")
fi
defs="-DGDEXTENSION -DTHREADS_ENABLED -DNDEBUG -DMACOS_ENABLED -DUNIX_ENABLED"
common="-std=c++17 -O2 -fno-exceptions -fvisibility=hidden -ffunction-sections -fdata-sections -ffp-contract=off -fno-fast-math -fno-builtin-pow $defs -I$here/src -I$cpp/include -I$cpp/gen/include -I$cpp/gdextension"
libs=""
for arch in aarch64 x86_64; do
	tgt="-target $arch-macos.11.0"
	[ "$arch" = x86_64 ] && tgt="$tgt -march=x86_64"
	obj="$W/obj-$arch"
	mkdir -p "$obj"
	lib="$W/libgodot-cpp.macos.$arch.a"
	if [ ! -f "$lib" ]; then
		find "$cpp/src" "$cpp/gen/src" -name '*.cpp' | while read -r f; do
			echo "$f $obj/$(echo "$f" | md5sum | cut -c1-10).o"
		done | xargs -P "${JOBS:-4}" -n 2 sh -c "[ -f \"\$1\" ] || $zig c++ $tgt $common -c \"\$0\" -o \"\$1\""
		$zig ar rcs "$lib" "$obj"/*.o
	fi
	$zig c++ $tgt $common -shared -o "$W/sbr_native.$arch.dylib" "$here"/src/*.cpp "$lib" \
		-Wl,-dead_strip -Wl,-install_name,@rpath/sbr_native.macos.universal.dylib
	libs="$libs $W/sbr_native.$arch.dylib"
done
$lipo -create $libs -output "$out/sbr_native.macos.universal.dylib"
ls -la "$out"
