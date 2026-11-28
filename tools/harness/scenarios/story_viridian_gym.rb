# Scenario: Viridian Gym (map 85): Giovanni E92 at (9,7), Gym Guide E40 at (35,40). Seven badges; the badge battle is the scene.
# Params: path=oak|giovanni (see _endgame_party.rb), map/x/y/dir start tile.
# Sets only the state the real run-up leaves; the seat walks into the scene.
dirs = { "down" => 2, "left" => 4, "right" => 6, "up" => 8 }
SynthBridge.new_game(SynthBridge.param(:map, 85), SynthBridge.param(:x, 9), SynthBridge.param(:y, 9),
                     dirs[SynthBridge.param(:dir, "up")] || 2, "Red")
SynthBridge.include_scenario("_endgame_party")
$Trainer.badges[7] = false
$game_switches[287] = true      # Giovanni is back at the gym (door open)
$game_map.need_refresh = true
