# ashbound

Co-op open-world FPS for up to 4 players, built with Godot 4.4 (GDScript).
Architecture rules and conventions are in [CLAUDE.md](CLAUDE.md).

## Playing

Open the project in Godot 4.4 and run it; the main scene is a greybox sandbox.
WASD to move, mouse to look, Space to jump, Shift to sprint, Esc to release the
mouse (click to capture it again).

## Running the checks

After a fresh clone, import the project once so Godot builds its `.godot/` cache:

```bash
godot --headless --path . --import
```

Unit tests (GUT):

```bash
godot --headless --path . -s addons/gut/gut_cmdln.gd
```

One test needs a display to capture the mouse and reports as pending in a
headless run. To run it too, drop `--headless` (on a machine without a screen,
prefix the command with `xvfb-run -a` and add `--rendering-driver opengl3`).

Multi-process network check (host, client, late joiner, disconnects):

```bash
tests/manual/net_smoke.sh
```

Set `GODOT` to the Godot binary if it is not on your `PATH` as `godot`.
