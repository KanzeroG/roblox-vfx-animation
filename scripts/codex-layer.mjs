#!/usr/bin/env node
// Generate one white VFX texture layer as a PNG with the Codex CLI's image tool.
//
//   node scripts/codex-layer.mjs <out.png> --role body "<shape description>"
//   node scripts/codex-layer.mjs <out.png> --role core --ref body.png "<shape description>"
//   node scripts/codex-layer.mjs <out.png> --raw "<full prompt, no layer rules added>"
//
// Options:
//   --role core|body|rim|glow|sprite  adds the layer rules (white on transparent,
//                                     padding, no scenery, role-specific edge)
//   --ref <file.png>                  a reference image, repeatable; use the body so a
//                                     core or rim keeps the same shape and position
//   --size <WxH>                      requested size (advisory: 1024 can come back 1254)
//   --raw                             send the prompt as written
//
// Needs `npm install -g @openai/codex` and `codex login` with a ChatGPT plan that has
// image generation (`codex features list` shows image_generation true). No API key.
// A call takes about 1 to 6 minutes, so run it in the background.
//
// Prints the absolute PNG path on success. On failure prints the end of the Codex log
// and exits non-zero. Codex runs in a workspace-write sandbox, so it writes into a
// temporary folder and this script copies the result to <out.png>. That handoff follows
// github.com/oakplank/gpt-image-bridge (MIT).

import { spawn } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

const ROLES = {
	body: "the main silhouette of the effect, solid white with soft inner detail and a tapered, slightly torn edge",
	core: "only the hottest inner part of the same shape, thinner and brighter, solid white with a crisp edge",
	rim: "only a thin bright outline that follows the outer edge of the same shape",
	glow: "a soft, blurred white halo around the same shape, low detail, fading to transparent",
	sprite: "a single isolated particle sprite, solid white with a soft edge",
};

function usage(message) {
	if (message) console.error(`codex-layer: ${message}`);
	console.error('usage: node scripts/codex-layer.mjs <out.png> [--role body|core|rim|glow|sprite] [--ref file.png]... [--size WxH] [--raw] "<prompt>"');
	process.exit(2);
}

const args = process.argv.slice(2);
let out;
let role;
let size;
let raw = false;
const refs = [];
const words = [];
for (let i = 0; i < args.length; i++) {
	const a = args[i];
	if (a === "--role") role = args[++i];
	else if (a === "--ref") refs.push(args[++i]);
	else if (a === "--size") size = args[++i];
	else if (a === "--raw") raw = true;
	else if (a.startsWith("--")) usage(`unknown option ${a}`);
	else if (!out) out = a;
	else words.push(a);
}
const prompt = words.join(" ").trim();
if (!out || !prompt) usage();
if (role && !ROLES[role]) usage(`unknown role ${role}`);
if (!out.toLowerCase().endsWith(".png")) usage("the output must be a .png file");

out = path.resolve(out);
if (!fs.existsSync(path.dirname(out))) usage(`output folder does not exist: ${path.dirname(out)}`);
for (const ref of refs) {
	if (!ref || !fs.existsSync(ref)) usage(`reference image not found: ${ref}`);
}

// npm's global folder is often missing from PATH in a non-login shell.
const npmBin = process.platform === "win32"
	? path.join(process.env.APPDATA || "", "npm")
	: path.join(os.homedir(), ".npm-global", "bin");
const envPath = [process.env.PATH || "", npmBin].join(path.delimiter);

function findOnPath(names) {
	for (const dir of envPath.split(path.delimiter)) {
		for (const name of names) {
			const full = path.join(dir, name);
			if (dir && fs.existsSync(full)) return full;
		}
	}
	return null;
}

// On Windows npm installs codex as a .cmd shim, which spawn cannot run without a shell.
// Run the package's own entry script with this Node instead.
let command;
let commandArgs = [];
if (process.platform === "win32") {
	const shim = findOnPath(["codex.cmd", "codex.ps1", "codex"]);
	const entry = shim && path.join(path.dirname(shim), "node_modules", "@openai", "codex", "bin", "codex.js");
	if (entry && fs.existsSync(entry)) {
		command = process.execPath;
		commandArgs = [entry];
	} else {
		command = findOnPath(["codex.exe"]);
	}
} else {
	command = findOnPath(["codex"]);
}
if (!command) {
	console.error("codex-layer: Codex CLI not found. Run: npm install -g @openai/codex && codex login");
	process.exit(127);
}

const rules = role
	? `
This is one layer of a Roblox particle texture, tinted later in the engine.
- Pure white (#ffffff) shape on a fully transparent background. No colour, no grey background, no black.
- The layer is ${ROLES[role]}.
- Centred, with at least 12% empty transparent padding on every side.
- No text, no scenery, no character, no ground, no baked lighting or shadow.${refs.length ? "\n- Match the attached reference's shape, position and scale exactly; draw only this layer of it." : ""}`
	: "";

const fullPrompt = raw
	? prompt
	: `Use your image_generation tool to create an image.

PROMPT: ${prompt}${size ? `\nSIZE: ${size}` : ""}${rules}

Requirements:
- You MUST call the image_generation tool. Do not write a script or build the PNG any other way.
- Save the PNG as out.png in your current working directory, using the relative path out.png.
- Reply with only the file name of the saved PNG.`;

const work = fs.mkdtempSync(path.join(os.tmpdir(), "codex-layer-"));
const log = `${work}.log`;
const refCopies = refs.map((ref, i) => {
	const copy = path.join(work, `ref${i}${path.extname(ref) || ".png"}`);
	fs.copyFileSync(ref, copy);
	return copy;
});

// -i takes several files, so it goes first and the prompt comes in on stdin.
const execArgs = [
	...commandArgs,
	"exec",
	...refCopies.flatMap((file) => ["-i", file]),
	"--skip-git-repo-check",
	"-s",
	"workspace-write",
	"-C",
	work,
];

const logStream = fs.createWriteStream(log);
const child = spawn(command, execArgs, { env: { ...process.env, PATH: envPath }, stdio: ["pipe", "pipe", "pipe"] });
child.stdout.pipe(logStream);
child.stderr.pipe(logStream);
child.stdin.end(fullPrompt);

function tail(file, lines = 30) {
	try {
		return fs.readFileSync(file, "utf8").split(/\r?\n/).slice(-lines).join("\n");
	} catch {
		return "(no log)";
	}
}

child.on("error", (err) => {
	console.error(`codex-layer: could not start Codex: ${err.message}`);
	process.exit(1);
});

child.on("close", (code) => {
	logStream.end();
	if (code !== 0) {
		console.error(`codex-layer: codex exec failed (exit ${code}). End of the log:\n${tail(log)}\n(full log: ${log})`);
		process.exit(1);
	}
	let image = path.join(work, "out.png");
	if (!fs.existsSync(image)) {
		// Codex sometimes picks its own file name; take the newest PNG it wrote.
		const pngs = fs.readdirSync(work)
			.filter((f) => f.toLowerCase().endsWith(".png") && !f.startsWith("ref"))
			.map((f) => path.join(work, f))
			.sort((a, b) => fs.statSync(b).mtimeMs - fs.statSync(a).mtimeMs);
		image = pngs[0];
	}
	if (!image || !fs.existsSync(image)) {
		console.error(`codex-layer: Codex finished but wrote no PNG. End of the log:\n${tail(log)}\n(full log: ${log})`);
		process.exit(1);
	}
	fs.copyFileSync(image, out);
	try {
		fs.rmSync(work, { recursive: true, force: true });
		fs.rmSync(log, { force: true });
	} catch {
		// A file held open by a scanner must not turn a finished image into a failure.
	}
	console.log(out);
});
