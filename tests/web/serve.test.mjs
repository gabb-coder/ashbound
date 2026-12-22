// The local server for browser builds, tools/web/serve.mjs.
//   node --test tests/web/serve.test.mjs
import assert from 'node:assert/strict';
import { mkdtemp, mkdir, rm, writeFile } from 'node:fs/promises';
import http from 'node:http';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { after, afterEach, before, describe, mock, test } from 'node:test';
import { serve } from '../../tools/web/serve.mjs';

const PAGE = '<script>const GODOT_CONFIG = {"args":[],"executable":"index"};</script>';
let folder;
let build;

before(async () => {
	folder = await mkdtemp(path.join(tmpdir(), 'ashbound_serve_'));
	build = path.join(folder, 'web');
	await mkdir(build);
	await writeFile(path.join(folder, 'secret.txt'), 'outside the build');
	await writeFile(path.join(build, 'index.html'), PAGE);
	await writeFile(path.join(build, 'index.wasm'), 'wasm');
});
after(() => rm(folder, { recursive: true, force: true }));

/** Runs `use` against a server that is always closed again. */
async function withServer(options, use) {
	const site = await serve(build, options);
	try {
		await use(site.url);
	} finally {
		await site.close();
	}
}

function post(url, body, origin = new URL(url).origin) {
	return fetch(`${url}api/signal`, { method: 'POST', headers: { origin }, body: JSON.stringify(body) });
}

describe('files', () => {
	test('of the build are served, and nothing outside it', () =>
		withServer({}, async (url) => {
			assert.equal(await (await fetch(url)).text(), PAGE);
			assert.equal((await fetch(`${url}index.wasm`)).headers.get('content-type'), 'application/wasm');
			for (const missing of ['nothing.js', '..%2fsecret.txt', '%2e%2e/secret.txt', '..%2f']) {
				assert.equal((await fetch(url + missing)).status, 404, missing);
			}
		}));

	test('start the engine with the arguments in the address', () =>
		withServer({}, async (url) => {
			const args = ['res://a.tscn', '--', '--join=ABC234', '</script>$&'];
			const page = await (await fetch(`${url}?room=ABC234&args=${encodeURIComponent(JSON.stringify(args))}`)).text();
			assert.ok(!page.includes('</script>$&'));
			const config = JSON.parse(page.match(/= (\{.*\});/)[1]);
			assert.deepEqual(config, { args, executable: 'index' });
		}));
});

describe('rooms', () => {
	afterEach(() => mock.restoreAll());

	test('work without any setting, and contact no outside server', () =>
		withServer({ env: {} }, async (url) => {
			const { code, token, iceServers } = await (await post(url, { op: 'open' })).json();
			assert.deepEqual(iceServers, []);
			assert.equal((await post(url, { op: 'join', code, build: 'b' })).status, 202);
			const { messages } = await (await post(url, { op: 'pull', token })).json();
			assert.equal(messages[0].kind, 'hello');
			assert.equal((await post(url, { op: 'open' }, 'https://evil.example')).status, 403);
			assert.equal((await fetch(`${url}api/signal`)).status, 405);
		}));

	test('can be made to fail by a test', () => {
		const intercept = async (body) => (body.includes('"join"') ? Response.json({}, { status: 503 }) : undefined);
		return withServer({ env: {}, intercept }, async (url) => {
			assert.equal((await post(url, { op: 'open' })).status, 201);
			assert.equal((await post(url, { op: 'join' })).status, 503);
		});
	});

	test('can have an answer lost on its way by a test', () => {
		const lost = [];
		const intercept = async (body, answer) => {
			if (!body.includes('"open"')) return undefined;
			lost.push(await (await answer()).json());
			return Response.json({}, { status: 502 });
		};
		return withServer({ env: {}, intercept }, async (url) => {
			assert.equal((await post(url, { op: 'open' })).status, 502);
			assert.equal((await post(url, { op: 'pull', token: lost[0].token })).status, 200);
		});
	});

	test('can be forwarded to a deployment, as if from its own page', async () => {
		const seen = [];
		const deployment = http.createServer(async (request, response) => {
			const parts = [];
			for await (const part of request) parts.push(part);
			const { origin, host, cookie } = request.headers;
			seen.push({ url: request.url, origin, host, cookie, pass: request.headers['x-pass'], body: Buffer.concat(parts).toString() });
			response.writeHead(202, { 'content-type': 'application/json' });
			response.end('{"guest":"g"}');
		});
		await new Promise((resolve) => deployment.listen(0, '127.0.0.1', resolve));
		const host = `127.0.0.1:${deployment.address().port}`;
		const env = { SIGNAL_COOKIE: 'login=1', SIGNAL_HEADERS: '{"x-pass":"p"}' };
		try {
			await withServer({ signal: `http://${host}/some/page`, env }, async (url) => {
				const reply = await post(url, { op: 'join' });
				assert.deepEqual([reply.status, await reply.json()], [202, { guest: 'g' }]);
				assert.equal((await post(url, { op: 'join' }, 'https://evil.example')).status, 403);
				assert.equal((await fetch(`${url}api/signal`, { method: 'POST', body: '{}' })).status, 403);
			});
		} finally {
			deployment.closeAllConnections();
			deployment.close();
		}
		assert.deepEqual(seen, [
			{ url: '/api/signal', origin: `http://${host}`, host, cookie: 'login=1', pass: 'p', body: '{"op":"join"}' },
		]);
	});

	test('answer 502 when that deployment cannot be reached', () => {
		mock.method(console, 'error', () => {});
		return withServer({ signal: 'http://127.0.0.1:9', env: {} }, async (url) => {
			assert.equal((await post(url, { op: 'open' })).status, 502);
		});
	});
});
