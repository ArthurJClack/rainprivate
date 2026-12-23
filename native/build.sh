#!/bin/sh
# Builds the car physics core into addons/sbr_native/bin.
#   native/build.sh linux|windows [path to godot-cpp]
# godot-cpp (https://github.com/godotengine/godot-cpp, the commit in native/README.md) must be built
# first, once per platform:
#   scons platform=linux   target=template_release api_version=4.7 arch=x86_64
#   scons platform=windows target=template_release api_version=4.7 arch=x86_64 use_mingw=yes
# Flags: the same defines godot-cpp's template_release uses, and no fused multiply-add / fast-math
# so the numbers match the GDScript's (see src/core.cpp); -fno-builtin-pow because the compiler turns pow(x, 2.0)
# into x * x, which is not always the same last digit as the pow() the engine calls.
set -e
plat="${1:-linux}"
cpp="${2:-${GODOT_CPP:-godot-cpp}}"
here="$(cd "$(dirname "$0")" && pwd)"
out="$here/../addons/sbr_native/bin"
mkdir -p "$out"
python3 "$here/gen_layout.py" >/dev/null
common="-std=c++17 -O2 -fno-exceptions -fvisibility=hidden -ffunction-sections -fdata-sections -ffp-contract=off -fno-fast-math -fno-builtin-pow -m64 -march=x86-64 -DGDEXTENSION -DTHREADS_ENABLED -DNDEBUG -I$here/src -I$cpp/include -I$cpp/gen/include -I$cpp/gdextension"
case "$plat" in
linux)
	g++ $common -fPIC -fno-gnu-unique -DLINUX_ENABLED -DUNIX_ENABLED -shared -o "$out/sbr_native.linux.x86_64.so" \
		"$here"/src/*.cpp "$cpp/bin/libgodot-cpp.linux.template_release.x86_64.a" \
		-Wl,--gc-sections -Wl,--no-undefined -static-libgcc -static-libstdc++ -s
	;;
windows)
	x86_64-w64-mingw32-g++ $common -DWINDOWS_ENABLED -shared -o "$out/sbr_native.windows.x86_64.dll" \
		"$here"/src/*.cpp "$cpp/bin/libgodot-cpp.windows.template_release.x86_64.a" \
		-Wl,--gc-sections -Wl,--no-undefined -Wl,--no-insert-timestamp -static -static-libgcc -static-libstdc++ -s
	;;
*)
	echo "usage: build.sh linux|windows [godot-cpp path]"; exit 1 ;;
esac
ls -la "$out"
