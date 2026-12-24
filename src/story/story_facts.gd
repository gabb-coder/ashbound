class_name StoryFacts
extends RefCounted
## What the host can see of the world at one moment, as plain numbers: what
## StoryCondition asks about besides the story's own state. The story level
## fills it before each StepRunner.advance(). A default one knows nothing:
## nobody is near anything and nothing has gone on for any time.

## The session clock, s.
var now: float = 0.0
## How long there has been no fighting, s. 0 while there is any.
var quiet_for: float = 0.0
## The nearest living player's distance to each named place, m.
var near: Dictionary[StringName, float] = {}
## Which named places a living player is looking at.
var in_view: Dictionary[StringName, bool] = {}
## Of those: how near the nearest of the players who are looking at it is, m.
var seen_from: Dictionary[StringName, float] = {}
## No printed line is waiting or on the strip (LineQueue.is_idle).
var lines_idle: bool = false
## How long the current step has lasted, s (StepRunner.step_seconds).
var step_seconds: float = 0.0
## Packs that have been called and have not arrived yet.
var packs_waiting: int = 0
