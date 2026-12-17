#!/usr/bin/env bash
# Builds SDL3 as a static library with only what snooker uses, for the downloads: they then need no SDL3 on the system.
#   scripts/linux/build-sdl.sh <prefix>
# Then: c3c build -L <prefix>/lib
set -euo pipefail
cd "$(dirname "$0")/../.."

prefix=$(realpath -m "${1:?usage: build-sdl.sh <prefix>}")
VERSION=3.4.22
SHA256=60311d7eb782ba4db8dcf29c01c25e04071973a464a31dd96016dcdbe3ec9427

if [[ -f $prefix/lib/libSDL3.a ]]; then echo "SDL3 is already in $prefix"; exit 0; fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
curl -fsSL -o "$work/sdl.tar.gz" "https://github.com/libsdl-org/SDL/releases/download/release-$VERSION/SDL3-$VERSION.tar.gz"
echo "$SHA256  $work/sdl.tar.gz" | sha256sum -c --quiet -
mkdir "$work/src"
tar -xzf "$work/sdl.tar.gz" -C "$work/src" --strip-components=1

off=()
for part in AUDIO CAMERA DIALOG GPU HAPTIC HIDAPI JOYSTICK KMSDRM POWER RENDER SENSOR TRAY VULKAN X11_XTEST; do
	off+=("-DSDL_$part=OFF")
done
cmake -S "$work/src" -B "$work/build" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$prefix" \
	-DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_POSITION_INDEPENDENT_CODE=ON -DSDL_SHARED=OFF -DSDL_STATIC=ON \
	-DSDL_TEST_LIBRARY=OFF "${off[@]}"
# SDL leaves these out without an error when their headers are missing
for part in SDL_VIDEO_DRIVER_X11 SDL_VIDEO_DRIVER_WAYLAND SDL_VIDEO_OPENGL_GLX SDL_VIDEO_OPENGL_EGL HAVE_LIBDECOR_H; do
	grep -rqE "^#define $part 1" "$work/build" --include=SDL_build_config.h || { echo "SDL3 would be built without $part" >&2; exit 1; }
done
cmake --build "$work/build"
cmake --install "$work/build"
