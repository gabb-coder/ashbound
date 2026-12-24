// Browser co-op, played by the real game in real browser pages that find each
// other by room code. Run it through tests/manual/web_smoke.sh.
//
// Its five parts run two at a time, each with its own browser and room service.
// More at once would not get done sooner on four cores, and every page takes some
// 600 MB of memory.
//   a hidden host   the host in another tab, and then crashed
//   a session       from the first friend to the host leaving
//   getting in      lost messages, seats that free up, refusals, and a hostile
//                   player
//   the story       a friend joins a crew in Chapter 2
//   late addresses  a link that only works by the address found last
//
//   LAG, JITTER (ms), LOSS (%)  a stand-in for a poor connection on every page
//   BUILD    the build to test, if not build/web_smoke
//   SIGNAL   a deployment to use the room service of (see tools/web/serve.mjs)
import assert from 'node:assert/strict';
import { describe } from 'node:test';
import { setTimeout as sleep } from 'node:timers/promises';
import { linkRawPeer } from './lib/raw_peer.mjs';
import { inSteps, setStage, unavailable } from './lib/stage.mjs';

const MONSTERS = 6;
const MAX_PLAYERS = 4;
const HOST_ID = '1';
// RoomSettings.seat_hold_seconds, and a little for the host to read its mail.
const SEAT_HOLD_MS = 21_000;
// RoomSettings.max_hello_age(), and a little.
const STALE_KNOCK_MS = 9000;
const LIMIT = { timeout: 300_000, concurrency: 1 };

const count = (state) => Object.keys(state.players).length;
const apart = (one, other) => Math.hypot(one[0] - other[0], one[1] - other[1]);
const between = (value, low, high, what) => assert.ok(value >= low && value <= high, `${what}: ${value}`);

/** Waits until every one of `players` has `number` players in the world. */
const allSee = (players, number, ms = 5000) =>
	Promise.all(players.map((one) => one.until(`${number} players`, (state) => count(state) === number, ms)));

/** Walks `player` forward for a moment and returns where it ended up. */
async function walk(player, id, ms = 1500) {
	const from = (await player.look()).players[id];
	await player.act('close_menu');
	await player.act('hold', 'move_forward');
	await sleep(ms);
	await player.act('release', 'move_forward');
	await sleep(600); // coming to a stop
	const to = (await player.look()).players[id];
	assert.ok(apart(from, to) > 2, `${player.name} walked from ${from} to ${to}`);
	return to;
}

const seesAt = (player, id, place) =>
	player.until(`player ${id} at ${place}`, ({ players }) => players[id] && apart(players[id], place) < 0.5, 3000);

function assertQuiet(players) {
	assert.deepEqual([...new Set(players.flatMap((player) => player.complaints()))], []);
}

describe('browser co-op', { concurrency: 2 }, () => {
	describe('a hidden host', LIMIT, () => {
		const stage = setStage();
		const step = inSteps();
		let cover, host, anna, ben;
		let code;

		const hide = async (isHidden) => {
			await (isHidden ? cover : host.tab).show();
			await host.tab.waitFor(`document.hidden === ${isHidden}`);
		};

		step('a solo game is paused while its page is hidden', async () => {
			cover = await stage.browser.openTab('about:blank');
			host = await stage.tabbedPlayer('host');
			await host.settle();
			await hide(true);
			await sleep(300);
			assert.equal((await host.pace(1500)).ticks, 0);
			await hide(false);
			await host.settle();
		});

		step('hiding and showing a hosting page again and again does it no harm', async () => {
			code = await host.host();
			anna = await stage.player('anna');
			await anna.join(code);
			await host.settle();
			for (let round = 1; round <= 4; round++) {
				await hide(true);
				await host.settle();
				await hide(false);
				await host.settle();
			}
		});

		step('a minute hidden goes unnoticed by friends, and another can join', async () => {
			await hide(true);
			await sleep(500);
			await anna.act('listen');
			const minute = host.pace(60_000);
			await sleep(15_000);
			ben = await stage.player('ben');
			await ben.join(code);
			await allSee([host, anna, ben], 3);
			const { id } = await anna.look();
			const annaAt = await walk(anna, id);
			await Promise.all([seesAt(host, id, annaAt), seesAt(ben, id, annaAt)]);
			// A page left to the browser gets about one a second.
			between((await minute).ticks, 50, 62, 'ticks/s over the minute');
			const { longest_silence: silence } = await anna.look();
			assert.ok(silence < 1500, `anna heard nothing for ${silence} ms`);
			await hide(false);
			await host.settle();
		});

		step('a host that crashes is missed within seconds', async () => {
			const crashedAt = Date.now();
			host.tab.call('Page.crash').catch(() => {}); // it never answers
			for (const player of [anna, ben]) {
				const ended = await player.waitForEvent('session_ended', crashedAt, 12_000);
				assert.equal(ended.event, 'session_ended:host_disconnected');
				assert.ok(ended.at - crashedAt < 8000, `${player.name} noticed after ${ended.at - crashedAt} ms`);
				assert.deepEqual([(await player.look()).room, count(await player.look())], ['IDLE', 1]);
			}
		});

		step('no page complained', () => assertQuiet(stage.players));
	});

	describe('a session', LIMIT, () => {
		const stage = setStage();
		const step = inSteps();
		let host, anna, ben, cyd, dan;
		let code, stoodAt;

		step('a friend who cancels just before the link opens does not turn up', async () => {
			host = await stage.player('host');
			code = await host.host();
			anna = await stage.player('anna');
			// The host reads the answer once anna is gone, and never her goodbye.
			let isGone = false;
			stage.fault = ({ op, kind, isHost }) =>
				kind === 'bye' || (op === 'pull' && isHost && !isGone && stage.requests.some((one) => one.kind === 'answer'))
					? unavailable()
					: undefined;
			await anna.knock(code);
			await anna.until('linking', ({ room }) => room === 'LINKING', 12_000);
			while (!stage.requests.some(({ kind }) => kind === 'answer')) await sleep(20);
			await anna.act('press', 'Leave');
			isGone = true;
			await sleep(6000); // the host tries again after four seconds at most
			const joined = host.events().filter(({ event }) => event.startsWith('joined:'));
			assert.deepEqual(joined.map(({ event }) => event), [`joined:${HOST_ID}`]);
			assert.equal(count(await host.look()), 1);
			stage.fault = () => undefined;
		});

		step('a friend joins by code and gets the same world', async () => {
			await anna.join(code);
			await allSee([host, anna], 2);
			const { seed } = await host.look();
			assert.ok(seed > 0);
			const isSame = (state) => state.seed === seed && state.monsters === MONSTERS;
			await Promise.all([host, anna].map((one) => one.until('the world', isSame, 5000)));
		});

		step('the friend sees the host walk', async () => {
			stoodAt = await walk(host, HOST_ID);
			await seesAt(anna, HOST_ID, stoodAt);
		});

		step('a third joins later and finds everything as it is', async () => {
			ben = await stage.player('ben');
			await ben.join(code);
			await allSee([host, anna, ben], 3);
			await ben.until('the monsters', ({ monsters }) => monsters === MONSTERS, 5000);
			await seesAt(ben, HOST_ID, stoodAt);
		});

		step("a friend's round hurts a drone for everyone", async () => {
			const { drone_health: full } = await host.look();
			await anna.act('shoot');
			const { drone_health: left } = await host.until('damage', (state) => state.drone_health < full, 5000);
			await Promise.all([anna, ben].map((one) => one.until('damage', (state) => state.drone_health === left, 5000)));
			assert.equal((await host.look()).refused_claims, 0);
		});

		step('a fifth player is told that the room is full', async () => {
			cyd = await stage.player('cyd');
			await cyd.join(code);
			await allSee([host, anna, ben, cyd], MAX_PLAYERS);
			dan = await stage.player('dan');
			await dan.knock(code);
			const { message, online } = await dan.until('a refusal', ({ problem }) => problem === 'FULL', 15_000);
			assert.deepEqual([message, online], ['That room is full.', false]);
			await allSee([host, anna, ben, cyd], MAX_PLAYERS);
		});

		step('a closed tab frees its seat at once, for the one who was refused', async () => {
			const { id } = await cyd.look();
			const closedAt = Date.now();
			await cyd.tab.close();
			const left = await host.waitForEvent(`left:${id}`, closedAt, 5000);
			assert.ok(left.at - closedAt < 1000, `noticed after ${left.at - closedAt} ms`);
			await dan.join(code);
			await allSee([host, anna, ben, dan], MAX_PLAYERS);
		});

		step('the host closing the page ends it for everyone, who play on alone', async () => {
			const closedAt = Date.now();
			await host.tab.close();
			for (const player of [anna, ben, dan]) {
				const ended = await player.waitForEvent('session_ended', closedAt, 5000);
				assert.equal(ended.event, 'session_ended:host_disconnected');
				assert.ok(ended.at - closedAt < 1000, `${player.name} noticed after ${ended.at - closedAt} ms`);
				const state = await player.look();
				assert.deepEqual([state.room, state.online, count(state), state.menu_open], ['IDLE', false, 1, true]);
				assert.match(state.message, /The host left or the connection was lost/);
			}
		});

		step('no page complained', () => assertQuiet(stage.players));
	});

	describe('getting in', LIMIT, () => {
		const stage = setStage();
		const step = inSteps();
		let host, anna, ben, cyd, lost;
		let code;

		/** A knock from someone who is not there any more. */
		const knockAsGhost = async () => {
			const { build } = await host.look();
			await stage.post({ op: 'join', code, build });
		};
		/** Has `player` found by the host, but unable to answer. */
		const getStuck = async (player) => {
			stage.fault = ({ kind }) => (kind === 'answer' ? unavailable() : undefined);
			await player.knock(code);
			await player.until('linking', ({ room }) => room === 'LINKING', 12_000);
		};
		const recover = () => (stage.fault = () => undefined);

		step('one failure of each kind of request does not keep a friend out', async () => {
			const failed = new Set();
			stage.fault = ({ op, kind = op, isHost }) => {
				const what = `${isHost ? 'host' : 'other'} ${kind}`;
				if (failed.has(what)) return undefined;
				failed.add(what);
				return unavailable();
			};
			host = await stage.player('host');
			code = await host.host();
			anna = await stage.player('anna');
			await anna.join(code, 25_000);
			recover();
			for (const what of ['other open', 'other join', 'host pull', 'other pull', 'host offer', 'other answer']) {
				assert.ok(failed.has(what), `no ${what} was sent`);
			}
			await anna.act('press', 'Leave');
			await allSee([host, anna], 1);
		});

		step('an answer that never reaches the host does not either', async () => {
			let isLost = false;
			stage.fault = async ({ op, isHost }, answer) => {
				if (isLost || op !== 'pull' || !isHost) return undefined;
				const reply = await answer();
				const { messages } = await reply.clone().json();
				isLost = messages.some(({ kind }) => kind === 'answer');
				return isLost ? unavailable() : reply;
			};
			const since = Date.now();
			await anna.join(code);
			recover();
			assert.ok(isLost);
			assert.ok(stage.requests.filter(({ kind, at }) => kind === 'answer' && at >= since).length >= 2);
			await anna.act('press', 'Leave');
			await allSee([host, anna], 1);
		});

		step('another version of the game is turned away', async () => {
			lost = await stage.player('lost', { args: ['--build=older'] });
			await lost.knock(code);
			const { message } = await lost.until('a refusal', ({ problem }) => problem === 'OTHER_BUILD', 15_000);
			assert.match(message, /different versions of the game/);
		});

		step('a wrong code is looked for', async () => {
			// In vain, which takes half a minute: the end of it is looked at below.
			await lost.knock(code === 'ZZZZZZ' ? 'YYYYYY' : 'ZZZZZZ');
			await lost.until('looking', ({ room }) => room === 'LOOKING', 2000);
		});

		step('cancelling frees the seat for the next at once', async () => {
			cyd = await stage.player('cyd');
			// Two hold seats until they are given up on, so anna gets the last.
			const heldUntil = Date.now() + SEAT_HOLD_MS;
			await knockAsGhost();
			await knockAsGhost();
			await getStuck(anna);
			await cyd.knock(code);
			await sleep(1500);
			assert.equal((await cyd.look()).room, 'LOOKING');
			await anna.act('press', 'Leave');
			recover();
			await cyd.until('in the room', ({ room }) => room === 'JOINED', heldUntil - Date.now());
			await allSee([host, cyd], 2);
		});

		step('and so does closing the page', async () => {
			ben = await stage.player('ben');
			await sleep(SEAT_HOLD_MS); // nobody holds a seat any more
			const heldUntil = Date.now() + SEAT_HOLD_MS;
			await knockAsGhost();
			await getStuck(anna);
			const closedAt = Date.now();
			await anna.tab.close();
			recover();
			await ben.knock(code);
			await ben.until('in the room', ({ room }) => room === 'JOINED', heldUntil - Date.now());
			assert.ok(stage.requests.some(({ kind, at }) => kind === 'bye' && at >= closedAt));
			await allSee([host, cyd, ben], 3);
		});

		step('seats are not given to those long gone', async () => {
			// The host cannot read its mail for a while, in which a seat frees.
			stage.fault = ({ op, isHost }) => (op === 'pull' && isHost ? unavailable() : undefined);
			await knockAsGhost();
			await knockAsGhost();
			const staleAt = Date.now() + STALE_KNOCK_MS;
			await host.until('trouble', ({ in_trouble: trouble }) => trouble, 15_000);
			assert.match((await host.look()).message, /New players cannot join right now/);
			await sleep(Math.max(0, staleAt - Date.now()));
			await ben.act('press', 'Leave');
			await allSee([host, cyd], 2);
			await ben.knock(code);
			await sleep(1000);
			const since = Date.now();
			recover();
			await ben.until('in the room', ({ room }) => room === 'JOINED', 15_000);
			const offered = stage.requests.filter(({ kind, at }) => kind === 'offer' && at >= since);
			assert.equal(new Set(offered.map(({ to }) => to)).size, 1);
			await host.until('no trouble', ({ in_trouble: trouble }) => !trouble, 1000);
		});

		step('and nobody answered to the wrong code', async () => {
			const { message, room } = await lost.until('no answer', ({ problem }) => problem === 'NO_ANSWER', 40_000);
			assert.equal(room, 'IDLE');
			assert.match(message, /No answer from that room/);
		});

		step('the host can change the code without ending the session', async () => {
			await host.act('press', 'NewCode');
			const changed = await host.until('a new code', (state) => state.room === 'OPEN' && state.code !== code, 10_000);
			await allSee([host, cyd, ben], 3);
			await ben.act('press', 'Leave');
			await allSee([host, cyd], 2);
			code = changed.code;
			await ben.join(code);
			await allSee([host, cyd, ben], 3);
		});

		step('no page complained', () => assertQuiet(stage.players));

		step('a player who sends more than the engine has room for is cut off', async () => {
			const { build } = await host.look();
			const raw = await stage.browser.openApart('about:blank');
			await linkRawPeer(raw, stage.post, code, build);
			await allSee([host, cyd, ben], MAX_PLAYERS);
			host.tab.log.length = 0;
			await raw.evaluate(() => {
				for (let i = 0; i < 20; i++) channels[0].send(new Uint8Array(200_000).fill(0xa5));
			});
			await allSee([host, cyd, ben], 3);
			await seesAt(ben, HOST_ID, await walk(host, HOST_ID));
			const cutOff = host.complaints();
			assert.equal(cutOff.length, 1, cutOff.join('\n'));
			assert.match(cutOff[0], /sent more than the game can take/);
		});
	});

	describe('the story', LIMIT, () => {
		const stage = setStage();
		const step = inSteps();
		const START = [-177.9, -301.7]; // of Cold Acre, in its places.tres
		const story = ({ chapter, step: reached }) => [chapter, reached];
		let host, anna;
		let code;

		step('someone in Cold Acre opens a room', async () => {
			host = await stage.player('host');
			assert.deepEqual(story(await host.look()), ['', '']);
			await host.act('press', 'ColdAcre');
			await host.until('Cold Acre', ({ chapter }) => chapter === 'ch2', 10_000);
			await host.settle();
			await host.act('open_menu');
			code = await host.host();
			assert.deepEqual(story(await host.look()), ['ch2', 'walk_out']);
		});

		step('a friend joins by code from free roam and is in the same chapter and step', async () => {
			anna = await stage.player('anna');
			assert.deepEqual(story(await anna.look()), ['', '']);
			await anna.join(code);
			await anna.until('Cold Acre', ({ chapter }) => chapter === 'ch2', 10_000);
			await allSee([host, anna], 2);
			assert.deepEqual(story(await anna.look()), ['ch2', 'walk_out']);
			assert.deepEqual(story(await host.look()), ['ch2', 'walk_out']);
		});

		step('they stand together at its start, and see each other walk', async () => {
			const { id, players } = await anna.look();
			for (const at of Object.values(players)) assert.ok(apart(at, START) < 12, `at ${at}`);
			await seesAt(host, id, await walk(anna, id));
			await seesAt(anna, HOST_ID, await walk(host, HOST_ID));
		});

		step('the host closing the page leaves the friend in the chapter, alone', async () => {
			const closedAt = Date.now();
			await host.tab.close();
			await anna.waitForEvent('session_ended', closedAt, 5000);
			const state = await anna.until('alone', (now) => count(now) === 1, 10_000);
			assert.deepEqual([...story(state), state.online], ['ch2', 'walk_out', false]);
		});

		step('no page complained', () => assertQuiet(stage.players));
	});

	describe('late addresses', { ...LIMIT, skip: process.env.SIGNAL ? 'the room service is a deployment' : false }, () => {
		// Longer than the game waits before it sends the addresses it has.
		const stage = setStage({ stunDelayMs: 1300 });
		const step = inSteps();

		// As between two homes: the address on one's own network leads nowhere.
		const early = `{
			const add = RTCPeerConnection.prototype.addIceCandidate;
			RTCPeerConnection.prototype.addIceCandidate = function (candidate, ...rest) {
				if (/ typ host/.test(candidate?.candidate)) return Promise.resolve();
				return add.call(this, candidate, ...rest);
			};
		}`;

		step('an address found after the offer went out still makes the link', async () => {
			const host = await stage.player('host', { early });
			const code = await host.host();
			const anna = await stage.player('anna', { early });
			await anna.join(code);
			await allSee([host, anna], 2);
			const addresses = (wanted) =>
				stage.requests.filter(({ kind }) => kind === wanted).flatMap(({ data }) => data.candidates.map(({ name }) => name));
			assert.ok(!addresses('offer').some((name) => name.includes(' typ srflx')));
			assert.ok(addresses('ice').some((name) => name.includes(' typ srflx')));
		});

		step('no page complained', () => assertQuiet(stage.players));
	});
});
