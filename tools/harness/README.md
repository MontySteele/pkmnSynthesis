# Play harness

Boots the injected game in `game_data/` and lets an agent play it through
two shell commands, `observe` and `act`. Two parts:

- `SynthBridge.rb` is the in-game half. `synth.rb embark` copies it to
  `game_data/Data/Scripts/998_SynthBridge/`, and `teardown` removes it. It does
  nothing unless `SYNTH_BRIDGE_DIR` is set. When it is set, the title screen is
  skipped, a scenario script is run, the game is driven by file IPC in the lane
  dir, and saves never touch `%APPDATA%`: the save folder is redirected to
  `<lane>/appdata/` and save writes are no-ops.
- `synth.rb` is the host client (Ruby 3+/4, stdlib only).

## Commands

Run all commands from the repo root. Add `--lane N` to any of them, or set
`SYNTH_LANE` (the default is 1). Add `--json` to get the raw observation.

```
ruby tools/harness/synth.rb embark --scenario silph_fork   # launch, wait for boot (up to 5 min), print obs
ruby tools/harness/synth.rb observe
ruby tools/harness/synth.rb act press C            # buttons: C/USE, B/BACK, A/ACTION, UP DOWN LEFT RIGHT; "DOWNx3 C"
ruby tools/harness/synth.rb act walk 19 21         # BFS path on the current map, stops if an event starts
ruby tools/harness/synth.rb act face up
ruby tools/harness/synth.rb act hold up 20         # hold a direction N frames: bumps doors and other touch events
ruby tools/harness/synth.rb act choose 1           # message choice, or battle menu / fight / target index
ruby tools/harness/synth.rb act wait 60            # frames (40 per second)
ruby tools/harness/synth.rb act speed 80           # frame rate 20..240
ruby tools/harness/synth.rb shot                   # PNG in <lane>/shots/
ruby tools/harness/synth.rb eval '$game_switches[1131]'   # ADMIN ONLY, never for seats
ruby tools/harness/synth.rb teardown
```

Every `act` waits until the game settles in one of these modes: `map`,
`message`, `choice`, `party`, `battle_menu`, or `battle_message`. It gives up after
about 40 s of game time and then reports `(not settled)`. If you see that,
run `act wait 40`.

In observations:
- `more pages` means the box is showing part of a long text, and C shows the
  next page.
- `speaker` is the event the speech bubble points at. `MISSING event N` means
  the bubble targets an event that is not on the map.
- `note:` lines report harness events, such as a walk being interrupted, and
  script errors that the game survived (a real player would see a popup).

## Lanes

Each lane is `.harness/lane<N>/` (gitignored). It is wiped on `embark` and
holds `pid.txt`, `cmd.txt`/`resp.json` (IPC), `bridge.log`, `client.log`,
`crash.txt`, `errors.txt`, `appdata/` and `shots/`. `embark` refuses to start
while another lane's game is running, unless `SYNTH_ALLOW_PARALLEL=1` is set.

Process safety:
- `teardown` and crash handling kill only the pid recorded in the lane.
- They first check that the pid's executable is this repo's
  `game_data\Game.exe`.
- Nothing is ever killed by image name.

## Crashes and hangs

An uncaught script error is written to `crash.txt`, and the game exits by
itself, so mkxp-z's modal box never appears. The client prints `GAME CRASHED`
with the contents of `crash.txt`.

If there is no reply within 90 s (`--timeout N` changes this) and the game is
still running, the client reports `NO REPLY` and kills that pid.

## Scenarios

- `silph_warp` is the real route. You start on Silph 7F (map 665) beside the
  warp pad, with switch 825 ON and no partner. Step on the pad with
  `act walk 4 8`. In the current data the pad lands on map 757 (10,15). There,
  Blue stops you at (18,27), you battle him, and he joins you. Giovanni's room
  is the vanilla one. Params: `map`, `x`, `y`, `dir`.
- `silph_fork` is the harness and fork proof. You start in the boardroom
  where the pad lands, with Blue already partnered. Walk to the fork trainer
  (`act walk 19 27` then `act walk 19 21` on 807) and choose.
  - The default is `--param map=807`, where the fork is injected today. 807's
    elevator area cannot reach the boardroom, and no warp goes there.
  - Use `--param map=757` once the fork is ported. 757's fork trainer is at
    (18,20).

Pass params with `embark ... --param key=value`. They reach the scenario as
`SynthBridge.param(:key, default)`, and the default's type decides how the
value is converted.

## Adding a scenario

Create `scenarios/<name>.rb`. It is evaluated inside the game at
TOPLEVEL_BINDING before the first map frame. Start it with
`SynthBridge.new_game(map_id, x, y, dir, name)`, then set up the party (e.g.
`pbAddPokemonSilent(:SPECIES, level)`), badges, switches, variables, partner
and followers with the game's own helpers. To reuse shared setup, put it in
`scenarios/_name.rb` and call `SynthBridge.include_scenario("_name")`, as with
`_silph_party.rb`. `silph_fork.rb` is the model.

Keep scenarios honest: set the state the real run-up would have set, then let
the seat walk into events. Don't call the event under test.

## Known limits

- The party screen is observable as `mode: party`:
  - `choose N` picks slot N, and 6 is Cancel.
  - A "Do what with X?" list follows as a normal choice.
  - In battle, the "Will you switch?" party screen accepts Cancel. The forced
    switch after a faint does not.
- The bag, summary, pause menu, shops, naming screens and other custom UI are
  not described. If you land in one, press B.
- The map grid marks walkability only. It does not show ledges, water or
  per-direction passability. `walk` uses the game's own `passable?`, so it is
  the authority.
- Text is the whole message, not the visible page.
- Battles may fetch sprites from the game's server, which is the game's own
  behaviour.
- The window opens on the desktop. It keeps ticking unfocused and minimised,
  and no mkxp config is needed.
- One game at a time by default. Lanes exist to keep runs isolated, not to
  run them in parallel on this machine.
