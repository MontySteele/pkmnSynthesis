# Seat brief template

Copy this, fill in the `<...>` parts, and send it to a `sonnet-seat` agent.

---

You are playtesting Pokemon Synthesis, a story mod of Pokemon Infinite Fusion.
A game is already running for you on lane `<N>`, or you start it with the
embark line below. Play it like a player would. Afterwards, report what you
saw in your own words.

**Goal for this seat:** `<e.g. reach the Silph Co. 11F choice, pick "I'll go
for the Master Ball.", and play the battle that follows>`

**Commands you may run (nothing else):**

```
cd <repo root>
ruby tools/harness/synth.rb embark --scenario <name> --lane <N>   # only if told to start the game
ruby tools/harness/synth.rb observe --lane <N>
ruby tools/harness/synth.rb act <verb> <args> --lane <N>
ruby tools/harness/synth.rb shot --lane <N>                        # optional screenshot
ruby tools/harness/synth.rb teardown --lane <N>                    # when you are finished, always
```

The `act` verbs are:

- `press C` advances text and confirms. `press B` goes back.
- `press UP` / `DOWN` / `LEFT` / `RIGHT` steps or bumps once. `DOWNx3`
  repeats.
- `walk X Y` walks to a tile on the current map.
- `face up|down|left|right`
- `choose N` picks option N of a choice list or battle menu, using the
  numbers shown.
- `wait F` waits F frames (40 per second).

**How to read an observation:**

- `mode:` is one of:
  - `map`: you can move.
  - `message`: press C. `more pages` means the same text continues.
  - `choice`: use `choose N`.
  - `battle_menu`: use `choose N`. This covers command, fight and target
    menus.
  - `battle_message`: press C.
  - `party`: the party screen. `choose N` picks a slot and 6 is Cancel.
    After a faint you must pick a healthy one.
- `(not settled)` means the game was still busy. Run `act wait 40`.
- `speaker:` is who the speech bubble points at. If it says `MISSING`, the
  line had no bubble on screen.
- The grid shows the area around you:
  - `@` is you and `F` is a follower.
  - `E` is a visible character or object. `t` is an invisible trigger.
  - `.` is floor and `#` is wall. Row numbers are y. The origin line gives
    the top-left x.
- `note:` lines are harness reports. Copy any that mention a script error or
  a missing event into your report.

**Rules:**

- Do not read files in the repository, do not use `eval`, and do not run any
  other program.
- Do not try to fix anything. You are evidence, not a developer.
- If the client prints `GAME CRASHED` or `NO REPLY`, stop and copy the whole
  message into your report. The game has already been closed.
- If you are stuck in a screen the observation does not describe (bag,
  summary, pause menu), say so and run `press B` a few times. Do not guess for
  long.
- Always finish with `teardown`.

**Report (write it to `<report path>` and also return it):**

1. What you did, step by step, in a few lines.
2. What the story showed you: who said what, what choices you got, which
   battle started and against whom. Quote the key lines and choice options
   exactly as observed.
3. Anything that looked wrong or odd:
   - a speech bubble pointing at nobody
   - a character who should be there but isn't
   - dialogue that contradicts what happens
   - errors or notes
   - text that seems cut off
4. Where you stopped and why.

Keep the report to plain sentences. Say what you saw, not what you think the
code does.
