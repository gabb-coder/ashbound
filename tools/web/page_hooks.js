// Runs in the page before the engine starts, and gives co-op what the browser
// or the engine leaves out. The game reaches it as window.ashboundPage.
(() => {
	'use strict';
	const FRAMES_PER_SECOND = 60;
	// Godot 4.4 copies a message into a buffer of this size without looking at its
	// length. A longer one would overwrite the game's memory with whatever another
	// player put in it. The game itself sends nothing near as long.
	const MAX_MESSAGE_BYTES = 65531;

	// ---- Links to other players ----

	const links = new Set();
	const createDataChannel = RTCPeerConnection.prototype.createDataChannel;

	// Godot 4.4 misspells the option that lets a late packet be dropped, and the
	// browser then resends every unreliable packet until it arrives. It also asks
	// for some of these in order, and the browser then holds everything back behind
	// a lost packet for up to a second. The game drops what is older than what it has.
	RTCPeerConnection.prototype.createDataChannel = function (label, options) {
		for (const link of links) if (link.connectionState === 'closed') links.delete(link);
		links.add(this);
		if (options && 'maxPacketLifetime' in options) {
			options = { ...options, maxPacketLifeTime: options.maxPacketLifetime, ordered: false };
		}
		const channel = createDataChannel.call(this, label, options);
		// Added before the engine's own listener, so it runs first.
		channel.addEventListener('message', (event) => {
			// Messages that were already here still arrive after a link is closed.
			const isClosed = this.signalingState === 'closed';
			if (!isClosed && sizeOf(event.data) <= MAX_MESSAGE_BYTES) return;
			event.stopImmediatePropagation();
			if (isClosed) return;
			console.warn('Another player sent more than the game can take, and was cut off.');
			this.close();
		});
		return channel;
	};

	/** Bytes of a message as the engine gets it, which is text in UTF-8. */
	function sizeOf(data) {
		return typeof data === 'string' ? new TextEncoder().encode(data).length : (data.byteLength ?? data.size);
	}

	let farewell = null;

	// Without this the others notice a closed tab only after some six seconds.
	window.addEventListener('pagehide', () => {
		if (farewell) navigator.sendBeacon(farewell.url, farewell.body);
		for (const link of links) link.close();
	});

	// ---- Frames while the page is hidden ----

	// A browser stops animation frames in a hidden page, and with them the game,
	// which would freeze a host's session for everyone. While keepRunning is on, a
	// worker's timer, which is not slowed down, stands in for the screen.
	const requestNativeFrame = window.requestAnimationFrame.bind(window);
	const waiting = new Map();
	let lastId = 0;
	let keepsRunning = false;
	let worker = null;
	// One of each at a time. A second worker tick would pile up behind a slow frame
	// and starve everything else; a second native frame would run the game twice
	// per screen refresh from then on.
	let isTickAsked = false;
	let isPaintAsked = false;

	const workerSource = `
		const period = 1000 / ${FRAMES_PER_SECOND};
		let due = 0;
		onmessage = () => {
			const now = performance.now();
			due = Math.max(now, due + period);
			setTimeout(() => postMessage(0), due - now);
		};`;

	function startWorker() {
		const url = URL.createObjectURL(new Blob([workerSource], { type: 'text/javascript' }));
		const started = new Worker(url);
		started.onmessage = () => {
			isTickAsked = false;
			if (keepsRunning && document.hidden) runFrame(performance.now());
		};
		return started;
	}

	function runFrame(time) {
		// Callbacks added while these run belong to the next frame.
		for (const id of [...waiting.keys()]) {
			const callback = waiting.get(id);
			if (!waiting.delete(id)) continue; // cancelled by one before it
			try {
				callback(time);
			} catch (error) {
				reportError(error);
			}
		}
	}

	function askForFrame() {
		if (!waiting.size) return;
		if (keepsRunning && document.hidden) {
			if (isTickAsked) return;
			isTickAsked = true;
			worker ??= startWorker();
			worker.postMessage(0);
		} else if (!isPaintAsked) {
			isPaintAsked = true;
			requestNativeFrame((time) => {
				isPaintAsked = false;
				runFrame(time);
			});
		}
	}

	window.requestAnimationFrame = (callback) => {
		waiting.set(++lastId, callback);
		askForFrame();
		return lastId;
	};
	window.cancelAnimationFrame = (id) => {
		waiting.delete(id);
	};
	document.addEventListener('visibilitychange', askForFrame);

	// ---- Pasting ----

	// The engine cancels what a browser does with a key, and with it the paste
	// event, the only way to be handed the clipboard without a permission prompt.
	// So it never gets to see this one. The game listens for the event instead.
	window.addEventListener(
		'keydown',
		(event) => {
			const isPaste =
				((event.ctrlKey || event.metaKey) && !event.altKey && event.key.toLowerCase() === 'v') ||
				(event.shiftKey && event.key === 'Insert');
			if (isPaste) event.stopImmediatePropagation();
		},
		true, // before it reaches the canvas, where the engine listens
	);

	// ---- What the game may call ----

	window.ashboundPage = {
		version: 2,

		/** Whether the game goes on running while the page is hidden. */
		keepRunning(on) {
			keepsRunning = Boolean(on);
			askForFrame();
		},

		/** Text to POST when the page is left; an empty body cancels it. */
		sendOnLeave(url, body) {
			farewell = body ? { url, body } : null;
		},
	};
})();
