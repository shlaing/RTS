#!/usr/bin/env python3
"""Reject explicit res:// dependencies that cross the architecture boundaries."""

from __future__ import annotations

import re
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
ALLOWED = {
    "data": set(),
    "sim": {"data"},
    "ai": {"sim", "data"},
    "view": {"sim", "data"},
    "game": {"sim", "ai", "data", "view"},
    "tools": {"sim", "ai", "data"},
    "tests": {"sim", "ai", "data"},
}
TEST_DEPENDENCY_EXCEPTIONS = {
    "mouse_tile_mapping_test.gd": {"view"},
    "isometric_camera_test.gd": {"view"},
    "debug_grid_test.gd": {"game"},
	"soldier_bubble_test.gd": {"view"},
}
RESOURCE_PATH = re.compile(r"res://([^\"']+)")


def main() -> int:
    violations: list[str] = []
    for owner, allowed_dependencies in ALLOWED.items():
        owner_dir = ROOT / owner
        if not owner_dir.exists():
            continue
        for script in owner_dir.rglob("*.gd"):
            script_dependencies = allowed_dependencies
            if owner == "tests" and script.name in TEST_DEPENDENCY_EXCEPTIONS:
                script_dependencies = (
                    allowed_dependencies | TEST_DEPENDENCY_EXCEPTIONS[script.name]
                )
            for line_number, line in enumerate(script.read_text(encoding="utf-8").splitlines(), 1):
                if not re.search(r"\b(?:preload|load)\s*\(", line):
                    continue
                for match in RESOURCE_PATH.finditer(line):
                    target_owner = match.group(1).split("/", 1)[0]
                    if target_owner in ALLOWED and target_owner not in script_dependencies:
                        relative = script.relative_to(ROOT)
                        violations.append(
                            f"{relative}:{line_number}: {owner}/ may not depend on {target_owner}/"
                        )

    if violations:
        print("Folder boundary violations:", file=sys.stderr)
        print("\n".join(violations), file=sys.stderr)
        return 1

    print("Folder boundaries passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
