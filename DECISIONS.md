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

## M0.3: Versioned JSON replays

A replay is JSON with a format version, a seed encoded as a decimal string, one
command list per tick, and an expected final state hash encoded as a string. The
headless runner replays the commands and exits non-zero for a malformed or
unsupported replay, or when the resulting hash differs from the expected hash.

M0.3 adds a test-only `test_adjust_counter` command that changes a counter
in simulation state. The counter is included in the canonical state hash after
the existing M0.2 fields. Tests must prove a saved replay matches and that removing
or changing its test command makes the hash mismatch. The test command is not a
gameplay command and exists only to verify replay handling until game commands are
implemented.

## M1.1: Integer grid movement and pathfinding

Maps are JSON files containing width, height and blocked tiles; edge cover is
deferred. The simulation uses integer A* with eight directions, cost 10 for a
straight step and 14 for a diagonal step, and forbids diagonal corner cutting.
The single test unit moves at 150 integer units per tick (3 m/s). Move commands
are recorded in replays. Unit position and path are part of the state hash. A move
to a blocked or unreachable tile is rejected without changing simulation state.
Maps use blocked tile pairs `[x, y]`; replays identify their map by JSON resource
path. The test unit starts at the center of tile `(0, 0)`. Its speed and the A*
step costs are stored in `data/simulation/m1_1_rules.json`, checked against
`data/schemas/m1_1_rules.schema.json`. Map files follow
`data/schemas/map.schema.json` and are validated when loaded.

M1.1 acceptance requires 100 seeded random moves to reachable destinations to
arrive successfully.

The M1.1 canonical state hash adds map dimensions and blocked tiles, movement
rule values, the last move target, then the test unit's position and remaining
path. Existing replay hashes are refreshed because these state fields are now
covered by the hash; no prior movement rule changed.

M1.1 adds the replay map field and move command under replay format version 2.
Version 1 remains supported for existing command-only logs and uses an empty
192-by-192 map. Its expected final hash is refreshed to include the new M1.1
state fields.

## M1.2: Squad selection and isometric controls

Replace the single test unit with one squad of six soldiers. A squad move gives
each soldier a separate destination tile near the clicked tile. Use an orthographic
isometric camera; WASD pans, the mouse wheel zooms, and Q/E rotate the view by 90°.
Left-click selects the squad and right-click issues its move order. The view reads
simulation state and sends commands, and does not change simulation positions.
Smooth movement between simulation ticks is view-only. Use Godot built-in shapes
for placeholder soldiers and terrain.

The 3-by-2 formation is centered on the clicked tile in map orientation, with
offsets `(-1,-1), (0,-1), (1,-1), (-1,0), (0,0), (1,0)` in stable roster order.
Invalid slots are reassigned to the
nearest free, in-bounds, unblocked tile reachable by that soldier. Nearest uses
octile tile distance; equal distances use row-major order (lower y, then lower
x). The squad move is rejected without changing state only if the clicked tile
is blocked, outside the map or unreachable from every soldier, or six valid
distinct destinations cannot be assigned. M1.2 tests destination assignment
beside a wall and in a map corner, plus mouse-click-to-tile conversion.

The architecture boundary has one explicit exception: the dedicated
`tests/mouse_tile_mapping_test.gd` may depend on `view/` to test mouse-click-to-tile
conversion. Other tests remain restricted to their existing dependency boundary.

The M1.2 state hash replaces the single test unit's position and path with, in
stable roster order for each soldier, position, destination tile and remaining
path. The test counter remains after the RNG state; map signature and movement
rules follow it. M0.3 and M1.1 replay hashes were refreshed solely because the
hashed state now includes six soldiers' positions, destinations and paths.

## M2.1: Line of sight and directional edge cover

Full blocked wall tiles block line of sight. Low and high edge cover do not.
A ray passing exactly through a tile corner is blocked only when both tiles
beside that corner are full wall tiles. Trenches and shooting are not part of
M2.1.

Edge cover is listed by tile, cardinal direction and level: `north`, `east`,
`south` or `west`, and `low` or `high`. North is decreasing y. Duplicate
tile/direction pairs, unknown directions or levels, and tiles outside the map
make a map invalid. Cover protects only the tile on which it is listed.

The cover query accepts shooter and target tiles and derives which target tile
edges face the shooter. Cardinal shots consider the edge toward the shooter.
Diagonal shots consider both adjoining cardinal edges and use the better cover
level without adding their effects. Front, flank and rear in the tests describe
the shot's direction relative to the covered edge; units do not gain a facing
field.

An integer range query accepts its range as a parameter and compares squared
tile distance with squared range. The exact range limit is in range. It does
not use weapon data or initiate shooting. The firing-range test level exercises
distance, line of sight and directional cover, and displays low and high edge
cover with Godot built-in shapes.

The low and high cover hit-chance penalties are 30 and 60 percent, stored in
`data/simulation/m2_1_cover_rules.json` and validated by its schema. Their
canonical rule signature follows the M1.1 movement-rule signature in the state
hash. M0.3 and M1.1 replay hashes were refreshed only to include the new M2.1
cover-rule values; command and movement rules are unchanged.
