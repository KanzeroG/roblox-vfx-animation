// Checks scripts/critic.mjs without calling an AI: sampling, scoring, keeping the best round
// and refusing a bad critique. Needs ffmpeg. Run with: node tests/critic.mjs
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const critic = new URL("../scripts/critic.mjs", import.meta.url).pathname.replace(/^\/([A-Za-z]:)/, "$1");
const work = mkdtempSync(join(tmpdir(), "critic-test-"));
const out = join(work, "review");
const clip = join(work, "clip.mp4");
let failures = 0;
let checks = 0;
function check(ok, label) {
	checks++;
	if (!ok) {
		failures++;
		console.log(`FAIL ${label}`);
	}
}
const node = (...args) => spawnSync(process.execPath, [critic, ...args], { encoding: "utf8" });
const made = spawnSync("ffmpeg", ["-v", "error", "-y", "-f", "lavfi", "-i", "testsrc=size=320x240:rate=30:duration=2", "-pix_fmt", "yuv420p", clip]);
if (made.status !== 0) {
	console.log("FAIL ffmpeg could not make the test clip");
	process.exit(1);
}

function reply(name, change = {}) {
	const file = join(work, `${name}.json`);
	const scores = { silhouette: 10, motion: 10, layering: 10, detail: 7, brief: 7, finish: 5, ...change.scores };
	writeFileSync(file, JSON.stringify({ scores, issues: change.issues ?? [{ when: "0.10 s", problem: "flat", fix: "add a rim" }], strengths: ["colour"], summary: "ok" }));
	return file;
}
const review = (file, ...extra) => node(clip, "--out", out, "--brief", "a test burst", "--reply", file, ...extra);
const saved = join(work, "effect.luau");

writeFileSync(saved, "-- version 1");
const first = review(reply("first"), "--save", saved, "--start", "0.5", "--end", "1.5", "--frames", "10");
check(first.status === 0 && /round 1: 49\/100/.test(first.stdout), `the parts add up to 49: ${first.stdout}${first.stderr}`);
check(existsSync(join(out, "round-1", "sheet-1.png")) && existsSync(join(out, "round-1", "sheet-2.png")), "ten frames make two sheets");
check(/sheet-1\.png.*: 0\.05 s, 0\.15 s/.test(readFileSync(join(out, "round-1", "prompt.md"), "utf8")), "frame times count from --start");

writeFileSync(saved, "-- version 2");
check(review(reply("second", { scores: { motion: 18 } }), "--save", saved).status === 0, "second round runs");
writeFileSync(saved, "-- version 3");
const third = review(reply("third", { scores: { motion: 2 } }), "--save", saved);
check(/best: round 2 \(57\/100\)/.test(third.stdout), `a worse later round does not win: ${third.stdout}`);
check(readFileSync(join(out, "round-2", "source", "effect.luau"), "utf8") === "-- version 2", "the best round keeps its own source");

// Sabotage: each of these has to be refused, and must not count as a round's score.
check(review(reply("over", { scores: { finish: 90 } })).status === 1, "a score above its maximum is refused");
check(review(reply("empty", { issues: [] })).status === 1, "a critique with no issues is refused");
const prose = join(work, "prose.json");
writeFileSync(prose, "Looks great!");
check(review(prose).status === 1, "a reply that is not JSON is refused");
check(/best: round 2/.test(node("best", out).stdout), "refused rounds are passed over");
check(node(clip, "--out", out, "--brief", "x", "--start", "5").status === 2, "a start past the end is refused");

const stills = join(work, "stills");
mkdirSync(stills);
for (const i of [1, 2, 10]) spawnSync("ffmpeg", ["-v", "error", "-y", "-ss", String(i / 10), "-i", clip, "-frames:v", "1", join(stills, `beat${i}.png`)]);
const folder = join(work, "folder-review");
check(node(stills, "--out", folder, "--brief", "x", "--reply", reply("stills")).status === 0, "a folder of stills works");
check(/beat1\.png, beat2\.png, beat10\.png/.test(readFileSync(join(folder, "round-1", "prompt.md"), "utf8")), "stills are in number order");

rmSync(work, { recursive: true, force: true });
console.log(`critic: ${checks} checks, ${failures} failure(s)`);
process.exit(failures ? 1 : 0);
