class_name AirMaking
extends RefCounted
## Makes what an AirRule asks for on a piece of a place: which AirMover, where
## it is held, and its parts.


static func mover(_piece: SceneryPiece, rule: AirRule) -> AirMover:
	match rule.mover:
		AirRule.Mover.WHEEL: return TurningWheel.new()
		AirRule.Mover.SHEET: return LooseRoofSheet.new()
		AirRule.Mover.CLOTH, AirRule.Mover.LINE: return FlappingCloth.new()
	return AirMover.new()


## Where its origin is, in the frame the piece is in.
static func frame(piece: SceneryPiece, rule: AirRule) -> Transform3D:
	return rule.slope_of(piece) if rule.mover == AirRule.Mover.SHEET else rule.pivot_of(piece)


## Gives `to` what it is seen by.
static func dress(to: AirMover, piece: SceneryPiece, rule: AirRule) -> void:
	var size: Vector3 = AirRule.measure(piece)
	# From the mover's origin back to the piece's.
	var back: Vector3 = -(size * rule.pivot + rule.offset)
	match rule.mover:
		AirRule.Mover.SWAYING:
			to.show_parts(SceneryKit.arrays(piece), Transform3D(Basis.IDENTITY, back), to)
		AirRule.Mover.WHEEL:
			_dress_wheel(to as TurningWheel, piece, Transform3D(Basis.IDENTITY, back))
		AirRule.Mover.SHEET:
			to.show_parts(AirParts.sheet(piece), Transform3D.IDENTITY, to)
		AirRule.Mover.CLOTH:
			(to as FlappingCloth).hang(
				SceneryKit.arrays(piece), func(at: Vector3) -> float: return maxf(size.y - at.y, 0.0)
			)
		AirRule.Mover.LINE:
			var long: float = size.x * rule.long
			(to as FlappingCloth).hang(
				AirParts.line(piece, long),
				func(at: Vector3) -> float: return AirParts.line_free(at, long)
			)


static func _dress_wheel(to: TurningWheel, piece: SceneryPiece, back: Transform3D) -> void:
	var turning: Dictionary[StringName, Array] = {}
	var still: Dictionary[StringName, Array] = {}
	var parts: Dictionary[StringName, Array] = SceneryKit.arrays(piece)
	for id: StringName in parts:
		turning[id] = AirParts.half(parts[id], AirParts.TAIL_FROM, true)
		still[id] = AirParts.half(parts[id], AirParts.TAIL_FROM, false)
	to.show_parts(turning, back, to.wheel)
	to.show_parts(still, back, to)
