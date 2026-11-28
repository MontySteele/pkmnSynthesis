# Saffron City & Silph Co. — Narrative Plan

## Phase 3: Crisis — "The Breaking Point" (MANDATORY NARRATIVE GATE)

---

## Creative Direction (Revised)

**Sabrina as Prophet/Test.** Sabrina foresaw the player's journey as the deciding factor between Oak's and Giovanni's ideals. She knew the player would come at this pivotal moment. She is the player's "test" — to see if they have what it takes to live up to their fate.

Key principles:
- Sabrina's prescience isn't just about sensing Mewtwo — she foresaw the player specifically
- Her gym challenge IS the test: "I saw you coming. I need to know if you're ready."
- She justifies opening up because she already knows the player's importance
- This gives her dialogue a weight and authority that goes beyond typical gym leader exposition
- Post-battle, she should confirm the path the player has chosen and warn of what's ahead

---

## 1. Overview

Saffron City is the most important area in the game. Everything before it is buildup; everything after it is consequence. This is where the Rocket arc climaxes, Giovanni's identity is revealed, the Master Ball enters play, and the player makes THE FORK: the single choice that defines the rest of the game.

**Narrative stakes:**
- Team Rocket has occupied Saffron City and seized Silph Co. to get the Master Ball prototype — the only device capable of capturing Mewtwo.
- The player and rival infiltrate Silph Co. together.
- Rocket propaganda hammers a single message: "Mewtwo could wake up any day." It is fear-based, and it is not entirely wrong.
- The Silph Co. president reveals the Master Ball's existence.
- Ariana can be turned or must be fought, depending on earlier player choices.
- Archer flees with the Master Ball. The player chooses: fight Giovanni, or chase the Ball.
- Two completely different post-fork scenes play out.
- Oak arrives and reveals the full Mewtwo story.
- Sabrina emerges from isolation, confirming she can sense Mewtwo.

**Tone:** Urgent, chaotic. The game stops being about exploration and becomes about crisis. Saffron is a city under martial law. NPCs are afraid. The atmosphere should feel like occupied territory.

**Estimated word count:** 15,000-20,000 words for this area alone (per story bible). This is by far the largest single dialogue effort in the game.

---

## 2. Map Inventory

### Saffron City Exterior & Buildings

| Map ID | Name | Text Events | Notes |
|--------|------|-------------|-------|
| 108 | Saffron City (main) | 38 | Primary overworld. Many "Rock Et" (Rocket) NPCs. Blue/rival event (73). |
| 120 | Saffron City | 5 | Secondary exterior area |
| 141 | Saffron City | 5 | Secondary exterior area |
| 153 | Saffron City | 8 | Secondary exterior area |
| 156 | Saffron City | 5 | Secondary exterior area |
| 180 | Saffron City | 2 | Minor area |
| 182 | Saffron City | 8 | Secondary area |
| 183 | Saffron City | 7 | Secondary area |
| 184 | Saffron City | 7 | Secondary area |
| 194 | Saffron City | 7 | Secondary area |
| 196 | Saffron City | 5 | Secondary area |
| 199 | Saffron City | 7 | Secondary area |
| 200 | Saffron City | 14 | Larger secondary area |
| 232 | Saffron City | 4 | Minor area |
| 772 | Saffron City | 2 | Minor area |
| 803 | Saffron City | 2 | Minor area |
| 110 | Saffron Hotel | 5 | |
| 111 | Saffron Hotel | 13 | |
| 701 | Saffron Hotel | 7 | |
| 702 | Saffron Hotel | 3 | |
| 112 | Saffron Bar | 11 | |
| 113 | Saffron Bar | 13 | |
| 115 | Saffron Bar | 15 | |
| 195 | Saffron Bar | 10 | |
| 825 | Saffron Bar | 23 | |
| 829 | Saffron Bar | 30 | |
| 114 | Saffron Nightclub | 22 | |
| 151 | Saffron Boutique | 7 | |

### Saffron City Gym

| Map ID | Name | Text Events | Notes |
|--------|------|-------------|-------|
| 152 | Saffron City Gym | 7 | Sabrina (event 92) + 5 trainers + 1 misc event |

### Fighting Dojo / Arena

| Map ID | Name | Text Events | Notes |
|--------|------|-------------|-------|
| 191 | Fighting Dojo | 15 | TYPE_EXPERT_FIGHTING NPCs, trainers |
| 546 | Fighting Arena | 36 | Larger fighting venue |

### Silph Co.

| Map ID | Name | Text Events | Notes |
|--------|------|-------------|-------|
| 121 | Silph Co. (Lobby/1F) | 4 | Entrance floor |
| 212 | Silph Co. (secondary) | 2 | Additional Silph area |
| 660 | 2F | 13 | Trainers + events |
| 661 | 3F | 12 | Trainers + events |
| 662 | 4F | 15 | Trainers + events |
| 663 | 5F | 19 | Trainers + events |
| 758 | 6F | 25 | Scientist NPC, many events |
| 665 | 7F | 26 | "Lapras guy" event, trainers |
| 666 | 8F | 22 | Trainers + events |
| 667 | 9F | 27 | Dense floor, many trainers |
| 668 | 10F | 12 | Upper floor |
| 757 | 11F (current) | 13 | **BOSS FLOOR.** President (event 2), Giovanni-controller (event 8), Blue/rival (events 9, 29), Teleport_switch (event 16) |
| 807 | 11F (variant) | 8 | **Alternate 11F layout.** Giovanni-controller (event 8), Teleport_switch (event 16). Possibly for post-completion state. |

### Legacy/Old Maps (Reference Only)

| Map ID | Name | Text Events | Notes |
|--------|------|-------------|-------|
| 131 | 9F --old-- | 23 | Old boss floor. Giovanni-controller-old, Blue. Preserved for reference. |
| 305 | 11F.old | 23 | Old 11F. Giovanni-controller, Blue. Preserved for reference. |

---

## 3. Dialogue Direction

### 3A. City NPCs — Occupation Atmosphere

**Goal:** Saffron should feel like a city under siege. Not cartoonish villainy — a civilian population living under an armed occupation by people who believe they're saving the world.

**Existing assets:** Map 108 has numerous "Rock Et" (Rocket) events at positions 2, 3, 5, 11, 12, 13, 14, 15, 16, 17, 21, 47, 52. Current dialogue is generic ("Being evil makes me feel so alive!"). All of these need full rewrites.

**Rocket grunt categories (vary across the city):**

1. **True Believers** — Repeat the Mewtwo propaganda line. "Do you know what's sleeping twenty miles north of here? The League does. They sealed it in a cave and hoped for the best. Giovanni has a plan." These are not mindless thugs; they are frightened people who have been given a purpose.

2. **Enforcers** — The ones enjoying the power. "No one in, no one out. Boss's orders." These are the minority, and they should feel out of place even among their own. One or two grunts maximum.

3. **Reluctant soldiers** — "I didn't sign up for... look, just stay out of trouble." These humanize the occupation. They're the grunts the player might remember when Ariana talks about losing faith.

**Civilian NPCs (hotels, bars, houses):**

- Scared residents describing the lockdown. Trains stopped. Shops shuttered.
- A bartender who serves Rockets because he has no choice. Overhears things. Can mention "some big project on the top floor of Silph" if the player talks to him.
- Hotel guests trapped in Saffron. Complaints that shade into real fear.
- Nightclub still operating — Rockets drink there. Drunk grunts let things slip. One mentions "the Ball" without context. Another mentions "Cerulean Cave" and gets shushed.
- One NPC who quietly says: "My neighbor joined them. He's not a bad person. He's just scared of... whatever they say is up there."
- A child NPC: "The men in black won't let my mom go to work."

**Key atmosphere beat:** The propaganda should feel earned. Every third or fourth Rocket grunt should mention Mewtwo (without naming it yet) — "what's sleeping in the cave," "the thing the League pretends doesn't exist," "why Giovanni really left the League." By the time the player reaches Silph Co., the drumbeat should be impossible to ignore.

### 3B. Sabrina & the Gym

**Sabrina's arc:** She is the isolationist Gym Leader. Her psychic abilities let her sense the pain of fused Pokemon — two minds merged into one — and she finds it disturbing. She has restricted fusion in Saffron beyond what League regulation requires. She is not politically active; she wants to be left alone.

**What no one knows:** Sabrina can sense Mewtwo. A vast, cold, furious consciousness radiating from the north. She has never told anyone. It is part of why she isolates.

**Pre-Silph gym dialogue:**
- Sabrina's existing dialogue is generic psychic boilerplate ("I had a vision of your arrival"). Replace entirely.
- Pre-battle: She acknowledges the occupation but has not acted. "The men outside have their reasons. Everyone has reasons. I am not interested in reasons. I am interested in silence, and there is precious little of it." She refuses to discuss fusion politics. If pressed (flavor text from trainers in the gym), her trainers explain that Sabrina banned most fusion in Saffron years ago and that "she feels things the rest of us can't."
- Post-battle: She gives the badge and TM. A brief flicker: "You are... going to Silph Co., aren't you. I can feel your intention." A pause. "Be careful. There is something in this city that is larger than what you think you're fighting for." She does not elaborate.

**Post-Silph emergence (requires SYNTH_SILPH_COMPLETE, Switch 1152):**
- This is a new page on Sabrina's event, gated by the Silph completion switch.
- Sabrina is no longer in the gym. She is standing outside (or the gym interior has changed — simplest approach is a new page on her existing event with different dialogue).
- She confirms what she has always known: "I can feel it. North of Cerulean. It has always been there. A mind like a wound that won't close. It knows something has changed."
- "Whatever you are going to do, do it before it decides to act."
- This scene is **identical in both paths.** Sabrina does not know or care which path the player took. She cares about Mewtwo.

**Gym trainers:** Rework their dialogue to reflect Sabrina's worldview. Psychic-types and isolation. "Sabrina says fusion is an act of violence against the self. Two minds forced into one body. She can feel their confusion." This establishes her moral position without making her preachy.

### 3C. Fighting Dojo

**Current state:** Map 191 has TYPE_EXPERT_FIGHTING NPCs and trainers. Map 546 (Fighting Arena) has 36 events.

**Synthesis role:** The Dojo is a minor counterpoint to the occupation. The fighters are traditionalists — they believe in training Pokemon the old way, no fusion, no technology. They're not political; they just think fusion is lazy. Under occupation, they're annoyed but not threatened. Rockets leave them alone because they're not relevant.

**Dialogue direction:**
- Dojo master: "Rockets, League, politics — none of it matters. A fist doesn't need a license." He is dismissive of fusion, not ideological about it.
- Fighters reference the occupation with irritation, not fear: "Those Rocket types won't come in here. They know better."
- One fighter can reference Sabrina obliquely: "The Psychic gym leader sealed herself away years ago. Can't say I blame her. This city's been going wrong for a long time."
- The Dojo should feel like a pocket of normalcy in an abnormal city. Comic relief is acceptable here — fighters bragging, challenging each other, one of them complaining about how fusion-type Pokemon make traditional fighting pointless.
- Keep the Hitmon gift event as-is mechanically. The flavor text around it can reference fusion: "These Pokemon have never been fused. They're pure. Take one and raise it right."

### 3D. Silph Co. — Shared Floors (Before the Fork)

Floors 1F through roughly 7F-8F are **shared content** — identical regardless of which path the player will later choose. The fork happens on 11F; everything before it is linear.

**Narrative structure of the climb:**

**1F (Lobby — Map 121):**
- The entrance. Rockets have taken over. The lobby receptionist is terrified.
- A Rocket grunt blocks the elevator initially (existing gate mechanic — Card Key required).
- Once the player has the Card Key: "Fine, go up. It won't matter. The boss has what he needs."
- The rival joins the player here. Brief exchange: "We go together. Whatever's up there, we handle it together." This is text-only — no cutscene. The rival sprite can be placed in the lobby via a new page on an existing event (or use the Blue event on Map 108, event 73, repositioned).

**2F-4F (Lower floors — Maps 660-662):**
- Rocket grunts and Silph employees. The employees are hostages/workers forced to continue under occupation.
- Grunt dialogue emphasizes the propaganda: "Mewtwo could wake up any day. Could destroy Cerulean. Could destroy Saffron. Only Giovanni with the Master Ball can protect us."
- Vary the delivery: some grunts are earnest believers, some are reciting lines, one or two are clearly uncomfortable.
- Silph employees: "They locked down everything above 5F. Whatever they're after is up there." / "Please, just don't make things worse."
- Scientists forced to work: "They want us to finish the... I can't say. Just stop them."

**5F-6F (Mid floors — Maps 663, 758):**
- Difficulty and tension increase. More trainer battles.
- Scientist NPC on 6F (event 20 "scientist"): This should be a Silph researcher who provides context. "The Master Ball project was classified. Even most of us didn't know what it was for. We just knew it was important enough that Professor Oak personally oversaw the specifications."
- The rival appears periodically (can reuse existing Blue events on these floors as touchpoints). Brief exchanges: "More of them up ahead." / "These people are scared, not evil. Most of them." / "What are they so afraid of? What's in Cerulean Cave?"
- The drumbeat intensifies. A grunt on 5F: "You think we're the bad guys? Ask the League what they're hiding in that cave. Ask them why they built the Ball."

**7F (Map 665):**
- The Lapras guy (event 35): Keep the Lapras gift. Rework the NPC as a Silph employee who was hiding. "Take this Pokemon. It was a research subject — they were going to use it for fusion experiments. Please, get it out of here."
- The Ariana encounter happens on this floor or nearby (see section 3H).

**8F-10F (Upper floors — Maps 666-668):**
- The final shared gauntlet. Heavier resistance.
- Proton appearance (if not used elsewhere): A Rocket admin who is *enjoying* this. Unlike the true believers, Proton doesn't care about Mewtwo or ideology. He likes hurting people. Brief encounter — a trainer battle with menacing dialogue. "Giovanni talks about saving the world. I just like winning."
- The president's office is encountered on one of these floors. The president (or an NPC representing him) reveals the Master Ball's existence: "It was commissioned by Professor Oak fifteen years ago. A failsafe. The only device capable of capturing... he said I should never tell anyone what it was designed for. But it doesn't matter now. They're going to take it." The rival's reaction: "They built a weapon for something they won't even name. And they kept it in an office building."
- Set SYNTH_MEWTWO_KNOWN (Switch 1153) = ON after this scene if Ariana already named Mewtwo. Otherwise it gets set during the post-fork Oak scene.

### 3E. Silph Co. — THE FORK Scene

**Location:** 11F (Map 757 or Map 807).

**Setup:** The player and rival reach the top floor. Giovanni is there. The existing giovanni-controller event (event 8) and Blue events (events 9, 29) are the mechanical foundation.

**The scene (TEXT ONLY — no complex cutscenes per user direction):**

1. **Confrontation text:** The player and rival face Giovanni. Giovanni delivers a brief speech — not a monologue, just enough to establish his position: "You're too late. The Master Ball is mine. And when I have what's in Cerulean Cave, the League's monopoly ends forever."

2. **The break:** Archer (Giovanni's second-in-command) breaks away from the confrontation. Text describes this: "Before anyone can react, a man in a Rocket uniform — Giovanni's lieutenant — sprints toward the vault corridor. He has the keycard."

3. **The rival's line:** "I'll go after the admin. You handle Giovanni." This is the rival's *suggestion*, not the player's decision yet.

4. **THE CHOICE (Show Choices command):**
   - **Option A:** "Right. I'll handle Giovanni." --> OAK PATH
   - **Option B:** "No — I'll go after the Master Ball." --> GIOVANNI PATH

5. **Switch setting:** The choice sets Switch 1130 (SYNTH_FORK_CHOSEN) = ON. Option B also sets Switch 1131 (SYNTH_GIOVANNI_PATH) = ON. Option A leaves 1131 OFF.

6. **Immediate text response (before the scene splits):**
   - **Oak Path chosen:** The rival nods. "Then I'll get the Ball. Don't let him walk out of here." The rival runs off-screen. Text: "[Rival] sprints down the corridor after Archer."
   - **Giovanni Path chosen:** The rival hesitates. A beat. "...Fine. I'll take Giovanni." Their expression is unreadable. Text: "You sprint down the corridor after Archer. Behind you, you hear [Rival] shout a challenge."

**Implementation:** This is a single event chain. The Show Choices command (code 102) sets the switches. Conditional branches (code 111) then direct to path-specific dialogue. No map transitions, no cutscene animations. Pure text.

### 3F. Silph Co. — Oak Path (Player fights Giovanni, Rival gets Ball)

**Condition:** Switch 1130 ON, Switch 1131 OFF.

**The Giovanni fight:**
- Use the existing giovanni-controller event (event 8 on Map 757). Replace the dialogue.
- Pre-battle: Giovanni regards the player. "So the child stays. Your friend chases the Ball and you... what? Think you can stop me?" A brief exchange where Giovanni lays out his philosophy — not a villain speech, a *position*: "I left the League because they were content to sit on a live bomb and call it governance. Mewtwo will wake up. When it does, only the person holding the Master Ball gets to decide what happens. I'd rather that person be me than a committee of cowards."
- The player can respond (flavor choice, no mechanical impact): "You're wrong." / "Maybe you have a point." / (silence)
- **Battle:** Standard boss battle. Giovanni's team. Mechanically identical to the existing fight.
- Post-battle: Giovanni is defeated. He does not become wise or reflective. He becomes ugly. Text: "Giovanni's expression twists. Not defeat — *rage.*"
- Giovanni's post-battle speech: "You think this changes anything? The Ball is already gone. Your friend has it — or my lieutenant does. Either way, I've already won. The secret is out. Mewtwo is out. The League can't hide it anymore." He leaves. (Existing movement route or simply: "Giovanni pushes past you and disappears down the stairwell.")
- The player goes to the vault area. Text: "The vault door is open. [Rival] is standing inside, holding something small."
- The rival holds the Master Ball. Their expression is unreadable. "I got it. It's... smaller than I expected. For something this important."
- The rival looks at the player. A long silence. They pocket the Ball. "Oak needs to explain this. All of it."

### 3G. Silph Co. — Giovanni Path (Player gets Ball, Rival fights Giovanni)

**Condition:** Switch 1130 ON, Switch 1131 ON.

**The pursuit of Archer:**
- Text describes the chase: "You sprint through the corridor. Ahead, Archer — Giovanni's lieutenant — is fast, but he doesn't know the building like the Silph employees who whispered directions to you on the way up."
- The Archer fight takes place on the same map (11F) or an adjacent area. **This requires a NEW trainer event** — Archer as a boss trainer with a team comparable in difficulty to Giovanni's. This is unavoidable new content.
- Pre-battle: Archer turns to face the player. He's calm — professional, not theatrical. "You chose the Ball over the boss fight. Interesting. Giovanni would respect that, actually. He'd also call you a fool." Archer draws his Pokemon. "The Master Ball is the most important object in Kanto. I'm not letting a child take it."
- **Battle:** New boss fight. Archer's team should be mechanically comparable to Giovanni's so neither path feels like the easy option.
- Post-battle: Archer is defeated. He hands over the Master Ball — not willingly, but because he has no Pokemon left and no options. "Take it. You have no idea what you're holding."
- Text: "You obtained the Master Ball." A beat. Then: "The only device capable of capturing a god."
- The player returns to the main floor. The rival is there. They've beaten Giovanni.
- The rival's expression is something the player has never seen before — not anger, but dread. "You have it." A pause. "I just watched Giovanni lose everything. And the thing that scared me wasn't what he said. It was that he *still thinks he's right.*" They look at the player. "You have it. Why do you have it?"
- The player can respond (flavor choice): "Someone had to." / "Because I don't trust anyone else with it." / (silence)
- The rival says nothing more. They turn and walk away.

**What the rival witnessed (conveyed through their dialogue, not shown):** Giovanni, beaten by this idealistic kid, did not become wise. He raged. He blamed everyone. He spat that the rival was a fool, that the Ball would end up in someone worse's hands. The rival saw a brilliant man reduced to bitterness and spite — and then watched the player walk toward them holding the Ball.

### 3H. Ariana Encounter (Branching Based on Flags)

**Location:** Floor 7F or nearby (Map 665 area). Occurs BEFORE the fork.

**Ariana's disposition is determined by earlier player choices:**

**Condition for Ariana standing down (SYNTH_ARIANA_ALLY, Switch 1139 = ON):**
- Requires: SYNTH_NUGGET_JOINED (Switch 1134) = ON — the player showed interest in the Rocket recruiter's pitch at Nugget Bridge
- AND/OR: SYNTH_FUJI_FREE (Switch 1136) = ON or SYNTH_FUJI_OVERSIGHT (Switch 1137) = ON — the player told Fuji that fusion should be available to everyone or needs better oversight (i.e., the player is not fully pro-League)

**If Ariana stands down:**
- Ariana confronts the player but recognizes something: "You're the one from Nugget Bridge. [Or: You're the trainer Fuji mentioned — the one who actually listened.]"
- She hesitates. "I joined because I believed in breaking the monopoly. I've stayed too long. Done too much."
- She provides critical information: "Giovanni isn't doing this for power. He's doing this for what's in Cerulean Cave. A Pokemon called Mewtwo. The League created it and lost control. The Master Ball is the only thing that can capture it."
- **This is the first time Mewtwo is named** if Ariana turns. Set SYNTH_MEWTWO_KNOWN (Switch 1153) = ON.
- She steps aside. No battle. "Go. Stop him — or don't. I'm done deciding for other people."
- Set SYNTH_ARIANA_ALLY (Switch 1139) = ON.

**If Ariana does NOT stand down:**
- Standard boss fight. Ariana is hostile.
- Pre-battle: "You're trespassing in a restricted facility. I don't care why you're here."
- Post-battle: She reveals nothing. Mewtwo is NOT named here; the player learns about it from Giovanni directly (Oak Path) or from Oak's arrival (both paths).
- SYNTH_ARIANA_ALLY remains OFF.

**Implementation:** This is a single event with conditional branches checking switches 1134 and 1136/1137. If conditions are met, skip the battle and show the ally dialogue. If not, run the trainer battle. Standard RPG Maker conditional branching — no custom scripts.

### 3I. Post-Fork: Oak's Arrival (Both Paths)

**Trigger:** After the fork resolution (both Giovanni and Archer encounters resolved). This scene plays on 11F after the player has either defeated Giovanni or claimed the Master Ball.

**Oak arrives.** Text: "The elevator chimes. Professor Oak steps out. He looks older than you've ever seen him."

**Oak's revelation — the full Mewtwo story:**
- This is the moment the game's central secret is laid bare. Oak confesses everything.
- "Fifteen years ago, Blaine and I attempted something that should never have been attempted. We fused the DNA of the Legendary Pokemon Mew with an engineered genetic template. We created a living creature — conscious, intelligent, and more powerful than anything that has ever existed. We called it Mewtwo."
- "It escaped. It destroyed the lab. It nearly killed Blaine. I tracked it to a cave north of Cerulean City and brokered an arrangement: we seal the cave, leave it alone, and it doesn't destroy everything."
- "The Master Ball was my failsafe. The only device capable of capturing it if the arrangement failed. I prayed it would never be needed."
- Set SYNTH_OAK_CONFESSION (Switch 1154) = ON.
- Set SYNTH_MEWTWO_KNOWN (Switch 1153) = ON (if not already set by Ariana).

**Path-variant reactions:**

**Oak Path (1131 OFF):**
- Oak sees the player. "You stopped Giovanni. Thank you." Then, quieter: "But the Ball..."
- The player tells Oak the rival has it. Oak's face changes. "That... complicates things."
- Oak delivers the revelation above.
- The player can respond: "Why didn't you tell anyone?" Oak: "Because telling people about Mewtwo is how you get people trying to capture Mewtwo. I was trying to protect — " He stops. "I was trying to control the situation. The same thing Giovanni accused me of."
- Oak leaves with: "Your friend has the Master Ball now. They're a good person. I hope that's enough."

**Giovanni Path (1131 ON):**
- Oak sees the player holding the Master Ball. His expression: fear. Text: "Oak looks at the Master Ball in your hand. For a moment, he looks at you the way he might look at a young Giovanni."
- Oak delivers the revelation above, but with a different emotional register — not confession, but *warning*.
- "You're holding the only device capable of capturing a god. Giovanni wanted it for the same reason you took it — because he didn't trust anyone else. That's how it starts."
- The player can respond: "I'm not Giovanni." Oak: "No. You're not. Not yet." / "I'll do the right thing." Oak: "That's what he said, too." / (silence) Oak looks away.
- Oak leaves with: "I can't stop you. I couldn't stop Giovanni either. I hope you're better than both of us."

**Implementation:** A single event with a conditional branch on Switch 1131. Two dialogue tracks. No cutscene animation — Oak's sprite appears (or is already present), delivers text, and the event ends. Standard text switch.

---

## 4. THE FORK — Technical Plan

### Switch Architecture

Per the switch_variable_plan.md (authoritative source):

| Switch | Name | Function |
|--------|------|----------|
| 1130 | `SYNTH_FORK_CHOSEN` | ON after the fork decision. Gates ALL path-variant content from this point forward. |
| 1131 | `SYNTH_GIOVANNI_PATH` | ON = Giovanni Path (player chased Master Ball). OFF = Oak Path (player fought Giovanni). Only meaningful when 1130 is ON. |

**Path-check logic:**
- Oak Path: `Switch 1130 ON` AND `Switch 1131 OFF`
- Giovanni Path: `Switch 1130 ON` AND `Switch 1131 ON`

> **NOTE:** The special_logic_areas.md references switches 1200/1201 for this purpose. Those IDs are outdated. The switch_variable_plan.md (switches 1130/1131) is the authoritative document. Update special_logic_areas.md when implementing.

### Supporting Switches Set in This Area

| Switch | Name | Set When |
|--------|------|----------|
| 1139 | `SYNTH_ARIANA_ALLY` | Set during Ariana encounter if conditions met (1134 + 1136/1137) |
| 1152 | `SYNTH_SILPH_COMPLETE` | Set at end of the Silph Co. sequence (after Oak's arrival) |
| 1153 | `SYNTH_MEWTWO_KNOWN` | Set when Mewtwo is first named (Ariana ally scene OR Oak's revelation) |
| 1154 | `SYNTH_OAK_CONFESSION` | Set when Oak delivers full Mewtwo backstory |

### Switches READ in This Area (Set Elsewhere)

| Switch | Name | Read Where |
|--------|------|------------|
| 1134 | `SYNTH_NUGGET_JOINED` | Ariana encounter — determines if she can be turned |
| 1135 | `SYNTH_FUJI_BAN` | Ariana encounter — contributes to disposition check |
| 1136 | `SYNTH_FUJI_FREE` | Ariana encounter — positive disposition |
| 1137 | `SYNTH_FUJI_OVERSIGHT` | Ariana encounter — positive disposition |
| 1138 | `SYNTH_FUJI_UNSURE` | Ariana encounter — neutral |

### The Fork — Mechanical Sequence

```
EVENT: Fork Choice (11F)
├── Text: Giovanni confrontation setup
├── Text: Archer breaks away
├── Text: Rival says "I'll go after the admin."
├── Show Choices: ["Right. I'll handle Giovanni.", "No — I'll go after the Master Ball."]
│
├── Choice 1 (Oak Path):
│   ├── Switch 1130 = ON
│   ├── Switch 1131 = OFF (default, no action needed)
│   ├── Text: Rival runs after Archer
│   ├── Giovanni pre-battle dialogue
│   ├── BATTLE: Giovanni (existing trainer event)
│   ├── Giovanni post-battle dialogue (rage, departure)
│   ├── Text: Player goes to vault, finds rival with Master Ball
│   └── Rival dialogue: "I got it..."
│
├── Choice 2 (Giovanni Path):
│   ├── Switch 1130 = ON
│   ├── Switch 1131 = ON
│   ├── Text: Rival hesitates, takes Giovanni
│   ├── Text: Player chases Archer (described in text)
│   ├── Archer pre-battle dialogue
│   ├── BATTLE: Archer (NEW trainer event)
│   ├── Archer post-battle dialogue
│   ├── Text: "You obtained the Master Ball."
│   ├── Text: Player returns, finds rival
│   └── Rival dialogue: "You have it..."
│
└── BOTH PATHS CONVERGE:
    ├── Oak arrival event
    ├── Conditional Branch: Switch 1131
    │   ├── OFF: Oak Path revelation dialogue
    │   └── ON: Giovanni Path revelation dialogue
    ├── Switch 1152 = ON (SYNTH_SILPH_COMPLETE)
    ├── Switch 1154 = ON (SYNTH_OAK_CONFESSION)
    └── Switch 1153 = ON (SYNTH_MEWTWO_KNOWN)
```

---

## 5. Simplification Notes

Per user direction: "For the two routes, make it a text switch rather than a special cutscene."

### What This Means in Practice

| Original Concept | Simplified To |
|-----------------|---------------|
| Cutscene showing Archer fleeing | Text: "A man in a Rocket uniform sprints toward the vault corridor." |
| Animated split where rival runs one way, player another | Text describing the split + rival sprite disappears (simple move route or erase) |
| Giovanni's rage shown through expressions/animations | Text describes his expression and behavior. No sprite animation. |
| Rival holding Master Ball with camera zoom | Text: "[Rival] is standing inside, holding something small." |
| Oak entering via elevator with dramatic pause | Text: "The elevator chimes. Professor Oak steps out." Oak sprite appears in place. |
| Player obtaining Master Ball with special fanfare | Standard item-get text: "You obtained the Master Ball." Followed by narrative text beat. |
| Chase sequence through upper floors (Giovanni Path) | All described in text. No actual movement between maps. The Archer fight happens in place on 11F. |

### What CANNOT Be Simplified Away

These elements require actual mechanical implementation regardless of text-only approach:

1. **The Show Choices command** — The fork must be an actual player choice. This is a standard RPG Maker command (code 102).
2. **Switch setting** — Switches 1130 and 1131 must be set by the choice. Standard Control Switches command (code 121).
3. **Conditional branches** — Post-fork dialogue must check Switch 1131 to deliver the correct path's text. Standard Conditional Branch command (code 111).
4. **The Archer trainer battle** — A new trainer event is unavoidable. The battle itself is standard; only the trainer data (team, AI) needs creation.
5. **The Giovanni trainer battle** — Already exists (event 8, giovanni-controller). Dialogue replacement only.
6. **NPC sprite visibility** — After the fork, the rival sprite should not be visible until the reunion. This requires a simple "Erase Event" or page condition. Minimal scripting.

### What CAN Be Standard Dialogue Replacement

Everything else. The entire emotional weight of the fork — Giovanni's rage, the rival's dread, Oak's confession, the Master Ball revelation — is carried through **text in message boxes**. No movement routes, no screen effects, no parallel processing events. Just words on screen.

This is actually appropriate for the tone. The moment is too important for animation to carry. Let the writing do the work.

---

## 6. Mechanical Info to Preserve

### Key Card System
- The Silph Co. Card Key unlocks doors throughout the building. This is a core existing mechanic. **Do not alter.**
- The Card Key pickup location and all locked-door events should remain mechanically identical.

### Warp Tiles / Teleporters
- Silph Co. uses warp tile puzzles on multiple floors. The Teleport_switch events on 11F (event 16 on both Maps 757 and 807) control these.
- **Preserve all warp tile mechanics.** The player navigates the building via these tiles; they are the dungeon puzzle and should not be changed.

### Item Locations
- Lapras gift (7F, Map 665, event 35 "lapras guy"): Preserve. Rework the NPC dialogue to fit the occupation narrative (see 3D above) but keep the Pokemon gift.
- President's reward Pokemon (11F, Map 757, event 2 "president"): Currently gives a choice of Chikorita/Cyndaquil/Totodile. **Preserve this gift mechanically.** Rework the president's dialogue to fit the Synthesis narrative but keep the reward.
- All TM, held item, and hidden item events throughout Silph Co.: **Preserve as-is.** These are mechanical rewards and do not need narrative rework.
- The Master Ball itself: In vanilla, the president gives the Master Ball. In Synthesis, the Master Ball is a plot device obtained through the fork. **The president's Master Ball gift must be removed or replaced.** The Master Ball is obtained narratively (not as a usable item — per story bible: "Master Ball is a plot device, not a player-usable item in either path").

### Trainer Battles
- All existing trainer events on floors 2F-10F: **Preserve mechanically.** Replace their pre/post-battle dialogue with Synthesis-appropriate text (Rocket grunts with ideology, Silph scientists, etc.).
- Giovanni boss battle (11F): **Preserve the battle mechanically.** Replace all dialogue.
- Rival battle on 11F (if one exists in vanilla): In Synthesis, the rival does NOT fight the player at Silph Co. They are allies here. **Remove or repurpose any vanilla rival battle trigger.**

---

## 7. New Events Needed

### Critical (Required for the Fork)

| Event | Map | Description | Complexity |
|-------|-----|-------------|------------|
| **Fork Choice Event** | 757 (11F) | Show Choices + switch setting + conditional branch to path-specific dialogue. Can potentially be built into the existing giovanni-controller (event 8) or Blue event (event 29). | Medium |
| **Archer Boss Trainer** | 757 (11F) | New trainer event. Archer's team (6 Pokemon, comparable to Giovanni). Pre/post-battle dialogue. Only activates on Giovanni Path (Switch 1131 ON). | Medium-High |
| **Oak Arrival Event** | 757 (11F) | Oak sprite appears. Conditional dialogue based on path. Sets switches 1152, 1153, 1154. Could potentially be added as a new page on an existing event or a new event on 11F. | Medium |

### Important (Required for Full Narrative)

| Event | Map | Description | Complexity |
|-------|-----|-------------|------------|
| **Ariana Encounter** | 665 (7F) or nearby | Conditional event: checks switches 1134, 1136, 1137. Either runs a boss battle or shows ally dialogue. Sets switch 1139. | Medium |
| **Rival Join Event** | 121 (1F) or 108 (city) | Rival appears and agrees to infiltrate together. Text-only. May reuse existing Blue event (Map 108, event 73). | Low |
| **Rival Floor Touchpoints** | 660-668 (2F-10F) | Brief rival dialogue at 2-3 points during the climb. Can reuse existing Blue events on floors where they exist. | Low |
| **President Master Ball Scene** | 757 (11F) | Rework event 2 (president). Remove Master Ball gift. Replace with narrative dialogue about the Ball's purpose. Keep Starter gift. | Low-Medium |

### Nice-to-Have (Enhance But Not Critical)

| Event | Map | Description | Complexity |
|-------|-----|-------------|------------|
| **Sabrina Post-Silph** | 152 (Gym) | New page on Sabrina's event (92) gated by Switch 1152. Post-Silph dialogue about sensing Mewtwo. | Low |
| **Proton Mini-Boss** | 666-667 (8F-9F) | Optional Rocket admin encounter. Could be layered onto an existing trainer event. | Low |
| **Drunk Grunt in Nightclub** | 114 | NPC who accidentally leaks info about the Master Ball. Flavor only. | Low |

---

## 8. Special Logic Flags — Complexity Categories

### Tier A: Simple Dialogue Replacement (No Scripting)

These events need new text but no conditional logic or new events.

- All Rocket grunt dialogue on Saffron City exterior (Map 108 events: 2, 3, 5, 11, 12, 13, 14, 15, 16, 17, 21, 47, 52)
- All civilian NPC dialogue (hotels, bars, houses, nightclub, boutique)
- Fighting Dojo NPC dialogue (Maps 191, 546)
- All Silph Co. trainer pre/post-battle dialogue (Maps 660-668, all Trainer events)
- Sabrina pre-battle dialogue (Map 152, event 92, page 0)
- Sabrina gym trainer dialogue (Map 152, trainer events)
- Lapras guy flavor text (Map 665, event 35)

**Estimated events:** ~150-180
**Estimated words:** 6,000-8,000
**Can be done by:** Dialogue writer, no technical skills needed.

### Tier B: Switch-Gated Dialogue (Simple Page Conditions)

These events need dialogue that changes based on a switch, but use standard RPG Maker page conditions — no complex scripting.

- Sabrina post-Silph dialogue (event 92 new page, condition: Switch 1152 ON)
- President's reworked scene (event 2 on Map 757, remove Master Ball gift, keep Starter gift)
- City NPCs that change after Silph completion (page conditions on Switch 1152)
- Any NPC referencing Mewtwo after it becomes known (page condition on Switch 1153)

**Estimated events:** 10-20
**Estimated words:** 2,000-3,000
**Can be done by:** Someone comfortable with RPG Maker page conditions.

### Tier C: Conditional Branching (In-Event Logic)

These events use Conditional Branch commands within a single event to deliver different text based on switches.

- **Ariana encounter:** Checks switches 1134, 1136, 1137 to determine ally vs enemy. If ally, skip battle and show ally dialogue. If enemy, run battle.
- **Oak's arrival:** Checks Switch 1131 to deliver Oak Path vs Giovanni Path revelation.
- **Post-fork rival dialogue:** Checks Switch 1131 for variant reactions.
- **Flavor response choices:** "You're wrong" / "Maybe you have a point" etc. — these are Show Choices with no mechanical impact, just dialogue variation.

**Estimated events:** 5-8
**Estimated words:** 3,000-5,000
**Can be done by:** Someone comfortable with RPG Maker conditional branches and Show Choices.

### Tier D: New Events + Battle Data (Technical Implementation)

These require creating new events, trainer data, or modifying existing event structures.

- **The Fork choice event:** Show Choices command setting switches 1130/1131. Conditional branches for both paths. This is the most complex single event in the game but is still achievable with standard RPG Maker commands — no custom scripts.
- **Archer boss trainer:** Brand new trainer event with a full team. Must be balanced against Giovanni. Requires trainer data creation (PBS/data files) and a new event on 11F.
- **Rival join event:** May require placing a new event or significantly reworking an existing Blue event to function as a narrative trigger rather than a battle trigger.

**Estimated events:** 3-5
**Estimated words:** 1,500-2,500 (dialogue portion)
**Requires:** Technical implementation by someone who can create trainer data and build complex event chains.

### Total Scripting Summary

| Tier | Events | Words | Who |
|------|--------|-------|-----|
| A: Dialogue replacement | ~150-180 | 6,000-8,000 | Writer |
| B: Page conditions | 10-20 | 2,000-3,000 | Writer + basic RPG Maker |
| C: Conditional branches | 5-8 | 3,000-5,000 | Intermediate RPG Maker |
| D: New events + trainer data | 3-5 | 1,500-2,500 | Technical implementation |
| **Total** | **~170-215** | **~12,500-18,500** | |

---

## 9. Estimated Word Count

| Section | Words |
|---------|-------|
| City exterior NPCs (Rockets, civilians, bars, hotels, nightclub) | 3,000-4,000 |
| Sabrina & Gym (pre-battle, post-battle, trainers, post-Silph) | 800-1,200 |
| Fighting Dojo | 600-800 |
| Silph Co. shared floors 1F-10F (grunts, scientists, rival touchpoints, Ariana) | 4,000-5,500 |
| THE FORK scene + both path branches + Oak's arrival | 4,000-5,500 |
| Post-completion variant dialogue (NPCs changing after Silph) | 1,000-1,500 |
| **Total** | **13,400-18,500** |

This aligns with the story bible estimate of 15,000-20,000 words for the area. The upper end accounts for flavor text, item descriptions, and sign/bookshelf text that may be added during implementation.

---

## Appendix A: Event-Level Reference for 11F (Map 757)

The boss floor is the mechanical heart of the fork. Current events:

| Event ID | Name | Synthesis Role |
|----------|------|----------------|
| 2 | president | Rework: remove Master Ball gift, add narrative dialogue, keep Starter gift |
| 3 | (unnamed) | Evaluate: may be a guard or NPC, rework dialogue |
| 4 | Trainer(3) | Keep as Rocket grunt trainer, rework dialogue |
| 5 | (unnamed) | Evaluate: may be environmental |
| 8 | giovanni-controller | **CRITICAL:** Rework as Giovanni boss fight (Oak Path) OR repurpose as fork trigger event |
| 9 | Blue | **CRITICAL:** Rival pre-fork and post-fork dialogue. Needs extensive rework with conditional branches. |
| 10 | EV010 | Evaluate |
| 16 | Teleport_switch | **PRESERVE:** Warp tile mechanic |
| 29 | Blue | **CRITICAL:** Second rival event. May handle post-fork dialogue. |
| 30 | EV030 | Evaluate |
| 37 | EV037 | Evaluate |
| 60 | EV060 | Evaluate |

**Map 807 (alternate 11F):** Contains a parallel set of events (giovanni-controller at event 8, Teleport_switch at event 16). This map may serve as the post-completion state of 11F or an alternate layout. Evaluate whether it can be used for one of the two fork paths (e.g., use Map 757 for Oak Path events and Map 807 for Giovanni Path events, with a transfer between them at the fork). This would simplify conditional branching by putting each path's events on a separate map entirely — but adds a map transfer, which may be more complex than in-event branching on a single map. **Decided (2026-11-27): the fork lives on Map 757.** The 7F warp pad (Map 665 E4) sends the player to Map 757 whenever switch 825 is ON, and the new-game intro always sets 825. Map 807 is reached only by the elevator and the 10F stairs, which land in a region sealed off from its E4/E8/E10, and 807 lacks the Blue events 21 and 29 that the fork scripts address. Map 807 is left vanilla.

## Appendix B: Cross-References

- **Switch/Variable IDs:** See `/home/user/pkmnSynthesis/docs/switch_variable_plan.md`
- **Story Bible — Saffron section:** See `/home/user/pkmnSynthesis/pokemon_synthesis_story_bible.md`, line ~275 ("Saffron City — The Breaking Point")
- **Special Logic Areas:** See `/home/user/pkmnSynthesis/docs/special_logic_areas.md` (note: switch IDs 1200/1201 in that doc are outdated; canonical IDs are 1130/1131)
- **Blue/Rival dialogue track:** See `/home/user/pkmnSynthesis/docs/blue_dialogue_track.md`
