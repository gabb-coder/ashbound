# ashbound

Co-op open-world FPS for up to 4 players, built with Godot 4.4 (GDScript).
Architecture rules and conventions are in [CLAUDE.md](CLAUDE.md).

## Playing

Open the project in Godot 4.4 and run it; the main scene is a small arena on
level ground, with three practice drones to shoot and two packs of
monsters further out, in the middle of 16 km of burnt hills you can walk
into on every side ([World](#world)). WASD to move, mouse to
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

You have 100 health, and it does not come back on its own. A hit knocks
your view away from where it came from and slows you for a moment. At 0 you
go down: your view drops to the ground, the rifle is lowered, you can only
crawl, and you bleed out in 30 s, or in 8 s if you are playing alone or the
whole squad is down. A teammate revives you by holding interact (E) within
2 m of you for 4 s; moving away or letting go stops it. One teammate
revives you at a time: a second one holding E takes over if the first lets
go. You get up with 30 health. If you bleed out you are dead, and 8 s later
you respawn at the start with full health, on a spot nobody is standing on.
After a revive or a respawn nothing can hurt you for 1.5 s. The host keeps
everyone's health and runs every timer. Rounds do not hurt other players
(there is no friendly fire); the Ashmaws do.

Ashmaws keep to dens past the arch to the north and out on the level ground
to the south-east, three to a pack. They know only what they see, hear and feel:
they see ahead of them and not behind, are slower to notice you when you
crouch or keep still, and cannot see through stone; a shot carries a long way, footfalls much less
so, and a wall between you muffles both. One that hears something comes to
look and searches the ground there. One that makes you out howls, which
brings the others, and the pack spreads round you rather than queueing up,
two going in at a time. Every attack is announced: the pale sac under its
jaw swells and it draws a rising breath (or hisses, with a paw raised, when
it is close). When the breath stops, it has picked its line and will not
turn from it: that is the moment to step aside. The sac is its weak spot,
and a round there before the breath stops breaks the attack off. Its skull is
plated: a hit there is worth no more than one to the body. They will not
follow you off the level ground round the arena, some 130 m out, nor for long to where they
cannot reach you: stay there three seconds or so and they give you up.

Everything that moves, fires or lands is heard. Footfalls follow your
stride and the ground under you (dirt, stone, wood, metal), and are quieter
at a crouch and louder at a sprint; kit shifts as you change stance or raise
the rifle. The rifle has its shot, a tail that carries, a click on an empty
magazine and the three stages of a reload. Rounds crack as they pass close
by, and what they strike sounds like what it is. The drones hum while they
stand. A monster's paws, breath, howl and jaws are heard as they are seen,
and its direction and distance can be told from them. Distant sounds arrive
late, at the speed of sound; anything with the world between it and you is
quieter and duller; and under the arch or close behind a wall the space
rings differently from open ground. Other players make the same sounds
for you that they make for themselves.

The HUD shows a compass, the squad with distances to the other players, your
ammo with a reload bar, a hit marker for confirmed hits and a line for each
kill. Your health is a bar in the lower left: a pale strip shows what the
last hit took before it drains away, and the bar turns red below 30. Red
arcs around the middle of the screen point to where hits came from and
fade. While you are down the middle of the screen counts down your
bleed-out, and a ring fills while a teammate revives you; while you are
dead it counts down to your respawn. Next to a downed teammate it says
HOLD [E] TO REVIVE, naming the key interact is bound to, and the ring fills
while you hold it. The squad list shows DOWN with the time left, or DEAD,
beside a teammate who has fallen. Damage numbers, a health number over each
target and a banner for your own kills are off by default; **Arcade hit
feedback** in the menu turns them on (the choice lasts until the game is
closed).

The land lies under a low afternoon sun seen through ash haze. Shadows are
long and soften away from what casts them, the light in them comes from the
sky, and distant things fade into the haze. Nothing else glows unless it is
hot or lit: the ground round the vents, a drone's core and the rifle's sight
dot. The look is tuned for the Forward+ renderer (the project default). The
Compatibility renderer has no ambient occlusion and no glow in the haze
toward the sun, so the scene is harsher and flatter there.

### The story

The start screen offers the story's chapters and **FREE ROAM**. The first
chapter, *The Lid*, is played in the same yard: a sledge brings three iron
lids, and three burning vents have to be closed. Hold E at the sledge to take a
lid. With one in your hands you walk, cannot fire, and put it down with E.
At a vent, hold E to set it, and then again to pack clay round its edge;
two at it are twice as quick, and what is packed stays packed if you let go.
The sledge also has ammunition. Friends join as in free roam, at any point.
What you carry when you fall or leave stays where you were; a lid left far
outside the yard is back beside the sledge once nobody is near it. If the host
leaves, everyone else can go on alone from there.

The second chapter, *Cold Acre*, begins at dusk, 350 m from the yard, with a
walk of 560 m over open ground to the farm. Follow the Standing Men uphill to
the farm; one of them has fallen and can be stood up again (hold E, quicker
with two). Three animals live at the farm. They are blind and go by what they
hear: walk softly near them, and a shot at tin, somewhere else, calls them
there. The last man before the farm has ammunition and dressings beside him,
and is where you wake if you fall; each man you have reached is a place to
wake, and marks on the ground show which way you were dragged. When everybody
falls, the animals are back at their places too.

At the end of the first chapter the host's end card offers to go on: everyone
in the session goes along, wherever they are, on their feet and with a full
weapon. The second chapter can also be started by itself. Nothing is saved
yet: quitting loses the story.

### Playing together

One player presses **Host session** in the menu. The others type that player's
address into **Host address**, keep the same port, and press **Join session**.
Up to four players; the menu lists who is in each slot. On one machine, run
the game twice and join `127.0.0.1`.

The session uses UDP on the chosen port (7777 by default). Across the
internet the host has to forward that port; there is no relay or matchmaking.
In a browser it is simpler: see [Browser version](#browser-version).

The host has the last word on hits. Your shot, its tracer and where it lands
show on your screen at once; your game then tells the host what your round
struck, and the host flies that round again before any damage is done.
Moving targets, monsters among them, are drawn on your screen a moment in the past, as late as
their updates have lately been arriving (0.06 s at the least, 0.35 s at the
most), and your game tells the host how far behind that is. To judge a hit
on something that moves, the host puts it back where your screen showed it
when your round got there, from a record of where it has been, so a hit on
what you saw counts. It rewinds at most one second; a claim that arrives
later than that is turned down. Targets that stand still, like the practice
drones, are judged where they stand. A monster's bite is judged the same way
round: against where you were when your screen showed its jaws close, so a
dodge that worked for you worked.

Your own player moves on your screen without waiting for anyone. The host
believes where your game says it is as long as a body could have got there:
not faster than anyone can run, not through the air or the ground. A player
who does not keep to that is put back where they last were.

The host runs every monster's mind. Everyone else is told each thing it does
as it starts, and draws it a moment late, as they do players.

## Browser version

The game also runs in a desktop browser, alone or with up to three friends,
with nothing to install. It is drawn with the simpler Compatibility renderer.

### Playing with friends in a browser

1. One of you opens the game's page and presses **Host a room**. A room code
   of six letters and numbers appears.
2. Press **Copy link** and send the link to your friends, or tell them the code.
3. Your friends open the link and press **Join room**. Without the link, they
   open the same page and type the code in first. Finding the room can take up
   to half a minute.

Friends can join at any time while there is a free place. If someone drops
out, they can join again with the same code.

What to know before you start:

- **The host's computer runs the game for everyone.** It has to stay awake and
  online. The host may switch to another tab or window, but closing or
  reloading the page ends the game for everybody, and the next room gets a new
  code.
- **Some networks do not let two players connect.** Office, school, hotel and
  mobile networks are the likeliest. The game then says that it found the room
  but could not connect; trying another network usually helps. Whoever runs
  the site can add a relay, which gets around most of this (see below).
- **Everyone needs the browser version.** The desktop version cannot join a
  browser room, nor the other way round.
- **Your friends' computers learn your network address**, and yours learns
  theirs, because the game runs directly between you. The website and the
  public servers that help you find each other see it too. Only share a code
  with people you trust. If it got out, **Change room code** in the menu gives
  the room another one, and those already in the game stay.
- **A room stops taking new players** when nobody has joined for two hours, or
  when the host has been alone with the page hidden for 20 minutes. The game
  goes on, and **Reopen room** lets people in again, perhaps with a new code.

### Building and running it

Build it into `build/web/` on Linux, then play it on this machine:

```bash
tools/web/build.sh
node tools/web/serve.mjs build/web
```

`serve.mjs` (Node 22) prints the address to open, and runs the service that
room codes need in the same process. Open the page in two windows to try
co-op. It serves this machine only and contacts no outside server.
`--port=` picks the port, and `--signal=https://...` uses the room service of
a deployment instead of its own.

`PREVIEW=1 tools/web/build.sh` makes a preview build, which may also offer what
is only being tried out (`src/tryout`, now the drag try-out). A preview
deployment on Vercel is one by itself. Every other build leaves that folder
out, and a production deployment refuses to be a preview.

The build fails when the game's data (`index.pck`) is larger than
`tools/web/check_pack.sh` allows, since everybody downloads all of it first.

`vercel.json` has Vercel run the same build. Pushing does not publish
anything: automatic deployments are off, so each one is started by hand.

A deployment also runs `api/signal.mjs`, which passes the players' connection
details between them until they are linked; the game itself never goes through
it. It waits for messages in Vercel Queues and reads these environment
variables:

| Variable | |
| --- | --- |
| `SIGNAL_SECRET` | **Required.** At least 32 random characters, for instance from `openssl rand -hex 32`. It signs the hosts' claims to their room codes. Without it nobody can open or join a room; solo play still works. |
| `ICE_SERVERS` | Optional. A JSON array of STUN or TURN servers, to use instead of the public STUN servers of Cloudflare and Google. |
| `TURN_KEY_ID`, `TURN_KEY_API_TOKEN` | Optional, and only together. A Cloudflare TURN key: players whose networks allow no direct connection then play through Cloudflare's relay, which is charged by traffic. |

Set them in the Vercel project's settings, never in the repository.

**Limit how often one address may call the service**, which cannot do that
itself: it keeps nothing between requests, and anyone can send it some. In the
Vercel project's firewall, add a rate limit rule for the path `/api/signal`:
300 requests in 60 seconds for each IP address, and deny what goes over. Four
players behind one address stay below that. Without the rule, one person with a
script can use up the project's queue operations and function time. Do not set
the TURN variables without it: whoever opens a room is handed access to the
relay, so they could also run up its bill.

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

It takes `LAG`, `JITTER` and `LOSS` too (see the movement check below);
then every message a peer receives, hit claims and the host's clock
included, comes through the poor connection.

Multi-process lag compensation check (a target sliding to and fro on a
rail: the host's shots at it and a client's shots at where its screen draws
it are accepted, and so are a late joiner's; claims aimed a metre above the
head, or stamped too long ago to rewind, are turned down; the host forgets
a client that leaves):

```bash
tests/manual/lagcomp_smoke.sh
LAG=120 JITTER=40 LOSS=10 tests/manual/lagcomp_smoke.sh
```

On a clean link every honest claim must be accepted; at 120/40/10, at least
95 % of the client's and 90 % of the late joiner's, and it also checks that
judging them where the target was when they arrived would have turned at
least half of them down. Past that profile (for instance
`LAG=250 JITTER=80 LOSS=5`) the view delay reaches its 0.35 s limit, so it
only checks that no dishonest claim is accepted and that nothing logs an
error, and reports how many honest claims got through.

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

The same check with every peer receiving everything from the others through
a stand-in for a poor connection (delay and jitter in milliseconds, loss in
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

Multi-process player health check (the host puts a client down and every
peer shows the same bleed-out deadline; a teammate walks over and revives
it; put down again with nobody coming, it bleeds out, dies and respawns,
and the others see it jump to the respawn point with no footfalls on the
way; a late joiner, arriving while it is down, is told the same health,
condition and deadline as the host holds; a reviver who leaves in the
middle of a revive ends it on every peer):

```bash
tests/manual/health_smoke.sh
LAG=120 JITTER=40 LOSS=10 tests/manual/health_smoke.sh
```

It uses shorter timers than the game (`tests/manual/fast_player_health.tres`)
and spaces its steps out further on a poor connection.

Multi-process monster check (a pack hears a shot, comes to look, howls,
hunts and bites a player; every peer is told the same states in time to
show each windup; a client's shots at the throat break an attack off; a late
joiner is told of monsters already hunting; a player who leaves is forgotten):

```bash
tests/manual/monsters_smoke.sh
LAG=120 JITTER=40 LOSS=10 tests/manual/monsters_smoke.sh
```

Multi-process open world check (the client is sent 440 m out and runs on over
a shift of its origin, the late joiner 620 m out the other way: all have the
same ground, the host keeps it solid round each of them and lets go of it
once they are gone, nobody gets to ground that is not there yet, everyone
sees the runner with its feet on the ground, and its rounds land in the same
place on every peer, on a hill none of them has loaded):

```bash
tests/manual/world_smoke.sh
LAG=120 JITTER=40 LOSS=10 tests/manual/world_smoke.sh
CHEAT=speed tests/manual/world_smoke.sh
```

With `CHEAT` the client breaks the rules in the middle of its run, and has to
be put back, once, where every peer then sees it, and be able to walk on:
`speed`, `teleport`, `fly` or `under` (into the ground).

Multi-process story check (the host starts the story and then hosts; a friend
hears of every change and gets over one that was lost, another who joins late
is told everything, what a leaver carried lies where they stood, a host whose
story is another version turns nobody's game upside down, and a guest whose
host has left goes on alone with its own copy):

```bash
tests/manual/story_net_smoke.sh
LAG=120 JITTER=40 LOSS=10 tests/manual/story_net_smoke.sh
```

Holding E and carrying (`story_hold_smoke.sh`), and the yard's vents, lids
and Standing Men (`story_yard_smoke.sh`), between three processes:

```bash
tests/manual/story_hold_smoke.sh
tests/manual/story_yard_smoke.sh
```

The chapters, played with the keys and the mouse by scripted players in the
real scene. `story_walkthrough.sh` has one play alone, from the start screen
to the end card (`plain` is the first chapter, `acre` the second, some four
minutes each; `both` goes on from one to the other), and then the other ways
they can go. `story_smoke.sh` has a host, a guest and a latecomer play the
first together, two of whom leave with a lid in their hands.
`story_acre_smoke.sh` is about the second: going on to it from the end card
with one friend dead and one in the menu, or with one who has already wandered
up the valley, a guest alone at the farm with the host 900 m away, joining
late, losing the host, and everybody falling:

```bash
tests/manual/story_walkthrough.sh plain acre
tests/manual/story_walkthrough.sh
tests/manual/story_smoke.sh
tests/manual/story_acre_smoke.sh
LAG=120 JITTER=40 LOSS=10 tests/manual/story_smoke.sh
LAG=120 JITTER=40 LOSS=10 tests/manual/story_acre_smoke.sh
```

#### How a chapter is written

A chapter is `src/story/content/<id>/`. Besides that, it is named by the
chapter before it (`ChapterData.next`), the start screen, its first step in
`StoryState.FIRST_STEPS`, whichever of its own scenes ask for it (as
`acre_parts.tscn` does), and `CHAPTERS` in `tests/test_story_content.gd`. The
folder holds:

- `chapter.tres`: its steps, each with its order and what ends it; its cues,
  what happens once when something is so; and what the chapters before it
  leave behind (`before`), for a crew that starts with this one.
- `lines/`: what is said. A line can be only for one step (`only_in`), and
  can ask for quiet after it (`pause_after`).
- `direction.tres`: which animals which cue calls, from where, to where.
- `places.tres`: where things are, where the crew starts, and where it wakes
  once which flag is set.

`tests/test_story_content.gd` holds every chapter to the same rules (every step
can end, every name exists, no line is longer than the strip), and
`tests/test_story_play_acre.gd` and `test_story_play_acre_troubles.gd` play the
second from start to end on paper in several ways, and with everybody falling,
parting or leaving at each step. `StoryChapters.prepared()` is the state a
later chapter starts from; `tests/test_story_chapters.gd` compares it with the
first played out.

The monsters' sounds, recorded as the game mixes them three metres off and
measured: a breath, a walk, each attack, the huff, the howl, a stagger, a
death and the corpse sinking are each heard, and each breath in before an
attack stops dead at the moment it commits, standing or just come to a stop.
The snap and the skid are only heard within the strike, and nothing is
compared with the rifle. It needs `xvfb-run`, `ffmpeg` and Python with
numpy, but no speakers:

```bash
tests/manual/creature_audio_capture.sh
```

Browser co-op check (the real game in Chromium pages: friends join by code,
walk and shoot; a full room, a wrong code and another version are turned
away; requests that fail once, an answer that gets lost, players who give up
or close their tab, even as the link opens, and a link that works only by the
address found last; a host who changes the code; a player who sends more than
the engine can take; a host whose page is hidden for a minute while another
friend joins, is closed, or crashes; a friend who joins a crew in Chapter 2):

```bash
tests/manual/web_smoke.sh
LAG=120 JITTER=40 LOSS=10 tests/manual/web_smoke.sh
```

It needs Node 22, Chromium and about 6 GB of free memory, and takes some four
minutes, most of it waiting for pages to start. Nothing is drawn, so it says
nothing about how the game looks. It first makes a debug build with the test
scenes in `build/web_smoke/`; `BUILD=build/web_smoke` tests the one already
there. Set `GODOT` and `TEMPLATES` (see `tools/web/build.sh`) so that this
does not download Godot, and `CHROMIUM` to the browser if it is not
Playwright's. The room service, the page's own script and the local server
have quicker tests of their own:

```bash
node --test tests/web/*.test.mjs
```

Set `GODOT` to the Godot binary if it is not on your `PATH` as `godot`.

## World

Everything outside the arena's level ground (256 × 320 m) is made from one
number, the ground seed. The host picks it for each session and sends it to
whoever joins; every peer works out the same hills from it, so no ground is
ever sent. The land spans about 85 m from its lowest hollow to its highest
ridge, with cliffs in between, and ends about 8 km out in a wall nobody can
climb. Ground steeper than 42° cannot be walked on: you slide down it.

- **Heights** (`src/world/terrain_generator.gd`): a pure function of the seed
  and a place, the same to the bit on every platform tried (x86-64, arm64,
  browser). `default_terrain.tres` holds the shape of the land. Changing it
  changes the world for everyone, so all players need the same version.
- **Levelled places** (`src/world/sites/`): a `SiteLayout` lists shelves,
  bowls and cuttings (`SiteStamp`) that the generator works into those
  heights, so solid ground, drawn ground, rays and the host's check of
  movement all have them. Only the story has any (`story_sites.tres`), and
  only on the seed they were fitted to, which `StoryGround` sets; free roam's
  ground is what it was, to the last bit. `tools/story/find_valley.tscn`
  looks for a seed that has room for them and fits them. Moving a place
  changes the story's land: every player needs the same build, and
  `tests/test_story_valley.gd` has to be pinned anew.
- **Solid ground** (`chunk_manager.gd`): height maps of 64 × 64 m in a block of
  three by three round each player: on the host round everyone and every
  monster, on a client round its own player. `ChunkManager.require()` makes the ground under a
  place at once, for spawns and teleports.
- **Seen ground** (`terrain_view.gd`): tiles of 32 m near the camera, up to
  1024 m at 4 km. A tile slides onto the next bigger one's surface before that
  takes over, so the change does not show. Soil gives way to bare rock on
  steep ground, in what you see and in what a foot or a round meets.
- **Rays** (`world_ray.gd`): use `WorldRay` for sight, sound and rounds, not the
  physics engine directly. It also meets ground nobody has loaded, and works
  round an engine fault that lets long rays through height maps.
- **Putting a character elsewhere** (`body_placement.gd`): call
  `BodyPlacement.settle()` after moving one a long way in one go. The physics
  engine otherwise sweeps it over all the ground between.
- **Time**: new ground gets at most 2 ms a frame, 1 ms in a browser
  (`default_ground_streaming.tres`). While there is none to stand on or see, at
  the start or in a new world, the screen stays dark.

In a browser, running 1 km took 0.29 ms a frame on average for new ground, and
0.36 ms for a host with three others running far apart. 95 % of frames spent
less than 1.3 ms on it; the worst spent 17 ms. The whole
frame took 4 to 5 ms, and 7 ms or less in 95 % of them. That is processor time
on the cloud machine this was made on, with the 3D view switched off. The first
ground takes about 0.6 s of work before the screen clears. What drawing it
costs has not been measured on a real GPU.

### What stands on the land

Woods, boulders, field walls, small ruins, houses, farmsteads and hamlets,
mills and engine houses, ropeways, small railways with their bridges, grass and
stones (`src/world/scenery/`). It is made like the ground: `SceneryPlan` works
out from the seed alone what stands in a chunk, every peer gets the same, and
nothing of it is sent.

- **Rules** (`default_scenery_rules.tres`): which kinds there are, how many, how
  far apart and on what ground. `free_scenery.tres` and `story_scenery.tres` add
  what one kind of world has of its own: what is put down by hand and what stays clear.
  In the story that is every start, wake spot, way and line of sight of its
  chapters.
- **Raise `SceneryPlan.VERSION`** with every change to what the plan answers for
  the same seed, and pin `tests/test_scenery_plan.gd` anew. A guest with
  another version is turned away: it would walk through another world.
- **Solid parts** are boxes of the chunk (`scenery_bodies.gd`), the same on every
  peer whatever its graphics settings, each with its surface. Grass, twigs,
  small stones and ropes are only drawn.
- **Kit** (`kit/`): buildings are put together from modules by recipes, and
  every module says which of its boxes are solid.
- **Drawn parts** (`view/`): chunks near the camera are drawn in full, those
  further off in simpler forms, up to 1.5 km. The reaches are in
  `scenery_view_settings.gd`; the browser has shorter ones.
- **The yard** (`src/world/yard/`) is laid out by `tools/yard/build_yard_plan.py`,
  the farm and its road by `tools/story/lay_fields.gd`. After changing what is
  solid there, bake the animals' map of the farm again
  (`tools/story/bake_site_nav.gd`; the command is at its head).

What the world does not have yet: monsters out in the open (the Ashmaws stay
on the level ground), anything to pick up there, and harm from falling.

What the host lets a cheat get away with (`default_movement_limits.tres`; it
leans towards believing, so that nobody honest is put back):

- Running about 1.3 times as fast as a sprint (8.1 m/s), or 9 m/s by
  bobbing up and down all the while.
- Up to 16 m at once now and then, and up to about 58 m after 5 s or more of
  saying nothing, as long as that is no faster on the whole.
- Floating 0.4 m over the ground, or for some 10 s up to 5 m over it by seldom
  saying where they are.
- Running on for up to 18 s after being downed, by keeping silent for most of
  that time.
- Running with a lid in their hands for the first 6 s of carrying it, and
  jumping with it.
- Getting up a cliff by 2 m at a time, from one ledge that can be stood on to
  the next.

Someone honest whose connection goes dead for longer than about 8 s while
they run straight on, and then comes back, is put back to where it broke off.

## Sound

Sounds are never played directly. Whatever makes one raises
`EventBus.noise_made` through `Sounds.make()`, and the `AudioDirector` in
the main scene plays it: in the listener's head for their own body and
weapon, from its place in the world for everything else. Monsters hear
the same events. Each sound is a `SoundSet` resource (`src/audio/sets/`):
layers of at least three recordings each, picked without immediate repeats
and varied in pitch and level.

The recordings are in `assets/audio/`, all CC0; `assets/audio/README.md`
lists where each came from. They are cut, levelled and in part synthesised
by `tools/audio/build_sounds.py`, which rebuilds them from the source packs;
the players' hurt sounds and the Ashmaw's are made by
`tools/audio/creature_sounds.py`, some from those recordings and some, its
voice among them, synthesised.
Levels were set by measuring a recording of the game's output, not by ear.

## Light and atmosphere

The world is lit the way an outdoor scene is: one shadow-casting sun,
11.5° above the horizon, and the sky. There is no fill light and no flat
ambient colour. Shade is lit by the sky alone, darkened by screen-space
ambient occlusion where surfaces close in. Exposure is fixed (AgX
tonemapping at exposure 1.0, no auto exposure), and every light value is in
one unit: 1 = 4403 cd/m², the sky's light on open ground divided by π.
Anything else that glows is hot or lit from inside. The vents are hot
ground at about 1400 K, each lighting its surroundings with an omni light
that falls off with the square of distance. Embers glow in some cracks and
drift on the air, at about 1300 K and too small to light anything; a drone's
core lights the drone, and the rifle's sight dot is an LED.

- **Sky** (`src/world/shaders/ash_sky.gdshader`): a per-channel Perez sky
  fitted to a Monte Carlo simulation of smoke haze (optical depth 0.25) with
  the sun at its current height. Its brightness follows the sun's, except
  for the haze at the horizon, which takes the fog's colour; a change to the
  sun's energy needs the same change to the fog's. The sky is the only
  source of ambient and reflected light.
- **Haze** (`src/world/atmosphere.gd`): exponential distance fog with 3 km
  visibility (0.0013 per metre). A wall at 50 m keeps 94 % of its contrast,
  one at 500 m about half, and the horizon fades into the sky. The
  `Atmosphere` script on the WorldEnvironment thins the haze with the
  viewer's canonical altitude (by a factor of e every 190 m) and copies it
  into the sky, so the horizon has no seam. Godot's own height fog is not
  used: it is set in engine space, so it would move with every
  floating-origin shift.
- **Shadows**: four cascades out to 250 m. The sun's 0.5° disc softens a
  shadow's edge with its distance from the caster.
- **Bounce light**: the sky's lower half holds the ground's reflection of
  sun and sky, so ambient light reaches surfaces facing down too. SDFGI was
  tried and left out: it stalled for two frames on every floating-origin
  shift and added 60-75 % to the frame time in this session's renderer.
- **Surfaces**: photographed CC0 PBR sets (`assets/textures/`) with
  roughness and normal maps. The ground (`ash_ground.gdshader`) mixes two
  sets with aperiodic noise and adds stony patches, soot cracks where the
  soil is baked, drifts of pale ash downwind and the vents' hot ground, all
  placed in canonical coordinates so nothing jumps when the origin shifts.
  Worn ways (`src/world/ground/`) are data: the yard's, the valley's track,
  and roads that find their own way into the hills of any seed. They are only
  drawn. `GroundPatches` tells scripts where the shader shows stones. The player figures, drones and rifle get roughness and normal
  variation from noise. The hot ground's positions are listed in the ground
  material and must match the vent nodes; `tests/test_sandbox_lighting.gd`
  checks that they do.

### Frame budget

Not measured on a real GPU: this was built in a session that had only a
software renderer (llvmpipe). The estimate for a GTX 1060 at 1920×1080 in
Forward+ is about 4.2 ms of a 16.7 ms frame for lighting, haze and the
post-processing chain, over the arena's own ground, before there was open
ground round it. In milliseconds:
- sun shadows: 1.5
- ground shader: 0.8
- SSAO: 0.7
- vent lights: 0.4
- glow: 0.3
- panel textures: 0.3
- sky, fog, tonemapping and debanding: about 0.2

These numbers are scaled from published benchmarks of each effect, not
measured; measure them before relying on them. Monsters are not in the
estimate: each is one skinned mesh of about 6,300 triangles in five draws,
plus its shadow. Posing one took about 0.13 ms of CPU a frame in a debug
build on the cloud machine it was made on. MSAA (4×, unchanged) is not
included.

Nor is the open ground. What it may add is 1.5 ms on such a card, and 3 ms on
integrated graphics in a browser. Those are targets; whether they are met has
not been measured. A frame with it has 300 to 600 draws and 0.6 to 1.1 million
triangles, shadows included (counted in seven views, Compatibility renderer).

Measured in that session, as a relative check only: on llvmpipe at
1280×720, the median frame over four views went from 170-245 ms to
405-615 ms, 2.0-2.5 times slower. More than half of that increase (120-200
ms a frame) is the 8× anisotropic filtering of the ground textures, which
llvmpipe does in software and a GPU does in hardware, so these figures say
little about GPU cost.

## Art and fonts

Everything on screen is made in the project from shaders, primitive meshes,
a monster built and posed in code (`src/enemies/monster_figure*.gd`),
particles and photographed textures. The trees, plants and stones of the open
land are built by the scripts in `tools/models/`; the shapes of the boulders are
cut down from a CC0 scan (`assets/models/scenery/README.md`). The
textures are CC0 PBR sets from Poly Haven and ambientCG, listed with their
sources in `assets/textures/README.md`. The UI font is Rajdhani (Indian Type
Foundry), under the SIL Open Font License; the licence is in
`assets/fonts/rajdhani/OFL.txt`.
