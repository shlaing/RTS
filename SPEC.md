# Hull Down: RTS specs for agentic development

Draft v0.4 · 16 December 2026 · working title

## Product brief

An original 3D, modern-warfare RTS in the same space as RBGames' Defilade. The player gives orders to squads, and individual soldiers handle cover, danger and wounded mates on their own. All names, art, factions and balance are original.

**MVP:** one map, two sides (Blue and Red), single-player skirmish against a scripted opponent, desktop build. A match lasts 15 to 25 minutes, with up to 60 soldiers per side.

**Not in the MVP:** multiplayer, campaign, aircraft, drones, a third faction, map editor.

## Architecture

Stack: Godot 4.8 with statically typed GDScript, gdUnit4 for tests and gdtoolkit for linting and formatting. Pin exact versions, and confirm in M0.1 that the addons run on 4.8; if not, use 4.7. Scripts and tests run headless from the command line.

| Folder | Owns | May use |
| --- | --- | --- |
| `sim/` | All game rules and state, as plain `RefCounted` classes | `data/` |
| `data/` | Units, weapons and maps as JSON with schemas | nothing |
| `ai/` | Opponent; reads visible state, emits commands | `sim/` types, `data/` |
| `view/` | 3D scenes, camera, models, animation, effects | `sim/` types, `data/` |
| `game/` | Main scene, input, UI, tick loop | all |
| `tools/`, `tests/` | Headless runner, replays, benchmarks, tests | `sim/`, `ai/`, `data/` |

### Simulation rules

- The sim runs at a fixed 20 ticks per second, with no nodes, scene tree, physics, navigation server, wall clock or rendering code. Pathfinding lives in the sim.
- State uses integers only. One tile is 1 m, stored as 1000 units.
- All randomness comes from one seeded RandomNumberGenerator held in state, never the global random functions.
- State changes only through `step(state, commands)`.
- The same seed and command log must produce the same state hash on every tick.

## Game systems

All numbers are starting values and live in `data`, never in code.

### Squads and orders

A squad has 4 to 8 soldiers. Orders are Move, Attack-move, Hold, Garrison, Dig, Retreat and Stop. A new order replaces the old one; Shift queues it.

### Soldier behaviour

Every 5 ticks each soldier picks the highest-priority action that applies:

1. Dive away from a grenade within 5 m.
2. If suppression is 80 or more, go prone and stop advancing.
3. If under fire and exposed, move to the best cover within 8 m.
4. Rescue a downed squadmate if suppression is below 40.
5. Fire at the best visible target in range.
6. Carry out the squad order.

One cover slot holds one soldier. A soldier keeps a chosen slot for at least 2 seconds unless it is destroyed or flanked, which prevents jitter.

### Cover, fire and casualties

- Each tile edge has no cover, low cover (hit chance -30%) or high cover (-60%). Cover counts only if it lies between shooter and target.
- Trenches give -70% from all directions.
- Near misses add 8 suppression and hits add 25, capped at 100. It falls by 10 per second without incoming fire.
- A lethal hit downs the soldier 60% of the time and kills 40%. A downed soldier dies after 45 seconds without rescue.
- A rescuer drags the casualty to cover and treats them for 6 seconds. The casualty returns at 40% health.

### Armoured carrier

- Carries one squad of up to 6. Boarding and leaving take 1 second per soldier.
- Its gun fires at infantry in range while stationary or moving, with lower accuracy on the move.
- It follows orders and does not chase targets. Under anti-armour fire it reverses toward cover, keeping its front to the threat.
- Rifles cannot damage it. Armour is weaker at the sides and rear.
- It stops for friendly soldiers in its path.
- At 25% health it is immobilised and passengers get out. When destroyed, each passenger is downed or killed.

### Economy and bases

- Two limits: supply (spent) and manpower (cap).
- Holding capture points produces supply.
- Trucks carry supply by road from points to a forward operating base (FOB). Destroyed trucks lose their load.
- Buildings: FOB, barracks, motor pool, sandbag wall.
- A side loses when its last FOB is destroyed.

### Units

| Unit | Supply | Manpower | Role |
| --- | --- | --- | --- |
| Rifle squad (6) | 100 | 6 | General infantry, can dig |
| Machine-gun team (3) | 90 | 3 | Suppression |
| Anti-armour team (2) | 110 | 2 | Kills vehicles |
| Armoured carrier | 220 | 4 | Transport and fire support |
| Supply truck | 60 | 1 | Logistics |

### Terrain and vision

The map is a 192 × 192 tile grid. Walls and sandbags have hit points, and destroying them updates cover and pathfinding in the same tick. Each side sees only what its units have line of sight to.

## Art and 3D assets

The view is 3D, while the simulation stays on its flat tile grid and owns all positions, cover and line of sight. Models never decide game results.

- **Camera:** isometric top-down, using an orthographic Camera3D at about 35° pitch and 45° yaw, with pan, zoom and 90° rotation.
- **Style:** low-poly, muted terrain and strong Blue and Red accents. Unit type and state must be readable at normal zoom.
- **Scale:** 1 Godot unit is 1 m, matching one tile.
- **Format:** glTF (`.glb`), from licensed asset packs or Blender. Record each asset's source and licence.
- **Soldier animations:** idle, run, crouch, fire, prone and downed, on one shared skeleton.
- **Order of work:** placeholder shapes until M2.3, then one finished soldier, building and terrain piece as a style test.

## Agent working rules

Copy this section into `AGENTS.md` or `CLAUDE.md` at the repository root.

- Take one task at a time, in milestone order.
- Write the failing test from the acceptance criteria first.
- A task is done only when `./check.sh` passes: typed-GDScript warnings, lint, folder boundaries, tests and replay hashes.
- Never weaken or delete a test to make it pass. Report the conflict instead.
- Never update a replay hash without stating which rule changed.
- Put tunable numbers in `data` with schema validation.
- If the spec is silent or contradictory, record the question in `DECISIONS.md` and ask before building.
- One commit per task, naming its ID.
- I am learning Godot. In each task summary, briefly explain any Godot concept used for the first time and point to the file that uses it.
- When a task needs an asset or model, ask me first. Say what it is for and suggest options. Do not create, generate, download or import it until I agree. Godot's built-in shapes are fine as placeholders.

## Milestones and tasks

Each milestone ends with something you can run and judge yourself.

| ID | Task | Accepted when |
| --- | --- | --- |
| M0.1 | Repository and checks | `./check.sh` passes headless on an empty Godot project |
| M0.2 | Tick loop, seeded generator, state hash | Two runs of 10,000 ticks give identical hashes |
| M0.3 | Headless runner and replays | A saved command log reproduces its final hash |
| M1.1 | Map grid and pathfinding | 100 random reachable moves all arrive |
| M1.2 | 3D camera, selection, move orders | A squad can be selected and moved by mouse |
| M2.1 | Line of sight and cover | Table tests cover front, flank and rear fire |
| M2.2 | Weapons, suppression, casualties | Covered squad beats equal exposed squad in at least 80 of 100 seeds |
| M2.3 | Soldier behaviour | Scripted scenarios pass for grenade, cover and rescue |
| M3.1 | Capture points, trucks, production | Cutting the road stops supply reaching the FOB |
| M3.2 | Vehicles and destruction | A destroyed wall opens a path and removes cover; the carrier test level passes |
| M3.3 | Trenches and fog of war | Hidden enemies never appear in the player's visible state |
| M4.1 | Scripted opponent | It captures points and attacks within 5 minutes |
| M4.2 | UI, win and loss, balance runs | 200 headless matches finish with no crash or stall |

## Test levels

Small maps in `data/levels/` that each test one thing. Each runs headless with a pass or fail result, and can be opened in the game to watch with the debug overlay.

| Level | Checks | Needed by |
| --- | --- | --- |
| Movement course | Paths, doorways and squads crossing | M1.1 |
| Firing range | Range, line of sight and directional cover | M2.1 |
| Squad duel | Suppression, casualties and balance over 100 seeds | M2.2 |
| Behaviour yard | Grenades, cover choice and rescue | M2.3 |
| Carrier course | Boarding, reversing under fire and side armour | M3.2 |

Add a test level for each new unit, and turn each reproducible bug into a scenario.

## Quality targets

- A sim tick with 120 soldiers takes under 10 ms at the 95th percentile.
- Rendering holds 60 fps on a mid-range laptop.
- A debug overlay shows each soldier's action, cover slot and suppression.
- Playtest after M2.3: if soldiers look erratic or ignore orders, fix that before adding content.

## First prompt for your agent

> Read the spec and AGENTS.md. Implement M0.1 only. Show me your plan and any open questions before writing code.
