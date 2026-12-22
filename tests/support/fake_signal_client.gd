class_name FakeSignalClient
extends SignalClient
## Test-only: a line to a signalling service that the check answers itself.

class Post:
	extends RefCounted
	var body: Dictionary
	var keep_trying_seconds: float
	var done: Callable

## Everything posted, answered or not.
var posts: Array[Post] = []
var unanswered: Array[Post] = []


func _ready() -> void:
	pass


func _process(_delta: float) -> void:
	pass


func post(body: Dictionary, keep_trying_seconds: float, done: Callable = Callable()) -> void:
	var sent: Post = Post.new()
	# What JSON makes of it, as the service and the other peer would see it.
	sent.body = JSON.parse_string(JSON.stringify(body))
	sent.keep_trying_seconds = keep_trying_seconds
	sent.done = done
	posts.append(sent)
	unanswered.append(sent)


func is_busy() -> bool:
	return not unanswered.is_empty()


func clear() -> void:
	unanswered.clear()


## Answers the oldest unanswered post.
func answer(status: int, reply: Dictionary = {}) -> void:
	var sent: Post = unanswered.pop_front()
	if sent.done.is_valid():
		sent.done.call(status, reply)


## The bodies posted that have `value` in field `key`.
func bodies(key: String, value: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for sent: Post in posts:
		if sent.body.get(key) == value:
			found.append(sent.body)
	return found
