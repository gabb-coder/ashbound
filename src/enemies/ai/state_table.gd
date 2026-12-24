class_name StateTable
extends RefCounted
## The states a monster's brain runs: one MonsterState for each
## MonsterStateId.Id it has a script for (DEAD has none: the corpse is
## MonsterCorpse's).


## A fresh set, for one brain, by MonsterStateId.Id.
static func make() -> Dictionary[int, MonsterState]:
	return {
		MonsterStateId.Id.ROAM: RoamState.new(),
		MonsterStateId.Id.INVESTIGATE: InvestigateState.new(),
		MonsterStateId.Id.SEARCH: SearchState.new(),
		MonsterStateId.Id.HOWL: HowlState.new(),
		MonsterStateId.Id.HUNT: HuntState.new(),
		MonsterStateId.Id.WINDUP: WindupState.new(),
		MonsterStateId.Id.STRIKE: StrikeState.new(),
		MonsterStateId.Id.RECOVER: RecoverState.new(),
		MonsterStateId.Id.STAGGER: StaggerState.new(),
		MonsterStateId.Id.YIELD: YieldState.new(),
		MonsterStateId.Id.DIG: DigState.new(),
	}
