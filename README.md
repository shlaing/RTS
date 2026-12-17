# Hull Down

This is a Godot 4.7.2 project. The project contains only a blank 3D scene at this
milestone.

## Development checks

Install Python 3, create a virtual environment, then install the pinned linter:

```sh
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements-dev.txt
```

gdUnit4 6.2.3 from
[godot-gdunit-labs/gdUnit4](https://github.com/godot-gdunit-labs/gdUnit4), tagged
`v6.2.3`, is included under `addons/gdUnit4` with its license. Run `./check.sh`
to import and launch the project, verify folder boundaries, lint GDScript, and
run the headless tests.
