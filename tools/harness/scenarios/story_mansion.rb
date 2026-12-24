# Scenario: Pokemon Mansion basement Blaine (map 187 E13 at (16,17)). fuji=0..4: the answer given to Fuji in the Tower (0 = none; 1..4 set 1135..1138 and var 341).
# Params: path=oak|giovanni (see _endgame_party.rb), map/x/y/dir start tile.
# Sets only the state the real run-up leaves; the seat walks into the scene.
dirs = { "down" => 2, "left" => 4, "right" => 6, "up" => 8 }
SynthBridge.new_game(SynthBridge.param(:map, 187), SynthBridge.param(:x, 16), SynthBridge.param(:y, 18),
                     dirs[SynthBridge.param(:dir, "up")] || 2, "Red")
SynthBridge.include_scenario("_endgame_party")
f = SynthBridge.param(:fuji, 0)
(1135..1138).each { |s| $game_switches[s] = false }
if f > 0
  $game_switches[1134 + f] = true; $game_variables[341] = f
end
$game_map.need_refresh = true
