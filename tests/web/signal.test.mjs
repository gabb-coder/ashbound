// The room service behind /api/signal, over both of its mailboxes.
//   node --test tests/web/signal.test.mjs
import assert from 'node:assert/strict';
import http from 'node:http';
import { after, afterEach, before, beforeEach, describe, mock, test } from 'node:test';
import { createIceSource } from '../../server/signal/ice.mjs';
import { createMemoryMailbox } from '../../server/signal/mailbox_memory.mjs';
import { createQueueMailbox } from '../../server/signal/mailbox_queue.mjs';
import { createSignalService } from '../../server/signal/service.mjs';
import { QUEUE_TOKEN, startFakeQueue } from './lib/fake_queue.mjs';

const SITE = 'https://game.example';
const SECRET = 'a secret for tests, thirty-two characters or more';
const HOUR = 3600;
const CANDIDATE = { media: '0', index: 0, name: 'candidate:1 1 udp 1 192.0.2.1 9 typ host' };
const OFFER = { peer: 7, sdp: 'v=0 offer', candidates: [CANDIDATE] };
const ANSWER = { sdp: 'v=0 answer', candidates: [] };

let clock; // ms
const now = () => clock;
const pass = (seconds) => (clock += seconds * 1000);

/** Resolves to { status, ...reply }. A string body is sent as it is. */
async function ask(service, body, headers = {}) {
	const request = new Request(`${SITE}/api/signal`, {
		method: 'POST',
		headers: { host: 'game.example', origin: SITE, 'x-vercel-oidc-token': QUEUE_TOKEN, ...headers },
		body: typeof body === 'string' ? body : JSON.stringify(body),
	});
	const reply = await service(request);
	assert.equal(reply.headers.get('cache-control'), 'no-store');
	return { status: reply.status, ...(await reply.json()) };
}

function newService(mailbox, options = {}) {
	return createSignalService({ secret: SECRET, mailbox, iceServers: async () => [], now, ...options });
}

beforeEach(() => {
	clock = Date.parse('2026-01-01T00:00:00Z');
	mock.method(console, 'error', () => {});
});
afterEach(() => mock.restoreAll());

const logged = () => console.error.mock.calls.map((call) => call.arguments.join(' '));

for (const kind of ['memory', 'queue']) {
	describe(`rooms over the ${kind} mailbox`, () => {
		let queue;
		let post;

		beforeEach(async () => {
			if (kind === 'queue') queue = await startFakeQueue({ now });
			const mailbox = queue ? createQueueMailbox({ base: queue.base, now }) : createMemoryMailbox({ now });
			const service = newService(mailbox);
			post = (body) => ask(service, body);
		});
		afterEach(() => queue?.close());

		async function openAndJoin() {
			const { code, token } = await post({ op: 'open' });
			const { guest } = await post({ op: 'join', code, build: 'b1' });
			const { messages } = await post({ op: 'pull', token });
			return { code, token, guest, hello: messages[0] };
		}

		test('a whole join, from hello to answer', async () => {
			const { code, token, lifetime } = await post({ op: 'open' });
			assert.match(code, /^[2-9A-HJKMNP-Z]{6}$/);
			assert.equal(lifetime, 3 * HOUR);
			const joined = await post({ op: 'join', code: code.toLowerCase(), build: 'b1' });
			assert.equal(joined.status, 202);
			assert.match(joined.guest, /^[0-9a-f]{32}$/);
			pass(2);

			const [hello, ...others] = (await post({ op: 'pull', token })).messages;
			assert.deepEqual(others, []);
			assert.deepEqual(Object.keys(hello).sort(), ['ack', 'age', 'data', 'from', 'id', 'kind']);
			assert.deepEqual([hello.kind, hello.data, hello.age], ['hello', { build: 'b1' }, 2]);
			assert.match(hello.from, /^g-[0-9a-f]{32}$/);
			assert.ok(!hello.from.includes(joined.guest), 'the host must not learn the joiner\'s key');

			assert.equal((await post({ op: 'send', token, to: hello.from, kind: 'offer', data: OFFER })).status, 202);
			const [offer] = (await post({ op: 'pull', guest: joined.guest })).messages;
			assert.deepEqual([offer.from, offer.kind, offer.data], ['host', 'offer', OFFER]);

			await post({ op: 'send', guest: joined.guest, code, kind: 'answer', data: ANSWER });
			const [answer] = (await post({ op: 'pull', token, ack: [hello.ack] })).messages;
			assert.deepEqual([answer.from, answer.kind, answer.data], [hello.from, 'answer', ANSWER]);
		});

		test('a joiner that repeats itself stays the same joiner', async () => {
			const { code, token } = await post({ op: 'open' });
			const guest = 'ab'.repeat(16);
			assert.equal((await post({ op: 'join', code, build: 'b1', guest })).guest, guest);
			await post({ op: 'join', code, build: 'b1', guest });
			await post({ op: 'join', code, build: 'b1' });
			const { messages } = await post({ op: 'pull', token });
			assert.equal(messages.length, 3);
			assert.equal(new Set(messages.map((message) => message.from)).size, 2);
		});

		test('a message comes back until it is acknowledged', async () => {
			const { token, hello } = await openAndJoin();
			assert.deepEqual((await post({ op: 'pull', token })).messages, [], 'it is hidden at first');
			pass(10);
			const [again] = (await post({ op: 'pull', token })).messages;
			assert.equal(again.id, hello.id);
			assert.equal(again.age, 10);
			await post({ op: 'pull', token, ack: [again.ack] });
			pass(10);
			assert.deepEqual((await post({ op: 'pull', token })).messages, []);
		});

		test('messages nobody reads are dropped', async () => {
			const { code, token } = await post({ op: 'open' });
			await post({ op: 'join', code, build: 'b1' });
			pass(120);
			assert.deepEqual((await post({ op: 'pull', token })).messages, []);
		});

		test('at most ten messages come at once, and none is lost', async () => {
			const { code, token } = await post({ op: 'open' });
			for (let i = 0; i < 12; i++) await post({ op: 'join', code, build: `b${i}` });
			const first = (await post({ op: 'pull', token })).messages;
			const rest = (await post({ op: 'pull', token, ack: first.map((message) => message.ack) })).messages;
			assert.deepEqual([first.length, rest.length], [10, 2]);
			const builds = [...first, ...rest].map((message) => message.data.build);
			assert.equal(new Set(builds).size, 12);
		});

		test('only the holder of a key reads its mailbox', async () => {
			const { code, token, hello } = await openAndJoin();
			await post({ op: 'send', token, to: hello.from, kind: 'offer', data: OFFER });
			assert.equal((await post({ op: 'pull', guest: hello.from })).status, 400);
			assert.equal((await post({ op: 'pull', guest: hello.from.slice(2) })).messages.length, 0);
			assert.equal((await post({ op: 'pull', code })).status, 400);
			const other = await post({ op: 'open' });
			await post({ op: 'join', code, build: 'b1' });
			assert.deepEqual((await post({ op: 'pull', token: other.token })).messages, []);
		});
	});
}

describe('the host\'s token', () => {
	let post;
	beforeEach(() => {
		const service = newService(createMemoryMailbox({ now }));
		post = (body) => ask(service, body);
	});

	test('is renewed for the same room while it is valid', async () => {
		const first = await post({ op: 'open' });
		assert.equal(first.status, 201);
		pass(2.5 * HOUR);
		const second = await post({ op: 'open', token: first.token });
		assert.deepEqual([second.status, second.code, second.lifetime], [200, first.code, 3 * HOUR]);
		assert.notEqual(second.token, first.token);
		assert.equal((await post({ op: 'pull', token: first.token })).status, 200);
		pass(HOUR);
		assert.equal((await post({ op: 'pull', token: first.token })).status, 401);
		assert.equal((await post({ op: 'pull', token: second.token })).status, 200);
		assert.equal((await post({ op: 'open', token: first.token })).status, 401);
	});

	test('cannot be altered or made without the secret', async () => {
		const { code, token } = await post({ op: 'open' });
		const [, expiry, signature] = token.split('.');
		const elsewhere = await ask(newService(createMemoryMailbox({ now }), { secret: SECRET.toUpperCase() }), { op: 'open' });
		const forged = [
			`${code === 'AAAAAA' ? 'BBBBBB' : 'AAAAAA'}.${expiry}.${signature}`,
			`${code}.${Number(expiry) + 1}.${signature}`,
			`${code}.${expiry}.`,
			`${code}.${expiry}`,
			elsewhere.token,
			'x'.repeat(201),
			'',
			null,
			7,
		];
		for (const token of forged) {
			for (const op of ['open', 'pull', 'send']) {
				const reply = await post({ op, token, to: `g-${'0'.repeat(32)}`, kind: 'bye', data: {} });
				assert.deepEqual(reply, { status: 401, error: 'token' }, `${op} with ${token}`);
			}
		}
	});

	for (const secret of [undefined, '', 'too short']) {
		test(`is never made with the secret ${JSON.stringify(secret)}`, async () => {
			const service = newService(createMemoryMailbox({ now }), { secret });
			for (const body of [{ op: 'open' }, { op: 'join', code: 'ABC234', build: 'b' }]) {
				assert.deepEqual(await ask(service, body), { status: 503, error: 'unavailable' });
			}
			assert.match(logged()[0], /SIGNAL_SECRET/);
		});
	}
});

describe('requests that are refused', () => {
	let post;
	let token;
	const guest = 'ab'.repeat(16);
	const to = `g-${'0'.repeat(32)}`;

	beforeEach(async () => {
		const service = newService(createMemoryMailbox({ now }));
		post = (body, headers) => ask(service, body, headers);
		({ token } = await post({ op: 'open' }));
	});

	test('from another site, or with no origin', async () => {
		for (const origin of ['https://evil.example', 'http://game.example:81', 'null', '']) {
			assert.deepEqual(await post({ op: 'open' }, { origin }), { status: 403, error: 'origin' }, origin);
		}
	});

	test('that are too large', async () => {
		const body = (size) => JSON.stringify({ op: 'open', x: '' }).replace('""', `"${'x'.repeat(size - 20)}"`);
		assert.equal(body(16384).length, 16384);
		assert.equal((await post(body(16384))).status, 201);
		assert.deepEqual(await post(body(16385)), { status: 413, error: 'size' });
		assert.deepEqual(await post(`{"op":"open","x":"${'é'.repeat(8200)}"}`), { status: 413, error: 'size' });
	});

	test('that are malformed', async () => {
		const cases = {
			json: ['', '{', 'null', '[]', '"open"'],
			op: [{}, { op: 'close' }, { op: 'toString' }, { op: ['open'] }],
			code: [
				{ op: 'join', build: 'b' },
				{ op: 'join', build: 'b', code: 'ABC23' },
				{ op: 'join', build: 'b', code: 'ABC10O' },
				{ op: 'send', guest, code: 'ABC2345', kind: 'bye' },
			],
			build: [undefined, '', 'a b', 'x'.repeat(65), 4].map((build) => ({ op: 'join', code: 'ABC234', build })),
			guest: [
				{ op: 'join', code: 'ABC234', build: 'b', guest: 'AB'.repeat(16) },
				{ op: 'join', code: 'ABC234', build: 'b', guest: null },
				{ op: 'send', code: 'ABC234', kind: 'bye' },
				{ op: 'pull' },
			],
			to: [undefined, 'host', 'h-ABC234', `${to}0`].map((to) => ({ op: 'send', token, to, kind: 'bye' })),
			kind: [
				{ op: 'send', token, to, kind: 'answer', data: ANSWER },
				{ op: 'send', token, to, kind: 'hello', data: { build: 'b' } },
				{ op: 'send', token, to, kind: 'constructor', data: {} },
				{ op: 'send', guest, code: 'ABC234', kind: 'offer', data: OFFER },
				{ op: 'send', guest, code: 'ABC234', kind: 'refused', data: { reason: 'full' } },
				{ op: 'send', guest, code: 'ABC234', data: {} },
			],
			ack: ['a', [7], [''], ['x'.repeat(1201)], Array(11).fill('a')].map((ack) => ({ op: 'pull', guest, ack })),
		};
		for (const [error, bodies] of Object.entries(cases)) {
			for (const body of bodies) {
				assert.deepEqual(await post(body), { status: 400, error }, JSON.stringify(body));
			}
		}
	});

	test('with data that does not fit its kind', async () => {
		const bad = {
			offer: [
				undefined,
				null,
				'v=0',
				ANSWER,
				{ ...OFFER, peer: 1 },
				{ ...OFFER, peer: 2.5 },
				{ ...OFFER, peer: 2 ** 31 },
				{ ...OFFER, sdp: '' },
				{ ...OFFER, sdp: 'x'.repeat(8193) },
				{ ...OFFER, sdp: 'v=0 \ud800' }, // half a pair, which the game's JSON parser gives up on
				{ ...OFFER, sdp: 'v=0 \u0000' },
				{ ...OFFER, sdp: 'v=0 \u00e9' },
				{ ...OFFER, candidates: [{ ...CANDIDATE, name: '\udc00' }] },
				{ ...OFFER, candidates: [{ ...CANDIDATE, media: '\ud83d\ude00' }] },
				{ ...OFFER, candidates: undefined },
				{ ...OFFER, candidates: Array(21).fill(CANDIDATE) },
				{ ...OFFER, candidates: [{ ...CANDIDATE, index: -1 }] },
				{ ...OFFER, candidates: [{ ...CANDIDATE, name: 'x'.repeat(1025) }] },
				{ ...OFFER, candidates: [null] },
			],
			ice: [{}, { candidates: [] }],
			refused: [{}, { reason: 'mood' }],
		};
		for (const [kind, list] of Object.entries(bad)) {
			for (const data of list) {
				const reply = await post({ op: 'send', token, to, kind, data });
				assert.deepEqual(reply, { status: 400, error: 'data' }, `${kind} ${JSON.stringify(data)?.slice(0, 80)}`);
			}
		}
	});

	test('but every kind that fits goes through, without fields nobody asked for', async () => {
		const { guest } = await post({ op: 'join', code: 'ABC234', build: 'b' });
		const { from: address } = await hello(guest);
		const extra = { surprise: 1 };
		const sent = {
			offer: OFFER,
			ice: { candidates: [CANDIDATE] },
			refused: { reason: 'full' },
			bye: {},
		};
		for (const [kind, data] of Object.entries(sent)) {
			await post({ op: 'send', token, to: address, kind, data: { ...data, ...extra } });
		}
		const { messages } = await post({ op: 'pull', guest });
		assert.deepEqual(Object.fromEntries(messages.map((message) => [message.kind, message.data])), sent);
	});

	/** The address a host sees for this joiner. */
	async function hello(guest) {
		const room = await post({ op: 'open' });
		await post({ op: 'join', code: room.code, build: 'b', guest });
		return (await post({ op: 'pull', token: room.token })).messages[0];
	}
});

describe('the queue', () => {
	let queue;
	let post;
	let service;

	beforeEach(async () => {
		queue = await startFakeQueue({ now });
		service = newService(createQueueMailbox({ base: queue.base, now }));
		post = (body) => ask(service, body);
	});
	afterEach(() => queue.close());

	test('may hand messages out in any order', async () => {
		const { code, token } = await post({ op: 'open' });
		for (const build of ['a', 'b', 'c']) {
			await post({ op: 'join', code, build });
			pass(1);
		}
		queue.isReversed = true;
		const { messages } = await post({ op: 'pull', token });
		assert.deepEqual(messages.map(({ data, age }) => [data.build, age]), [['c', 1], ['b', 2], ['a', 3]]);
	});

	test('may lose an ack without losing anything else', async () => {
		const { code, token } = await post({ op: 'open' });
		await post({ op: 'join', code, build: 'a' });
		const [first] = (await post({ op: 'pull', token })).messages;
		pass(10); // the lease is over, so the queue answers the ack with 409
		const [again] = (await post({ op: 'pull', token, ack: [first.ack] })).messages;
		assert.equal(again.id, first.id);
	});

	test('never gives a negative age when its clock is ahead', async () => {
		const { code, token } = await post({ op: 'open' });
		await post({ op: 'join', code, build: 'a' });
		const behind = newService(createQueueMailbox({ base: queue.base, now: () => clock - 500 }));
		assert.equal((await ask(behind, { op: 'pull', token })).messages[0].age, 0);
	});

	test('may leave an ack unanswered without holding up the messages', async () => {
		const { code, token } = await post({ op: 'open' });
		await post({ op: 'join', code, build: 'a' });
		const [first] = (await post({ op: 'pull', token })).messages;
		await post({ op: 'join', code, build: 'b' });
		queue.ignoresAcks = true;
		const start = performance.now();
		const { status, messages } = await post({ op: 'pull', token, ack: [first.ack] });
		const seconds = (performance.now() - start) / 1000;
		assert.deepEqual([status, messages.map((message) => message.data.build)], [200, ['b']]);
		assert.ok(seconds < 2, `took ${seconds.toFixed(1)} s`);
	});

	for (const status of [401, 429, 500]) {
		test(`answering ${status} makes every call "unavailable", and logs no body`, async () => {
			const { code, token } = await post({ op: 'open' });
			queue.failWith = status;
			const guest = 'ab'.repeat(16);
			const secretText = 'candidate-with-an-address';
			const bodies = [
				{ op: 'join', code, build: 'a' },
				{ op: 'pull', token, ack: [] },
				{ op: 'send', guest, code, kind: 'answer', data: { sdp: secretText, candidates: [] } },
			];
			for (const body of bodies) assert.deepEqual(await post(body), { status: 503, error: 'unavailable' });
			assert.ok(logged().some((line) => line.includes(String(status))));
			assert.ok(!logged().join().includes(secretText));
		});
	}

	test('that cannot be reached makes calls "unavailable"', async () => {
		const { token } = await post({ op: 'open' });
		await queue.close();
		assert.equal((await post({ op: 'pull', token })).status, 503);
	});

	test('sees no more than one call for each pull and each ack', async () => {
		const { code, token } = await post({ op: 'open' });
		assert.equal(queue.calls.length, 0);
		for (const build of ['a', 'b']) await post({ op: 'join', code, build });
		const { messages } = await post({ op: 'pull', token });
		queue.calls.length = 0;
		await post({ op: 'pull', token, ack: messages.map((message) => message.ack) });
		assert.deepEqual(queue.calls.map((call) => call.method).sort(), ['DELETE', 'DELETE', 'POST']);
	});

	test('is not bothered with acks for what that mailbox was never given', async () => {
		const { code, token } = await post({ op: 'open' });
		await post({ op: 'join', code, build: 'a' });
		const [{ ack }] = (await post({ op: 'pull', token })).messages;
		const other = await post({ op: 'open' });
		queue.calls.length = 0;
		const madeUp = ['..', '.', 'a', `.${ack.split('.')[1]}`, `${ack}x`, `x${ack}`];
		assert.equal((await post({ op: 'pull', token, ack: madeUp })).status, 200);
		assert.equal((await post({ op: 'pull', token: other.token, ack: [ack] })).status, 200);
		assert.deepEqual(queue.calls.map((call) => call.method), ['POST', 'POST']);
	});
});

describe('the ice servers', () => {
	const STUN = { urls: ['stun:one.example:3478'] };
	const RELAY = { username: 'u', credential: 'c' };
	let turn;
	let asked;
	let turnStatus;

	before(async () => {
		turn = http.createServer(async (request, response) => {
			const parts = [];
			for await (const part of request) parts.push(part);
			asked.push({ url: request.url, key: request.headers.authorization, body: JSON.parse(Buffer.concat(parts)) });
			response.writeHead(turnStatus);
			const urls = ['turn:relay.example:3478?transport=udp', 'turn:relay.example:53?transport=udp'];
			response.end(JSON.stringify({ iceServers: [{ urls: ['stun:relay.example'] }, { urls, ...RELAY }] }));
		});
		await new Promise((resolve) => turn.listen(0, '127.0.0.1', resolve));
	});
	after(() => {
		turn.closeAllConnections();
		turn.close();
	});
	beforeEach(() => {
		asked = [];
		turnStatus = 201;
	});

	const source = (env) => createIceSource({ env, now, turnApi: `http://127.0.0.1:${turn.address().port}/keys` });
	const withTurn = { ICE_SERVERS: JSON.stringify([STUN]), TURN_KEY_ID: 'id', TURN_KEY_API_TOKEN: 'key' };
	const relayEntry = { urls: ['turn:relay.example:3478?transport=udp'], ...RELAY };

	test('are public STUN servers unless the environment names others', async () => {
		assert.match((await source({})())[0].urls[0], /^stun:/);
		assert.deepEqual(await source({ ICE_SERVERS: '[]' })(), []);
		assert.match((await source({ ICE_SERVERS: '{oops' })())[0].urls[0], /^stun:/);
		assert.match(logged()[0], /ICE_SERVERS/);
	});

	test('gain a relay when a TURN key is set, for longer than a host takes to renew', async () => {
		const servers = source(withTurn);
		assert.deepEqual(await servers(), [STUN, relayEntry]);
		assert.deepEqual(asked, [
			{ url: '/keys/id/credentials/generate-ice-servers', key: 'Bearer key', body: { ttl: 12 * HOUR } },
		]);
		await servers();
		assert.equal(asked.length, 1, 'joins close together share credentials');
		pass(HOUR);
		await servers();
		assert.equal(asked.length, 2, 'a renewal gets fresh ones');
	});

	test('fall back to STUN while the relay service is failing', async () => {
		turnStatus = 500;
		const servers = source(withTurn);
		assert.deepEqual(await servers(), [STUN]);
		assert.match(logged()[0], /500/);
		turnStatus = 201;
		assert.deepEqual(await servers(), [STUN, relayEntry]);
	});

	test('come with open, its renewal and join', async () => {
		const service = newService(createMemoryMailbox({ now }), { iceServers: async () => [STUN] });
		const { code, token, iceServers } = await ask(service, { op: 'open' });
		const renewed = await ask(service, { op: 'open', token });
		const joined = await ask(service, { op: 'join', code, build: 'b' });
		assert.deepEqual([iceServers, renewed.iceServers, joined.iceServers], [[STUN], [STUN], [STUN]]);
	});
});
