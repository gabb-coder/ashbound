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

Rounds take time to arrive and drop on the way: the rifle is sighted in at
100 m, so it hits a little high closer in and low beyond that. Shots from
the hip scatter; raising the sight, crouching and standing still tighten
them, and the crosshair's gap is the real spread. Holding the trigger makes
the rifle climb in a set pattern you can learn to pull against. Every third
round is a tracer. What a round strikes decides what it throws up (dust,
stone chips, sparks, splinters) and the mark it leaves.

Other players see what your body is doing: crouching, sliding, sprinting
with the rifle lowered, aiming and reloading all show on your figure on
their screens.

A target shows what a hit did to it: it rocks away from the shot, further
for a hit to the head, and sparks or debris fly from where the round struck.
Firing and rounds landing close by rattle the camera a little.

Everything that moves, fires or lands is heard. Footfalls follow your
stride and the ground under you (dirt, stone, wood, metal), and are quieter
at a crouch and louder at a sprint; kit shifts as you change stance or raise
the rifle. The rifle has its shot, a tail that carries, a click on an empty
magazine and the three stages of a reload. Rounds crack as they pass close
by, and what they strike sounds like what it is. The drones hum while they
stand. Distant sounds arrive late, at the speed of sound; anything with
the world between it and you is quieter and duller; and under the arch or
close behind a wall the space rings differently from the open plain. Other
players make the same sounds for you that they make for themselves.

The HUD shows a compass, the squad with distances to the other players, your
ammo with a reload bar, a hit marker for confirmed hits and a line for each
kill. Damage numbers, a health number over each target and a banner for your
own kills are off by default; **Arcade hit feedback** in the menu turns them
on (the choice lasts until the game is closed).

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

Multi-process combat check (a client's hit claims judged by the host, which
flies each claimed round again; dishonest claims, including one stamped
with a time that has not come yet, are turned down; who hears a drone
rock, drop and start up again, and a late joiner finding one already down
without hearing it fall):

```bash
tests/manual/combat_smoke.sh
```

Multi-process lobby check (the real main scene driven through the menu:
host, join, leave, host leaving, nobody hosting):

```bash
tests/manual/lobby_smoke.sh
```

Multi-process movement check (spawn slots, a client's movement and crouch
seen by the host and a late joiner, its footfalls and shifting kit heard
by the host, cleanup when peers leave):

```bash
tests/manual/sync_smoke.sh
```

The same check with every peer receiving the others' movement through a
stand-in for a poor connection (delay and jitter in milliseconds, loss in
percent):

```bash
LAG=120 JITTER=40 LOSS=10 tests/manual/sync_smoke.sh
```

Multi-process shot check (each player's shots drawn and heard on the other
peers, and a late joiner shown only the shots fired after it joined):

```bash
tests/manual/shots_smoke.sh
```

It takes `LAG` and `JITTER` the same way. Shots are sent unreliably, so its
exact counts cannot hold with loss.

Set `GODOT` to the Godot binary if it is not on your `PATH` as `godot`.

## Sound

Sounds are never played directly. Whatever makes one raises
`EventBus.noise_made` through `Sounds.make()`, and the `AudioDirector` in
the main scene plays it: in the listener's head for their own body and
weapon, from its place in the world for everything else. Enemies will hear
the same events. Each sound is a `SoundSet` resource (`src/audio/sets/`):
layers of at least three recordings each, picked without immediate repeats
and varied in pitch and level.

The recordings are in `assets/audio/`, all CC0; `assets/audio/README.md`
lists where each came from. They are cut, levelled and in part synthesised
by `tools/audio/build_sounds.py`, which rebuilds them from the source packs.
Levels were set by measuring a recording of the game's output, not by ear.

## Art and fonts

Everything on screen is made in the project from shaders, primitive meshes
and particles; there are no imported models or textures. The UI font is
Rajdhani (Indian Type Foundry), under the SIL Open Font License; the licence
is in `assets/fonts/rajdhani/OFL.txt`.
