# ashbound

Co-op open-world FPS for up to 4 players, built with Godot 4.4 (GDScript).
Architecture rules and conventions are in [CLAUDE.md](CLAUDE.md).

## Playing

Open the project in Godot 4.4 and run it; the main scene is a greybox sandbox.
WASD to move, mouse to look, Space to jump, Shift to sprint, left mouse to
fire, R to reload. Esc opens and closes the menu; the game starts with it
open and keeps running behind it.

### Playing together

One player presses **Host** in the menu. The others type that player's
address into **Host address**, keep the same port, and press **Join**. Up to
four players. On one machine, run the game twice and join `127.0.0.1`.

The session uses UDP on the chosen port (7777 by default). Across the
internet the host has to forward that port; there is no relay or matchmaking.

## Running the checks

After a fresh clone, import the project once so Godot builds its `.godot/` cache:

```bash
godot --headless --path . --import
```

Unit tests (GUT):

```bash
godot --headless --path . -s addons/gut/gut_cmdln.gd
```

Multi-process network check (host, client, late joiner, disconnects):

```bash
tests/manual/net_smoke.sh
```

Multi-process combat check (a client's hit claims judged by the host):

```bash
tests/manual/combat_smoke.sh
```

Multi-process lobby check (the real main scene driven through the menu:
host, join, leave, host leaving, nobody hosting):

```bash
tests/manual/lobby_smoke.sh
```

Multi-process movement check (spawn slots, a client's movement seen by the
host and a late joiner, cleanup when peers leave):

```bash
tests/manual/sync_smoke.sh
```

Multi-process shot check (each player's shots drawn on the other peers,
and a late joiner shown only the shots fired after it joined):

```bash
tests/manual/shots_smoke.sh
```

Set `GODOT` to the Godot binary if it is not on your `PATH` as `godot`.
