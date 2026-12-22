// The mailbox on Vercel Queues, over its HTTP API in poll mode: one topic per
// box, read by one consumer group. https://vercel.com/docs/queues/api
import { KEEP_SECONDS, LEASE_SECONDS, MAX_MESSAGES } from './mailbox_limits.mjs';

const DEFAULT_REGION = 'iad1';
const CONSUMER = 'reader';
// Short enough to answer 503 before the function's own time runs out.
const REQUEST_TIMEOUT_MS = 4000;

export function createQueueMailbox({ region = DEFAULT_REGION, base, now = Date.now } = {}) {
	const topics = `${base ?? `https://${region}.vercel-queue.com`}/api/v3/topic`;

	// Vercel puts a token for this project on each request to the function.
	function call(request, method, path, headers = {}, body = undefined) {
		const authorization = `Bearer ${request.headers.get('x-vercel-oidc-token') ?? ''}`;
		return fetch(`${topics}/${path}`, {
			method,
			body,
			headers: { authorization, ...headers },
			signal: AbortSignal.timeout(REQUEST_TIMEOUT_MS),
		});
	}

	// An ack that fails only means the message comes again, and readers drop repeats.
	async function acknowledge(request, box, receipt) {
		try {
			await call(request, 'DELETE', `${box}/consumer/${CONSUMER}/lease/${encodeURIComponent(receipt)}`);
		} catch (error) {
			console.error(`signal: ack failed: ${error.message}`);
		}
	}

	return {
		async push(request, box, message) {
			const headers = { 'content-type': 'application/json', 'vqs-retention-seconds': String(KEEP_SECONDS) };
			const reply = await call(request, 'POST', box, headers, JSON.stringify(message));
			if (!reply.ok) throw new Error(`queue refused a message with ${reply.status}`);
		},

		async pull(request, box, acks) {
			const headers = {
				accept: 'application/x-ndjson',
				'vqs-max-messages': String(MAX_MESSAGES),
				'vqs-visibility-timeout-seconds': String(LEASE_SECONDS),
			};
			const [reply] = await Promise.all([
				call(request, 'POST', `${box}/consumer/${CONSUMER}`, headers),
				...acks.map((receipt) => acknowledge(request, box, receipt)),
			]);
			if (reply.status === 204) return [];
			if (!reply.ok) throw new Error(`queue refused a read with ${reply.status}`);
			const lines = (await reply.text()).split('\n').filter((line) => line.trim());
			return lines.map((line) => unpack(JSON.parse(line)));
		},
	};

	function unpack({ messageId, receiptHandle, timestamp, body }) {
		// The queue's clock and this one can differ by a little.
		const age = Math.max(0, (now() - Date.parse(timestamp)) / 1000) || 0;
		return { id: messageId, ack: receiptHandle, age, ...JSON.parse(Buffer.from(body, 'base64').toString()) };
	}
}
