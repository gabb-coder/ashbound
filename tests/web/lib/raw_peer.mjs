// A player who is not running the game: a bare link to a host, made the way the
// game makes one, that can send whatever it likes.
import { randomBytes } from 'node:crypto';
import { setTimeout as sleep } from 'node:timers/promises';

const LINK_MS = 15_000;
const POLL_MS = 500;

/**
 * Has `tab`, any page, join the room `code` of a game of version `build` through
 * `post`, which makes a room request. Its channels are then in window.channels:
 * reliable, ordered and unordered.
 */
export async function linkRawPeer(tab, post, code, build) {
	const guest = randomBytes(16).toString('hex');
	const { iceServers } = await post({ op: 'join', code, build, guest });
	const offer = await waitForOffer(post, guest);
	const answer = await tab.evaluate(answerOffer, iceServers, offer);
	await post({ op: 'send', guest, code, kind: 'answer', data: answer });
	await tab.waitFor(`channels.every((channel) => channel.readyState === 'open')`, LINK_MS);
}

async function waitForOffer(post, guest) {
	const deadline = Date.now() + LINK_MS;
	while (Date.now() < deadline) {
		const { messages } = await post({ op: 'pull', guest });
		const offer = messages.find(({ kind }) => kind === 'offer');
		if (offer) return offer.data;
		await sleep(POLL_MS);
	}
	throw new Error('the host made no offer');
}

/** Runs in the page. */
async function answerOffer(iceServers, { sdp, candidates }) {
	const link = new RTCPeerConnection({ iceServers });
	const kinds = [{ ordered: true }, { ordered: true, maxPacketLifeTime: 100 }, { ordered: false, maxPacketLifeTime: 100 }];
	window.channels = kinds.map((kind, i) => link.createDataChannel(`${i}`, { ...kind, negotiated: true, id: i + 1 }));
	const found = [];
	const hasAll = new Promise((resolve) => {
		link.onicecandidate = ({ candidate }) => {
			if (!candidate) return resolve();
			const { sdpMid: media, sdpMLineIndex: index, candidate: name } = candidate;
			if (name) found.push({ media, index, name });
		};
	});
	await link.setRemoteDescription({ type: 'offer', sdp });
	for (const { media, index, name } of candidates) {
		await link.addIceCandidate({ sdpMid: media, sdpMLineIndex: index, candidate: name });
	}
	await link.setLocalDescription();
	await hasAll;
	return { sdp: link.localDescription.sdp, candidates: found };
}
