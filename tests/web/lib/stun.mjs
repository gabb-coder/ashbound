// A STUN server: it tells a page the address that others see it at. It can take
// its time over that, as one far away or behind a struggling router does.
import dgram from 'node:dgram';

const BINDING_REQUEST = 0x0001;
const BINDING_REPLY = 0x0101;
const XOR_MAPPED_ADDRESS = 0x0020;
const IPV4 = 1;
const HEADER_BYTES = 20;
const ADDRESS_BYTES = 8;
const COOKIE_AT = 4; // its bytes scramble the address
const PORT_MASK = 0x2112;

/** Resolves to { iceServers, close() }; it answers after `delayMs`. */
export async function startStun(delayMs) {
	const socket = dgram.createSocket('udp4');
	const waiting = new Set();
	socket.on('message', (request, sender) => {
		if (request.length < HEADER_BYTES || request.readUInt16BE(0) !== BINDING_REQUEST) return;
		const timer = setTimeout(() => {
			waiting.delete(timer);
			socket.send(replyTo(request, sender), sender.port, sender.address);
		}, delayMs);
		waiting.add(timer);
	});
	await new Promise((resolve) => socket.bind(0, '127.0.0.1', resolve));
	return {
		iceServers: [{ urls: [`stun:127.0.0.1:${socket.address().port}`] }],
		close() {
			for (const timer of waiting) clearTimeout(timer);
			socket.close();
		},
	};
}

function replyTo(request, { address, port }) {
	const reply = Buffer.alloc(HEADER_BYTES + 4 + ADDRESS_BYTES);
	reply.writeUInt16BE(BINDING_REPLY, 0);
	reply.writeUInt16BE(4 + ADDRESS_BYTES, 2);
	request.copy(reply, COOKIE_AT, COOKIE_AT, HEADER_BYTES); // cookie and transaction
	reply.writeUInt16BE(XOR_MAPPED_ADDRESS, HEADER_BYTES);
	reply.writeUInt16BE(ADDRESS_BYTES, HEADER_BYTES + 2);
	reply.writeUInt8(IPV4, HEADER_BYTES + 5);
	reply.writeUInt16BE(port ^ PORT_MASK, HEADER_BYTES + 6);
	const parts = address.split('.').map(Number);
	parts.forEach((part, index) => reply.writeUInt8(part ^ request[COOKIE_AT + index], HEADER_BYTES + 8 + index));
	return reply;
}
