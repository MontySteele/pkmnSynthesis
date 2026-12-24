# Scenario: Lance (map 318 E3 at (9,7)): the first Lance fight, before the Hall of Fame.
# Params: path=oak|giovanni (see _endgame_party.rb), map/x/y/dir start tile.
# Sets only the state the real run-up leaves; the seat walks into the scene.
dirs = { "down" => 2, "left" => 4, "right" => 6, "up" => 8 }
SynthBridge.new_game(SynthBridge.param(:map, 318), SynthBridge.param(:x, 9), SynthBridge.param(:y, 9),
                     dirs[SynthBridge.param(:dir, "up")] || 2, "Red")
SynthBridge.include_scenario("_endgame_party")
$game_switches[11] = true
$game_map.need_refresh = true
