class_name StoryClock
extends RefCounted
## How long ago something in the story happened, for what is shown or heard
## as it happens. Moments are keys of the story's state that end in `.at`, s
## on the session clock.


## Seconds since the moment `key`; INF when there is none or this peer cannot
## tell yet, a guest whose clock is not set. So whatever happened too long
## ago to be new, or may have, is INF or large, and is shown as already done.
static func since(key: StringName) -> float:
	var at: float = Story.state.get_value(key, INF)
	if not is_finite(at) or not (Story.is_host() or NetManager.clock.is_synced()):
		return INF
	# A guest's clock is a guess, so a moment can seem to lie just ahead.
	return maxf(NetManager.session_time() - at, 0.0)
