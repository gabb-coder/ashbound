# ashbound

Co-op open-world FPS for up to 4 players, built with Godot 4.4 (GDScript).
Architecture rules and conventions are in [CLAUDE.md](CLAUDE.md).

## Playing

Open the project in Godot 4.4 and run it; the main scene is a small arena on
a scorched plain, with three practice drones to shoot. WASD to move, mouse to
look, Space to jump (pressed while moving at a ledge up to chest height, it climbs
onto it), Shift to sprint, Ctrl or C to crouch (at a sprint this
drops into a slide), left mouse to fire, right mouse to aim down the sight, R to reload. Running
lowers the rifle; it takes a moment to come back up before it fires. Esc
opens and closes the menu; the game starts with it open and keeps running
behind it.

Other players see what your body is doing: crouching, sliding, sprinting
with the rifle lowered, aiming and reloading all show on your figure on
their screens.

The HUD shows a compass, the squad with distances to the other players, your
ammo with a reload bar, a hit marker and damage numbers for confirmed hits,
and a banner when a target goes down.

The look is tuned for the Forward+ renderer (the project default). The
Compatibility renderer has no volumetric fog or ambient occlusion, so the
scene is flatter there.

### Playing together

One player presses **Host session** in the menu. The others type that player's
address into **Host address**, keep the same port, and press **Join session**.
Up to four players; the menu lists who is in each slot. On one machine, run
the game twice and join `127.0.0.1`.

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

Multi-process movement check (spawn slots, a client's movement and crouch
seen by the host and a late joiner, cleanup when peers leave):

```bash
tests/manual/sync_smoke.sh
```

The same check with every peer receiving the others' movement through a
stand-in for a poor connection (delay and jitter in milliseconds, loss in
percent):

```bash
LAG=120 JITTER=40 LOSS=10 tests/manual/sync_smoke.sh
```

Multi-process shot check (each player's shots drawn on the other peers,
and a late joiner shown only the shots fired after it joined):

```bash
tests/manual/shots_smoke.sh
```

It takes `LAG` and `JITTER` the same way. Shots are sent unreliably, so its
exact counts cannot hold with loss.

Set `GODOT` to the Godot binary if it is not on your `PATH` as `godot`.

## Art and fonts

Everything on screen is made in the project from shaders, primitive meshes
and particles; there are no imported models or textures. The UI font is
Rajdhani (Indian Type Foundry), under the SIL Open Font License; the licence
is in `assets/fonts/rajdhani/OFL.txt`.
