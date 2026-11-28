# Scenario: Silph 6F (map 758) after Silph: fabricator NPC E21 at (15,13), item ball E22 at (16,14). Also usable for map 121 with --param map=121.
# Params: path=oak|giovanni (see _endgame_party.rb), map/x/y/dir start tile.
# Sets only the state the real run-up leaves; the seat walks into the scene.
dirs = { "down" => 2, "left" => 4, "right" => 6, "up" => 8 }
SynthBridge.new_game(SynthBridge.param(:map, 758), SynthBridge.param(:x, 15), SynthBridge.param(:y, 15),
                     dirs[SynthBridge.param(:dir, "up")] || 2, "Red")
SynthBridge.include_scenario("_endgame_party")

$game_map.need_refresh = true
