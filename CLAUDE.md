# CLAUDE.md — Co-op Open-World FPS

## Project Overview
A 3D co-op open-world first-person shooter where up to 4 friends explore streaming terrain chunks, fight monster packs/bosses, and share loot/progression.
- **Engine:** Godot 4.x (GDScript, text-based `.tscn` / `.tres` scenes)
- **Networking:** Host-authoritative peer-to-peer (`ENetMultiplayerPeer` on the desktop, `WebRTCMultiplayerPeer` with room codes in the browser / `MultiplayerSynchronizer` + RPCs)
- **World:** Deterministic procedural/heightmap chunks with floating-origin support

## Directory Structure
```text
project/
├── addons/             # Third-party plugins (DO NOT modify unless explicitly asked)
├── api/                # The browser build's one server function (POST /api/signal: room codes)
├── assets/             # Raw models, audio, textures, shaders (read-only unless asked)
├── server/             # What api/ is made of: rooms, mailboxes, connection helpers (Node)
├── src/
│   ├── autoload/       # Singletons: GameState, NetManager, EventBus, WorldOrigin, Combat, Story
│   ├── player/         # FPS controller, camera, input, client prediction, health/revive
│   ├── weapons/        # BaseWeapon, hitscan/projectile logic, recoil, ammo, weapon data (.tres)
│   ├── enemies/        # Monster state machines, AI sensors, nav, archetypes, loot tables
│   ├── world/          # ChunkManager, terrain generation and drawn tiles, WorldRay, surfaces, nav baking of the level
│   ├── net/            # Lobby, RPC schemas, authority validation, interpolation buffers
│   │   └── rooms/      # Browser co-op: room codes, signalling, WebRTC links
│   ├── story/          # The story: its state and messages, steps, lines, props, content/ (.tres)
│   ├── story/          # Story steps, cues, lines, vents and lids, packs on cue; content/ (.tres). Plan: docs/story/
│   ├── audio/          # AudioDirector, SoundSet/SoundPool, occlusion, reverb zones, foley; sets/ (.tres)
│   └── ui/             # HUD, hitmarkers, world-space healthbars, lobby/inventory screens
├── tools/              # Offline scripts that build assets (e.g. audio/build_sounds.py); not loaded by the game
└── tests/              # Headless GUT unit/integration tests
```

## Architecture & Invariants (Strictly Enforce)
1. **Network Authority Rules**
   - **Host owns:** Enemy AI state, pathfinding, hit validation/damage calculation, loot drops, world chunk seed/state, and revive timers.
   - **Client owns:** Local movement input, look rotation, and immediate cosmetic effects (muzzle flash, local shell eject, audio).
   - **Never** trust client-reported damage directly; clients send hit claims `(target_id, hit_zone, origin, dir, fire_time, weapon_id)` and the host flies that round again itself, checking line of sight, range and flight time before applying damage. `fire_time` is on the session clock (`NetManager.session_time()`).
   - All RPCs must declare explicit mode (`@rpc("any_peer", "call_local", "reliable")` or `"unreliable_ordered"` for frequent transforms).

2. **Open-World & Floating Origin**
   - World coordinates shift via `WorldOrigin` whenever the local player moves > `512.0` units from `(0, 0, 0)`.
   - Never cache raw global positions across frames for network sync; convert to/from canonical world coordinates (`WorldOrigin.to_world(pos)` / `WorldOrigin.to_local(pos)`).
   - On the host, `ChunkManager` loads/unloads chunks based on the union of all connected players' canonical positions; a client keeps only those round its own player.

3. **Physics Layers & Masks**
   - Layer 1: `World` (terrain, static geometry)
   - Layer 2: `PlayerBody`
   - Layer 3: `EnemyBody`
   - Layer 4: `Hitbox` (head/weakpoint/limb `Area3D`s — a round's ray segments hit Layer 1 + Layer 4)
   - Layer 5: `Interactable` (loot, ammo crates, revive triggers)
   - Layer 6: `Projectile`

4. **Decoupled Communication**
   - Cross-system events (e.g., `enemy_killed`, `player_downed`, `chunk_loaded`) go through `EventBus` signals rather than hardcoded node paths (`get_node("../../...")` is forbidden).

## Coding Conventions
- **Static typing everywhere** in GDScript (`var speed: float = 7.5`, `func take_damage(amount: float) -> void:`).
- **Naming:** `snake_case` for files, functions, variables; `PascalCase` for class names and scene nodes; `SCREAMING_SNAKE_CASE` for constants.
- **Keep scripts focused:** Max ~250 lines per script. Extract state machines, weapon behaviors, and AI tasks into child nodes or `Resource` classes.
- **No magic numbers:** Expose tuning parameters via `@export` or `.tres` data resources.

## Realism & Game-Feel Standard (Strictly Enforce)
The target is grounded realism: believable weight, ballistics, light and sound. When spectacle and plausibility conflict, plausibility wins; an exception needs a stated reason (responsiveness or readability). This is the bar for all new and changed code. Code that predates it is not a pattern to copy.

1. **Body Presence (movement, camera, viewmodel)**
   - Gameplay movement only changes velocity through `PlayerMotor`, by accelerating toward a target. No instant starts, stops or reversals: accelerating, braking and turning each have their own tunable rate or curve. Spawns, teleports and collision-tested ground following (`GroundFollower`: stepping over low ledges, staying on slopes) are the only direct position writes.
   - Real units and human limits: 1 unit = 1 m. Speeds, jump height and gravity stay in a range a person carrying a weapon could manage, and live in the movement settings resource with their units.
   - Stance (stand, crouch, sprint, slide, vault) is explicit state with timed transitions. Collider height, eye height, speed and accuracy change together, and other peers see it.
   - The camera sits on a rig of layered offsets (bob, landing, tilt, recoil, shake). Each layer is driven by simulation state (stride phase from distance travelled, landing from impact speed), never by a free-running timer.
   - Look input is applied the frame it arrives: never smoothed, delayed or scaled by window size. Cosmetic offsets never move where shots go.
   - Everything the player sees move is frame-rate independent and smooth at any refresh rate: interpolate between physics ticks, and ease with `1 - exp(-rate * delta)` or a spring, never a constant per-frame lerp.
   - One "camera motion" setting scales every cosmetic camera layer, down to zero.

2. **Gunplay & Impact Feedback**
   - Rounds are simulated: muzzle velocity, gravity and drag from `WeaponData`, advanced in ray segments each physics tick. Nothing lands instantly beyond the first tick's travel. A round's path depends only on `(origin, direction, fire time, weapon id)`, so every peer draws it and the host checks it the same way.
   - One spread model decides accuracy from stance, movement, sustained fire and aiming. The HUD reads that model; UI never shows accuracy the simulation does not use.
   - Recoil is authored per weapon as data: climb, drift and recovery, with separate camera and viewmodel parts. Randomness only varies an authored pattern.
   - Every impact resolves a surface material (flesh, armor, dirt, stone, metal, wood) and takes its decal, particles, sound and impulse from that material's resource. A missing material logs a warning; it is never silently generic.
   - Targets react in proportion to the hit: flinch or stagger by zone and damage. The world reacts first, the HUD second.
   - Hitstop and shake are local and cosmetic. They never pause the simulation, input or networking.

3. **Light, Atmosphere & Scale**
   - Light is physically motivated: one shadow-casting sun plus sky light. No shadowless fill lights and no flat ambient colour to lift shadows; fix a dark scene with exposure, bounce light or GI. Emission only where there is a real light source.
   - Surfaces are PBR with roughness and normal variation across them; no large surface with one constant roughness. Albedo stays in a plausible range (no pure black or white).
   - Distance fog and height fog are tuned to the scene's real scale, so depth reads at 50 m, at 500 m and at the horizon.
   - Anything visible beyond its chunk has a LOD or visibility-range plan. Loading and unloading must not be visible from anywhere a player can stand.
   - State a frame budget for visual changes and measure it on a real GPU. A session without one must say it was not measured.

4. **Audio & Foley**
   - Nothing that moves, fires or hits is silent.
   - Every sound event is a set: layered, at least three variations, random pitch and volume, no immediate repeat.
   - Sounds are triggered by the same simulation state as the visuals (stride phase, surface material, impact speed), never by a separate timer.
   - World sounds are positional with distance attenuation, occlusion (low-pass and level) through geometry, and reverb from the zone the listener is in.
   - Noise that enemies can hear goes through one `EventBus` noise event, so what AI hears and what players hear cannot drift apart. Nothing plays a sound directly: call `Sounds.make()`, which raises `EventBus.noise_made`; the `AudioDirector` plays it.
   - Audio assets live under `assets/audio/` with their licence recorded next to them.

5. **Enemies**
   - Enemies act only on what they have perceived: sight (cone, range, line of sight), sound (noise events) and being hit. No reading a player's position directly.
   - Every attack has a telegraph: a windup with motion and sound long enough to react to, with its timing in the archetype's data.
   - Packs coordinate spacing and who attacks; no stacking on one spot or queuing in a line.
   - The host runs all AI. Clients receive state changes reliably and transforms through snapshot interpolation; no AI decisions on clients.

6. **Co-op Feel**
   - The local player's own actions show on the frame they happen: movement, firing, recoil, its tracer and impact. Never wait on the host to show them; the host confirms outcomes (damage, kills) afterwards.
   - Other entities are drawn from timestamped snapshots, interpolated. Positions snap only for teleports or errors past a tunable threshold.
   - The host judges a hit against where the target was when the round reached it (bounded rewind), not where it is when the claim arrives.
   - Anything about one player that another can see or hear (stance, speed, aiming, firing) is replicated or derived from replicated state.
   - A multiplayer feature is not done until it has been run with simulated latency, jitter and packet loss as well as on a clean link.

7. **Tuning & Proof**
   - Every feel value lives in a `Resource` (`.tres`) with units in its doc comment. Pure models (motor, ballistics, recoil, spread, perception) hold no scene references and have unit tests.
   - A feel change is reported with what was run, what was seen, and what could not be checked in that session (no audio device, software renderer, no real network).

## Workflow & Verification Rules
- **Plan first:** Before writing multi-file features, output a brief file tree and RPC/signal contract and wait for confirmation if requirements are ambiguous.
- **Small diffs:** Implement one subsystem at a time (e.g., movement -> weapon -> dummy -> sync) and keep existing tests green.
- **Verify changes:**
  - Run headless syntax/test check: `godot --headless --path . -s addons/gut/gut_cmdln.gd` (or `godot --headless --quit` to verify zero script parse errors).
  - For every multiplayer feature, explicitly verify: (1) host behavior, (2) remote client behavior, (3) late-join/disconnect cleanup.
- **Do not** rewrite `.tscn` files wholesale when a targeted script or sub-scene edit suffices.
