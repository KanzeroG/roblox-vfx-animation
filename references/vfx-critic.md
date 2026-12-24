# Independent critic for Roblox VFX

Read this in the Review step of an effect that has to look finished: an ability,
an ultimate, a showcase, or anything the user asked to make "keren" or
trailer-ready. Skip it for a texture-only request, a small tweak, or when the
user says to skip the critic.

You know what every layer was meant to do, so you see the intention in a weak
frame. `scripts/critic.mjs` gives the recording to a second AI that has never
seen the code, the plan or your earlier scores. It returns points per part, the
worst issues with the time they show, and what a fix must not lose.

## Before the first round

- Do your own pass first ([vfx-polish.md](vfx-polish.md)). A missing texture or a
  camera pointing the wrong way wastes a round.
- Tell the user that each round uses their own Claude, Codex or Antigravity
  quota, and that you plan up to three. Fewer is fine if they say so.
- Get a clip. With the Studio MCP, start a playtest, call `video_capture` with
  `is_start = true`, trigger the effect, let it fade out completely, then stop.
  The result lists the video's path. Use the player's camera, with the caster and
  target in frame: an effect can look clear close up and fall apart at gameplay
  distance. Keep the Studio window uncovered. A clip the user recorded works too.
- Look at the first sheet before you spend the next round. The critic only reports
  that something is missing, and the cause can be the recording. In one test an
  `AlwaysOnTop` BillboardGui glow was on in the game but absent from the video, and
  a caster far from any player was removed by `StreamingEnabled`. Turn
  `AlwaysOnTop` off, and set a demo rig's `ModelStreamingMode` to `Persistent`.
- No clip? Save 6 to 12 stills of the beats in one folder, numbered in order, and
  pass the folder. The critic then judges motion from the stills, so check the
  timing yourself.

## A round

```sh
node SKILL_DIR/scripts/critic.mjs clip.mp4 --out vfx_review/frost_grab \
  --start 2.4 --end 5.0 --save src/FrostGrab \
  --brief "Frost chain grab, cold blue on a dark arena. The chain should feel heavy."
```

- `--start` and `--end` cut to the effect. Eighteen frames over 2.6 s show the
  beats. Over a 20 s clip they miss them. For a long cinematic, run one review
  per beat into its own folder, or raise `--frames` to 36.
- `--brief` says what the viewer should see, in the user's words. Leave out how it
  was built and what you fixed since the last round, and use the same brief,
  frames and camera every round. Otherwise the scores cannot be compared.
- `--ref` adds a reference image when the user gave one.
- `--save` copies this version's source into the round, so a worse later version
  can be undone. For an effect that lives only in Studio, export its Luau or
  build JSON to a file first.
- `--critic codex` or `--critic agy` uses another CLI. The default is Claude. AI
  judges tend to favour work from their own model
  ([study](https://arxiv.org/abs/2604.06996)), so a critic from another maker is
  the more independent choice, though not always a harsher one. Offer it, and use
  it only when the user agrees, because it sends the frames to that service. Stay
  with one critic for all rounds: one clip got 62 and 59 from Claude, 70 from
  Codex and 68 from Antigravity.
- It can take from 20 seconds to several minutes, so run it in the background.

## Between rounds

1. Check each issue against the sheets in `round-N`. The critic sees stills, so it
   can misread a beam as a crack or miss what happens between two frames. Drop an
   issue you can show is wrong, and say so in the report.
2. The user's notes and the brief outrank the critic. If they asked for a huge
   flash, "the flash is too big" is not an issue.
3. Fix the top one to three issues, at the layer that causes them. Changing
   everything at once hides which change helped. Protect the `keep:` lines.
4. Record again with the same camera and timing, and run the next round into the
   same `--out` folder.

Stop after three rounds, or earlier when the remaining issues are taste or the
score has stopped rising. The points are a noisy opinion: the same clip scored 62
and then 59 with the same critic (2026-12-24). Treat a difference under about 5
as a tie and compare the two rounds' sheets yourself. A full run on a new cutscene
went 48, 55, 61, and the sheets improved in the same order.

## Finish

`node SKILL_DIR/scripts/critic.mjs best vfx_review/frost_grab` prints every score
and the best round. If that is not the last one, put its `source` folder back,
rebuild the effect, and check that it plays. Then report the first and best scores,
what changed, and any issue you left. A score is the critic's opinion, so never
present it as proof that the effect is good. Offer the sheets so the user can judge.

Keep the review folder out of the game's repository unless the user wants it.
