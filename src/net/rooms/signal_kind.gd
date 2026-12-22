class_name SignalKind
extends RefCounted
## The messages two peers pass through the signalling service while they
## link up, and what each carries.

## Joiner to host: may I come in? {"build": the version of its game}
const HELLO: String = "hello"
## Host to joiner: LinkBundle, and "peer", the joiner's peer id.
const OFFER: String = "offer"
## Joiner to host: LinkBundle.
const ANSWER: String = "answer"
## Either: addresses found after the bundle was sent, {"candidates": [...]}.
const ICE: String = "ice"
## Host to joiner: no, and why, {"reason": REASON_*}.
const REFUSED: String = "refused"
## Either: I have given up on this. Nothing more.
const BYE: String = "bye"

const REASON_FULL: String = "full"
const REASON_BUILD: String = "build"
const REASON_CLOSED: String = "closed"
