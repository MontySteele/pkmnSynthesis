# Scenario: Fuchsia City (map 472) after Silph: Koga badge (sw8), fork done (1130). Enter the Pokemon Center door E18 at (27,29), come back out; rival E76 page 4 (sw1174) autoruns.
# Params: path=oak|giovanni (see _endgame_party.rb), map/x/y/dir start tile.
# Sets only the state the real run-up leaves; the seat walks into the scene.
dirs = { "down" => 2, "left" => 4, "right" => 6, "up" => 8 }
SynthBridge.new_game(SynthBridge.param(:map, 472), SynthBridge.param(:x, 27), SynthBridge.param(:y, 30),
                     dirs[SynthBridge.param(:dir, "up")] || 2, "Red")
SynthBridge.include_scenario("_endgame_party")
$game_switches[8] = true
$game_map.need_refresh = true
