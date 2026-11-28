# Scenario: one continuous story run. Starts ONCE, on Pokemon Tower 7F (map 469)
# in front of Mr. Fuji (E6 at (9,4)), with the state a real player has just before
# Saffron: Silph Scope (sw153), four badges (Brock, Misty, Surge, Erika), Rocket
# still in Silph, the fork not chosen, no Synthesis switch or variable set.
# Fuji's question comes before Silph in the story order, so it is played first;
# the driver then moves the same game on to the Silph 7F warp pad (map 665) and
# through every later scene without re-embarking.
#
# Between scenes the driver may only use the admin eval to transfer, heal or
# strengthen the party, add items and set the vanilla progress that the skipped
# travel would produce (badges, HMs, intermediate leaders, Elite Four 1-4). It
# never sets Synthesis switches 1130-1180 or variables 341-348.
#
#   embark --scenario story_continuous
#
# Params: map/x/y/dir = start tile (default: Tower 7F, two tiles below Fuji).

dirs = { "down" => 2, "left" => 4, "right" => 6, "up" => 8 }
SynthBridge.new_game(SynthBridge.param(:map, 469), SynthBridge.param(:x, 9), SynthBridge.param(:y, 6),
                     dirs[SynthBridge.param(:dir, "up")] || 8, "Red")
SynthBridge.include_scenario("_silph_party")
4.times { |i| $Trainer.badges[i] = true }
(4..7).each { |i| $Trainer.badges[i] = false }
$game_variables[12] = "Blue"    # rival's name (\V[12]), set by the intro
$game_switches[96] = true       # Pallet opening scene done (set by the intro)
$game_switches[153] = true      # Silph Scope (map 457 E3)
# Blue has not met you on 11F yet; Giovanni's 11F scene has not run.
[222, 232, 628, 629].each { |s| $game_switches[s] = false }
# Prove the start is clean: no Synthesis state at all.
(1130..1180).each { |s| $game_switches[s] = false }
(341..348).each { |v| $game_variables[v] = 0 }
$game_map.need_refresh = true
