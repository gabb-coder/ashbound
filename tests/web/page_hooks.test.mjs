// tools/web/page_hooks.js in a real browser, with tabs that are truly hidden.
//   node --test tests/web/page_hooks.test.mjs
import assert from 'node:assert/strict';
import { mkdtemp, copyFile, rm, writeFile } from 'node:fs/promises';
import http from 'node:http';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { after, before, beforeEach, describe, test } from 'node:test';
import { setTimeout as sleep } from 'node:timers/promises';
import { launchBrowser } from './lib/hidden_browser.mjs';
import { serve } from '../../tools/web/serve.mjs';

const HOOKS = new URL('../../tools/web/page_hooks.js', import.meta.url);
// A game loop like the engine's: each frame asks for the next. `busy` is how
// long a frame takes, in ms.
const PAGE = `<!DOCTYPE html><script src="page_hooks.js"></script><script>
	window.frames_run = 0;
	window.busy = 0;
	const loop = () => {
		frames_run++;
		for (const end = performance.now() + busy; performance.now() < end;);
		requestAnimationFrame(loop);
	};
	requestAnimationFrame(loop);
	const other = () => requestAnimationFrame(other); // a page may have more than one
	requestAnimationFrame(other);
</script>`;

let folder;
let site;
let browser;
let cover;
let tab;

before(async () => {
	folder = await mkdtemp(path.join(tmpdir(), 'ashbound_page_'));
	await copyFile(HOOKS, path.join(folder, 'page_hooks.js'));
	await writeFile(path.join(folder, 'index.html'), PAGE);
	site = await serve(folder);
	browser = await launchBrowser();
	cover = await browser.openTab('about:blank');
});

after(async () => {
	await browser?.close();
	await site?.close();
	await rm(folder, { recursive: true, force: true });
});

beforeEach(async () => {
	await tab?.close();
	tab = await browser.openTab(site.url);
	await setHidden(false);
});

async function setHidden(isHidden) {
	await (isHidden ? cover : tab).show();
	await tab.waitFor(`document.hidden === ${isHidden}`);
	await sleep(200);
}

/** Loop frames per second over `ms`. */
async function frameRate(ms = 1500) {
	const read = () => tab.evaluate(() => [frames_run, performance.now()]);
	const [frames, start] = await read();
	await sleep(ms);
	const [framesNow, end] = await read();
	return ((framesNow - frames) * 1000) / (end - start);
}

function assertNear60(rate, when) {
	assert.ok(rate > 50 && rate < 66, `${rate.toFixed(1)} frames/s ${when}`);
}

describe('frames', () => {
	test('a hidden page stops unless it is told to keep running', async () => {
		assertNear60(await frameRate(), 'while visible');
		await setHidden(true);
		assert.equal(await frameRate(), 0);
		await tab.evaluate(() => ashboundPage.keepRunning(true));
		assertNear60(await frameRate(), 'while hidden and kept running');
		await tab.evaluate(() => ashboundPage.keepRunning(false));
		await sleep(100);
		assert.equal(await frameRate(), 0);
		await setHidden(false);
		assertNear60(await frameRate(), 'after coming back');
	});

	test('hiding and showing the page again and again never doubles the game loop', async () => {
		await tab.evaluate(() => ashboundPage.keepRunning(true));
		for (let round = 1; round <= 4; round++) {
			await setHidden(true);
			assertNear60(await frameRate(700), `while hidden, round ${round}`);
			await setHidden(false);
			assertNear60(await frameRate(700), `while visible, round ${round}`);
		}
	});

	test('slow frames in a hidden page do not hold up its requests', async () => {
		await tab.evaluate(() => {
			busy = 40;
			ashboundPage.keepRunning(true);
		});
		await setHidden(true);
		await sleep(3000); // long enough for a backlog of ticks to build up
		const slowest = await tab.evaluate(async () => {
			const times = [];
			for (let i = 0; i < 10; i++) {
				const start = performance.now();
				await (await fetch('page_hooks.js')).text();
				times.push(performance.now() - start);
			}
			return Math.max(...times);
		});
		assert.ok(slowest < 400, `the slowest request took ${slowest.toFixed(0)} ms`);
		const rate = await frameRate();
		assert.ok(rate > 15 && rate < 26, `${rate.toFixed(1)} frames/s with 40 ms frames`);
	});

	test('callbacks keep the browser\'s rules', async () => {
		const seen = await tab.evaluate(async () => {
			const order = [];
			let second;
			requestAnimationFrame((time) => {
				order.push(typeof time);
				cancelAnimationFrame(second);
				requestAnimationFrame(() => order.push('next frame'));
				order.push('first done');
			});
			second = requestAnimationFrame(() => order.push('cancelled'));
			requestAnimationFrame(() => order.push('third'));
			await new Promise((resolve) => setTimeout(resolve, 200));
			return order;
		});
		assert.deepEqual(seen, ['number', 'first done', 'third', 'next frame']);
	});

	test('a callback that throws is reported and does not stop the others', async () => {
		await tab.evaluate(() => {
			requestAnimationFrame(() => {
				throw new Error('thrown on purpose');
			});
		});
		await sleep(200);
		assertNear60(await frameRate(700), 'after the error');
		assert.ok(tab.log.some(({ level, text }) => level === 'exception' && text.includes('on purpose')));
	});
});

describe('links', () => {
	test('packets that may be lost never hold back the ones after them', async () => {
		const channels = await tab.evaluate(() => {
			const link = new RTCPeerConnection();
			const late = link.createDataChannel('unreliable', { ordered: false, maxPacketLifetime: 100 });
			const inOrder = link.createDataChannel('unreliable ordered', { ordered: true, maxPacketLifetime: 100 });
			const all = link.createDataChannel('reliable', { ordered: true });
			const plain = link.createDataChannel('plain');
			return [late, inOrder, all, plain].map((c) => [c.label, c.ordered, c.maxPacketLifeTime]);
		});
		assert.deepEqual(channels, [
			['unreliable', false, 100],
			['unreliable ordered', false, 100],
			['reliable', true, null],
			['plain', true, null],
		]);
	});

	test('leaving the page closes every link', async () => {
		const states = await tab.evaluate(() => {
			const links = [new RTCPeerConnection(), new RTCPeerConnection()];
			for (const link of links) link.createDataChannel('game');
			const read = () => links.map((link) => link.signalingState);
			const before = read();
			window.dispatchEvent(new Event('pagehide'));
			return [before, read()];
		});
		assert.deepEqual(states, [['stable', 'stable'], ['closed', 'closed']]);
	});

	/** Links `tab` with `friend`: each gets a `link`, a `channel` and the sizes `got`. */
	async function linkWith(friend) {
		// Prepares a link and returns its description, with the first address found.
		const describeLink = async (remote) => {
			window.link = new RTCPeerConnection();
			window.channel = link.createDataChannel('game', { negotiated: true, id: 1 });
			window.isClosed = false;
			window.got = [];
			channel.onclose = () => (window.isClosed = true);
			channel.onmessage = ({ data }) => got.push(data.length ?? data.byteLength ?? data.size);
			const hasAddress = new Promise((resolve) => (link.onicecandidate = resolve));
			if (remote) await link.setRemoteDescription(remote);
			await link.setLocalDescription();
			await hasAddress;
			return link.localDescription.toJSON();
		};
		const offer = await tab.evaluate(describeLink);
		const answer = await friend.evaluate(describeLink, offer);
		await tab.evaluate((remote) => link.setRemoteDescription(remote), answer);
		await tab.waitFor(`channel.readyState === 'open'`);
		await friend.waitFor(`channel.readyState === 'open'`);
	}

	test('a message the engine has no room for never reaches it, and ends the link', async () => {
		const MOST = 65531;
		const friend = await browser.openApart(site.url);
		try {
			await linkWith(friend);
			await friend.evaluate((size) => {
				channel.send(new Uint8Array(size));
				channel.send('x'.repeat(size));
			}, MOST);
			await tab.waitFor('got.length === 2');
			assert.deepEqual(await tab.evaluate(() => [got, link.signalingState]), [[MOST, MOST], 'stable']);

			for (const tooLong of [
				'new Uint8Array(65532)', '"x".repeat(65532)', '"\u00e9".repeat(32766)', 'new Uint8Array(200000)',
			]) {
				await linkWith(friend);
				tab.log.length = 0;
				await friend.call('Runtime.evaluate', { expression: `channel.send(${tooLong}); channel.send('after')` });
				await friend.waitFor('isClosed');
				assert.deepEqual(await tab.evaluate(() => [got, link.signalingState]), [[], 'closed'], tooLong);
				assert.equal(tab.log.filter(({ text }) => text.includes('was cut off')).length, 1, tooLong);
			}
		} finally {
			await friend.close();
		}
	});

	test('the others notice at once when a tab is closed', async () => {
		const friend = await browser.openApart(site.url);
		await linkWith(friend);
		const start = performance.now();
		await friend.close();
		await tab.waitFor('window.isClosed');
		const seconds = (performance.now() - start) / 1000;
		assert.ok(seconds < 2, `noticed after ${seconds.toFixed(1)} s`);
	});
});

describe('leaving', () => {
	let inbox;
	let received;

	before(async () => {
		received = [];
		inbox = http.createServer(async (request, response) => {
			const parts = [];
			for await (const part of request) parts.push(part);
			received.push({ method: request.method, body: Buffer.concat(parts).toString(), origin: request.headers.origin });
			response.end();
		});
		await new Promise((resolve) => inbox.listen(0, '127.0.0.1', resolve));
	});

	after(() => {
		inbox.closeAllConnections();
		inbox.close();
	});

	beforeEach(() => {
		received.length = 0;
	});

	const address = () => `http://127.0.0.1:${inbox.address().port}/`;

	test('the last message set is sent when the tab closes', async () => {
		await tab.evaluate((url) => {
			ashboundPage.sendOnLeave(url, 'old');
			ashboundPage.sendOnLeave(url, '{"kind":"bye"}');
		}, address());
		await tab.close();
		tab = null;
		await sleep(500);
		assert.deepEqual(received, [{ method: 'POST', body: '{"kind":"bye"}', origin: site.url.slice(0, -1) }]);
	});

	test('a message taken back is not sent', async () => {
		await tab.evaluate((url) => {
			ashboundPage.sendOnLeave(url, 'bye');
			ashboundPage.sendOnLeave(url, '');
		}, address());
		await tab.call('Page.navigate', { url: 'about:blank' });
		await sleep(500);
		assert.deepEqual(received, []);
	});
});

describe('pasting', () => {
	// As the engine does: it listens on its canvas, and cancels every key.
	beforeEach(() => tab.evaluate(() => {
		const canvas = document.body.appendChild(document.createElement('canvas'));
		canvas.tabIndex = 0;
		canvas.focus();
		window.keys = [];
		window.pasted = [];
		canvas.addEventListener('keydown', (event) => {
			keys.push(event.key);
			event.preventDefault();
		});
		document.addEventListener('paste', (event) => pasted.push(event.clipboardData.getData('text')));
	}));

	async function press(key, code, windowsVirtualKeyCode, modifiers = 0) {
		await tab.call('Input.dispatchKeyEvent', { type: 'rawKeyDown', key, code, windowsVirtualKeyCode, modifiers });
		await tab.call('Input.dispatchKeyEvent', { type: 'keyUp', key, code, windowsVirtualKeyCode, modifiers });
		await sleep(100);
	}

	const CTRL = 2;

	test('the game is handed the clipboard on the first press', async () => {
		await tab.call('Runtime.evaluate', {
			expression: "navigator.clipboard.writeText('ABC234')", userGesture: true, awaitPromise: true,
		});
		await press('v', 'KeyV', 86, CTRL);
		assert.deepEqual(await tab.evaluate(() => pasted), ['ABC234']);
		assert.deepEqual(await tab.evaluate(() => keys), []);
	});

	test('every other key goes to the engine as before', async () => {
		await press('v', 'KeyV', 86);
		await press('c', 'KeyC', 67, CTRL);
		assert.deepEqual(await tab.evaluate(() => keys), ['v', 'c']);
		assert.deepEqual(await tab.evaluate(() => pasted), []);
	});
});

test('the game can tell which hooks it has', async () => {
	assert.equal(await tab.evaluate(() => ashboundPage.version), 2);
});
