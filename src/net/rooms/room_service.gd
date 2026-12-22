class_name RoomService
extends Node
## Starts co-op sessions between browser pages: the host opens a room and
## gets a code, friends type it in, and each links straight to the host's
## page. The signalling service only introduces them (RoomMailbox); the
## session itself runs over the links, and NetManager has it from there.
##
## Until there is a link the player goes on playing solo. EventBus.room_changed
## tells when anything public here has changed.

enum State {
	IDLE,
	OPENING,  ## Asking for a code, for a new room or to reopen one.
	OPEN,  ## Hosting; friends can join with the code.
	CLOSED,  ## Hosting; nobody new can join until reopen_room().
	LOOKING,  ## Waiting for the host of a room to answer.
	LINKING,  ## The host answered; opening the link.
	JOINED,  ## In someone else's session.
}

## Why the last try to open or join a room came to nothing.
enum Problem {
	NONE,
	SERVICE_DOWN,  ## The signalling service cannot be reached.
	NO_ANSWER,  ## No room answers to that code.
	FULL,
	OTHER_BUILD,  ## The host's game is a different version.
	LINK_FAILED,  ## The room was found, but no connection to it opened.
	CLOSED,  ## The host closed the room.
}

const BUILD_SETTING: String = "application/config/version"
const UNSTAMPED_BUILD: String = "dev"

@export var settings: RoomSettings = preload("res://src/net/rooms/default_rooms.tres")

var state: State = State.IDLE
## The room's code: the one being hosted, joined or looked for. It stays
## after a try to join or a session joined, to try the same room again.
var code: String = ""
var problem: Problem = Problem.NONE
## The room is open, but the service has stopped answering, so that nobody
## new can join. Clears by itself.
var is_in_trouble: bool = false

## Checks put their own of these here before this enters the tree.
var page: BrowserPage
var mailbox: RoomMailbox
## Makes each WebRTCPeerConnection.
var make_connection: Callable = func() -> WebRTCPeerConnection:
	# Not WebRTCPeerConnection.new itself: a release build refuses that.
	return WebRTCPeerConnection.new()

## The two sides of a room. One is kept after its use is over, since it may
## be what is telling that it is over; `state` says which one counts.
var _host: RoomHost
var _guest: RoomGuest


func _ready() -> void:
	page = page if page != null else BrowserPage.new()
	mailbox = mailbox if mailbox != null else RoomMailbox.new()
	add_child(page)
	add_child(LinkWatch.new())
	mailbox.settings = settings
	add_child(mailbox)
	mailbox.use_url(page.signal_url())
	mailbox.arrived.connect(_on_message_arrived)
	mailbox.locked_out.connect(_on_locked_out)
	mailbox.goodbyes_said.connect(_keep_page_running)
	# In the tree before any scene, so when the menu hears of an end, `problem` is set.
	EventBus.session_started.connect(_on_session_started)
	EventBus.session_ended.connect(_on_session_ended)


func _process(delta: float) -> void:
	match state:
		State.OPEN:
			_host.tick(delta, page.is_hidden())
		State.LOOKING, State.LINKING:
			_guest.tick(delta)


## Whether this build can use rooms at all. The desktop game cannot.
func is_supported() -> bool:
	return page.has_hooks()


## Asks for a code. Once it comes this peer hosts and the state is OPEN;
## otherwise the state is IDLE again and `problem` says why.
func open_room() -> Error:
	var error: Error = _can_start()
	if error == OK:
		_host = RoomHost.new(settings, mailbox, _build(), make_connection)
		_host.opened.connect(_on_host_opened)
		_host.failed.connect(_on_host_failed)
		_host.closed.connect(_enter.bind(State.CLOSED))
		_host.trouble_changed.connect(_on_trouble_changed)
		code = ""
		_enter(State.OPENING)
		_host.open()
	return error


## Lets new players join a CLOSED room again. The code may change.
func reopen_room() -> Error:
	if state != State.CLOSED:
		return ERR_UNAVAILABLE
	_enter(State.OPENING)
	_host.open()
	return OK


## Gives an OPEN room another code, after which the old one lets nobody in.
## Those in the session stay.
func change_code() -> Error:
	if state != State.OPEN:
		return ERR_UNAVAILABLE
	_enter(State.OPENING)
	_host.open_anew()
	return OK


## Looks for the room that `text`, as the player typed it, is the code of.
## ERR_INVALID_PARAMETER when it cannot be one.
func join_room(text: String) -> Error:
	var error: Error = _can_start()
	var wanted: String = RoomCode.clean(text)
	if error == OK and not RoomCode.is_valid(wanted):
		error = ERR_INVALID_PARAMETER
	if error == OK:
		_guest = RoomGuest.new(settings, mailbox, wanted, _build(), make_connection)
		_guest.offered.connect(_on_guest_offered)
		_guest.failed.connect(_on_guest_failed)
		page.send_on_leave(_guest.bye_body())
		code = wanted
		_enter(State.LOOKING)
	return error


## Gives up asking for a code, looking for a room or linking to it. A
## session that has started is left with NetManager.leave_game().
func cancel() -> void:
	match state:
		State.OPENING:
			mailbox.close()
			_enter(State.CLOSED if NetManager.is_online() else State.IDLE)
		State.LOOKING:
			_guest.say_bye()
			_stop_joining(Problem.NONE)
		State.LINKING:
			NetManager.leave_game()


## Makes sure nothing meant for the last room reaches the next.
func _can_start() -> Error:
	if not is_supported():
		return ERR_UNAVAILABLE
	if state != State.IDLE or NetManager.is_online():
		return ERR_ALREADY_IN_USE
	mailbox.close()
	return OK


func _build() -> String:
	var stamped: String = str(ProjectSettings.get_setting(BUILD_SETTING, ""))
	return UNSTAMPED_BUILD if stamped.is_empty() else stamped


func _enter(new_state: State, new_problem: Problem = Problem.NONE) -> void:
	state = new_state
	problem = new_problem
	is_in_trouble = false
	_keep_page_running()
	EventBus.room_changed.emit(state, code)


## A page that stopped before the last goodbye went out would never send it.
func _keep_page_running() -> void:
	page.keep_running(state != State.IDLE or mailbox.is_saying_goodbye())


func _stop_joining(why: Problem) -> void:
	_guest.give_up()
	mailbox.close()
	page.send_on_leave({})
	_enter(State.IDLE, why)


func _on_message_arrived(message: SignalInbox.Message) -> void:
	match state:
		State.OPEN:
			_host.take(message)
		State.LOOKING, State.LINKING:
			_guest.take(message)


func _on_locked_out() -> void:
	if state == State.OPEN:
		_host.close()


func _on_host_opened() -> void:
	code = _host.code()
	if not NetManager.is_online():
		NetManager.start_hosting(_host.rtc)
	_enter(State.OPEN)


func _on_host_failed() -> void:
	_enter(State.CLOSED if NetManager.is_online() else State.IDLE, Problem.SERVICE_DOWN)


func _on_trouble_changed() -> void:
	is_in_trouble = _host.is_in_trouble
	EventBus.room_changed.emit(state, code)


func _on_guest_offered(rtc: WebRTCMultiplayerPeer) -> void:
	_enter(State.LINKING)
	NetManager.start_joining(rtc, settings.link_seconds)


func _on_guest_failed(why: Problem) -> void:
	var was_linking: bool = state == State.LINKING
	_stop_joining(why)
	if was_linking:
		NetManager.leave_game()


func _on_session_started() -> void:
	if state == State.LINKING:
		# The link is NetManager's from here, to close when it says so.
		_guest = null
		mailbox.close()
		page.send_on_leave({})
		_enter(State.JOINED)


func _on_session_ended(reason: StringName) -> void:
	match state:
		State.LINKING:
			_guest.say_bye()
			_stop_joining(Problem.NONE if reason == NetManager.END_LEFT else _guest.link_problem())
		State.IDLE, State.LOOKING:
			pass
		_:
			if state == State.OPEN:
				_host.stop()
			mailbox.close()
			_enter(State.IDLE)
