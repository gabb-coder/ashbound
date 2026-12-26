// How large the browser build's data may be: tools/web/check_pack.sh.
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync, truncateSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";
import { fileURLToPath } from "node:url";

const script = fileURLToPath(new URL("../../tools/web/check_pack.sh", import.meta.url));
const most = Number(/^MOST_BYTES=(\d+)$/m.exec(readFileSync(script, "utf8"))[1]);

function check(bytes) {
	const folder = mkdtempSync(join(tmpdir(), "pack-"));
	const pack = join(folder, "index.pck");
	writeFileSync(pack, "");
	truncateSync(pack, bytes);
	const run = spawnSync("bash", [script, pack], { encoding: "utf8" });
	rmSync(folder, { recursive: true });
	return run;
}

test("a build as large as it may be passes", () => {
	assert.equal(check(most).status, 0);
});

test("one byte more fails, and says by how much and where to look", () => {
	const run = check(most + 1);
	assert.equal(run.status, 1);
	assert.match(run.stderr, new RegExp(`${most + 1} bytes, 1 more than the ${most}`));
	assert.match(run.stderr, /assets\/textures\/README\.md/);
});

test("a build that left no data fails", () => {
	assert.notEqual(spawnSync("bash", [script, "/nonexistent/index.pck"]).status, 0);
});
