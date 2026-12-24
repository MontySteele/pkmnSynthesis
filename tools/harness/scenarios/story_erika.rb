# Scenario: Celadon City (map 95): walk into the Gym door; Erika's gym is map 542. Three badges.
# Params: path=oak|giovanni (see _endgame_party.rb), map/x/y/dir start tile.
# Sets only the state the real run-up leaves; the seat walks into the scene.
dirs = { "down" => 2, "left" => 4, "right" => 6, "up" => 8 }
SynthBridge.new_game(SynthBridge.param(:map, 95), SynthBridge.param(:x, 19), SynthBridge.param(:y, 35),
                     dirs[SynthBridge.param(:dir, "up")] || 2, "Red")
SynthBridge.include_scenario("_endgame_party")
$game_switches[1130] = false; $game_switches[1131] = false; $game_switches[228] = false; $game_switches[191] = false
$game_switches[152] = true      # gym door unlocked (set at map 457 E4)
$game_map.need_refresh = true
