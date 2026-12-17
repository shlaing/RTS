#!/usr/bin/env python3
"""Run gdtoolkit with its parser cache inside the workspace."""

from pathlib import Path

from gdtoolkit.parser import parser


parser._cache_dirpath = str(Path(__file__).resolve().parents[1] / ".cache" / "gdtoolkit")

from gdtoolkit.linter.__main__ import main


if __name__ == "__main__":
    main()
