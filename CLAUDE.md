# CLAUDE.md — Co-op Open-World FPS

## Project Overview
A 3D co-op open-world first-person shooter where up to 4 friends explore streaming terrain chunks, fight monster packs/bosses, and share loot/progression.
- **Engine:** Godot 4.x (GDScript, text-based `.tscn` / `.tres` scenes)
- **Networking:** Host-authoritative peer-to-peer (`ENetMultiplayerPeer` / `MultiplayerSynchronizer` + RPCs)
- **World:** Deterministic procedural/heightmap chunks with floating-origin support

## Directory Structure
```text
project/
├── addons/             # Third-party plugins (DO NOT modify unless explicitly asked)
├── assets/             # Raw models, audio, textures, shaders (read-only unless asked)
├── src/
│   ├── autoload/       # Singletons: GameState, NetManager, EventBus, WorldOrigin, Combat
│   ├── player/         # FPS controller, camera, input, client prediction, health/revive
│   ├── weapons/        # BaseWeapon, hitscan/projectile logic, recoil, ammo, weapon data (.tres)
│   ├── enemies/        # Monster state machines, AI sensors, nav, archetypes, loot tables
│   ├── world/          # ChunkManager, terrain/POI streaming, NavRegion baking, interactables
│   ├── net/            # Lobby, RPC schemas, authority validation, interpolation buffers
│   └── ui/             # HUD, hitmarkers, world-space healthbars, lobby/inventory screens
└── tests/              # Headless GUT unit/integration tests
```

## Architecture & Invariants (Strictly Enforce)
1. **Network Authority Rules**
   - **Host owns:** Enemy AI state, pathfinding, hit validation/damage calculation, loot drops, world chunk seed/state, and revive timers.
   - **Client owns:** Local movement input, look rotation, and immediate cosmetic effects (muzzle flash, local shell eject, audio).
   - **Never** trust client-reported damage directly; clients send hit claims `(target_id, hit_zone, origin, dir)` and host validates line-of-sight/range before applying damage.
   - All RPCs must declare explicit mode (`@rpc("any_peer", "call_local", "reliable")` or `"unreliable_ordered"` for frequent transforms).

2. **Open-World & Floating Origin**
   - World coordinates shift via `WorldOrigin` whenever the local player moves > `512.0` units from `(0, 0, 0)`.
   - Never cache raw global positions across frames for network sync; convert to/from canonical world coordinates (`WorldOrigin.to_world(pos)` / `WorldOrigin.to_local(pos)`).
   - `ChunkManager` loads/unloads chunks based on the union of all connected players' canonical positions.

3. **Physics Layers & Masks**
   - Layer 1: `World` (terrain, static geometry)
   - Layer 2: `PlayerBody`
   - Layer 3: `EnemyBody`
   - Layer 4: `Hitbox` (head/weakpoint/limb `Area3D`s — hitscan raycasts hit Layer 1 + Layer 4)
   - Layer 5: `Interactable` (loot, ammo crates, revive triggers)
   - Layer 6: `Projectile`

4. **Decoupled Communication**
   - Cross-system events (e.g., `enemy_killed`, `player_downed`, `chunk_loaded`) go through `EventBus` signals rather than hardcoded node paths (`get_node("../../...")` is forbidden).

## Coding Conventions
- **Static typing everywhere** in GDScript (`var speed: float = 7.5`, `func take_damage(amount: float) -> void:`).
- **Naming:** `snake_case` for files, functions, variables; `PascalCase` for class names and scene nodes; `SCREAMING_SNAKE_CASE` for constants.
- **Keep scripts focused:** Max ~250 lines per script. Extract state machines, weapon behaviors, and AI tasks into child nodes or `Resource` classes.
- **No magic numbers:** Expose tuning parameters via `@export` or `.tres` data resources.

## Workflow & Verification Rules
- **Plan first:** Before writing multi-file features, output a brief file tree and RPC/signal contract and wait for confirmation if requirements are ambiguous.
- **Small diffs:** Implement one subsystem at a time (e.g., movement -> weapon -> dummy -> sync) and keep existing tests green.
- **Verify changes:**
  - Run headless syntax/test check: `godot --headless --path . -s addons/gut/gut_cmdln.gd` (or `godot --headless --quit` to verify zero script parse errors).
  - For every multiplayer feature, explicitly verify: (1) host behavior, (2) remote client behavior, (3) late-join/disconnect cleanup.
- **Do not** rewrite `.tscn` files wholesale when a targeted script or sub-scene edit suffices.
