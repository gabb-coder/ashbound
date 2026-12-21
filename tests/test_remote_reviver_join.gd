extends RemotePlayerCase
## A peer that joins while another player is reviving someone learns of the
## revive from the host's catch-up, which can come before that player's
## Player exists here. The reviver is drawn with its weapon lowered all the
## same, as its owner and every other peer draw it, until the revive ends.

const ALIVE: PlayerCondition.Kind = PlayerCondition.Kind.ALIVE
const DOWNED_CONDITION: PlayerCondition.Kind = PlayerCondition.Kind.DOWNED
const TARGET: int = 7
const BLEED_OUT: float = 30.0
const REVIVE: float = 4.0
## Long enough for the weapon to go all the way down or up, s.
const HANDLING_SECONDS: float = 0.6


func before_each() -> void:
	Combat.player_health._reset_entries()
	var now: float = NetManager.session_time()
	# The catch-up: the reviver is up, the target down with the reviver on it.
	Combat.player_health._roster.take_catch_up(REMOTE_PEER_ID, ALIVE, 100.0, 0.0, 0, 0.0, 0.0)
	Combat.player_health._roster.take_catch_up(
		TARGET, DOWNED_CONDITION, 0.0, now + BLEED_OUT, REMOTE_PEER_ID, now, now + REVIVE
	)
	# Then the spawner makes the reviver's Player.
	super()


func after_each() -> void:
	super()
	Combat.player_health._reset_entries()


func test_a_reviver_first_seen_mid_revive_is_drawn_with_its_weapon_lowered() -> void:
	var weapon: Weapon = _player.get_node("Head/Camera3D/Weapon")
	_drive(HANDLING_SECONDS, Vector3.ZERO, STAND)
	assert_true(_remote.reviving, "the host's word on the revive is drawn")
	assert_almost_eq(weapon.get_lowered_amount(), 1.0, NEAR, "lowered for the revive")
	EventBus.revive_progress_changed.emit(TARGET, 0, 0.0, 0.0)
	_drive(HANDLING_SECONDS, Vector3.ZERO, STAND)
	assert_almost_eq(weapon.get_lowered_amount(), 0.0, NEAR, "raised once it ends")
