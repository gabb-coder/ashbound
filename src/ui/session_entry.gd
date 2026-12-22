class_name SessionEntry
extends Node
## One way for the lobby menu to start, join and describe a session. It is
## part of the menu's scene and works the controls that belong to that way;
## the menu works the rest. This one covers what every way has in common.

## Something the menu shows has changed.
signal changed
## A try came to nothing, for a reason the player should get to read.
signal failed


## Called once, by the menu that is going to use this one.
func begin() -> void:
	pass


func host() -> void:
	pass


func join() -> void:
	pass


## Leaves the session, or gives up starting one.
func leave() -> void:
	NetManager.leave_game()


## The session ended; `reason` is one of NetManager's END_* constants.
func take_session_end(_reason: StringName) -> void:
	pass


## In a session or on the way to one, so that no other can be started.
func is_busy() -> bool:
	return NetManager.is_online()


## On the way to a session, and still able to give it up.
func is_connecting() -> bool:
	return (
		NetManager.is_online()
		and not NetManager.is_host()
		and not NetManager.is_connected_to_host()
	)


## What the player is doing, on one line.
func status_text() -> String:
	return LobbyMenu.STATUS_SOLO


## What went wrong or needs the player to do something; empty for nothing.
func message() -> String:
	return ""


func leave_text() -> String:
	return LobbyMenu.LEAVE_TEXT


## Brings the controls that are this one's own up to date.
func refresh() -> void:
	pass


## The control to start from when the menu opens; null for the usual one.
func first_control() -> Control:
	return null
