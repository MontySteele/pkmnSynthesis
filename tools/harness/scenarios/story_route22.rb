# Scenario: Route 22 rival (map 171 E7). Eight badges (sw11 ON) arms the touch tiles E8-E10 at (29,15..17); walk onto one.
# Params: path=oak|giovanni (see _endgame_party.rb), map/x/y/dir start tile.
# Sets only the state the real run-up leaves; the seat walks into the scene.
dirs = { "down" => 2, "left" => 4, "right" => 6, "up" => 8 }
SynthBridge.new_game(SynthBridge.param(:map, 171), SynthBridge.param(:x, 31), SynthBridge.param(:y, 16),
                     dirs[SynthBridge.param(:dir, "left")] || 2, "Red")
SynthBridge.include_scenario("_endgame_party")
$game_switches[11] = true       # Giovanni beaten (8th badge)
$game_map.need_refresh = true
