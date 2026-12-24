# Pokemon: Synthesis — Switch & Variable Plan

The base game uses switches up to 1125 and variables up to 333. Synthesis owns
**switches 1126–1201** and **variables 334 and up**. Nothing in the base game's maps or
common events touches these IDs.

This file is the registry. Every Synthesis ID that a JSON file sets or reads must be
listed here, and `tools/validate_paths.rb` checks the injected maps against the tables
below (read-never-set, an ID not listed here, an ID the maps use differently).

"Set at" / "Read at" give the map, event and page. Status: **live** (set and read),
**set only** (recorded for later dialogue, nothing reads it yet), **planned** (allocated,
nothing sets it yet), **retired** (do not reuse without updating this file).

---

## Path Switches (The Fork)

| ID | Name | Set at | Read at | Status |
|----|------|--------|---------|--------|
| 1130 | `SYNTH_FORK_CHOSEN` | Silph 11F, Map 757 E4 P0 (both battle-won branches) | Map 152 E92 P1 (Sabrina post-Silph branch) | live |
| 1131 | `SYNTH_GIOVANNI_PATH` | Map 757 E4 P0: ON in the "I'll go for the Master Ball." branch, OFF in "I'll fight Giovanni." | Map 757 E10, Map 221 E2 (Blaine gym) and the path-branched story beats | live |

**Logic:** `1130 ON + 1131 OFF` = Oak Path (player fought Giovanni). `1130 ON + 1131 ON` =
Giovanni Path (player fought Archer and took the Master Ball). Story beats after Silph
branch in-page with `111 [0, 1131, 0]` (the third parameter is mandatory: 0 = "is ON").

The fork is on **Map 757**, the 11F the 7F warp pad (Map 665 E4) sends the player to.
Map 807 is a sealed copy of 11F and is left vanilla.

---

## Positional Choice Switches

| ID | Name | Set at | Read at | Status |
|----|------|--------|---------|--------|
| 1132 | `SYNTH_MISTY_REFORMIST` | Map 4 E3 P0 ("You're right -- reform needed") | - | set only |
| 1133 | `SYNTH_MISTY_CAUTIOUS` | Map 4 E3 P0 ("The League knows best") | - | set only |
| 1134 | `SYNTH_NUGGET_JOINED` | Map 8 E12 P1, Map 8 E16 P0 (Nugget Bridge) | - | set only |
| 1135 | `SYNTH_FUJI_BAN` | Fuji's question, Pokemon Tower F7, Map 469 E6 P0 ("Ban it.") | Map 187 E13 P0 (Mansion Blaine) | live |
| 1136 | `SYNTH_FUJI_FREE` | Map 469 E6 P0 ("Free for everyone.") | Map 187 E13 P0 | live |
| 1137 | `SYNTH_FUJI_OVERSIGHT` | Map 469 E6 P0 ("Better oversight.") | Map 187 E13 P0 | live |
| 1138 | `SYNTH_FUJI_UNSURE` | Map 469 E6 P0 ("I don't know anymore.") | Map 187 E13 P0 | live |
| 1139 | `SYNTH_ARIANA_ALLY` | not built | - | planned |

Fuji asks his question once, in the Pokemon Tower F7 rescue (Map 469 E6 P0, the page that
gives the Poke Flute; it then sets its self switch A, so the re-talk page P1 takes over).
The Tower F2 Fuji/rival cutscene (Map 401 E10/E12) is not the carrier: both pages need a
self switch A that nothing sets in 6.x. A player who skips the Tower sees the Mansion's
"no Fuji answer" fallback.

---

## Flavor Choice Switches

| ID | Name | Set at | Read at | Status |
|----|------|--------|---------|--------|
| 1140 | `SYNTH_OAK_WHY_PROTECT` | not built (`pallet_town.json` notes describe it; no block sets it) | - | planned |
| 1141 | `SYNTH_OAK_WHY_EXPLORE` | not built | - | planned |
| 1142 | `SYNTH_OAK_WHY_STRENGTH` | not built | - | planned |
| 1143 | `SYNTH_OAK_WHY_UNSURE` | not built | - | planned |
| 1144 | `SYNTH_SURGE_AGREED` | Map 24 E2 P0 ("Yes, sir.") | - | set only |
| 1145 | `SYNTH_SURGE_DISAGREED` | Map 24 E2 P0 ("No. I don't.") | - | set only |
| 1146 | `SYNTH_SURGE_COMPLICATED` | Map 24 E2 P0 ("It's more complicated than that.") | - | set only |
| 1147 | `SYNTH_VROAD_TRUST` | Route 22 rival, Map 171 E7 P0 (option 1: "I trust you." / "Maybe you're right -- but I need to try.") | - | set only |
| 1148 | `SYNTH_VROAD_CHALLENGE` | Map 171 E7 P0 (option 2: "I'll come take it." / "You can't stop me.") | - | set only |
| 1149 | `SYNTH_VROAD_MIRROR` | Map 171 E7 P0 (option 3: "You sound like him." / "This is different and you know it.") | - | set only |

The "Victory Road" conversation (Encounter 10 in `docs/blue_dialogue_track.md`) is carried
by the Route 22 rival event, Map 171 E7, because the injector cannot add an event inside
Victory Road.

---

## Gym Leader Answer Switches

Each of these gym leaders asks one question after the badge. The variable records the
answer (1–3); the switches mirror it. They were first allocated on top of story switches
(1147–1158, var 344) and were moved here on 2026-11-27. Nothing read the old IDs except
Koga's 1153, which made the Mansion think the player already knew about Mewtwo.

| ID | Name | Set at | Answer |
|----|------|--------|--------|
| 1161 | `SYNTH_ERIKA_UNDERSTAND` | Erika, Map 542 E9 P0 | "I understand." |
| 1162 | `SYNTH_ERIKA_FRONT` | Map 542 E9 P0 | "The Game Corner is a front." |
| 1163 | `SYNTH_ERIKA_NOT_MY_BUSINESS` | Map 542 E9 P0 | "It's not my business." |
| 1164 | `SYNTH_SABRINA_FEAR` | Sabrina, Map 152 E92 P1 (post-Silph branch) | "Fear." |
| 1165 | `SYNTH_SABRINA_RESPONSIBILITY` | Map 152 E92 P1 | "Responsibility." |
| 1166 | `SYNTH_SABRINA_PROTECTING` | Map 152 E92 P1 | "You were protecting it." |
| 1167 | `SYNTH_KOGA_STRENGTH` | Koga, Map 479 E1 P0 | "Yes. Strength is what matters." |
| 1168 | `SYNTH_KOGA_PRINCIPLES` | Map 479 E1 P0 | "No. Principles matter more." |
| 1169 | `SYNTH_KOGA_NOT_SIMPLE` | Map 479 E1 P0 | "It's not that simple." |
| 1170 | `SYNTH_BLAINE_CAPTURE` | Blaine, Map 221 E2 P0 | "It should be captured." |
| 1171 | `SYNTH_BLAINE_LEAVE` | Map 221 E2 P0 | "It should be left alone." |
| 1172 | `SYNTH_BLAINE_UNSURE` | Map 221 E2 P0 | "I don't know yet." |

All twelve are **set only**. Sabrina's question sits inside `if 1130 ON`; before the
renumbering it sat inside `if 1152 ON`, a switch only her own third answer could set, so
the question never appeared.

---

## Story Progression Switches

| ID | Name | Set at | Read at | Status |
|----|------|--------|---------|--------|
| 1150 | `SYNTH_VISITED_LAVENDER` | - | - | planned |
| 1151 | `SYNTH_TOWER_COMPLETE` | - | - | planned |
| 1152 | `SYNTH_SILPH_COMPLETE` | - | - | **retired**: use 1130, which both fork branches set |
| 1153 | `SYNTH_MEWTWO_KNOWN` | Map 187 E13 P0 (Mansion Blaine) | Map 187 E13 P0 | live |
| 1154 | `SYNTH_OAK_CONFESSION` | - | - | planned |
| 1155 | `SYNTH_MANSION_JOURNALS` | Map 187 E13 P0 | - | set only |
| 1156 | `SYNTH_CHAMPION_DEFEATED` | - | - | **retired**: base switches 425 (Champion beaten) and 12 (Hall of Fame) record it |
| 1157 | `SYNTH_CAVE_ENTERED` | - | - | planned |
| 1173 | `SYNTH_MASTERBALL_RECEIVED` | Giovanni path: Silph 11F, Map 757 E4 P0 (after Archer). Oak path: Champion, Map 328 E2 P5-P8 (the rival's hand-over after his first loss) | the same places (each grant sits inside "if 1173 OFF") | live |
| 1173 note | | **One Master Ball.** These are the only two grants; `validate_paths` (check `masterball`) fails on any other Master Ball grant and on a path with none. The other vanilla grants give base-game items instead (`dialogue_changes/master_ball_one.json`). | | |
| 1160 | `SYNTH_FUCHSIA_RIVAL_SEEN` | Fuchsia rival, end of Map 472 E76 P4 | condition of Map 472 E76 P5 (empty page that retires the scene) | live |
| 1174 | `SYNTH_FUCHSIA_RIVAL_ARMED` | Fuchsia Pokemon Center door, Map 472 E18 P0, when 1130 is ON; cleared at the end of E76 P4 | condition of Map 472 E76 P4 (the Encounter 9 scene) | live |
| 1175 | `SYNTH_EPI_OAK` | Hall of Fame, Map 341 E2 P0 (1131 OFF, unless 1179); cleared by Oak's closing line (Map 77, Map 551, Map 552, Map 593, Map 659: Oak E7 appended page 3) | lab Oak E7 appended pages 1-2 (Maps 77/551/552/593/659); Pallet rival Map 42 E45; Mewtwo narration Map 324 E2 P0 | live |
| 1176 | `SYNTH_EPI_GIO` | Hall of Fame, Map 341 E2 P0 (1131 ON, unless 1179); cleared by the closing line at the cave mouth (Map 106 E16 P3) | lab Oak E7 appended page 4 (Oak absent); Pallet rival Map 42 E46 P1-P2; Route 4 Oak Map 106 E16; Mewtwo narration Map 324 E2 P0 | live |
| 1177 | `SYNTH_EPI_A_DONE` | end of Oak's lab scene (Map 77, Map 551, Map 552, Map 593, Map 659: Oak E7 appended page 1); cleared with 1175 by the closing line | lab E7 appended pages 2-3; Map 42 E45 | live |
| 1178 | `SYNTH_EPI_MEWTWO_DONE` | Map 324 E2 P0 after the Mewtwo battle (caught or won), only while 1175 or 1176 is ON | lab E7 appended page 3 (Oak path closing); Map 106 E16 P3 (Giovanni path closing) | live |
| 1179 | `SYNTH_EPI_CLOSED` | either closing line (Map 77, Map 551, Map 552, Map 593, Map 659: Oak E7 appended page 3; Map 106 E16 P3) | Hall of Fame Map 341 E2 P0 (the epilogue never restarts) | live |
| 1180 | `SYNTH_EPI_GIO_AFTER` | closing line at the cave mouth, Map 106 E16 P3 | Pallet rival by the sea, Map 42 E46 P3-P4 (after-cave lines) | live |
| 1175 note | | **Epilogue** (`dialogue_changes/epilogue.json`, draft v2 A-F). Each scene plays once; a re-talk shows its last box (self switch A/B on the new events, 1177 for the lab, self switch D on Mewtwo for the narration). | | |

---

## Variables

| ID | Name | Set at | Status |
|----|------|--------|--------|
| 340 | `SYNTH_OAK_CHOICE` | not built | planned |
| 341 | `SYNTH_FUJI_CHOICE` | Map 469 E6 P0 (1=ban, 2=free, 3=oversight, 4=unsure) | set only |
| 342 | `SYNTH_MISTY_CHOICE` | Map 4 E3 P0 (1=reform, 2=caution, 3=undecided) | set only |
| 343 | `SYNTH_SURGE_CHOICE` | Map 24 E2 P0 (1=agree, 2=disagree, 3=complicated) | set only |
| 344 | `SYNTH_VROAD_CHOICE` | Map 171 E7 P0 (the option number, 1-4, on either path) | set only |
| 345 | `SYNTH_SABRINA_CHOICE` | Map 152 E92 P1 (1-3) | set only |
| 346 | `SYNTH_KOGA_CHOICE` | Map 479 E1 P0 (1-3) | set only |
| 347 | `SYNTH_BLAINE_CHOICE` | Map 221 E2 P0 (1-3) | set only |
| 348 | `SYNTH_ERIKA_CHOICE` | Map 542 E9 P0 (1-3); was 344 until 2026-11-27 | set only |

---

## Switch Dependency Map

```
SYNTH_FORK_CHOSEN (1130)
├── Required for: Sabrina's post-Silph branch
└── SYNTH_GIOVANNI_PATH (1131)
    ├── OFF (Oak Path) → Giovanni fight aftermath, rival has Ball
    │   ├── Fuchsia rival: "hope" vs "action" conversation
    │   ├── Viridian Giovanni: sneers, hopes rival succeeds
    │   ├── Route 22 (Victory Road conversation): rival explains reform plan
    │   └── Champion: rival holds Ball, idealist-gone-far
    └── ON (Giovanni Path) → Archer fight, player has Ball
        ├── Fuchsia rival: wary of player, Giovanni mirror
        ├── Viridian Giovanni: furious player took "his" Ball
        ├── Route 22 (Victory Road conversation): rival will stop player
        └── Champion: rival as last line of defense

SYNTH_NUGGET_JOINED (1134) + SYNTH_FUJI_* (1135-1138)
└── Determines: SYNTH_ARIANA_ALLY (1139) at Silph Co. (not built)

SYNTH_MEWTWO_KNOWN (1153)
└── Gates: Mansion Blaine's dialogue (Map 187 E13)
```

---

## Free Range

Switches 1126–1129, 1158–1159 and 1181–1201, and variables 334–339 and 349 up, are free.
Allocate here first, then use.
