// How every mailbox treats a message.

/** Long enough for any join still in progress; anything older is stale. */
export const KEEP_SECONDS = 120;
/** How long a message handed out stays hidden before it is handed out again. */
export const LEASE_SECONDS = 10;
/** Messages handed out at once. */
export const MAX_MESSAGES = 10;
