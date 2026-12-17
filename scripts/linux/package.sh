#!/usr/bin/env bash
# Packages build/snooker for download, into build/dist:
#   snooker-<version>-linux-x86_64.tar.gz   bin/ and share/
#   snooker-<version>-x86_64.AppImage       the same as one file that runs by itself
#   scripts/linux/package.sh <version>
set -euo pipefail
cd "$(dirname "$0")/../.."

version=${1:?usage: package.sh <version>}
version=${version//\//-} # a tag may have slashes
app=snooker-scoreboard   # the name the program gives its window: finds the icon for it

TOOL=https://github.com/AppImage/appimagetool/releases/download/1.9.1/appimagetool-x86_64.AppImage
TOOL_SHA256=ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0
RUNTIME=https://github.com/AppImage/type2-runtime/releases/download/20251108/runtime-x86_64
RUNTIME_SHA256=2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d

[[ -x build/snooker ]] || { echo "build/snooker is missing: c3c build first" >&2; exit 1; }
if ldd build/snooker | grep -q SDL3; then echo "build/snooker needs the system's SDL3: see build-sdl.sh" >&2; exit 1; fi

dist=build/dist
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
rm -rf "$dist"
mkdir -p "$dist"

name=snooker-$version-linux-x86_64
tree=$work/$name
install -D -s -m 755 build/snooker "$tree/bin/snooker"
install -D -m 644 packaging/linux/$app.desktop "$tree/share/applications/$app.desktop"
install -D -m 644 packaging/linux/$app.svg "$tree/share/icons/hicolor/scalable/apps/$app.svg"
install -D -m 644 LICENSE "$tree/share/licenses/snooker/LICENSE"
install -D -m 644 resources/fonts/FiraSans-OFL.txt "$tree/share/licenses/snooker/FiraSans-OFL.txt"
install -D -m 644 lib/stb/LICENSE "$tree/share/licenses/snooker/stb.txt"
tar -czf "$dist/$name.tar.gz" --owner=0 --group=0 -C "$work" "$name"

mkdir "$work/AppDir"
cp -r "$tree" "$work/AppDir/usr"
ln -s usr/bin/snooker "$work/AppDir/AppRun"
ln -s usr/share/applications/$app.desktop "$work/AppDir/$app.desktop"
ln -s usr/share/icons/hicolor/scalable/apps/$app.svg "$work/AppDir/$app.svg"
curl -fsSL -o "$work/appimagetool" "$TOOL"
curl -fsSL -o "$work/runtime" "$RUNTIME"
sha256sum -c --quiet - <<< "$TOOL_SHA256  $work/appimagetool
$RUNTIME_SHA256  $work/runtime"
chmod +x "$work/appimagetool"
# Extracted to run, as build machines have no FUSE
ARCH=x86_64 APPIMAGE_EXTRACT_AND_RUN=1 "$work/appimagetool" --no-appstream --runtime-file "$work/runtime" \
	"$work/AppDir" "$dist/snooker-$version-x86_64.AppImage"
ls -l "$dist"
