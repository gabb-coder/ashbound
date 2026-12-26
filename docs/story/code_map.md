# Technical map: adding a campaign to Ashbound

Paths are relative to the repository root. Line numbers are those of commit c47c4e7. Where this and `story_plan.md` disagree, the plan is right: it was checked against the code later. "Host" is the player whose machine runs the shared game; alone, you are your own host.

How sure each statement is:
- **Read**: seen in the code, with a file and line.
- **Sum**: arithmetic from settings in the code.
- **Estimate** or **Not verified**: judgement, or general knowledge of the engine, not checked here.

Nothing was built, run, measured or downloaded for this map.

## The short version

1. The game can carry a campaign. The state, the messages between players, the radio-and-text storytelling and the places all fit patterns that already exist.
2. Three gaps must be closed before any chapter works: **ammunition never refills**, **respawns are fixed at the arena**, and **nothing is saved**.
3. Use **one fixed world for the campaign**. Random worlds stay for free roam.
4. Build places as **levelled spots in the ordinary terrain**, not as copies of the arena's special ground.
5. Monsters exist only in the arena today. Letting them live elsewhere is the largest piece of necessary work.
6. Plan **no vehicles, no tunnels or basements, no large roaming boss, no full night**.
7. Build one complete chapter first, tested alone, with friends and in a browser, before making the rest.

## Gaps that block a campaign today

| Gap | Evidence | What it means |
| --- | --- | --- |
| Ammunition never refills | src/weapons/weapon.gd:61-62 sets it once; :246-247 is the only other change to the reserve. Respawning does not refill it. | 30 + 90 = 120 rounds for a whole session. An Ashmaw has 180 health and a body hit does 20, so 9 body hits each: about 13 monsters with perfect aim, body shots only (sum). |
| Respawn is always at the arena | src/player/default_player_health.tres:16-17; src/player/vitals_roster.gd:182; src/net/player_spawner.gd:143 | Dying 1 km out costs a run of nearly 3 minutes. |
| No saving | A search of src for user://, FileAccess and ConfigFile finds nothing | Closing the game loses everything. |
| Monsters only in the arena | src/world/nav_baker.gd:61, :139; src/enemies/monster_packs.gd:45-48, :186 | No fights anywhere else. |
| Nothing to interact with | The interact key only revives (src/player/player_vitals_link.gd:138-155) | No logs, switches or crates. |

---

## 1. Story state

### Where it lives
Copy the pattern of src/player/player_health.gd, which already does this job for health: a node at the same path on every machine, changed only by the host.

- `StoryState`: plain data with no scene references, so it can be unit tested. Holds chapter, objective and its progress, choices, found logs, cleared sites, opened doors, checkpoint, a revision number and a content version.
- `StoryDirector`: the node that sends it. Use names for everything (`&"relay_power_on"`), never position in a list, so adding content later does not break old saves.
- Chapters, objectives, radio lines and logs are `.tres` data, not code.
- Do not put it in `GameState`: `GameState.reset()` runs whenever a session ends (src/autoload/net_manager.gd:159-160).

### How it reaches the others
| Need | Existing pattern |
| --- | --- |
| Host announces a change | reliable, host-only calls, player_health.gd:117-147 |
| A player asks to do something | request call, player_health.gd:162-175 |
| Late joiner gets everything | `_on_player_joined`, player_health.gd:205; catch-up call :151 |
| Test on a bad connection | `_deliver`, player_health.gd:169, through `NetManager.links.deliver` |
| Tell the screen, sound and places | new `EventBus` signals |

Suggested contract:
- Host to all: `_apply_story_change(revision, key, value)`, `_play_line(line_id, starts_at)`
- Host to one: `_catch_up_story(snapshot)`
- Player to host: `_request_interact(interactable_id, holding)`

Only the host decides that something happened. It has what it needs: player positions, `enemy_killed`, interactions it granted, and the shared session clock (`NetManager.session_time()`, net_manager.gd:149).

### Late joiners
- Send the whole snapshot. Lines already playing carry a start time, so a joiner sees the rest as text.
- Place them at the current checkpoint, not at the fixed slot (player_spawner.gd:120-128).
- **Trap:** health catch-up covers only targets already loaded. A site loaded later would show a destroyed thing as whole. Store "destroyed", "open" and "cleared" in the story state and let the site read it as it loads.

### The host leaving
There is no handover to another player (net_manager.gd:251). Each remaining player drops into their own solo game, in the same world, standing where they were.
- Every machine already holds the whole story snapshot, so each player can carry on alone from the last checkpoint, or host again and invite the others.
- `ground_seed` is kept when leaving, so the land does not change.
- Real handover mid-fight is expensive. Do not plan it.

### Solo
`is_host()` is true when offline (net_manager.gd:113), so solo and co-op use the same code. Someone with their own solo story who joins a friend must have it saved first and given back afterwards.

### Choices
For choices that cannot be undone: gather the squad at the place, show a short countdown, and let the host's machine record the result. Never let one distant player decide silently.

---

## 2. Places in the streamed land

### How the land works
- `TerrainGenerator.height_at(x, z)` (src/world/terrain_generator.gd:80) is the single source. Collision, drawing, bullet and sight rays and the host's movement check all come from it.
- It must give identical results on every machine, so only + - * /, square root, floor, max, smoothstep and the noise are allowed (:8). No sin, cos, exp or pow.
- The arena "pad" is one flat rectangle, 256 x 320 m, blended over 320 m (src/world/default_terrain.tres; terrain_settings.gd:17-19).

### More pads: not recommended
A pad is a hole in the terrain filled by hand-made ground. A second one touches terrain_generator.gd:81-85, terrain_settings.gd:80, tile_tree.gd:13, :92, :108, terrain_shape.gdshaderinc (the uniform `pad`), far_ground.gd:31, :63 and chunk_ring.gd:20.

### Stamped sites: recommended
Inside `height_at`, blend the natural height towards a site's level near its centre. The ground stays ordinary terrain, so collision, drawing, rays and movement checks follow with no extra work.

- Level = the natural height at the site's centre, worked out once in `_init` (:48).
- Outside the site's radius the result must be exactly the old one, bit for bit.
- Steepness: the blend adds at most 1.5 x (height difference / blend width). To add no more than about 20 degrees, make the blend at least 4 times the height difference (sum).
- Speed: this runs once per ground sample. Pick the sites that touch a block once, in `fill_rows` (:138), not per sample. **The cost is not measured**; new ground is allowed 2 ms a frame, 1 ms in a browser (README.md:407).
- Shapes other than flat also work: a shelf in a hillside, a shallow bowl, a cutting, a causeway.

### The pinned check
tests/test_terrain_generator.gd:30-46 pins the exact ground at five blocks, for seeds 1, 77 and the largest. A site clear of these leaves it passing:

| Corner | Size |
| --- | --- |
| (128, -32) and (640, -960) | 32 m square |
| (-4096, 2048) and (7500, 0) | about 1 km square |
| (-5800, 5600) | about 256 m square |

Add a second pinned hash for the campaign world with its sites. If a stamp ever changes the first hash, re-pin deliberately, never just to get a pass.

### One fixed campaign world
- Today each session starts from a random seed, and the seed is the only world data sent to joiners (net_manager.gd:206, :222).
- With one fixed seed, sites can be fitted by hand, screenshots repeat, and monster walking maps can be prepared before release.
- Send a "world kind" (campaign or free roam) with the seed. Otherwise the sites appear in every random world.

### What terrain cannot do
- One height per point: **no caves, overhangs or tunnels**.
- The host rejects anyone more than 0.6 m below the ground surface (src/net/movement_judge.gd:144-146). A basement would throw co-op guests back out.
- Interiors must stand on the ground, or sit in a cutting with a built roof. A half-buried bunker works; a mine does not.

### Rules for building a site
- One root per site at the canonical origin, with an `OriginShiftFollower` (src/world/origin_shift_follower.gd).
- Every solid part names its surface (metal, stone, wood), or footsteps and impacts log a warning.
- **The host needs the solid parts of any site a guest is standing in**, even if the host is far away. Without them the host sees a guest on a roof as hovering and pulls them back.
- Use `WorldRay` for all sight, sound and bullet checks.
- Merge meshes and reuse parts. Avoid large numbers of CSG shapes.
- Anything visible from afar needs a simple distant version.

### Distances and pace
Sprint 6.2 m/s, walk 4.0, crouch 2.0 (src/player/player_movement_settings.gd:10-14). No stamina limit was found. Flat ground (sum):

| Distance | Sprinting | Walking |
| --- | --- | --- |
| 400 m | 1 min 05 | 1 min 40 |
| 600 m | 1 min 37 | 2 min 30 |
| 800 m | 2 min 09 | 3 min 20 |
| 1 km | 2 min 41 | 4 min 10 |
| 2 km | 5 min 23 | 8 min 20 |

Hills probably add 15-30 % (estimate).

- Neighbouring sites 500-900 m apart; the first at least 450 m out, past the arena's blend.
- Keep the whole campaign within about 3 km of the arena.
- Put something at the middle of every long walk: a radio call, a wreck, a sound, a view.
- Haze hides distance. Contrast left: 52 % at 500 m, 27 % at 1 km, 14 % at 1.5 km, 7 % at 2 km (sum from 0.0013 per metre, src/world/atmosphere.gd:29). A landmark leads the eye to about 1-1.5 km.

---

## 3. Monsters away from the arena

### What exists
- One set of dens, one kind, all created at once (monster_packs.gd:39, :186).
- Killed packs return after 120 s if nobody is within 40 m (:55-57, :214).
- The walking map covers one box and reads only CSG shapes (nav_baker.gd:61, :139).
- One monster container can be registered (src/net/enemy_sync.gd:65) and one kind is listed (:30).
- `PackMinds` uses that container's single kind.

### What a site den needs
1. **A stable name** for each site and den, in place of its position in a sorted list (monster_packs.gd:135).
2. **A walking map per site.** Best prepared in advance, which the fixed world allows. Baking live in a browser is likely to freeze the picture for a moment, since that build has no spare threads (not verified).
3. **Appearing and leaving.** Create at about 250 m, remove at about 350 m. Every living or dead monster also keeps ground loaded around it (src/world/ground_users.gd:25), so sleeping dens must hold no monsters.
4. **"Cleared" in the story state**, instead of the timed return.
5. **Several containers or a manager**, so each den can name its own kind.
6. **Gentle ground.** No code was found that tilts monsters to a slope. Keep dens and fights on levelled ground until checked.

### How many
- The test sets 1.5 ms a tick for 24 monsters with one player in view. With four players it records going over that budget as a known shortfall, up to a 3.0 ms limit (tests/test_monster_brain_cost.gd:22, :46-47, :80, :92). Read, not run.
- Moving and drawing the bodies costs extra.
- Suggested limits: 12 active in a browser, 24 anywhere (estimate). There are two dens today.

### Other creatures

| Creature | Effort | Why |
| --- | --- | --- |
| Ashmaw variant: colour, health, speed, voice pitch | Low | Mostly data |
| Ashmaw variant: size or proportions | Medium | Bone lengths are constants in monster_bones.gd |
| Another four-legged animal | Medium-high | New figure and roughly 14 sound sets; the gait can be reused |
| Two legs, many legs or flying | High | New movement, pose, figure, attacks |
| Large roaming boss | Highest | Also its own walking map, more hit areas, new attacks |

The pose has exactly 5 hit areas (src/enemies/monster_pose.gd:15-22) and the behaviour a fixed list of 10 states.

**Finale advice:** a huge thing that mostly stays in one place, with several weak points, clear warnings before each attack, and Ashmaws arriving between phases. It can reuse the existing hit and damage code and needs no walking map.

**Storms:** monster sight does not know about haze. If a storm should hide players, the host's sight check must change too, or monsters will see through it.

---

## 4. Interaction, screen, radio, light, checkpoints

### Interactables (layer 5)
- Layer 5 is already used by downed players' revive triggers (player_vitals_link.gd:119).
- Copy the hold-to-revive exchange (:138-155): the player asks, the host checks distance and state, the host grants.
- One search must choose between "revive" and "use", with **revive always first**.
- Prompt and progress ring exist in src/ui/hud/downed_overlay.gd.
- First three to make: ammunition crate, written log, switch.

### On the screen

| Item | Effort | Notes |
| --- | --- | --- |
| Objective line | Low | New HUD part listening to `EventBus` |
| Subtitles | Low | Speaker name, readable size, on by default |
| Compass marker | Low | Same sum as the existing marks, src/ui/hud/compass.gd:55-69 |
| Title card and chapter fade | Low | Build on src/ui/ground_veil.gd, which already darkens on long moves |
| Reading a log | Low-medium | Must work without the mouse; in a browser, losing the mouse opens the menu |
| Log collection page | Medium | New menu page |

The game never pauses, by design, so there can be no scenes that freeze the world. Put important radio lines in safe places, and do not start them mid-fight.

### Radio
- `SoundSet` requires three variations, right for footsteps and wrong for a spoken line. Give radio its own small player and record it as a stated exception to the audio rule.
- One line at a time, in a queue, with urgent lines first.
- A loudspeaker monsters can hear is possible through the existing noise event, and makes a good set piece.

### Light and weather
- **Ash storm: cheap.** Haze thickness is one number (atmosphere.gd:29).
- **Time of day: medium.** The sky formula was fitted to this one sun height, 11.55 degrees (src/world/shaders/ash_sky.gdshader:12-14), and sun and fog brightness must change together (:9-11). Use 3-4 prepared looks, switched between chapters behind a fade. No continuous day and night.
- **Full night: risky.** The project bans fill lights, so it would be nearly black.

### Checkpoints
- The respawn message already carries the position (player_health.gd:146), so only the host needs to know the checkpoint.
- Replace the fixed points in player_spawner.gd:143 and vitals_roster.gd:182. Use the real ground height; the present points assume height 0.
- Missing rule: what resets when the whole squad falls. A shorter timer exists (player_health.gd:193) but nothing resets the fight. Suggested: back to the checkpoint, that fight restarts, finished steps stay finished, ammunition topped up.

### The host's movement check
- It believes about 8 m/s at most and calls a jump of over 10 m a teleport (src/net/default_movement_limits.tres).
- **Lawful moves exist:** call `expect()` (src/net/player_state_sync.gd:76, movement_judge.gd:82) and then place the player. Use this for chapter starts.
- **Vehicles, moving lifts, zip lines and trains players ride** would be rejected. Each needs new rules run by the host. Leave them out; show a vehicle as a wreck or a passing sight.

---

## 5. Saving

- A small, versioned JSON file in `user://`: story snapshot plus found logs. A few kilobytes.
- Write a temporary file, rename it, keep one backup. A damaged save falls back to the backup and never stops the game from starting.
- Save at checkpoints, choices and found logs. **Never rely on saving at exit**: browsers give no dependable moment for it.
- Do not save positions of monsters or mid-fight state.

**In a browser** (not verified in this build): `user://` is kept in the browser's own storage.
- It belongs to one web address, so a preview address has different saves from the live one.
- Clearing site data deletes it, private windows forget it, and Safari may remove it after about a week unused.
- Check `OS.is_userfs_persistent()` and say plainly when progress cannot be kept.
- Offer "copy save code" and "paste save code" early. It is cheap and covers all of these.

**Co-op:** the host's save decides the session. Every player also saves a copy at each checkpoint, so anyone can host next time. Found logs are added to each player's own collection. A guest's older or newer solo save is never overwritten without asking.

**Versions:** browser guests must have the same build. No such check was seen for desktop, so send the content version with the story and refuse a mismatch with a clear message.

---

## 6. Voices without actors

Licences and quality below are general knowledge, **not checked today**. Check each one before use.

| Option | Quality | Cost and licence | Advice |
| --- | --- | --- | --- |
| Text with made radio noise: clicks, hiss, bursts | Good if well written | Free, made by us, tiny | **Do first** |
| Wordless voice-like murmur under static, with text | Atmospheric; can turn comic | Free, made with tools/audio | Try on one line |
| Owner or friends recorded on a phone | Best feeling | Free; written permission from each | Best upgrade |
| Free voice software run offline (Kokoro, some Piper voices) | Clear, a little flat; radio effect hides much | Kokoro believed Apache 2.0; Piper differs per voice | Needs the owner's yes |
| Paid voice service | Very good | Monthly cost, terms on games and AI voices | Ask first |
| The browser's built-in speech | Differs per machine | Free | Avoid |

Avoid XTTS (believed non-commercial) and never copy a real person's voice.

The owner has approved **CC0 assets only**; anything else must be asked first. That includes both voice software options.

**Size:** radio-quality speech is about 3-4 KB a second, so 15 minutes is roughly 3-4 MB (estimate).

**Design rule:** every line works as text alone, with an optional sound file. Voices can then be added late, or never.

**Browser risk (likely, not confirmed by listening):** the threadless browser build seems to play sounds without the mixer's effects. The built page (build/web/index.js) has a separate browser mixer with calls for volume, mute and routing, and none for effects, and the project never chooses another mode. If so, muffling behind walls and echo are already missing there, and a live radio effect would be too. Bake the radio sound into the files and test this early.

---

## 7. Cost, risk and browser limits

**Cheap:** story state, objective line, subtitles, compass marker, title cards, written logs, radio noise, ammunition crates, ash storms, Ashmaw colour and strength variants.

**Medium:** saving, checkpoints and fight reset, stamped sites, interactables, prepared light looks, distant versions of landmarks, size variants.

**Expensive:** monsters away from the arena (needed), new body types, the set-piece finale, spoken voices at scale.

**Leave out:** vehicles, underground places, talking people, continuous day and night, a roaming giant, host handover.

### Browser limits
- **Download:** game data 21.6 MB and engine 43.7 MB on disk, uncompressed. Suggested limit for the whole campaign: 15 MB more, mostly sound and textures. Reuse the existing textures.
- **Memory:** sounds may be held unpacked, about 176 KB per second of mono (not verified). Load radio per chapter.
- **Frame time:** README reports 4-5 ms of processor work a frame, 300-600 draws and 0.6-1.1 million triangles. **None of it was measured on a real graphics card**, and cloud sessions have none.
- **Lights:** the browser renderer limits how many lights reach one object, about 8 (not verified). Few real lights per site.
- **Threads:** none. Anything heavy must be prepared beforehand or spread over frames.

### Main risks

| Risk | Guard |
| --- | --- |
| Too many half-finished chapters | Finish one completely first |
| Walking feels empty | Test spacing with plain boxes before decorating |
| Players split up, or one skips ahead | Decide per objective: anyone, or everyone nearby |
| A late joiner sees the wrong world | Rebuild every site from the story state; test it for each site |
| A guest is pulled back inside a site | Test each site with a guest inside and the host far away |
| Runs badly on ordinary laptops | Owner tests the first chapter on a real machine before more are built |
| Old saves break | Names instead of numbers, version field, tests with old saves |

---

## 8. Order of building

Each step leaves the game working and tested.

1. **Story state.** Pure data, sending, late join, host leaving, tests with delay and loss. Nothing visible yet.
2. **Interaction and screen.** Ammunition crate first, then log and switch; objective line, subtitles, compass marker, title card.
3. **Checkpoints and saving.** Respawn at a checkpoint, squad-wipe rule, saves on desktop and browser, save code.
4. **Campaign world.** Fixed seed, world kind, stamped sites, new pinned hash, cost measured. Walk the route with plain boxes and correct the distances.
5. **Site dens.** Walking map per site, appearing and leaving, "cleared" kept in the story.
6. **Chapter 1, complete.** One real site with light, sound, radio, fight and choice. Test solo, four players, late join, host leaving, poor connection and browser. **The owner plays it before anything else is built.**
7. **Light looks, storms, radio sound**, as chapter 1 shows they are needed.
8. **Remaining chapters**, one at a time.
9. **Creature variants, then the finale.**
10. **Voices if approved, polish, and timing on a real graphics card.**

Steps 1-3 need no story decisions and can start while the story is being written.

### Decisions for the owner
1. Voices: text and radio noise only, recordings by people they know, or voice software?
2. How long should the campaign be? Suggested: 5-6 chapters, about 2 hours (estimate).
3. One fixed world for the campaign, with random worlds kept for free roam?
4. When friends join partway: start at the squad's current point (recommended), or only from chapter starts?

## Not checked
- No tests, builds, browsers or timings were run.
- Browser saving and the light limit are general engine knowledge. Missing browser sound effects are inferred from the built page, not heard.
- Voice licences were not looked up.
- Monsters on slopes: a search found no tilting code; behaviour was not observed.
