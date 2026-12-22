class_name RoomTexts
extends RefCounted
## What the lobby menu says about a room (RoomService), in words for someone
## who only wants to play with friends.

const HOST: String = "HOST A ROOM"
const JOIN: String = "JOIN ROOM"
const LEAVE: String = "LEAVE ROOM"
const END: String = "END ROOM"
const NEW_CODE: String = "CHANGE ROOM CODE"
const COPY: String = "COPY LINK"
const COPIED: String = "LINK COPIED"

const STATUS_OPENING: String = "Getting a room code ..."
const STATUS_OPEN: String = "Room %s  -  %d / %d players"
const STATUS_CLOSED: String = "Room closed  -  %d / %d players"
const STATUS_LOOKING: String = "Looking for room %s ..."
const STATUS_LINKING: String = "Connecting to the host ..."
const STATUS_JOINED: String = "In room %s  -  %d / %d players"

const INVITED: String = "A friend invited you to room %s. Press JOIN ROOM."
const NO_CODE: String = "Type the room code your friend gave you first."
const BAD_CODE: String = "A room code has 6 letters and numbers. Check it and try again."
const LOOKING: String = "This can take up to half a minute."
const CLOSED: String = "Your room is closed to new players. The game goes on as before."
const IN_TROUBLE: String = "New players cannot join right now. This should clear up by itself."
const HOST_SILENT: String = "The host is not responding. Waiting for them to come back ..."
const HOST_GONE: String = (
	"The host left or the connection was lost. Press JOIN ROOM to try again. "
	+ "If nobody answers, ask the host for a new code."
)
const CODE_CHANGED: String = "Your room has a new code. The old one no longer works."
const COPY_FAILED: String = "Your browser did not allow copying. Tell your friends the code."
const UNAVAILABLE: String = (
	"Playing with friends did not load. Reload the page to try again, or play solo."
)
const PROBLEMS: Dictionary[RoomService.Problem, String] = {
	RoomService.Problem.SERVICE_DOWN: "Room codes are not working right now. Try again in a minute.",
	RoomService.Problem.NO_ANSWER:
	"No answer from that room. Check the code, and ask your friend if the room is still open.",
	RoomService.Problem.FULL: "That room is full.",
	RoomService.Problem.OTHER_BUILD:
	"You and the host have different versions of the game. Both of you, reload the page.",
	RoomService.Problem.LINK_FAILED:
	"Found the room, but could not connect. One of your networks may block it. Try another one.",
	RoomService.Problem.CLOSED: "The host closed that room.",
}

const NOTE_OPEN: String = (
	"Send friends the code or the link. Closing or reloading this page ends the game for everyone."
)
const NOTE_FULL: String = (
	"The room is full. Closing or reloading this page ends the game for everyone."
)
const NOTE_CLOSED: String = (
	"Rooms close when nobody new comes for a while. This code no longer works; "
	+ "reopening may change it."
)
const NOTE_JOINED: String = (
	"Friends can join with this code, unless the host has closed the room or changed its code."
)
const NOTE_JOINED_FULL: String = "The room is full. A friend can join when someone leaves."


## What the player is doing, on one line.
static func status(rooms: RoomService) -> String:
	var players: int = GameState.player_count()
	match rooms.state:
		RoomService.State.OPENING:
			return STATUS_OPENING
		RoomService.State.OPEN:
			return STATUS_OPEN % [rooms.code, players, GameState.MAX_PLAYERS]
		RoomService.State.CLOSED:
			return STATUS_CLOSED % [players, GameState.MAX_PLAYERS]
		RoomService.State.LOOKING:
			return STATUS_LOOKING % rooms.code
		RoomService.State.LINKING:
			return STATUS_LINKING
		RoomService.State.JOINED:
			return STATUS_JOINED % [rooms.code, players, GameState.MAX_PLAYERS]
	return LobbyMenu.STATUS_SOLO


## What the player should know about the room beyond that; empty for nothing.
static func report(rooms: RoomService) -> String:
	if rooms.problem != RoomService.Problem.NONE:
		return PROBLEMS[rooms.problem]
	if rooms.is_in_trouble:
		return IN_TROUBLE
	if NetManager.is_host_silent():
		return HOST_SILENT
	match rooms.state:
		RoomService.State.LOOKING:
			return LOOKING
		RoomService.State.CLOSED:
			return CLOSED
	return ""


## What goes under the code on the room's card.
static func note(rooms: RoomService) -> String:
	match rooms.state:
		RoomService.State.OPEN:
			return NOTE_FULL if GameState.is_full() else NOTE_OPEN
		RoomService.State.JOINED:
			return NOTE_JOINED_FULL if GameState.is_full() else NOTE_JOINED
	return NOTE_CLOSED
