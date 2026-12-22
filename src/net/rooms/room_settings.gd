class_name RoomSettings
extends Resource
## How browser players find each other by room code and link up. Times are
## seconds, sizes characters of the signalling message.

@export_group("Asking the service")
## How long one request to the signalling service may take, s.
@export var request_timeout_seconds: float = 8.0
## Wait before a failed request is sent again, s. It doubles with each
## failure, up to `max_retry_seconds`.
@export var retry_seconds: float = 0.5
@export var max_retry_seconds: float = 4.0
## How long getting a room code, or the first knock on a room, keeps trying
## before the service counts as down, s.
@export var reach_service_seconds: float = 15.0
## How long the host's polls must have been failing before it is told that
## nobody new can join, s.
## A joiner whose link did not open blames the service rather than the
## network if its own polls were failing for as long.
@export var trouble_seconds: float = 5.0

@export_group("Polling")
## Wait between two polls while someone is linking up, and for
## `busy_seconds` after the room opened or a friend left, s.
@export var poll_seconds: float = 1.0
@export var busy_seconds: float = 300.0
## Wait between polls after that, and while the session is full, s.
@export var idle_poll_seconds: float = 5.0
## Wait between polls once nobody has joined for `drowsy_seconds`, s.
@export var drowsy_poll_seconds: float = 15.0
@export var drowsy_seconds: float = 1800.0
## Polls without a wait between them while each brings as many messages as one
## can. Keeps a crowd, or someone sending rubbish, from burying a hello.
@export var max_pulls_in_a_row: int = 5

@export_group("Room")
## Nobody having joined for this long closes the room to new players, s.
@export var close_seconds: float = 7200.0
## So does the host being alone with the page hidden for this long, s.
@export var hidden_alone_seconds: float = 1200.0
## How often an open room's claim on its code is renewed, s. Well inside the
## life the service gives it, and inside that of the relay credentials that
## come with each renewal.
@export var renew_seconds: float = 3600.0
## Wait before a renewal that failed is tried again, s.
@export var renew_retry_seconds: float = 60.0

@export_group("Joining")
## How often a joiner repeats its hello until the host makes an offer, and
## then its answer until the link opens, s.
## The host takes a hello older than twice this for one whose sender has
## given up.
@export var hello_repeat_seconds: float = 4.0
## How long a joiner waits for that offer, s. It has to outlast the slowest
## poll, one poll that failed, and the host gathering its offer.
@export var answer_wait_seconds: float = 30.0
## Newcomers a host deals with per minute; the rest wait their turn.
@export var max_newcomers_per_minute: int = 20
## Hellos that one newcomer repeats sooner than this get no answer, s.
@export var min_reply_seconds: float = 2.0

@export_group("Link")
## How long a peer collects the addresses it can be reached at before it
## sends the first of them, s. Later ones follow.
@export var gather_seconds: float = 1.0
## Addresses found after that are sent at most this often, s.
@export var late_address_seconds: float = 0.5
## How long a joiner may take from the host's offer to an open link, s.
@export var link_seconds: float = 15.0
## How long the host keeps a seat for someone linking up, s. Longer than
## `link_seconds`, which starts later, so the host never gives up first.
@export var seat_hold_seconds: float = 20.0
## How long the browser may keep trying to deliver an unreliable packet, ms.
@export var unreliable_lifetime_ms: int = 100
## Longest session description taken from another player.
@export var max_sdp_length: int = 8192
## Most addresses in one message, and in all from one player.
@export var max_candidates: int = 20
@export var max_candidates_per_link: int = 60


## Oldest hello that still counts, s.
func max_hello_age() -> float:
	return 2.0 * hello_repeat_seconds


## Wait before the next try after `failures` failed ones in a row, s.
func retry_delay(failures: int) -> float:
	return minf(retry_seconds * pow(2.0, failures - 1), max_retry_seconds)
