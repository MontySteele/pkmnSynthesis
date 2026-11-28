# Handoff: fix/story-paths (2026-11-28)

State of the branch for whoever picks it up next, including a Mac-side session.
Nothing here is merged to `main`. No release or mobile package has been built from it.

## What the branch fixes

- **The story fork was never offered.** It had been injected into Map 807, a copy of
  Silph Co. 11F that the 7F warp pad never reaches. It now lives on Map 757.
- **The path switch (1131) now drives the rest of the story**: Fuchsia rival, Mansion
  Blaine, Viridian Gym, Route 22, Lance, Champion, Hall of Fame and a playable epilogue.
- **One Master Ball.** Giovanni path: at Silph after Archer. Oak path: from the rival
  after the Champion fight. Every other source gives another reward.
- **Fuji's question** is asked and its answer is read later by Blaine.
- **Erika's gym text** moved from a dead map to the live gym (Map 542).
- **Starter labs**: Pallet lab text ported to the alternate starter labs where the
  original text matches. See "Known gaps".
- **Tooling**: the injector fails loudly, the game clone is pinned to upstream commit
  064a0966 (6.4.5), `--inject` clones when `game_data/` is missing, validators run in CI,
  and `tools/harness/` can play the game from the command line.

## What was played, and how

An agent played every scene in the table through `tools/harness/` on Windows, on both
paths, from scenario scripts that set the starting state and then drive the scene with
real input. Scenarios are in `tools/harness/scenarios/`.

| Scene | Result |
|---|---|
| Silph fork on the real 7F -> 11F route, both choices, wins and losses | pass |
| Former Master Ball sources | pass |
| Fuchsia rival | pass |
| Mansion Blaine | pass |
| Fuji's question, all four answers | pass |
| Viridian Gym | pass |
| Route 22 rival | pass |
| Lance | pass |
| Champion, Hall of Fame, credits, waking at home | pass |
| Epilogue, both paths, capture and defeat | pass |
| Erika (after a fix) | pass |
| New-game lab scene, Kanto set and custom set | pass |

### Continuous story run (2026-11-28)

One running game per path, from Fuji's question to the end of the epilogue, through the
`story_continuous` scenario. No Synthesis switch or variable was set by hand: each scene
inherited its state from the scene before it. Travel, party levels, two badges and the
Viridian Gym door switch (287) were set by hand between scenes.

Both paths finished with the right lines and exactly one Master Ball. The run found one
bug, now fixed: Blaine's gym post-battle branch read the path switch inverted.

Not played in that run:

- Nothing: a follow-up run played the Giovanni cave-mouth scene on foot, the Oak-path
  Blaine gym and Oak's two postgame talks. Oak at the cave mouth could be walked past;
  the cave door now starts his scene until it has played (commit 64c5e20).

Never played: a run from a new game to Fuji; the naming and outfit screens; the Johto,
Hoenn, Sinnoh and Kalos labs; the Champion rematch post-battle pages.

## Known gaps

- **The epilogue cannot be finished straight after the credits.** Cerulean Cave is only
  reached by climbing a waterfall, and the base game allows Waterfall at 9 badges (the
  first Johto badge) or with the Jetpack. Both epilogue paths send the player to the
  cave with 8 badges. Open decision for the owner.
- **Alternate starter labs show a mix** of mod and base-game lines. Oak's opening and
  his fusion speech have no counterpart there. The Kanto starter set gives the full intro.
- **Long boxes**: 172 were split. 20 still run to four rows (listed as known-open by the
  `boxlen` check in validate_paths), and a few Mansion and Fuchsia boxes break mid-sentence.
- **Lance** says "My Normals are not simply strong" and then "My dragons gave everything."
- **Blaine's post-battle boxes** have no speech bubble.
- **Silph 6F worker**: his second line repeats the item ball's text.
- **Giovanni path, losing to Archer**: switch 1131 stays on.
- **validate_paths** lists Maps 469 and 77 as unreachable. That is a false report: its
  model ignores the Silph Scope switch.

## To check on a Mac (Empo for Mac)

A first Mac run on an earlier commit passed: boot, a battle, save across a quit, real
fusion sprites. Still open:

1. `./build_and_launch.sh --inject` on a fresh clone now fetches the game itself. Confirm.
2. **Update over a save.** Save in Empo, import a newer build of the game, and confirm
   Continue still loads. This decides whether a fix can be shipped mid-playthrough.
3. Audio, a wild battle, the Pokedex, and the party screen after a reload.
4. The first Mac run saw a "where did you download the game" survey that exits on
   "Other". No such survey exists in the 6.4.5 game data. Find out what showed it.
5. The black band on the right indoors: compare with the base game.

## iPhone install (free route)

One-time, from a Mac: install SideStore with iloader over USB, install LocalDevVPN on the
phone, install Empo in SideStore, import the game folder (it must contain `Game.exe` and
`Data/`). Weekly, on the phone: Wi-Fi on, LocalDevVPN on, open SideStore, Refresh All.
Never delete Empo: the game and saves live inside it. A pairing file that expires needs
the Mac again. Empo needs iOS 17 or later; the game is about 2 GB.

## Before a release build

- Decide the open wording items above.
- Decide how the player reaches Cerulean Cave for the epilogue (see Known gaps).
- Build the package only after that (`--mobile` is the JoiPlay/Android package; Empo
  takes the plain `game_data/` folder without `.git` and `.originals`).
