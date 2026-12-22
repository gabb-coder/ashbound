// What players may send each other through the mailbox. Each check returns the
// known fields only, or null for data that does not fit.
const MAX_SDP_LENGTH = 8192;
const MAX_CANDIDATES = 20;
const MAX_CANDIDATE_LENGTH = 1024;
const MAX_MEDIA_LENGTH = 64;
const MAX_MEDIA_INDEX = 255;
const MIN_GUEST_PEER = 2; // 1 is the host
const MAX_PEER = 2 ** 31 - 1;
const REFUSALS = ['full', 'build', 'closed'];
const BUILD = /^[\w.-]{1,64}$/;
// Descriptions and addresses are plain ASCII lines. The game's JSON parser gives
// up on a whole reply over some of what lies beyond, such as half a surrogate
// pair, and with it everything else that was in the mailbox.
const PLAIN_TEXT = /^[\r\n\x20-\x7e]*$/;

const FROM_HOST = { offer, ice, refused, bye };
const FROM_GUEST = { answer, ice, bye };

export function isBuild(value) {
	return typeof value === 'string' && BUILD.test(value);
}

/** The check for this kind of message, or null when that side may not send it. */
export function checkFor(kind, isHost) {
	const allowed = isHost ? FROM_HOST : FROM_GUEST;
	return typeof kind === 'string' && Object.hasOwn(allowed, kind) ? allowed[kind] : null;
}

function offer(data) {
	const description = answer(data);
	const isPeer = isWhole(data?.peer, MIN_GUEST_PEER, MAX_PEER);
	return description && isPeer ? { peer: data.peer, ...description } : null;
}

function answer(data) {
	const candidates = candidateList(data?.candidates);
	return isText(data?.sdp, 1, MAX_SDP_LENGTH) && candidates ? { sdp: data.sdp, candidates } : null;
}

function ice(data) {
	const candidates = candidateList(data?.candidates);
	return candidates?.length ? { candidates } : null;
}

function refused(data) {
	return REFUSALS.includes(data?.reason) ? { reason: data.reason } : null;
}

function bye() {
	return {};
}

function candidateList(value) {
	if (!Array.isArray(value) || value.length > MAX_CANDIDATES) return null;
	const isCandidate = (item) =>
		isText(item?.media, 0, MAX_MEDIA_LENGTH) &&
		isWhole(item.index, 0, MAX_MEDIA_INDEX) &&
		isText(item.name, 1, MAX_CANDIDATE_LENGTH);
	if (!value.every(isCandidate)) return null;
	return value.map(({ media, index, name }) => ({ media, index, name }));
}

function isText(value, min, max) {
	return typeof value === 'string' && value.length >= min && value.length <= max && PLAIN_TEXT.test(value);
}

function isWhole(value, min, max) {
	return Number.isInteger(value) && value >= min && value <= max;
}
