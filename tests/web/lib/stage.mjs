// Where one part of the browser co-op check plays out: its own room service and
// its own browser, so that parts can run side by side.
import assert from 'node:assert/strict';
import { after, before, test } from 'node:test';
import { serve } from '../../../tools/web/serve.mjs';
import { launchBrowser } from './hidden_browser.mjs';
import { openPlayer } from './players.mjs';
import { startStun } from './stun.mjs';

// This and a STUN server of its own let pages link up on a machine that has no
// network but itself.
const LOOPBACK = '--allow-loopback-in-peer-connection';

/**
 * Sets a stage up around the tests of the suite this is called in. Its pages
 * learn after `stunDelayMs` what address they are seen at.
 */
export function setStage({ stunDelayMs = 0 } = {}) {
	const stage = {
		stun: null,
		site: null,
		browser: null,
		players: [],
		/** Every room request so far: { at, isHost, ...body }. */
		requests: [],
		/**
		 * Answers a room request in place of the service, or not:
		 * async (request, answer) => Response or undefined. The service's own
		 * Response is what answer() resolves to.
		 */
		fault: () => undefined,

		/** A player in a browser of their own. */
		async player(name, options) {
			const { browser, site, players } = stage;
			const player = await openPlayer(browser.openApart, site, name, options);
			players.push(player);
			return player;
		},

		/** A player in a tab of the window that stage.cover is in too. */
		async tabbedPlayer(name, options) {
			const player = await openPlayer(stage.browser.openTab, stage.site, name, options);
			stage.players.push(player);
			return player;
		},

		async post(body) {
			const { url } = stage.site;
			const headers = { origin: new URL(url).origin };
			const reply = await fetch(`${url}api/signal`, { method: 'POST', headers, body: JSON.stringify(body) });
			assert.ok(reply.ok, `the room service answered ${reply.status} to ${body.op}`);
			return reply.json();
		},
	};

	before(async () => {
		stage.stun = await startStun(stunDelayMs);
		stage.site = await serve(process.env.BUILD || 'build/web_smoke', {
			signal: process.env.SIGNAL || '',
			env: { ...process.env, ICE_SERVERS: JSON.stringify(stage.stun.iceServers) },
			intercept: async (text, answer) => {
				const body = JSON.parse(text);
				const request = { at: Date.now(), isHost: body.token !== undefined, ...body };
				stage.requests.push(request);
				return stage.fault(request, answer);
			},
		});
		stage.browser = await launchBrowser([LOOPBACK]);
	});
	after(async () => {
		await stage.browser?.close();
		await stage.site?.close();
		stage.stun?.close();
	});
	return stage;
}

/**
 * Returns step(name, run), which adds a test that needs those before it: once
 * one has failed the rest are skipped, not left to run into their time limits.
 */
export function inSteps() {
	let failed = '';
	return (name, run) =>
		test(name, async (context) => {
			if (failed) return context.skip(`after "${failed}"`);
			try {
				await run(context);
			} catch (error) {
				failed = name;
				throw error;
			}
		});
}

export function unavailable() {
	return Response.json({ error: 'unavailable' }, { status: 503 });
}
