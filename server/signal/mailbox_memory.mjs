// A mailbox inside one process, for local play and tests. It behaves like the
// queue: messages stay until acknowledged, come back when a lease runs out,
// and expire.
import { KEEP_SECONDS, LEASE_SECONDS, MAX_MESSAGES } from './mailbox_limits.mjs';

export function createMemoryMailbox({ now = Date.now } = {}) {
	const boxes = new Map();
	let count = 0;

	function dropExpired() {
		const oldest = now() - KEEP_SECONDS * 1000;
		for (const [box, letters] of boxes) {
			const kept = letters.filter((letter) => letter.sentAt > oldest);
			if (kept.length) boxes.set(box, kept);
			else boxes.delete(box);
		}
	}

	return {
		async push(_request, box, message) {
			dropExpired();
			const letter = { id: `m${++count}`, sentAt: now(), hiddenUntil: 0, receipt: null, body: JSON.stringify(message) };
			boxes.set(box, [...(boxes.get(box) ?? []), letter]);
		},

		async pull(_request, box, acks) {
			dropExpired();
			const letters = (boxes.get(box) ?? []).filter((letter) => !acks.includes(letter.receipt));
			boxes.set(box, letters);
			const due = letters.filter((letter) => letter.hiddenUntil <= now()).slice(0, MAX_MESSAGES);
			return due.map((letter) => {
				letter.hiddenUntil = now() + LEASE_SECONDS * 1000;
				letter.receipt = `r${++count}`;
				const age = (now() - letter.sentAt) / 1000;
				return { id: letter.id, ack: letter.receipt, age, ...JSON.parse(letter.body) };
			});
		},
	};
}
