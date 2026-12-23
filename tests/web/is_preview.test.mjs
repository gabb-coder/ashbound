// Which browser builds are previews: tools/web/is_preview.sh.
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import test from "node:test";
import { fileURLToPath } from "node:url";

const script = fileURLToPath(new URL("../../tools/web/is_preview.sh", import.meta.url));

function ask(environment) {
	const { VERCEL_ENV, PREVIEW, ...rest } = process.env;
	const run = spawnSync("bash", [script], { env: { ...rest, ...environment }, encoding: "utf8" });
	return { status: run.status, says: run.stdout.trim() };
}

test("an ordinary build is not a preview", () => {
	assert.deepEqual(ask({}), { status: 0, says: "no" });
	assert.deepEqual(ask({ PREVIEW: "0" }), { status: 0, says: "no" });
});

test("a preview is asked for, or is a preview deployment", () => {
	assert.deepEqual(ask({ PREVIEW: "1" }), { status: 0, says: "yes" });
	assert.deepEqual(ask({ VERCEL_ENV: "preview" }), { status: 0, says: "yes" });
	assert.deepEqual(ask({ VERCEL_ENV: "preview", PREVIEW: "0" }), { status: 0, says: "no" });
});

test("a production deployment never is one", () => {
	assert.deepEqual(ask({ VERCEL_ENV: "production" }), { status: 0, says: "no" });
	assert.deepEqual(ask({ VERCEL_ENV: "production", PREVIEW: "1" }), { status: 1, says: "" });
});
