// Drives Chromium over its DevTools protocol. Playwright's own pages always
// count as visible; here a tab behind another one is truly hidden, as it is
// for a player who switches tabs.
//
// Uses the browser named by CHROMIUM, or else Playwright's. Pages can only link
// to each other where there is a network interface besides loopback.
import { execFileSync, spawn } from 'node:child_process';
import { rmSync } from 'node:fs';
import { mkdtemp, rm } from 'node:fs/promises';
import { createRequire } from 'node:module';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { setTimeout as sleep } from 'node:timers/promises';

const START_TIMEOUT_MS = 30_000;
const CALL_TIMEOUT_MS = 30_000;
const BLANK = 'about:blank';
const FLAGS = [
	'--headless=new',
	'--remote-debugging-port=0',
	'--no-sandbox',
	'--no-first-run',
	'--no-default-browser-check',
	'--disable-background-networking',
	'--disable-component-update',
	'--disable-dev-shm-usage',
	'--use-gl=angle',
	'--use-angle=swiftshader',
	'--enable-unsafe-swiftshader',
	'--ignore-gpu-blocklist',
	'--window-size=960,540',
];

/**
 * Resolves to { openTab(url, early), openApart(url, early), close() }. A tab
 * opened apart shares neither window, process nor storage with the others, like
 * another player's browser. `early` is script to run in the page before its own.
 * Always close the browser, or it stays running.
 */
export async function launchBrowser(extraFlags = []) {
	const profile = await mkdtemp(path.join(tmpdir(), 'ashbound_browser_'));
	const browser = spawn(findChromium(), [...FLAGS, `--user-data-dir=${profile}`, ...extraFlags, BLANK], {
		detached: true, // its own process group, so its helpers can be stopped with it
		stdio: ['ignore', 'ignore', 'pipe'],
	});
	const exited = new Promise((resolve) => browser.once('exit', resolve));
	const stop = () => {
		try {
			process.kill(-browser.pid, 'SIGKILL');
		} catch {
			// Gone already.
		}
	};
	const quit = () => process.exit(1);
	const stopAtExit = () => {
		stop();
		rmSync(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 100 });
	};
	process.once('exit', stopAtExit);
	process.once('SIGTERM', quit); // skips the exit event unless it is handled

	async function close() {
		stop();
		await exited;
		process.off('exit', stopAtExit);
		process.off('SIGTERM', quit);
		await rm(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
	}

	try {
		const devtools = await connect(await devtoolsAddress(browser));
		return {
			openTab: (url, early) => openTab(devtools, url, early),
			async openApart(url, early) {
				const { browserContextId } = await devtools.send('Target.createBrowserContext');
				return openTab(devtools, url, early, browserContextId);
			},
			close,
		};
	} catch (error) {
		await close();
		throw error;
	}
}

function findChromium() {
	if (process.env.CHROMIUM) return process.env.CHROMIUM;
	const globalModules = execFileSync('npm', ['root', '-g']).toString().trim();
	const require = createRequire(path.join(globalModules, 'index.js'));
	return require('playwright').chromium.executablePath();
}

function devtoolsAddress(browser) {
	return new Promise((resolve, reject) => {
		let log = '';
		const timer = setTimeout(() => reject(new Error(`the browser did not start: ${log}`)), START_TIMEOUT_MS);
		browser.once('error', reject);
		browser.stderr.on('data', (data) => {
			log = (log + data).slice(-4000);
			const address = log.match(/listening on (ws:\/\/\S+)/);
			if (!address) return;
			clearTimeout(timer);
			resolve(address[1]);
		});
	});
}

/** Resolves to { send(method, params, session), onEvent(session, callback) }. */
async function connect(address) {
	const socket = new WebSocket(address);
	await new Promise((resolve, reject) => {
		socket.onopen = resolve;
		socket.onerror = () => reject(new Error('no DevTools connection'));
	});
	const replies = new Map();
	const listeners = new Map();
	let lastId = 0;
	socket.onmessage = ({ data }) => {
		const message = JSON.parse(data);
		if (!message.id) return listeners.get(message.sessionId)?.(message);
		const { resolve, reject, timer } = replies.get(message.id) ?? {};
		if (!replies.delete(message.id)) return; // given up on
		clearTimeout(timer);
		if (message.error) reject(new Error(message.error.message));
		else resolve(message.result);
	};
	let isGone = false;
	socket.onclose = () => {
		isGone = true;
		for (const { reject, timer } of replies.values()) {
			clearTimeout(timer);
			reject(new Error('the browser is gone'));
		}
		replies.clear();
	};
	return {
		send(method, params = {}, sessionId = undefined) {
			return new Promise((resolve, reject) => {
				if (isGone) return reject(new Error('the browser is gone'));
				const id = ++lastId;
				const giveUp = () => {
					replies.delete(id);
					reject(new Error(`no answer to ${method} ${params.expression ?? ''}`));
				};
				replies.set(id, { resolve, reject, timer: setTimeout(giveUp, CALL_TIMEOUT_MS) });
				socket.send(JSON.stringify({ id, method, params, sessionId }));
			});
		},
		onEvent: (session, callback) => listeners.set(session, callback),
	};
}

/**
 * tab.log collects { at, level, text } of the page's console and uncaught
 * errors, `at` in ms since 1970.
 * tab.show() brings it to the front, which hides the tab that was there.
 */
async function openTab({ send, onEvent }, url, early = '', browserContextId = undefined) {
	const { targetId } = await send('Target.createTarget', { url: BLANK, browserContextId });
	const { sessionId } = await send('Target.attachToTarget', { targetId, flatten: true });
	const log = [];
	onEvent(sessionId, ({ method, params }) => {
		const at = params.timestamp;
		if (method === 'Runtime.consoleAPICalled') {
			log.push({ at, level: params.type, text: params.args.map((arg) => arg.value ?? arg.description ?? '').join(' ') });
		} else if (method === 'Runtime.exceptionThrown') {
			const { exception, text } = params.exceptionDetails;
			log.push({ at, level: 'exception', text: exception?.description ?? text });
		}
	});
	const call = (method, params) => send(method, params, sessionId);

	async function evaluate(code, ...args) {
		const expression = typeof code === 'function' ? `(${code})(...${JSON.stringify(args)})` : code;
		const reply = await call('Runtime.evaluate', { expression, returnByValue: true, awaitPromise: true });
		if (reply.exceptionDetails) throw new Error(reply.exceptionDetails.exception?.description ?? 'page error');
		return reply.result.value;
	}

	const tab = {
		log,
		call,
		evaluate,
		show: () => send('Target.activateTarget', { targetId }),
		close: () => send('Target.closeTarget', { targetId }),
		async waitFor(code, timeoutMs = 10_000) {
			const deadline = Date.now() + timeoutMs;
			while (Date.now() < deadline) {
				if (await evaluate(code).catch(() => false)) return;
				await sleep(50);
			}
			throw new Error(`waited ${timeoutMs} ms for ${code}`);
		},
	};
	await call('Page.enable');
	await call('Runtime.enable');
	if (early) await call('Page.addScriptToEvaluateOnNewDocument', { source: early });
	if (url !== BLANK) {
		await call('Page.navigate', { url });
		await tab.waitFor(`location.href !== '${BLANK}' && document.readyState === 'complete'`, START_TIMEOUT_MS);
	}
	return tab;
}
