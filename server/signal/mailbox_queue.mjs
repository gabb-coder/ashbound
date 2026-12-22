// The mailbox on Vercel Queues, over its HTTP API in poll mode: one topic per
// box, read by one consumer group. https://vercel.com/docs/queues/api
import { KEEP_SECONDS, LEASE_SECONDS, MAX_MESSAGES } from './mailbox_limits.mjs';

const DEFAULT_REGION = 'iad1';
const CONSUMER = 'reader';
// Short enough to answer 503 before the function's own time runs out.
const REQUEST_TIMEOUT_MS = 4000;
// An ack is worth less than the messages that would have to wait for it.
const ACK_TIMEOUT_MS = 1000;

export function createQueueMailbox({ region = DEFAULT_REGION, base, now = Date.now } = {}) {
	const topics = `${base ?? `https://${region}.vercel-queue.com`}/api/v3/topic`;

	// Vercel puts a token for this project on each request to the function.
	function call(request, method, path, { headers = {}, body = undefined, timeout = REQUEST_TIMEOUT_MS } = {}) {
		const authorization = `Bearer ${request.headers.get('x-vercel-oidc-token') ?? ''}`;
		return fetch(`${topics}/${path}`, {
			method,
			body,
			headers: { authorization, ...headers },
			signal: AbortSignal.timeout(timeout),
		});
	}

	// An ack that fails only means the message comes again, and readers drop repeats.
	async function acknowledge(request, box, receipt) {
		try {
			const path = `${box}/consumer/${CONSUMER}/lease/${encodeURIComponent(receipt)}`;
			await call(request, 'DELETE', path, { timeout: ACK_TIMEOUT_MS });
		} catch (error) {
			console.error(`signal: ack failed: ${error.message}`);
		}
	}

	// The reply is read to its end here: its time goes on running out while the
	// acks are waited for.
	async function read(request, box) {
		const headers = {
			accept: 'application/x-ndjson',
			'vqs-max-messages': String(MAX_MESSAGES),
			'vqs-visibility-timeout-seconds': String(LEASE_SECONDS),
		};
		const reply = await call(request, 'POST', `${box}/consumer/${CONSUMER}`, { headers });
		if (!reply.ok) throw new Error(`queue refused a read with ${reply.status}`);
		const lines = (await reply.text()).split('\n').filter((line) => line.trim());
		return lines.map((line) => unpack(JSON.parse(line)));
	}

	return {
		async push(request, box, message) {
			const headers = { 'content-type': 'application/json', 'vqs-retention-seconds': String(KEEP_SECONDS) };
			const reply = await call(request, 'POST', box, { headers, body: JSON.stringify(message) });
			if (!reply.ok) throw new Error(`queue refused a message with ${reply.status}`);
		},

		async pull(request, box, acks) {
			const [messages] = await Promise.all([
				read(request, box),
				...acks.map((receipt) => acknowledge(request, box, receipt)),
			]);
			return messages;
		},
	};

	function unpack({ messageId, receiptHandle, timestamp, body }) {
		// The queue's clock and this one can differ by a little.
		const age = Math.max(0, (now() - Date.parse(timestamp)) / 1000) || 0;
		return { id: messageId, ack: receiptHandle, age, ...JSON.parse(Buffer.from(body, 'base64').toString()) };
	}
}
