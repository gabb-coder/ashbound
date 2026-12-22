// Serves a browser build on this machine, with the room service next to it.
//
//   node tools/web/serve.mjs build/web [--port=8060] [--signal=https://host]
//
// Rooms live in this process, unless --signal names a deployment to forward
// /api/signal to. For one behind a login, these are added to each request:
//   SIGNAL_COOKIE    a Cookie header
//   SIGNAL_HEADERS   more headers, as a JSON object
// ICE_SERVERS and the TURN keys work as on the server, but by default no
// outside server is contacted: players on one machine need none.
//
// A page opened with ?args=["res://some/scene.tscn","--","--flag"] (URL-encoded)
// starts the engine with those arguments.
import { randomBytes } from 'node:crypto';
import { createReadStream } from 'node:fs';
import { readFile, stat } from 'node:fs/promises';
import http from 'node:http';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { parseArgs } from 'node:util';
import { createIceSource } from '../../server/signal/ice.mjs';
import { createMemoryMailbox } from '../../server/signal/mailbox_memory.mjs';
import { createSignalService, isSameOrigin } from '../../server/signal/service.mjs';

const SIGNAL_PATH = '/api/signal';
const NO_ARGS = '"args":[]';
const TYPES = {
	'.html': 'text/html; charset=utf-8',
	'.js': 'text/javascript; charset=utf-8',
	'.png': 'image/png',
	'.wasm': 'application/wasm',
};

/**
 * Starts serving `folder` on 127.0.0.1 and resolves to { url, close }.
 * port: 0 picks a free one. signal: a deployment to forward rooms to.
 * intercept: async (body text, answer) => Response to answer a room request with
 * instead, or undefined to let it through; tests use it to cause faults. Its
 * answer() resolves to the Response the request would have got.
 */
export async function serve(folder, { port = 0, signal = '', intercept = undefined, env = process.env } = {}) {
	const root = path.resolve(folder);
	const answer = signal ? forwardTo(signal, env) : localService(env);

	async function answerSignal(request, response) {
		if (request.method !== 'POST') return finish(response, 405);
		const body = await readAll(request);
		const reply = (await intercept?.(body.toString(), () => answer(request, body))) ?? (await answer(request, body));
		response.writeHead(reply.status, {
			'content-type': reply.headers.get('content-type') ?? 'text/plain',
			'cache-control': 'no-store',
		});
		response.end(Buffer.from(await reply.arrayBuffer()));
	}

	async function answerFile(url, response) {
		const wanted = url.pathname === '/' ? '/index.html' : decodeURIComponent(url.pathname);
		const file = path.join(root, wanted);
		const isInside = file.startsWith(root + path.sep);
		const isFile = isInside && (await stat(file).then((found) => found.isFile(), () => false));
		if (!isFile) return finish(response, 404);
		response.writeHead(200, {
			'content-type': TYPES[path.extname(file)] ?? 'application/octet-stream',
			'cache-control': 'no-store',
		});
		const args = url.searchParams.get('args');
		if (args && path.extname(file) === '.html') {
			return response.end(withArgs(await readFile(file, 'utf8'), args));
		}
		createReadStream(file).pipe(response);
	}

	const server = http.createServer(async (request, response) => {
		try {
			const url = new URL(request.url, 'http://localhost');
			if (url.pathname === SIGNAL_PATH) await answerSignal(request, response);
			else await answerFile(url, response);
		} catch (error) {
			console.error(`serve: ${error.message}`);
			if (response.headersSent) response.destroy();
			else finish(response, 502);
		}
	});
	await new Promise((resolve, reject) => {
		server.once('error', reject);
		server.listen(port, '127.0.0.1', resolve);
	});
	return {
		url: `http://127.0.0.1:${server.address().port}/`,
		close() {
			server.closeAllConnections();
			return new Promise((resolve) => server.close(resolve));
		},
	};
}

function localService(env) {
	const service = createSignalService({
		secret: randomBytes(32).toString('hex'),
		mailbox: createMemoryMailbox(),
		iceServers: createIceSource({ env: { ...env, ICE_SERVERS: env.ICE_SERVERS ?? '[]' } }),
	});
	return (request, body) => {
		const url = `http://${request.headers.host}${SIGNAL_PATH}`;
		return service(new Request(url, { method: 'POST', headers: plainHeaders(request), body }));
	};
}

/**
 * The deployment sees these requests as coming from its own page, so whether
 * they do has to be checked here: any other site open in the browser could spend
 * the login that is added to them.
 */
function forwardTo(deployment, env) {
	const { origin } = new URL(deployment);
	const extra = JSON.parse(env.SIGNAL_HEADERS || '{}');
	if (env.SIGNAL_COOKIE) extra.cookie = env.SIGNAL_COOKIE;
	const headers = { ...extra, origin, 'content-type': 'application/json' };
	return async (request, body) => {
		if (!isSameOrigin(plainHeaders(request))) return Response.json({ error: 'origin' }, { status: 403 });
		return fetch(origin + SIGNAL_PATH, { method: 'POST', headers, body });
	};
}

function plainHeaders(request) {
	const headers = new Headers({ host: request.headers.host ?? '' });
	for (const name of ['origin', 'content-type']) {
		if (request.headers[name]) headers.set(name, request.headers[name]);
	}
	return headers;
}

function withArgs(page, text) {
	const args = JSON.parse(text);
	if (!Array.isArray(args) || !page.includes(NO_ARGS)) throw new Error('cannot put these arguments in the page');
	// A "<" could end the page's script early.
	const list = JSON.stringify(args.map(String)).replaceAll('<', '\\u003c');
	return page.replace(NO_ARGS, () => `"args":${list}`);
}

async function readAll(request) {
	const parts = [];
	for await (const part of request) parts.push(part);
	return Buffer.concat(parts);
}

function finish(response, status) {
	response.writeHead(status);
	response.end();
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
	const { positionals, values } = parseArgs({
		allowPositionals: true,
		options: { port: { type: 'string', default: '0' }, signal: { type: 'string', default: '' } },
	});
	if (positionals.length !== 1) {
		console.error('usage: node tools/web/serve.mjs <build folder> [--port=N] [--signal=URL]');
		process.exit(2);
	}
	const { url } = await serve(positionals[0], { port: Number(values.port), signal: values.signal });
	console.log(`serving ${url}`);
}
