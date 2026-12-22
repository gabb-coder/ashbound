class_name LinkWatch
extends Node
## Notices links that have closed before a physics step sends anything over
## them. The engine looks only after the physics steps of a frame, while the
## browser may have closed a link at any time since the frame before, and every
## message sent over it then is an error in the log.


func _ready() -> void:
	# Comes before the _physics_process of any node.
	get_tree().physics_frame.connect(_look)


func _look() -> void:
	if multiplayer.multiplayer_peer is WebRTCMultiplayerPeer:
		multiplayer.poll()
