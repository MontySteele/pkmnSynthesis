# Scenario: Champion room (map 328): rival E2 at (9,10). First fight (sw12 OFF) unless rematch=1. The win runs the Oak hand-over (Oak path), the walk to the Hall of Fame (map 341), credits and the wake-up at home.
# Params: path=oak|giovanni (see _endgame_party.rb), map/x/y/dir start tile.
# Sets only the state the real run-up leaves; the seat walks into the scene.
dirs = { "down" => 2, "left" => 4, "right" => 6, "up" => 8 }
SynthBridge.new_game(SynthBridge.param(:map, 328), SynthBridge.param(:x, 9), SynthBridge.param(:y, 12),
                     dirs[SynthBridge.param(:dir, "up")] || 2, "Red")
SynthBridge.include_scenario("_endgame_party")
$game_switches[11] = true
$game_switches[12] = SynthBridge.param(:rematch, false)   # Hall of Fame done before
$game_switches[850] = SynthBridge.param(:hard, false)     # hard mode (page 4)
if SynthBridge.param(:rematch, false) && SYNTH_PATH == "oak"
  $PokemonBag.pbStoreItem(:MASTERBALL); $game_switches[1173] = true   # the hand-over already happened
end
$game_map.need_refresh = true
