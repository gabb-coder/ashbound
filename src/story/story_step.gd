class_name StoryStep
extends Resource
## One step of a chapter: what the crew is to do, what changes as it
## begins, and when it is over.

@export var id: StringName = &""
## What the crew is told to do, as a short order. Empty shows nothing.
@export var objective: String = ""
## The place the compass points to. Empty for none.
@export var target: StringName = &""
## The order while `objective` needs a lid and nobody in the crew has one in
## their hands; the compass then points to the nearest that is free. Empty if
## `objective` needs none.
@export var fetch_objective: String = ""
## Orders that take the place of `objective` as the job goes on. The last
## one whose `when` is met is shown.
@export var later_objectives: Array[StoryObjective] = []
## What the step changes in the state as it begins: key to value.
@export var enter_changes: Dictionary = {}
## Lines called for as it begins.
@export var enter_lines: Array[StoryCuedLine] = []
## When it is over. Empty only for a chapter's last step.
@export var done: StoryCondition
## The step after it. Empty for a chapter's last step.
@export var next: StringName = &""


func objective_text(state: StoryState) -> String:
	var later: StoryObjective = _later_objective(state)
	return later.text if later != null else objective


func objective_target(state: StoryState) -> StringName:
	var later: StoryObjective = _later_objective(state)
	return later.target if later != null else target


## Whether the crew has to get hold of a lid first. `is_carried`: somebody
## has one.
func needs_fetching(state: StoryState, is_carried: bool) -> bool:
	return fetch_objective != "" and not is_carried and _later_objective(state) == null


func _later_objective(state: StoryState) -> StoryObjective:
	var nothing_known: StoryFacts = StoryFacts.new()
	var found: StoryObjective = null
	for later: StoryObjective in later_objectives:
		if later.when.is_met(state, nothing_known):
			found = later
	return found
