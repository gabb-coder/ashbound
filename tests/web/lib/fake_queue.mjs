// A stand-in for the Vercel Queues HTTP API (poll mode), as its reference
// describes it: https://vercel.com/docs/queues/api
import { randomUUID } from 'node:crypto';
import http from 'node:http';

export const QUEUE_TOKEN = 'project-token';
const PATH = /^\/api\/v3\/topic\/([\w-]{1,256})(?:\/consumer\/([\w-]+)(?:\/lease\/(.+))?)?$/;

/**
 * `now` is shared with the code under test. Set `failWith` to a status to
 * refuse everything, `isReversed` to hand messages out newest first, and
 * `ignoresAcks` to leave acks without an answer.
 */
export async function startFakeQueue({ now }) {
	const topics = new Map();
	const queue = { failWith: 0, isReversed: false, ignoresAcks: false, calls: [] };

	function publish(topic, headers, body, response) {
		const keep = Number(headers['vqs-retention-seconds'] ?? 86400);
		if (keep < 60 || keep > 604800) return reply(response, 400);
		const message = { id: `msg_${randomUUID()}`, body, sentAt: now(), expiresAt: now() + keep * 1000, hiddenUntil: 0 };
		topics.set(topic, [...(topics.get(topic) ?? []), message]);
		reply(response, 201, JSON.stringify({ messageId: message.id }));
	}

	function receive(topic, headers, response) {
		if (headers.accept !== 'application/x-ndjson') return reply(response, 400);
		const due = (topics.get(topic) ?? []).filter((m) => !m.isDone && m.hiddenUntil <= now() && m.expiresAt > now());
		if (queue.isReversed) due.reverse();
		const taken = due.slice(0, Number(headers['vqs-max-messages'] ?? 1));
		if (!taken.length) return reply(response, 204);
		const lines = taken.map((message) => {
			message.hiddenUntil = now() + Number(headers['vqs-visibility-timeout-seconds'] ?? 60) * 1000;
			message.receipt = `rh/${randomUUID()}+=`; // needs escaping in a path
			return JSON.stringify({
				messageId: message.id,
				receiptHandle: message.receipt,
				timestamp: new Date(message.sentAt).toISOString(),
				expiresAt: new Date(message.expiresAt).toISOString(),
				body: message.body.toString('base64'),
			});
		});
		reply(response, 200, `${lines.join('\n')}\n`);
	}

	function acknowledge(topic, receipt, response) {
		const message = (topics.get(topic) ?? []).find((m) => m.receipt === receipt);
		if (!message || message.hiddenUntil <= now()) return reply(response, 409);
		message.isDone = true;
		reply(response, 204);
	}

	const server = http.createServer(async (request, response) => {
		const parts = [];
		for await (const part of request) parts.push(part);
		queue.calls.push({ method: request.method, url: request.url });
		if (queue.failWith) return reply(response, queue.failWith);
		if (request.headers.authorization !== `Bearer ${QUEUE_TOKEN}`) return reply(response, 401);
		const [, topic, consumer, receipt] = request.url.match(PATH) ?? [];
		if (!topic) return reply(response, 400);
		if (request.method === 'DELETE' && queue.ignoresAcks) return;
		if (request.method === 'DELETE' && receipt) return acknowledge(topic, decodeURIComponent(receipt), response);
		if (request.method !== 'POST') return reply(response, 405);
		if (consumer) return receive(topic, request.headers, response);
		publish(topic, request.headers, Buffer.concat(parts), response);
	});
	await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
	queue.base = `http://127.0.0.1:${server.address().port}`;
	queue.close = () => {
		server.closeAllConnections();
		return new Promise((resolve) => server.close(resolve));
	};
	return queue;
}

function reply(response, status, body = '') {
	response.writeHead(status);
	response.end(body);
}
