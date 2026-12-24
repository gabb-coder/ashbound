class_name StubStandingPack
extends StoryStandingPack
## A StoryStandingPack without animals, for tests of what tells it when they
## stand: it keeps what it was told, in order.

var told: Array[StringName] = []


func _physics_process(_delta: float) -> void:
	pass


func start() -> void:
	told.append(&"start")


func stop() -> void:
	told.append(&"stop")


func start_over() -> void:
	told.append(&"start_over")
