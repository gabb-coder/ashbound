// Answers /api/signal requests: checks each one, then writes to or reads from
// a mailbox. Request bodies are never logged: they hold players' IP addresses.
import { checkFor, isBuild } from './messages.mjs';
import {
	HOST_ADDRESS,
	MIN_SECRET_LENGTH,
	ROOM_LIFETIME_SECONDS,
	cleanCode,
	codeOfToken,
	guestAddress,
	hostMailbox,
	hostToken,
	isGuestAddress,
	isGuestKey,
	newCode,
	newGuestKey,
	openReceipt,
	sealReceipt,
} from './rooms.mjs';

const MAX_BODY_BYTES = 16 * 1024;
const MAX_ACKS = 10;
const MAX_ACK_LENGTH = 1200;

/** A request that cannot be served, with the name of what is wrong with it. */
class Refusal extends Error {
	constructor(status, name) {
		super(name);
		this.status = status;
	}
}

/**
 * mailbox: { push(request, box, message), pull(request, box, acks) }
 * iceServers: async () => array, now: () => milliseconds
 */
export function createSignalService({ secret, mailbox, iceServers, now = Date.now }) {
	const operations = { open, join, send, pull };

	async function open(_request, body) {
		const isRenewal = body.token !== undefined;
		const code = isRenewal ? ownedCode(body) : newCode();
		const reply = {
			code,
			token: hostToken(code, secret, now()),
			lifetime: ROOM_LIFETIME_SECONDS,
			iceServers: await iceServers(),
		};
		return json(isRenewal ? 200 : 201, reply);
	}

	async function join(request, body) {
		const code = requireThat(cleanCode(body.code), 'code');
		requireThat(isBuild(body.build), 'build');
		const guest = body.guest === undefined ? newGuestKey() : guestKey(body);
		const hello = { from: guestAddress(guest), kind: 'hello', data: { build: body.build } };
		const [servers] = await Promise.all([iceServers(), mailbox.push(request, hostMailbox(code), hello)]);
		return json(202, { guest, iceServers: servers });
	}

	async function send(request, body) {
		const isHost = body.token !== undefined;
		let box;
		let from;
		if (isHost) {
			ownedCode(body);
			requireThat(isGuestAddress(body.to), 'to');
			box = body.to;
			from = HOST_ADDRESS;
		} else {
			from = guestAddress(guestKey(body));
			box = hostMailbox(requireThat(cleanCode(body.code), 'code'));
		}
		const check = requireThat(checkFor(body.kind, isHost), 'kind');
		const data = requireThat(check(body.data), 'data');
		await mailbox.push(request, box, { from, kind: body.kind, data });
		return json(202, {});
	}

	async function pull(request, body) {
		const isHost = body.token !== undefined;
		const box = isHost ? hostMailbox(ownedCode(body)) : guestAddress(guestKey(body));
		// Receipts this box never got are ignored, as the mailbox does with old ones.
		const receipts = ackList(body.ack).map((ack) => openReceipt(ack, box, secret));
		const messages = await mailbox.pull(request, box, receipts.filter((receipt) => receipt !== null));
		return json(200, { messages: messages.map((message) => ({ ...message, ack: sealReceipt(message.ack, box, secret) })) });
	}

	function ownedCode(body) {
		const code = codeOfToken(body.token, secret, now());
		if (!code) throw new Refusal(401, 'token');
		return code;
	}

	return async function answer(request) {
		try {
			if (!isSameOrigin(request.headers)) throw new Refusal(403, 'origin');
			const body = await readBody(request);
			requireThat(typeof body.op === 'string' && Object.hasOwn(operations, body.op), 'op');
			if (typeof secret !== 'string' || secret.length < MIN_SECRET_LENGTH) {
				throw new Error(`SIGNAL_SECRET is not set, or is shorter than ${MIN_SECRET_LENGTH} characters`);
			}
			return await operations[body.op](request, body);
		} catch (error) {
			if (error instanceof Refusal) return json(error.status, { error: error.message });
			console.error(`signal: ${error.message}`);
			return json(503, { error: 'unavailable' });
		}
	};
}

function requireThat(value, name) {
	if (!value) throw new Refusal(400, name);
	return value;
}

function guestKey(body) {
	requireThat(isGuestKey(body.guest), 'guest');
	return body.guest;
}

function ackList(value) {
	if (value === undefined) return [];
	const isAck = (item) => typeof item === 'string' && item.length > 0 && item.length <= MAX_ACK_LENGTH;
	requireThat(Array.isArray(value) && value.length <= MAX_ACKS && value.every(isAck), 'ack');
	return value;
}

/** Browsers put Origin on every POST, so another site cannot leave it out. */
export function isSameOrigin(headers) {
	const origin = headers.get('origin') ?? '';
	return URL.canParse(origin) && new URL(origin).host === headers.get('host');
}

async function readBody(request) {
	if (Number(request.headers.get('content-length')) > MAX_BODY_BYTES) throw new Refusal(413, 'size');
	const bytes = await request.arrayBuffer();
	if (bytes.byteLength > MAX_BODY_BYTES) throw new Refusal(413, 'size');
	let body = null;
	try {
		body = JSON.parse(new TextDecoder().decode(bytes));
	} catch {
		// Refused below.
	}
	requireThat(body !== null && typeof body === 'object' && !Array.isArray(body), 'json');
	return body;
}

function json(status, body) {
	return Response.json(body, { status, headers: { 'cache-control': 'no-store' } });
}
