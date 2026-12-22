// Players in the browser co-op check: each is a page running the game's smoke
// scene (tests/web/page_smoke.gd), worked and watched from here.
import { setTimeout as sleep } from 'node:timers/promises';

const SCENE = 'res://tests/web/page_smoke.tscn';
const START_MS = 90_000;
const POLL_MS = 50;
const EVENT = 'SMOKE ';
// Of the 60 ticks in a second. A page left to the browser gets about one.
const FEWEST_TICKS = 50;
// How far two counts of the same frames, read a moment apart, may differ.
const FRAME_SLACK = 5;

// A browser slows the frames of a page that nothing changes on, unless it is
// the one in focus. These pages draw nothing, so something has to change. This
// also counts the frames the browser really gives, in window.browserFrames: it
// keeps hold of the browser's own function, which the game's page wraps.
const KEEP_CHANGING = `const nextFrame = requestAnimationFrame.bind(window);
window.browserFrames = 0;
addEventListener('DOMContentLoaded', () => {
	const dot = document.createElement('div');
	dot.style.cssText = 'position:fixed;left:0;top:0;width:1px;height:1px';
	document.body.append(dot);
	const change = () => {
		dot.style.background = ++window.browserFrames % 2 ? '#000' : '#111';
		nextFrame(change);
	};
	nextFrame(change);
});`;

// What these pages log without anything being wrong.
const EXPECTED = [
	/Screen-space ambient occlusion \(SSAO\) can only be enabled/,
	/at: environment_set_ssao/,
	/A user gesture is required to request Pointer Lock/,
	/AudioContext was not allowed to start/,
];

// The engine's own complaint when the last movement of someone who left, passed
// on by the host, arrives together with the news that they are gone. It drops
// it, which is right. At any other time it is a fault.
const AFTER_A_LEAVE = [
	/Parameter "pinfo" is null/,
	/at: get_cached_object \(modules\/multiplayer\/scene_cache_interface/,
	/Invalid packet received\. Requested node was not found/,
	/at: process_rpc \(modules\/multiplayer\/scene_rpc_interface/,
];
const LEAVE_MS = 1000;

/**
 * Opens the game as a player called `name`. `open` is one of the browser's two
 * ways to open a page, `args` go to the smoke scene, and `early` is script to
 * run in the page first.
 */
export async function openPlayer(open, site, name, { args = [], early = '' } = {}) {
	const list = JSON.stringify([SCENE, '--', `--label=${name}`, ...linkArgs(), ...args]);
	const tab = await open(`${site.url}?args=${encodeURIComponent(list)}`, KEEP_CHANGING + early);

	/** Does something as the player (see page_smoke.gd) and returns the state after it. */
	async function act(command, value = '') {
		return JSON.parse(await tab.evaluate((...words) => (window.smoke(...words), window.smokeState), command, value));
	}
	const look = () => act('look');

	async function count() {
		const read = () => (window.smoke('look', ''), [window.smokeState, window.browserFrames]);
		const [state, given] = await tab.evaluate(read);
		return { ...JSON.parse(state), given };
	}

	/** Waits until `holds(state)`, and returns that state. */
	async function until(what, holds, ms) {
		const deadline = Date.now() + ms;
		for (;;) {
			const state = await look();
			if (holds(state)) return state;
			if (Date.now() > deadline) {
				throw new Error(`${name}: ${what}: not within ${ms} ms; ${JSON.stringify(state)}\n${lastLines(tab.log)}`);
			}
			await sleep(POLL_MS);
		}
	}

	/** What happened in this player's session, oldest first, `at` in ms since 1970. */
	function events() {
		const lines = tab.log.filter(({ text }) => text.startsWith(EVENT));
		return lines.map(({ at, text }) => ({ at, ...JSON.parse(text.slice(EVENT.length)) }));
	}

	await tab.waitFor('window.smoke !== undefined', START_MS);
	return {
		name,
		tab,
		act,
		look,
		until,
		events,

		async waitForEvent(event, since, ms) {
			const find = () => events().find((one) => one.event.startsWith(event) && one.at >= since);
			const deadline = Date.now() + ms;
			while (!find() && Date.now() < deadline) await sleep(POLL_MS);
			if (!find()) throw new Error(`${name}: no ${event} within ${ms} ms\n${lastLines(tab.log)}`);
			return find();
		},

		/** Opens a room from the menu and returns its code. */
		async host() {
			await act('press', 'Host');
			return (await until('a room', ({ room }) => room === 'OPEN', 20_000)).code;
		},

		/** Types a code into the menu and presses the button. */
		async knock(code) {
			await act('type_code', code);
			await act('press', 'Join');
		},

		async join(code, ms = 20_000) {
			await this.knock(code);
			return until(`in room ${code}`, ({ room }) => room === 'JOINED', ms);
		},

		/**
		 * What the game ran per second over `ms`: frames, physics ticks, and the
		 * frames the browser gave the page.
		 */
		async pace(ms) {
			const before = await count();
			await sleep(ms);
			const after = await count();
			const seconds = (after.now - before.now) / 1000;
			const per = (what) => (after[what] - before[what]) / seconds;
			return { frames: per('frames'), ticks: per('ticks'), given: per('given') };
		},

		/**
		 * Waits until the game keeps up its normal pace, from which pages starting
		 * up nearby can hold it back. On show it has to run exactly once in every
		 * frame of the browser's: more would be a second game loop.
		 */
		async settle(ms = 40_000) {
			const deadline = Date.now() + ms;
			for (;;) {
				const { frames, ticks, given } = await this.pace(1000);
				const isShown = await tab.evaluate(() => !document.hidden);
				const extra = isShown ? frames - given : 0;
				const seen = `${name}: ${frames.toFixed(0)} frames/s of ${given.toFixed(0)}, ${ticks.toFixed(0)} ticks/s`;
				if (extra > FRAME_SLACK) throw new Error(`more than one game loop: ${seen}`);
				if (extra > -FRAME_SLACK && ticks > FEWEST_TICKS) return;
				if (Date.now() > deadline) throw new Error(`${seen} after ${ms} ms`);
			}
		},

		/** Everything in the console that should not be there. */
		complaints() {
			const leaves = events().filter(({ event }) => event.startsWith('left:'));
			const isKnown = ({ at, text }) =>
				EXPECTED.some((known) => known.test(text)) ||
				(AFTER_A_LEAVE.some((known) => known.test(text)) &&
					leaves.some((left) => at >= left.at && at - left.at < LEAVE_MS));
			const isTrouble = (line) =>
				['error', 'warning', 'exception', 'assert'].includes(line.level) && !isKnown(line);
			return tab.log.filter(isTrouble).map(({ text }) => `${name}: ${text}`);
		},
	};
}

/** The stand-in for a poor connection that LAG, JITTER (ms) and LOSS (%) ask for. */
function linkArgs() {
	return ['LAG', 'JITTER', 'LOSS'].map((option) => `--${option.toLowerCase()}=${process.env[option] || 0}`);
}

function lastLines(log) {
	return log.slice(-12).map(({ level, text }) => `    ${level}: ${text.slice(0, 300)}`).join('\n');
}
