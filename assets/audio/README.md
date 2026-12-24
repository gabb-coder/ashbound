# Sounds

Every file under this folder is **CC0 1.0** (public domain dedication,
<https://creativecommons.org/publicdomain/zero/1.0/>): either cut from a pack
its author published as CC0, or synthesised for this project and released the
same way. No attribution is required; the sources are listed so that each file
can be traced.

All files are 44.1 kHz 16-bit mono WAV, built by
`tools/audio/build_sounds.py` from the packs below. To rebuild, download and
unpack each pack into the folder the script names for it and run the script.
The files under `player/`, `ashmaw/` and `story/` are derived from files
already in this folder, by `tools/audio/creature_sounds.py` (which
`build_sounds.py` runs last) and the `tools/audio/ashmaw_sounds.py`,
`tools/audio/story_sounds.py` and `tools/audio/acre_sounds.py` (Chapter 2) it
runs, with numpy pitch shifts, filters,
envelopes and mixes and some synthesis: no download is needed to rebuild them,
and they are CC0 like their sources.
Nothing here has been mixed by ear yet: levels were set by measuring a
recording of the game's output (`--write-movie`), not by listening. The
`player/` and `story/` files have so far only been measured as files (peak,
RMS, length); `tools/audio/measure_sets.py` puts every set beside the others
as it would reach a listener at so many metres. Chapter 2's have been measured
in a recording of the mix too (`tests/manual/acre_sounds_capture.sh`). Those of
them that begin with a blow begin 17 ms late: the engine fades a sound in the
world in over the first block it mixes, and a dry crack on the first sample is
lost in that.

## Packs

| Folder for the script | Pack | Author | Page |
| --- | --- | --- | --- |
| `firearm/` | The Free Firearm Sound Library | Ben Jaszczak et al. (Still North Media) | https://opengameart.org/content/the-free-firearm-sound-library |
| `steps/` | Different steps on wood, stone, leaves, gravel and mud | TinyWorlds | https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud |
| `impact/` | Impact | qubodup | https://opengameart.org/content/impact |
| `owlish/` | Sound Effects Pack | OwlishMedia | https://opengameart.org/content/sound-effects-pack |
| `sfx100/` | 100 CC0 SFX #2 | rubberduck | https://opengameart.org/content/100-cc0-sfx-2 |
| `metal-impact/` | Metal Impact Sounds | BMacZero | https://opengameart.org/content/metal-impact-sounds |
| `reload-a/` | Gun reload sounds | SpringySpringo | https://opengameart.org/content/gun-reload-sounds |
| `reload-b/` | Gun Reload Sound Effects | BMacZero | https://opengameart.org/content/gun-reload-sound-effects |

Each page was checked on 2026-12-17 and showed CC0 as its only licence.

## Files

| Files | From |
| --- | --- |
| `weapons/rifle/shot` | firearm: SKS, near (`U_14P.wav`), five single shots |
| `weapons/rifle/tail` | firearm: SKS, mid distance (`U_19P.wav`), the echo after each of three shots, low-passed |
| `weapons/rifle/dry` | sfx100: `switch_01`, `switch_02`; reload-b: `clipload2` |
| `weapons/rifle/mag_out` | reload-a: start of `assaultriflereload1_0` and of `gunreload1`; sfx100: start of `lock_open_01` |
| `weapons/rifle/mag_in` | reload-a: middle of `assaultriflereload1_0`; reload-b: `clipload1`, `singlebullet1` |
| `weapons/rifle/bolt` | reload-a: end of `assaultriflereload1_0` and of `gunreload1`; sfx100: end of `lock_open_01` |
| `rounds/fly_by` | synthesised |
| `impacts/flesh` | impact: `Meat01`, `Meat02`; owlish: `Impacts/fruit1`, `fruit3` |
| `impacts/armor` | metal-impact: `thud2`, `thud3`; owlish: `Impacts/clamour5`; sfx100: `metal_hit_01` |
| `impacts/metal` | metal-impact: `clink1_0`, `clink2`, `clink3`, `bing1`; impact: `Metal` |
| `impacts/stone` | impact: `Stone`; sfx100: `stones_01` to `stones_03` |
| `impacts/wood` | impact: `Wood`; sfx100: `wood_hit_01` to `wood_hit_03` |
| `impacts/dirt` | synthesised thump and grit over steps: `gravel`, `mud02`; owlish: `Footsteps/grassy-footstep2`, `grassy-footstep3` |
| `footsteps/dirt` | owlish: `Footsteps/grass_footsteps`, seven steps |
| `footsteps/stone` | owlish: `Footsteps/hard-footstep1` to `4`; steps: `stone01` |
| `footsteps/wood` | steps: `wood01`, `wood03`; sfx100: `footstep_wood_01`, `03`, `04` |
| `footsteps/metal` | owlish: `Impacts/alt-toasterstep1` to `4` |
| `foley/cloth` | owlish: `Cloth, Rustle/blanket-movement-2`, `-4`, `-6`, two cuts each |
| `foley/rattle` | owlish: `Impacts/clamour1`, `8`, `4`, `3` |
| `foley/land` | owlish: `Footsteps/step2` to `step4`, lowered five semitones |
| `foley/slide` | owlish: `Impacts/scrape1` to `scrape3` |
| `drone/hum` | synthesised; loops |
| `drone/servo` | synthesised |
| `drone/clatter` | owlish: `Impacts/clamour7`, `9`, `10` |
| `drone/down` | synthesised wind-down over owlish: `Impacts/clamour2` |
| `drone/up` | synthesised |
| `player/hurt_blow` | derived: `impacts/flesh_01` to `03`, lowered six semitones, low-passed 1.2 to 1.6 kHz |
| `player/hurt_cloth` | derived: the loudest 0.2 s of `foley/cloth_02`, `04`, `06`, raised two semitones, band-limited 250 Hz to 9 kHz |
| `player/hurt_exhale` | synthesised: a falling voiced grunt and breath through the formants of three open vowels |
| `player/downed_fall` | derived: `foley/land_01` to `03`, lowered seven semitones, low-passed 900 Hz, with a softer second thud lowered two more |
| `player/downed_rattle` | derived: `foley/rattle_01`, `03`, `04` lowered two semitones, each followed by a quieter `foley/rattle` settling |
| `player/downed_cloth` | derived: `foley/cloth_01`, `03`, `05`, lowered two semitones, band-limited 120 Hz to 3 kHz |
| `player/revive_cloth` | derived: pairs of `foley/cloth` cross-faded, lowered one semitone, band-limited 120 Hz to 4 kHz |
| `player/revive_gear` | derived: `foley/rattle_02` to `04`, lowered four semitones, band-limited 150 Hz to 1.6 kHz |
| `ashmaw/step_pad` | derived: `footsteps/dirt_01` to `06`, lowered seven semitones, low-passed 1.2 kHz, cut to 0.32 s |
| `ashmaw/step_claw` | derived: `footsteps/metal_01` to `04`, raised five semitones, high-passed 2 kHz, with synthesised 3 to 7 kHz claw ticks |
| `ashmaw/skid` | derived: `foley/slide_01` to `03`, lowered four semitones, low-passed 1.8 kHz |
| `ashmaw/breath` | synthesised: nasal band noise, 300 Hz to 1.5 kHz |
| `ashmaw/huff` | synthesised: two bursts of noise through a 140 Hz nasal formant |
| `ashmaw/inhale` | synthesised: band noise rising 400 Hz to 2 kHz with a throat flutter; exactly 0.55 s, cut dead at the end |
| `ashmaw/hiss` | synthesised: 2 to 6 kHz noise; exactly 0.40 s, cut dead at the end |
| `ashmaw/howl_voice` | synthesised: a voiced glide from about 280 to 520 Hz and back through the formants of an open throat |
| `ashmaw/howl_rasp` | synthesised: 500 Hz to 3.5 kHz noise beating at 30 Hz |
| `ashmaw/lunge_push` | derived: `foley/slide_01` to `03`, lowered three semitones, low-passed 3 kHz |
| `ashmaw/lunge_snarl` | synthesised: a rough voiced growl falling from about 115 to 80 Hz |
| `ashmaw/snap_clack` | derived: `impacts/wood_01` to `04`, raised four semitones, struck twice 40 ms apart |
| `ashmaw/snap_wet` | derived: `impacts/flesh_01` to `03`, band-limited 200 Hz to 5 kHz |
| `ashmaw/hurt` | synthesised: a rough voiced yelp falling from about 470 to 170 Hz |
| `ashmaw/death_rattle` | synthesised: a slow voiced rattle over a long breath out |
| `ashmaw/death_thud` | derived: `foley/land_01` to `03`, lowered nine semitones, low-passed 700 Hz |
| `ashmaw/sink` | derived: `foley/slide_01` to `03`, lowered eight semitones, low-passed 700 Hz, under synthesised trickling grit |
| `story/lid_ring` | synthesised: the many disagreeing notes of a thin steel sheet, from about 95 Hz up, over three seconds |
| `story/lid_strike` | derived: `impacts/armor_01` to `03`, lowered five semitones, with a synthesised slap and thud |
| `story/lid_drag` | derived: `foley/slide_01` to `03`, lowered three semitones, sounding through a synthesised steel sheet |
| `story/lid_pack` | derived: `impacts/flesh_01` to `04` and `foley/cloth_01` to `05`, lowered and low-passed, with a synthesised slap |
| `story/vent_fire` | synthesised: a fluttering low roar with spits; loops |
| `story/vent_choke` | synthesised: that roar in weakening gulps, and a hiss |
| `story/vent_flare` | synthesised: that roar swelling for 1.5 s, held 1 s, dying over 3 s |
| `story/stone_fall` | derived: `impacts/stone_02` to `04`, lowered, three strikes each further down, with synthesised echoes |
| `story/howl_far` | synthesised: a voiced glide from about 220 to 410 Hz and back, low-passed 1.1 kHz, with a valley's echo |
| `story/printer_tick` | synthesised: a pin on paper over a roller |
| `story/man_fall` | derived: `foley/land_01` to `03`, lowered six semitones, with `drone/clatter_01` to `03`, lowered four |
| `story/tile_step` | derived: `footsteps/stone_01` to `05`, band-limited 70 to 900 Hz from their loudest moment, under a synthesised dry crack, a weaker second one and a hollow tick |
| `story/tile_grit` | synthesised: small pieces of fired clay moving under a boot |
| `story/tile_burst` | derived: `impacts/stone_01` to `04`, raised three semitones, high-passed 500 Hz, under a synthesised burst |
| `story/tile_fall` | synthesised: the pieces coming down, for 0.85 s |
| `story/tin_strike` | derived: `impacts/metal_01` to `05`, lowered six semitones, under a synthesised clap |
| `story/tin_ring` | synthesised: a loose sheet of roofing tin, struck: 15 disagreeing notes from about 100 Hz that sag as it bends, over 140 more up to 6.5 kHz, for three seconds |
| `story/tin_rattle` | synthesised: its free edge chattering on its nails |
| `story/roof_slam` | synthesised: a sheet of four square metres coming down flat, and once more |
| `story/roof_ring` | synthesised: as `tin_ring`, from about 60 Hz, for nearly four seconds |
| `story/roof_rattle` | synthesised: it bounces and settles on the battens |
| `story/wind_bed` | synthesised: wind over open ground and through a ruin, 14 s; loops (brought in at 22 kHz) |
| `story/gust_air` | synthesised: one gust going by, with a faint whistle at its height |
| `story/gust_ash` | synthesised: ash driven along the ground |
| `story/marker_seat` | derived: `foley/land_01` to `03`, lowered four semitones, with `impacts/armor_01` to `04`, lowered seven |
| `story/marker_creak` | synthesised: an iron frame taking weight in small jerks |
| `story/marker_tread` | derived: pairs of `footsteps/dirt`, lowered two and three semitones |
| `story/lift_creak` | synthesised: iron groaning in slow jerks, two or three heaves in 2.5 s |
| `story/lift_ash` | synthesised: a foot turning in ash, and ash running off what is lifted |
| `story/coat_turn` | derived: pairs of `foley/cloth`, lowered five and seven semitones, and `foley/land` under them |
| `story/coat_ash` | synthesised: ash running off cloth |
| `story/paper_crackle` | synthesised: hundreds of small buckles in stiff paper |
| `story/paper_slide` | synthesised: 1.7 to 7 kHz noise, a hand's slide long |
| `story/dress_tear` | synthesised: a strip torn from a roll, thread by thread |
| `story/dress_wrap` | derived: `foley/cloth` three times over, raised two, one and no semitones, band-limited 250 Hz to 5.5 kHz |
| `story/dig_ash` | derived: `footsteps/dirt_01` to `05`, lowered four semitones, under a synthesised scoop; one stroke |
| `story/dig_claw` | synthesised: three claws set down |
| `story/dig_tin` | synthesised: the tin beside it trembling |

## Not used

"Gunshot Sounds" (https://opengameart.org/content/gunshot-sounds) is listed
as CC0 on its page, but the archive carries a CC BY 3.0 notice. With the two
in conflict it was left out.
