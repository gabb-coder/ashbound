// POST /api/signal: the one server function browser co-op needs. It hands
// connection offers from a host to its friends and back; the game itself then
// runs directly between the players.
//
// Environment:
//   SIGNAL_SECRET     signs the hosts' tokens; at least 32 characters
//   SIGNAL_MAILBOX    "memory" only for a single local process
//   ICE_SERVERS, TURN_KEY_ID, TURN_KEY_API_TOKEN: see server/signal/ice.mjs
import { createIceSource } from '../server/signal/ice.mjs';
import { createMemoryMailbox } from '../server/signal/mailbox_memory.mjs';
import { createQueueMailbox } from '../server/signal/mailbox_queue.mjs';
import { createSignalService } from '../server/signal/service.mjs';

const inMemory = process.env.SIGNAL_MAILBOX === 'memory';
const answer = createSignalService({
	secret: process.env.SIGNAL_SECRET,
	mailbox: inMemory ? createMemoryMailbox() : createQueueMailbox({ region: process.env.VERCEL_REGION }),
	iceServers: createIceSource({ env: process.env }),
});

export async function POST(request) {
	return answer(request);
}
