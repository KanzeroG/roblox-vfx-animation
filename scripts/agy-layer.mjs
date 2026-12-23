#!/usr/bin/env node
// Generate one piece of painted source art with the Antigravity CLI (`agy`), on flat magenta.
//
//   node scripts/agy-layer.mjs <out.jpg> "<what to draw>"
//   node scripts/agy-layer.mjs <out.jpg> --ref style.jpg --ratio 2:3 "<what to draw>"
//
// Its image model returns an opaque JPEG, so the subject is asked for on #FF00FF and cut out in
// PhotoCraft (references/vfx-photocraft.md). Use another key with --key when the art has pink in it.
// Needs `agy login`. Takes about 1 to 3 minutes: run it in the background, two at a time at most,
// because more get "no capacity" errors. Prints the absolute path; exits 1 if there is no image.
import { spawnSync } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

const args = process.argv.slice(2);
const options = { "--ref": "", "--ratio": "1:1", "--key": "#FF00FF", "--model": "gemini-4-neon-medium" };
const words = [];
for (let i = 0; i < args.length; i++) {
	if (args[i] in options) options[args[i]] = args[++i] ?? "";
	else words.push(args[i]);
}
const [out, ...rest] = words;
const subject = rest.join(" ").trim();
if (!out || !subject || words.some((w) => w.startsWith("--"))) {
	console.error('usage: node scripts/agy-layer.mjs <out.jpg> [--ref file] [--ratio 1:1] [--key #FF00FF] [--model id] "<what to draw>"');
	process.exit(2);
}

const work = fs.mkdtempSync(path.join(os.tmpdir(), "agy-layer-"));
const name = `layer_${path.basename(work).slice(-6).toLowerCase().replace(/[^a-z0-9]/g, "x")}`;
let style = "";
if (options["--ref"]) {
	const file = `reference${path.extname(options["--ref"])}`;
	fs.copyFileSync(options["--ref"], path.join(work, file));
	style = `Look at ${file} in this workspace and pass it to the image tool as the style reference: same line work, palette and materials, not the same subject. `;
}
const prompt = `${style}Use your image generation tool to create exactly one ${options["--ratio"]} image named ${name}. Do not write scripts and do not draw it with code. Wait until it is finished. PROMPT: ${subject} One single object, centred, fully inside the frame with a 6 percent margin, on a perfectly flat solid ${options["--key"]} background that also shows through every hole. No text, frame, drop shadow or scenery. Reply with the path of the image.`;

// The CLI keeps pictures in its own folder, one per conversation, whatever folder it is asked for.
const brain = path.join(os.homedir(), ".gemini", "antigravity-cli", "brain");
const find = () =>
	(fs.existsSync(brain) ? fs.readdirSync(brain) : [])
		.map((id) => path.join(brain, id))
		.filter((dir) => fs.statSync(dir).isDirectory())
		.flatMap((dir) => fs.readdirSync(dir).filter((f) => f.startsWith(name) && /\.(jpe?g|png|webp)$/i.test(f)).map((f) => path.join(dir, f)))[0];

let log = "";
let image;
for (let attempt = 0; attempt < 3 && !image; attempt++) {
	if (attempt) Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, 20000);
	const run = spawnSync("agy", ["-p", prompt, "--model", options["--model"], "--mode", "accept-edits", "--print-timeout", "170s", "--output-format", "text"], { cwd: work, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] });
	log = run.error ? String(run.error) : `${run.stdout}\n${run.stderr}`;
	image = find();
	if (!image && !/503|capacity|unavailable/i.test(log)) break; // only a busy server is worth a retry
}
try {
	fs.rmSync(work, { recursive: true, force: true, maxRetries: 3, retryDelay: 500 });
} catch {
	// On Windows the CLI can still hold its folder for a moment. It is only a temporary folder.
}
if (!image) {
	console.error(`agy-layer: no image. End of the log:\n${log.trim().slice(-800)}`);
	process.exit(1);
}
const target = path.resolve(out);
fs.mkdirSync(path.dirname(target), { recursive: true });
fs.copyFileSync(image, target);
console.log(target);
