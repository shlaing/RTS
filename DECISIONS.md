# Decisions

## M0.1: Pin Godot 4.7.2

The project uses the installed Godot 4.7.2 release. The spec prefers Godot 4.8 but
allows a 4.7 fallback if the addons do not run on 4.8. gdUnit4 6.2.3 documents
support for Godot 4.7 and does not list Godot 4.8, so M0.1 uses the available 4.7
line. The exact engine version is enforced by `check.sh`.

## M0.2: Minimal deterministic tick state

The initial simulation state has no game entities. It contains the tick count, the
initial seed and the state of its `RandomNumberGenerator`. Each simulation step
accepts an empty command list, advances the tick count by one and draws one number
from that generator so seeded randomness is exercised. The canonical state hash
includes these fields in this fixed order: tick count, initial seed, generator
state. Future state fields must be added to the hash in a documented order.

M0.2 determinism checks compare hashes after 10,000 ticks: the same seed must
produce the same hash in separate runs, and different seeds must produce different
hashes.
