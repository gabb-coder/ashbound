// The servers that help two browsers find a path to each other.
//
//   ICE_SERVERS          JSON array that replaces the public STUN servers below
//   TURN_KEY_ID and      a Cloudflare TURN key. With both set, players also get a
//   TURN_KEY_API_TOKEN   relay for networks that allow no direct path.
const PUBLIC_STUN = [{ urls: ['stun:stun.cloudflare.com:3478', 'stun:stun.l.google.com:19302'] }];
const TURN_API = 'https://rtc.live.cloudflare.com/v1/turn/keys';
// A relayed link has to outlive its credentials, so they cover a long evening.
const TURN_LIFETIME_SECONDS = 12 * 60 * 60;
// Repeated hellos and renewals share credentials for this long.
const TURN_REUSE_MS = 10 * 60 * 1000;
const TURN_TIMEOUT_MS = 3000;
// Browsers refuse to connect to port 53, and waste time trying.
const BLOCKED_PORT = /:53(\?|$)/;

export function createIceSource({ env, turnApi = TURN_API, now = Date.now }) {
	const always = staticServers(env.ICE_SERVERS);
	let relays = [];
	let relaysUntil = 0;

	return async function iceServers() {
		if (!env.TURN_KEY_ID || !env.TURN_KEY_API_TOKEN) return always;
		if (now() >= relaysUntil) {
			try {
				relays = await fetchRelays(turnApi, env);
				relaysUntil = now() + TURN_REUSE_MS;
			} catch (error) {
				// Most pairs connect without a relay, so a room is still worth opening.
				console.error(`signal: no relay credentials: ${error.message}`);
				return always;
			}
		}
		return [...always, ...relays];
	};
}

function staticServers(text) {
	if (!text) return PUBLIC_STUN;
	try {
		const servers = JSON.parse(text);
		if (Array.isArray(servers)) return servers;
	} catch {
		// Reported below.
	}
	console.error('signal: ICE_SERVERS is not a JSON array; using the public STUN servers');
	return PUBLIC_STUN;
}

async function fetchRelays(turnApi, env) {
	const reply = await fetch(`${turnApi}/${env.TURN_KEY_ID}/credentials/generate-ice-servers`, {
		method: 'POST',
		headers: { authorization: `Bearer ${env.TURN_KEY_API_TOKEN}`, 'content-type': 'application/json' },
		body: JSON.stringify({ ttl: TURN_LIFETIME_SECONDS }),
		signal: AbortSignal.timeout(TURN_TIMEOUT_MS),
	});
	if (!reply.ok) throw new Error(`status ${reply.status}`);
	const { iceServers } = await reply.json();
	return iceServers
		.filter((server) => server.credential)
		.map((server) => ({ ...server, urls: [server.urls].flat().filter((url) => !BLOCKED_PORT.test(url)) }));
}
