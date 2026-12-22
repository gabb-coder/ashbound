class_name SessionClock
extends RefCounted
## Decides when a client next asks the host what time it is: often until it
## has had enough answers to trust its estimate, and now and then after that.

## Seconds between questions while there have been fewer than
## `settle_answers` answers, and after that.
var settle_seconds: float = 0.1
var settle_answers: int = 8
var steady_seconds: float = 2.0

var _wait: float = 0.0
var _answers: int = 0


## Whether it is time to ask, `delta` seconds after the last call.
func tick(delta: float) -> bool:
	_wait -= delta
	if _wait > 0.0:
		return false
	_wait = steady_seconds if _answers >= settle_answers else settle_seconds
	return true


func answered() -> void:
	_answers += 1


func reset() -> void:
	_wait = 0.0
	_answers = 0
