#!/usr/bin/env bash
# Builds the solo browser version of the game into build/web/.
#
#   tools/web/build.sh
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

# Built from a copy, so nobody's own export presets are touched.
mkdir "$work/game"
tar -C "$root" --exclude=./.git --exclude=./.godot --exclude=./build -cf - . | tar -C "$work/game" -xf -
sed "s|@TEMPLATES@|$TEMPLATES|" "$root/tools/web/export_presets.web.cfg" > "$work/game/export_presets.cfg"
out="$root/build/web"
mkdir -p "$out"
touch "$root/build/.gdignore" # keeps Godot from importing the build
"$GODOT" --headless --path "$work/game" --import
"$GODOT" --headless --path "$work/game" --export-release Web "$out/index.html"

# Godot can report success after a failed export.
for part in index.html index.js index.wasm index.pck; do
	[[ -s "$out/$part" ]] || { echo "The export left no $part" >&2; exit 1; }
done
ls -l "$out"
