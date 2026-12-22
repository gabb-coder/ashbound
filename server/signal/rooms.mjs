// Room codes, the host's proof that it owns one, and who may read which
// mailbox. Nothing is stored: a token carries its own signature, and a
// joiner's mailbox is named after a hash of the joiner's secret key.
import { createHash, createHmac, randomBytes, randomInt, timingSafeEqual } from 'node:crypto';

// No 0, 1, I, L or O, which are easily misread or misheard.
const ALPHABET = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';
const CODE_LENGTH = 6;
const CODE = new RegExp(`^[${ALPHABET}]{${CODE_LENGTH}}$`);
const GUEST_KEY = /^[0-9a-f]{32}$/;
const GUEST_ADDRESS = /^g-[0-9a-f]{32}$/;
const MAX_TOKEN_LENGTH = 200;

export const ROOM_LIFETIME_SECONDS = 3 * 60 * 60;
export const MIN_SECRET_LENGTH = 32;
export const HOST_ADDRESS = 'host';

export function newCode() {
	return Array.from({ length: CODE_LENGTH }, () => ALPHABET[randomInt(ALPHABET.length)]).join('');
}

/** The code in upper case, or null when it is not one. */
export function cleanCode(value) {
	const code = typeof value === 'string' ? value.toUpperCase() : '';
	return CODE.test(code) ? code : null;
}

export function hostToken(code, secret, now) {
	const claim = `${code}.${Math.floor(now / 1000) + ROOM_LIFETIME_SECONDS}`;
	return `${claim}.${sign(claim, secret)}`;
}

/** The code this token owns at time `now` (ms), or null. */
export function codeOfToken(token, secret, now) {
	if (typeof token !== 'string' || token.length > MAX_TOKEN_LENGTH) return null;
	const cut = token.lastIndexOf('.');
	if (cut < 0) return null;
	const claim = token.slice(0, cut);
	if (!isSignature(token.slice(cut + 1), claim, secret)) return null;
	const [code, expiry] = claim.split('.');
	return now / 1000 < Number(expiry) ? code : null;
}

export function newGuestKey() {
	return randomBytes(16).toString('hex');
}

export function isGuestKey(value) {
	return typeof value === 'string' && GUEST_KEY.test(value);
}

/** What others may know of a joiner: enough to write to it, not to read. */
export function guestAddress(key) {
	return `g-${createHash('sha256').update(key).digest('hex').slice(0, 32)}`;
}

export function isGuestAddress(value) {
	return typeof value === 'string' && GUEST_ADDRESS.test(value);
}

export function hostMailbox(code) {
	return `h-${code}`;
}

/**
 * A mailbox's receipt as its reader gets it. Each one that comes back costs an
 * operation, so only those handed out for that same box may.
 */
export function sealReceipt(receipt, box, secret) {
	return `${sign(receiptClaim(receipt, box), secret)}.${receipt}`;
}

/** The receipt in what sealReceipt() made for this box, or null. */
export function openReceipt(sealed, box, secret) {
	const cut = sealed.indexOf('.');
	if (cut < 0) return null;
	const receipt = sealed.slice(cut + 1);
	return isSignature(sealed.slice(0, cut), receiptClaim(receipt, box), secret) ? receipt : null;
}

// The spaces keep it apart from what a host's token signs.
function receiptClaim(receipt, box) {
	return `receipt ${box} ${receipt}`;
}

function sign(claim, secret) {
	return createHmac('sha256', secret).update(claim).digest('base64url');
}

function isSignature(text, claim, secret) {
	const given = Buffer.from(text);
	const expected = Buffer.from(sign(claim, secret));
	return given.length === expected.length && timingSafeEqual(given, expected);
}
