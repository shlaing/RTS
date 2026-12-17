# Decisions

## M0.1: Pin Godot 4.7.2

The project uses the installed Godot 4.7.2 release. The spec prefers Godot 4.8 but
allows a 4.7 fallback if the addons do not run on 4.8. gdUnit4 6.2.3 documents
support for Godot 4.7 and does not list Godot 4.8, so M0.1 uses the available 4.7
line. The exact engine version is enforced by `check.sh`.
