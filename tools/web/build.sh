#!/usr/bin/env bash
# Builds the browser version of the game into build/web/.
#
#   tools/web/build.sh
#   SMOKE=1 tools/web/build.sh   # a debug build with the test scenes, in build/web_smoke/
#   PREVIEW=1 tools/web/build.sh # with what only a preview may offer: src/tryout
#
# A preview deployment on Vercel is a preview build by itself. Any other build
# leaves src/tryout out altogether, and a production deployment refuses PREVIEW=1.
#
# Fetches Godot and its export templates from the official release and checks
# them against the SHA-512 sums below. To use copies already on this machine:
#   GODOT      the editor binary
#   TEMPLATES  a folder holding web_nothreads_debug.zip and _release.zip
# Works in a new temporary folder, which it leaves behind (about 1.5 GB when
# it had to fetch everything).
set -euo pipefail

VERSION=4.4.1-stable
RELEASE="https://github.com/godotengine/godot/releases/download/$VERSION"
EDITOR_FILE="Godot_v${VERSION}_linux.x86_64"
EDITOR_SHA512=ef4e76880a514257175544952c61191106fdef3095b909bafed9fcbeb230c3e5533920a0f3012882dd4bbde83028a67549825794e2d2c3cf76eba7918b71370e
TEMPLATES_FILE="Godot_v${VERSION}_export_templates.tpz"
TEMPLATES_SHA512=8f461c7d6e91a0fbabfc95b1e4ca70ff1732c6f2920956a16b086ec2a85b5f7e238baf4dbce60dcc5630fae3bcb9a1fa2ae2027b92cb495c02d082705715e441

root="$(cd "$(dirname "$0")/../.." && pwd)"
preview="$(bash "$root/tools/web/is_preview.sh")" || exit 1
work="$(mktemp -d)"

fetch() { # file, sha512
	curl -fsSL --retry 3 -o "$work/$1" "$RELEASE/$1"
	echo "$2  $work/$1" | sha512sum --check --quiet
}

# python3 stands in for unzip, which a build machine may not have.
unpack() { # archive, member, folder
	python3 -I -c '
import pathlib, sys, zipfile
archive, member, folder = sys.argv[1:]
data = zipfile.ZipFile(archive).read(member)
(pathlib.Path(folder) / pathlib.PurePosixPath(member).name).write_bytes(data)
' "$@"
}

if [[ -z "${GODOT:-}" ]]; then
	fetch "$EDITOR_FILE.zip" "$EDITOR_SHA512"
	unpack "$work/$EDITOR_FILE.zip" "$EDITOR_FILE" "$work"
	GODOT="$work/$EDITOR_FILE"
	chmod +x "$GODOT"
fi
if [[ -z "${TEMPLATES:-}" ]]; then
	fetch "$TEMPLATES_FILE" "$TEMPLATES_SHA512"
	for kind in debug release; do
		unpack "$work/$TEMPLATES_FILE" "templates/web_nothreads_$kind.zip" "$work"
	done
	TEMPLATES="$work"
fi

# What the game does not need stays out of the copy it is built from.
leave_out=(--exclude=./.git --exclude=./.godot --exclude=./build --exclude=./api --exclude=./server
	--exclude=./tools --exclude=./vercel.json)
if [[ "${SMOKE:-}" == 1 ]]; then
	out="$root/build/web_smoke"
	mode=--export-debug
	# The unit tests need GUT, which is not exported.
	leave_out+=('--exclude=./tests/test_*' '--exclude=./tests/support/*_case.gd*')
else
	out="$root/build/web"
	mode=--export-release
	leave_out+=(--exclude=./tests)
fi

features=
if [[ "$preview" == yes ]]; then
	features=preview # what OS.has_feature() is asked for
else
	leave_out+=(--exclude=./src/tryout '--exclude=./tests/manual/drag_try*')
fi

# Built from a copy, so nobody's own export presets are touched.
mkdir "$work/game"
tar -C "$root" "${leave_out[@]}" -cf - . | tar -C "$work/game" -xf -
sed "s|@TEMPLATES@|$TEMPLATES|; s|@FEATURES@|$features|" "$root/tools/web/export_presets.web.cfg" > "$work/game/export_presets.cfg"

# Players can only join a host whose game is the same as theirs, so the build
# carries a fingerprint of the game's files as its version.
build_id="$(cd "$work/game" && find src assets project.godot -type f -print0 | LC_ALL=C sort -z \
	| xargs -0 sha256sum | sha256sum | cut -c1-16)"
sed -i "s|^config/name=.*|&\nconfig/version=\"$build_id\"|" "$work/game/project.godot"
grep -q "^config/version=\"$build_id\"$" "$work/game/project.godot" \
	|| { echo "Could not stamp the build id" >&2; exit 1; }

mkdir -p "$out"
touch "$root/build/.gdignore" # keeps Godot from importing the build
"$GODOT" --headless --path "$work/game" --import
"$GODOT" --headless --path "$work/game" "$mode" Web "$out/index.html"
cp "$root/tools/web/page_hooks.js" "$out/page_hooks.js"

# Godot can report success after a failed export.
for part in index.html index.js index.wasm index.pck page_hooks.js; do
	[[ -s "$out/$part" ]] || { echo "The export left no $part" >&2; exit 1; }
done
# The test scenes of a debug build are nobody's download.
[[ "${SMOKE:-}" == 1 ]] || bash "$root/tools/web/check_pack.sh" "$out/index.pck"
echo "Build $build_id (preview: $preview)"
ls -l "$out"
