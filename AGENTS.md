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