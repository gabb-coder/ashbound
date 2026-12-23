class_name AddressEntry
extends SessionEntry
## Sessions by address and port, as the desktop game has them.

## The address and port of the session being hosted, joined or attempted.
var _address: String = ""
var _port: int = 0
## Outcome of the last action that went wrong; empty when nothing did.
var _message: String = ""

@onready var _address_edit: LineEdit = %Address
@onready var _port_spin: SpinBox = %Port


func begin() -> void:
	_address_edit.text = NetManager.default_address
	_port_spin.value = NetManager.default_port


func host() -> void:
	_port = int(_port_spin.value)
	var error: Error = NetManager.host_game(_port)
	_message = "" if error == OK else LobbyMenu.MESSAGE_HOST_FAILED % _port


func join() -> void:
	_address = _address_edit.text.strip_edges()
	_port = int(_port_spin.value)
	if _address.is_empty():
		_message = LobbyMenu.MESSAGE_NO_ADDRESS
	else:
		var error: Error = NetManager.join_game(_address, _port)
		_message = "" if error == OK else LobbyMenu.MESSAGE_JOIN_FAILED % [_address, _port]


func take_session_end(reason: StringName) -> void:
	match reason:
		NetManager.END_CONNECTION_FAILED:
			_message = LobbyMenu.MESSAGE_CONNECTION_FAILED % [_address, _port]
		NetManager.END_HOST_DISCONNECTED:
			_message = LobbyMenu.MESSAGE_HOST_DISCONNECTED
		NetManager.END_OTHER_VERSION:
			_message = LobbyMenu.MESSAGE_OTHER_VERSION
		_:
			_message = ""


func status_text() -> String:
	var players: int = GameState.player_count()
	if not NetManager.is_online():
		return LobbyMenu.STATUS_SOLO
	if NetManager.is_host():
		return LobbyMenu.STATUS_HOSTING % [_port, players, GameState.MAX_PLAYERS]
	if is_connecting():
		return LobbyMenu.STATUS_CONNECTING % [_address, _port]
	return LobbyMenu.STATUS_CONNECTED % [_address, _port, players, GameState.MAX_PLAYERS]


func message() -> String:
	return _message


func refresh() -> void:
	_address_edit.editable = not is_busy()
	_port_spin.editable = not is_busy()
