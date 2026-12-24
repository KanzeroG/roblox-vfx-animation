<div align="center">

# Roblox VFX Animation

**An Agent Skill for Claude Code and Codex that builds Roblox VFX and animation.**

Describe an effect in one sentence. Get it built in Roblox Studio.

[![GitHub stars](https://img.shields.io/github/stars/KanzeroG/roblox-vfx-animation?style=flat&logo=github&label=Stars)](https://github.com/KanzeroG/roblox-vfx-animation/stargazers)
[![License: MIT](https://img.shields.io/github/license/KanzeroG/roblox-vfx-animation?style=flat)](LICENSE)
[![Last commit](https://img.shields.io/github/last-commit/KanzeroG/roblox-vfx-animation?style=flat)](https://github.com/KanzeroG/roblox-vfx-animation/commits/main)
<br>
[![Claude Code skill](https://img.shields.io/badge/Claude%20Code-skill-D97757?style=flat)](https://code.claude.com/docs/en/skills)
[![Codex skill](https://img.shields.io/badge/Codex-skill-111111?style=flat)](https://developers.openai.com/codex/skills)
[![Roblox Studio MCP](https://img.shields.io/badge/Roblox%20Studio-MCP-00A2FF?style=flat&logo=roblox&logoColor=white)](https://create.roblox.com/docs/studio/mcp)

[Showcase](#showcase) · [Quick start](#quick-start) · [Install](#install-the-skill) · [Troubleshooting](#troubleshooting)

</div>

Describe an effect in one sentence and get it built in your Roblox place. This Agent Skill lets Claude Code or Codex make visual effects and character animation directly in Roblox Studio through MCP, then check its own work with Studio screenshots.

You can ask in plain language, in English or another language ("bikin vfx slash", "animasi serang"). You do not need to know particle settings, Luau, or how emitters work. The skill can:

- **Build effects:** impacts, explosions, ground slams, beams, trails, wind, lightning, auras, camera shake, and impact frames.
- **Size effects to your avatars:** by default, effects are sized against your game's R6 or R15 character height. If you ask for a size ("60 studs", "a huge explosion", "as big as the tower"), the skill follows your request instead.
- **Animate characters:** R15, R6, NPCs, and custom creature rigs, including rigging a model's loose parts.
- **Choreograph character skills:** sync R6/R15 animation markers directly to body-attached auras, dynamic tendrils/trails, multi-beat slams, hitstop, and camera punch with automatic interrupt cleanup, plus target reactions (grab, lift, knockback, ragdoll, fling) on client-side stand-ins.
- **Bend meshes live:** seas, long creatures, and water crowns that move every frame, with textures painted in code and nothing uploaded ([live surface guide](references/vfx-live-surface.md)). Best for short cutscenes, because it costs CPU every frame.
- **Draw textures:** white 4 × 4 flipbooks and sprite sheets in [PhotoCraft](#install-photocraft-optional) or Blender, without opening Studio.
- **Reuse a gallery:** select layers from your own `.rbxl` or `.rbxm` assets ([asset library guide](references/asset-library.md)).

The reference notes come from about 5,000 particle emitters in published effects, with measured examples for Hollow Purple, Explosion, and Lightning.

## Showcase

<table>
  <tr>
    <td colspan="2" align="center">
      <b>Energy collision</b><br>
      <img src="docs/showcase/energy-collision.webp" alt="A red and a blue energy orb charge, collide and explode into purple energy" width="100%"><br>
      <sub>An 8-second looping cinematic, built from a longer brief and a reference image.</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <b>Jaw shrine</b><br>
      <img src="docs/showcase/jaw-shrine.webp" alt="A jawed shrine rises in a red domain and a storm of cuts fills the arena" width="100%"><br>
      <sub>A domain ultimate: hand seal, rising shrine, and a storm of cuts.</sub>
    </td>
    <td width="50%" align="center">
      <b>Shadow puppets</b><br>
      <img src="docs/showcase/shadow-puppets.webp" alt="A naga shadow puppet hunts its foes on a lit cloth, then bursts out in full colour" width="100%"><br>
      <sub>A wayang kulit ultimate for R6: a naga hunts the foes on a lit cloth, then bursts out of it.</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <b>Sword slash</b><br>
      <img src="docs/showcase/slash.gif" alt="Sword slash" width="100%"><br>
      <sub>"Make a sword slash for my R15 basic attack, with a hit spark when it lands."</sub>
    </td>
    <td width="50%" align="center">
      <b>Explosion</b><br>
      <img src="docs/showcase/explosion.gif" alt="Explosion" width="100%"><br>
      <sub>"Make a huge finishing explosion, about 60 studs radius, with smoke and debris."</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <b>Lightning</b><br>
      <img src="docs/showcase/lightning.gif" alt="Lightning" width="100%"><br>
      <sub>"Make a purple lightning strike on the target, with camera shake and an impact frame."</sub>
    </td>
    <td width="50%" align="center">
      <b>Ground slam</b><br>
      <img src="docs/showcase/ground-slam.gif" alt="Ground slam" width="100%"><br>
      <sub>"Make a ground slam with a shockwave and debris that matches the floor."</sub>
    </td>
  </tr>
</table>

The four smaller effects were built by the skill from the prompt under them, in an empty test place, with no assets uploaded. Their textures come from a VFX pack that earlier versions of this skill bundled, or from Roblox's built-in textures. Each of the four can be replayed in Edit mode.

Energy collision goes further: its textures were [generated with Codex CLI](#set-up-codex-cli-for-generated-layers-optional) and cleaned up in PhotoCraft, and a custom Luau module plays it in world space during a playtest.

## Quick start

1. **Install the skill.** Run `git clone https://github.com/KanzeroG/roblox-vfx-animation.git ~/.claude/skills/roblox-vfx-animation` (see [Install the skill](#install-the-skill) for Windows and Codex).
2. **Connect Roblox Studio.** Open a test place and turn on Studio's MCP server ([Connect Roblox Studio](#connect-roblox-studio)).
3. **Ask for an effect.** Start a new session and type something like *"make a fire punch for my R15 character with a hit spark"*.

The skill plans the layers, builds them in your place, takes screenshots, and fixes what looks wrong. It then gives you a one-line command to replay the effect.

## Why I draw VFX in layers

Most AI image tools hand you one finished, full-colour picture. That works for a thumbnail. For a particle it doesn't: the colour is baked in, Roblox can't recolour it, and you can't separate the glow from the core.

So I split every texture into white layers: a hot core, the body, a thin rim and a soft glow. [PhotoCraft](#install-photocraft-optional) assembles them. It builds the 4 × 4 grid, keeps every layer pure white, blurs the glow and leaves a margin so no frame touches its cell edge. In Studio each layer gets its own emitter and its own `Color`. One slash sheet can then be a blue sword, a red claw or a green poison cut without redrawing anything.

The shapes come from two places, and I mix them all the time:

- **Slashes, claws and shards** are drawn from polygon points by a script (`scripts/photocraft/slash-gen.mjs`), because each frame has to line up with the next.
- **Painterly textures** come from Codex, one layer at a time. It draws the body once per stage. PhotoCraft derives the core and glow from it and masks every other layer to the body's shape so they stay aligned.

If you have both Claude Code and the Codex CLI, use both. Codex CLI can generate images, and that's where it earns its place: torn fire edges, smoky wisps, magic runes, anything with texture that would take hundreds of polygon points to fake. I let Claude plan the effect and build it in Studio, and hand the complex layers to Codex. Then PhotoCraft lines everything up.

The rule I keep coming back to: don't ask for the finished picture. Ask for the parts.

## Contents

- [Showcase](#showcase)
- [Quick start](#quick-start)
- [Why I draw VFX in layers](#why-i-draw-vfx-in-layers)
- [What you need](#what-you-need)
- [Install the skill](#install-the-skill)
- [Connect Roblox Studio](#connect-roblox-studio)
- [Install PhotoCraft (optional)](#install-photocraft-optional)
- [Set up Codex CLI (optional)](#set-up-codex-cli-for-generated-layers-optional)
- [Try it](#try-it)
- [Upload assets to Roblox (optional)](#upload-assets-to-roblox-optional)
- [Troubleshooting](#troubleshooting)
- [Contributing](#contributing)
- [Source and license](#source-and-license)

## What you need

| Tool | Required | Used for |
| --- | --- | --- |
| [Claude Code](https://code.claude.com/docs) or [Codex CLI](https://developers.openai.com/codex/cli) | Yes | Running the skill. |
| [Codex CLI](#set-up-codex-cli-for-generated-layers-optional) next to Claude Code | Optional | Generating complex texture layers (fire, smoke, runes). |
| [Roblox Studio](https://create.roblox.com/docs/studio/setup) with its built-in MCP server | For effects and animation | Building in your place and taking screenshots. |
| [Node.js](https://nodejs.org/) 18 or later | Yes | Animation, texture, and upload scripts. |
| [PhotoCraft](#install-photocraft-optional) | Optional | Drawing flipbook layers and sprite sheets. |
| [Blender](https://www.blender.org/download/) | Optional | Custom mesh shapes and rendered flipbooks. |
| [Aftman](https://github.com/LPGhatguy/aftman) and Lune | Optional | Searching your own `.rbxm` packs and running the Luau tests. |

## Install the skill

Clone the repository into your client's skill folder. Use both commands if you use both clients.

**Windows PowerShell**

```powershell
git clone https://github.com/KanzeroG/roblox-vfx-animation.git "$env:USERPROFILE/.claude/skills/roblox-vfx-animation"
git clone https://github.com/KanzeroG/roblox-vfx-animation.git "$env:USERPROFILE/.agents/skills/roblox-vfx-animation"
```

**macOS or Linux**

```sh
git clone https://github.com/KanzeroG/roblox-vfx-animation.git ~/.claude/skills/roblox-vfx-animation
git clone https://github.com/KanzeroG/roblox-vfx-animation.git ~/.agents/skills/roblox-vfx-animation
```

The first line of each block is for Claude Code and the second is for Codex.

Start a new session, then invoke `/roblox-vfx-animation` in Claude Code or `$roblox-vfx-animation` in Codex. The skill also loads by itself when you ask for a Roblox effect, animation, or VFX texture.

**Update** an existing install with `git pull` inside the skill folder. Back up any local changes first.

[Claude Code skills](https://code.claude.com/docs/en/skills) · [Codex skills](https://developers.openai.com/codex/skills)

## Connect Roblox Studio

Roblox Studio includes an MCP server. Follow the [Roblox Studio MCP guide](https://create.roblox.com/docs/studio/mcp) to enable it and connect Claude Code or Codex with Quick Connect.

1. Update Roblox Studio to the latest version.
2. Open the place you want to work in.
3. Enable the MCP server and connect your client as the guide describes.
4. Start a new client session so it loads the Studio tools.

The skill uses `execute_luau` to build and `screen_capture` to review. It also uses `get_console_output`, `start_stop_play`, `insert_asset`, `upload_image`, and `open_cloud_invoke` when they are available. Tool names can change between Studio releases. If a tool is missing, check the guide for its current name.

> [!WARNING]
> `execute_luau` runs code in the open place with your permissions. Work in a test place or keep a saved copy before you start.

## Install PhotoCraft (optional)

[PhotoCraft](https://github.com/storytold/photocraft) is a free, open-source image editor from ArtCraft. This skill uses it to assemble flipbook layers with its headless `photocraft-cli`. You only need it to draw textures or sprite sheets. Effects and animation work without it.

PhotoCraft is in early alpha, so commands and tool names may change between releases.

### 1. Download

| System | How to install |
| --- | --- |
| Windows | Download the installer from the [PhotoCraft releases page](https://github.com/storytold/photocraft/releases), or run `winget install --id ArtCraft.PhotoCraft -e`. |
| macOS | Download from the [releases page](https://github.com/storytold/photocraft/releases), or run `brew install --cask photocraft`. For the CLI alone, run `brew install photocraft-cli`. |
| Linux | Download the build for your system from the [releases page](https://github.com/storytold/photocraft/releases). |

Download only from the official releases page or a package manager. Check the file against the release's `SHA256SUMS.txt` when one is provided.

### 2. Find `photocraft-cli`

The CLI is installed with the app. Check that it runs:

```sh
photocraft-cli --help
```

On Windows the installer may not add it to `PATH`. Look for `photocraft-cli.exe` in the install folder, usually under `C:\Program Files\` or `%LOCALAPPDATA%\Programs\`. Use its full path in the next step.

### 3. Register the MCP server

Choose a work folder for the textures. PhotoCraft can only read and write inside the folders you grant.

**Claude Code**

```sh
claude mcp add photocraft --scope user -- "<path to photocraft-cli>" mcp --automation-read-root "<work folder>" --automation-write-root "<work folder>"
```

**Codex**

```sh
codex mcp add photocraft -- "<path to photocraft-cli>" mcp --automation-read-root "<work folder>" --automation-write-root "<work folder>"
```

Start a new session to load the `mcp__photocraft__*` tools. Without them, the skill can drive the CLI directly with `scripts/photocraft/mcp-client.mjs`. Set `PHOTOCRAFT_CLI` to the CLI's full path if it is not on `PATH`.

### 4. Test it

```sh
node scripts/photocraft/slash-gen.mjs steps.json vfx_output/sword_slash
node scripts/photocraft/mcp-client.mjs "<work folder>" steps.json
node scripts/photocraft/sheet-verify.mjs "<work folder>/vfx_output/sword_slash" 4
```

This draws a 16-frame sword slash as four white sheets (`slash_hot_core`, `slash_body`, `slash_rim`, `slash_glow`) and checks each one. The [PhotoCraft guide](references/vfx-photocraft.md) has the full workflow.

## Set up Codex CLI for generated layers (optional)

You only need this if you want generated texture layers. Effects, animation and polygon-drawn sheets work without it. Codex makes the images with OpenAI's image model on your ChatGPT plan, so there is no API key and no per-image bill.

1. Install it (needs Node.js):

   ```sh
   npm install -g @openai/codex
   ```

2. Log in. This opens a browser, so run it yourself:

   ```sh
   codex login
   ```

3. Check that it worked:

   ```sh
   codex login status         # should say "Logged in using ChatGPT"
   codex features list        # image_generation should be on
   ```

   If `image_generation` is off, your plan doesn't include image generation.

After that, ask for a generated layer ("make the fire body with Codex, then build the sheet in PhotoCraft") and the skill runs its bundled `scripts/codex-layer.mjs` for you. That script adds the layer rules (white on transparent, padding, no scenery) and can take the body as a reference so every layer lines up. Each image takes about 1 to 6 minutes. Plan the effect in Claude Code and let Codex make the complex layers. The [PhotoCraft guide](references/vfx-photocraft.md#generated-layers-from-codex-fixed-in-photocraft) has the full recipe.

On Windows, npm's global folder is sometimes missing from `PATH` in a fresh shell. If `codex` isn't found, add `%APPDATA%\npm` to `PATH`.

## Let a second AI review the effect (optional)

For an ability or showcase, the skill can record the effect and give the clip to a second AI that never saw the code. It scores the effect out of 100 and lists what looks weak. The skill fixes that and tries again, up to three rounds, and keeps the best version. You need [ffmpeg](https://ffmpeg.org/download.html) on `PATH` and one logged-in CLI: Claude Code (default), Codex, or Antigravity. Every round uses your own plan's quota. Say "skip the critic" to leave it out. See the [critic guide](references/vfx-critic.md).

## Try it

Copy one of these prompts into your client:

> Use the Roblox VFX Animation skill in my test place. Make a ground slam from this reference image. Use a brief flash, a widening shockwave, and debris that matches the surface. Leave an Edit-mode preview so I can inspect the effect.

> Make a purple lightning strike that hits the selected part, with a short camera shake and an impact frame.

> Give this NPC an idle, a walk, and a heavy two-handed sword attack. Wire them so the walk follows its speed.

> Draw a 4 × 4 sword slash flipbook in PhotoCraft as four white layers: hot core, body, rim, and glow.

For the best result, attach a reference image or a few still frames from a video, and name the place and the object the effect should play on.

## Upload assets to Roblox (optional)

Textures, meshes, and animations made outside Studio must be uploaded before they work in a live game. The skill supports two routes.

### Option A: Studio MCP with Open Cloud (recommended)

Recent versions of the Roblox Studio MCP server can call Open Cloud through your signed-in account, with the `open_cloud_invoke` tool. You do not need an API key. Follow [Use Open Cloud with the Studio MCP server](https://create.roblox.com/docs/studio/mcp-open-cloud):

1. Open a place that belongs to a **published** game you can manage.
2. In **Game Settings → Security**, turn on **Enable Studio Access to API Services**.
3. Click the **MCP** button at the bottom right of Studio and open **MCP Permissions**. Allow asset read and write only.
4. Add the folder that holds your textures (for example, the PhotoCraft work folder) as an approved upload folder.
5. Start a new client session, then ask the skill to upload the finished files.

Grant only the permissions you need. Broader Open Cloud permissions can publish to the live game or spend Robux. Try this in a test copy of your game first.

### Option B: Upload script with an API key

Use `scripts/upload.mjs`, which calls the [Open Cloud Assets API](https://create.roblox.com/docs/cloud/guides/usage-assets), when the Studio route is not available.

1. Create an API key at [Creator Hub → Open Cloud → API Keys](https://create.roblox.com/dashboard/credentials) with **Assets** read and write access.
2. Set the key and the creator in your shell:

   ```sh
   export ROBLOX_API_KEY="<your key>"
   export ROBLOX_USER_ID="<your user ID>"   # or ROBLOX_GROUP_ID for a group
   ```

3. Upload:

   ```sh
   node scripts/upload.mjs Decal vfx_output/slash_body.png "Slash Body"
   ```

Keep your API key out of the repository and out of the chat.

### Before you upload

- Every upload is moderated and permanent. Open Cloud cannot delete an asset, so upload only finished files.
- An animation plays in a live game only for the place's owner. Upload it under the user or group that owns the game.

## Troubleshooting

| Problem | What to check |
| --- | --- |
| The skill does not load | Confirm the folder name is `roblox-vfx-animation` and it contains `SKILL.md`. Start a new session. |
| Studio tools are missing | Confirm the Studio MCP server is enabled and the place is open, then start a new session. |
| The screenshot is blank | Focus the Studio viewport and frame the camera on the effect. |
| Changes to a module do not apply | Studio caches `require` results in Edit mode. Delete the ModuleScript and create a new one. |
| `photocraft-cli` is not found | Use the full path to the executable, or set `PHOTOCRAFT_CLI`. |
| `codex` is not found, or images fail | Add npm's global folder to `PATH`, then check `codex login status` and `codex features list`. |
| An asset does not load in your game | Its owner must grant access, or set it to Open Use. |
| `open_cloud_invoke` is missing or refused | Update Studio, publish the game, turn on API Services access, and grant asset permissions in MCP Permissions. |

Known engine and Studio MCP traps are listed in [references/engine-traps.md](references/engine-traps.md).

## Contributing

Issues and pull requests are welcome. When you add an engine trap or a recipe, say how you measured it in Studio. Run the tests from the skill folder before you open a pull request (Node 18+, ffmpeg, and Lune via `aftman install`):

```sh
lune run tests/emit-scale.luau
lune run tests/reaction.luau
node tests/animate-recipes.mjs
node tests/sheet-verify.mjs
node tests/critic.mjs
```

Each test also breaks its target on purpose and has to catch it. They don't replace looking at the effect in Studio.

## Source and license

Maintained by KanzeroG under the [MIT license](LICENSE). It includes MIT-licensed code whose notice is listed in [credits](CREDITS.md). PhotoCraft, Roblox Studio, and referenced Roblox assets keep their own licenses and terms.

---

<div align="center">

If this skill saves you time, please give it a ⭐. It helps other Roblox developers find it.

Made with ♥ by [KanzeroG](https://github.com/KanzeroG)

</div>
