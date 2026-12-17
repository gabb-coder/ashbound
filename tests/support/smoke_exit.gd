class_name SmokeExit
extends RefCounted
## Ends a smoke peer's process without cutting a sound off mid-play. The
## engine reports the playback of any sound still playing at exit as
## leaked, and the smokes count every error in their logs.

## Time the audio server gets to let go of what was playing, s.
const SETTLE_SECONDS: float = 0.25


## Frees the running scene, waits for its sounds to be let go, then quits.
static func quit(tree: SceneTree, exit_code: int = 0) -> void:
	if tree.current_scene != null:
		tree.current_scene.queue_free()
	await tree.create_timer(SETTLE_SECONDS).timeout
	tree.quit(exit_code)
