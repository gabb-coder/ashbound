class_name CardFade
extends RefCounted
## How visible a card is as it comes, stays and goes. Pure.


## 0 to 1 at `age` seconds after it was called for: it comes over `fade_in`,
## stays for `hold` and goes over `fade_out`, all s.
static func level(age: float, fade_in: float, hold: float, fade_out: float) -> float:
	var coming: float = smoothstep(0.0, maxf(fade_in, 0.001), age)
	var going: float = smoothstep(0.0, maxf(fade_out, 0.001), age - fade_in - hold)
	return coming * (1.0 - going)


## Whether it has gone by `age`.
static func is_over(age: float, fade_in: float, hold: float, fade_out: float) -> bool:
	return age >= fade_in + hold + fade_out
