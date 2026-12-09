#!/usr/bin/env bash
# Builds Godot's iOS release engine (device and simulator, arm64) for one
# profile and packs it into dist/.
#   tools/build.sh PROFILE GODOT_VERSION [OPTIMIZE] [LTO]
# OPTIMIZE and LTO: empty = profile_ios.py's value, else size / none.
set -euo pipefail
P="${1:?profile}"; GODOT_VERSION="${2:?godot version}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PD="$ROOT/profiles/$P"
[ -f "$PD/profile.py" ] || { echo "error: no profiles/$P/profile.py"; exit 1; }
SRC="$HOME/godot-src"; VENV="$HOME/engine-venv"; DIST="$ROOT/dist"
rm -rf "$DIST"; mkdir -p "$DIST"

pios() { [ -f "$PD/profile_ios.py" ] && sed -n "s/^$1[[:space:]]*=[[:space:]]*\"\\([^\"]*\\)\".*/\\1/p" "$PD/profile_ios.py" | tail -1 || true; }
pios_args() {
  [ -f "$PD/profile_ios.py" ] || return 0
  sed -n 's/^\([a-z_][a-z0-9_]*\)[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1=\2/p' "$PD/profile_ios.py" \
    | grep -Ev '^(optimize|lto|platform|target|arch)=' | tr '\n' ' '
}
OPT="${3:-}"; [ -n "$OPT" ] || OPT="$(pios optimize)"; OPT="${OPT:-size}"
LTO="${4:-}"; [ -n "$LTO" ] || LTO="$(pios lto)"; LTO="${LTO:-none}"
OPTIONS="platform=ios target=template_release arch=arm64 optimize=$OPT lto=$LTO metal=no vulkan=no module_camera_enabled=yes debug_symbols=no $(pios_args)"
OPTIONS="$(echo "$OPTIONS" | sed 's/ *$//')"

# The newest Xcode on this Mac.
X="$(ls -d /Applications/Xcode_27.2*.app 2> /dev/null | tail -1)"; [ -n "$X" ] || X="$(ls -d /Applications/Xcode_*.app /Applications/Xcode.app 2> /dev/null | sort -V | tail -1)"
echo "Xcodes here:"; ls -d /Applications/Xcode*.app || true
sudo xcode-select -s "$X/Contents/Developer"
XCODE="$(xcodebuild -version | head -1)"
echo "using $XCODE"
echo "$XCODE" | grep -Eq '^Xcode (2[7-9]|[3-9][0-9])' || echo "::warning::$XCODE is older than Xcode 27 (the App Store builds link with Xcode 27.2)"

python3 -m venv "$VENV"
"$VENV/bin/pip" install --quiet "scons==4.10.1"
rm -rf "$SRC"
git clone -q --depth 1 --branch "$GODOT_VERSION" https://github.com/godotengine/godot.git "$SRC"
GODOT_COMMIT="$(git -C "$SRC" rev-parse HEAD)"
for p in "$PD"/patches/*.patch "$PD"/patches/ios/*.patch; do
  [ -e "$p" ] || continue
  echo "applying ${p#$PD/}"; git -C "$SRC" apply -v "$p"
done

export BUILD_NAME=gamefactory
build() { # LOG EXTRA...
  local log="$1"; shift
  ( cd "$SRC" && "$VENV/bin/scons" $OPTIONS "$@" "profile=$PD/profile.py" progress=no -j"$(sysctl -n hw.ncpu)" ) > "$DIST/$log" 2>&1 \
    || { grep -E "error:|Error " "$DIST/$log" | head -40; tail -60 "$DIST/$log"; exit 1; }
}
t0=$SECONDS; build scons-sim.log simulator=yes; SIM_MIN=$(( (SECONDS - t0) / 60 ))
t0=$SECONDS; build scons.log; DEV_MIN=$(( (SECONDS - t0) / 60 ))
LIB="$(cd "$SRC/bin" && ls libgodot.ios*template_release*arm64*.a | grep -v simulator | head -1)"
SIM="$(cd "$SRC/bin" && ls libgodot.ios*template_release*simulator*.a | head -1)"
ls -l "$SRC/bin"
cp "$SRC/bin/$LIB" "$DIST/libgodot.ios.template_release.arm64.a"
cp "$SRC/bin/$SIM" "$DIST/libgodot.ios.template_release.arm64.simulator.a"
cp "$SRC/LICENSE.txt" "$DIST/LICENSE.godot.txt"
cp "$SRC/COPYRIGHT.txt" "$DIST/COPYRIGHT.godot.txt" 2> /dev/null || true
( cd "$DIST" && shasum -a 256 libgodot*.a > libs.sha256 && xz -T0 -6 libgodot*.a )
{
  echo "profile=$P"
  echo "godot_version=$GODOT_VERSION"
  echo "godot_commit=$GODOT_COMMIT"
  echo "xcode=$XCODE"
  echo "options=$OPTIONS"
  echo "device_minutes=$DEV_MIN"
  echo "simulator_minutes=$SIM_MIN"
  echo "built_from=$(git -C "$ROOT" rev-parse HEAD)"
  ( cd "$PD" && find . -type f | sort | while read -r f; do echo "sha256 ${f#./} $(shasum -a 256 "$f" | cut -d' ' -f1)"; done )
  sed 's/^/lib_sha256 /' "$DIST/libs.sha256"
} > "$DIST/BUILD.txt"
cat "$DIST/BUILD.txt"; ls -l "$DIST"
