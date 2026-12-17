#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"
PATH="$ROOT_DIR/.venv/bin:$PATH"
export PATH
XDG_CACHE_HOME="$ROOT_DIR/.cache"
export XDG_CACHE_HOME

GODOT_BIN="${GODOT_BIN:-godot}"
EXPECTED_GODOT_VERSION="4.7.2.stable.official.ed1daf0bf"
ACTUAL_GODOT_VERSION="$("$GODOT_BIN" --version)"
if [[ "$ACTUAL_GODOT_VERSION" != "$EXPECTED_GODOT_VERSION" ]]; then
	printf 'Expected Godot %s; found %s.\n' "$EXPECTED_GODOT_VERSION" "$ACTUAL_GODOT_VERSION" >&2
	exit 1
fi

if ! command -v gdlint >/dev/null 2>&1; then
	printf 'gdlint is missing. Install requirements-dev.txt in your Python environment.\n' >&2
	exit 1
fi
ACTUAL_GDTOOLKIT_VERSION="$(gdlint --version | awk '{print $2}')"
if [[ "$ACTUAL_GDTOOLKIT_VERSION" != "4.8.0" ]]; then
	printf 'Expected gdtoolkit 4.8.0; found %s.\n' "$ACTUAL_GDTOOLKIT_VERSION" >&2
	exit 1
fi

if [[ ! -f addons/gdUnit4/bin/GdUnitCmdTool.gd ]]; then
	printf 'gdUnit4 6.2.3 is missing from addons/gdUnit4. See README.md.\n' >&2
	exit 1
fi
if [[ "$(cat addons/gdUnit4/VERSION)" != "6.2.3" ]]; then
	printf 'Expected gdUnit4 6.2.3 in addons/gdUnit4.\n' >&2
	exit 1
fi

echo 'Checking GDScript folder boundaries...'
python3 tools/check_folder_boundaries.py

echo 'Linting project GDScript...'
find ai game sim tests tools view -type f -name '*.gd' -print0 | \
	xargs -0 python3 tools/run_gdlint.py

echo 'Importing project headlessly...'
"$GODOT_BIN" --headless --path . --editor --quit

echo 'Launching the empty main scene headlessly...'
"$GODOT_BIN" --headless --path . --quit-after 2

echo 'Running gdUnit4 tests headlessly...'
"$GODOT_BIN" --headless --path . -s \
	res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests --ignoreHeadlessMode
