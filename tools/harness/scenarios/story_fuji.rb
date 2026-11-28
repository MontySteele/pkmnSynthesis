# Scenario: Pokemon Tower 7F (map 469): Mr. Fuji E6 at (9,4) after the rescue. Silph Scope picked up (sw153). Before Silph: the fork is not chosen yet.
# Params: path=oak|giovanni (see _endgame_party.rb), map/x/y/dir start tile.
# Sets only the state the real run-up leaves; the seat walks into the scene.
dirs = { "down" => 2, "left" => 4, "right" => 6, "up" => 8 }
SynthBridge.new_game(SynthBridge.param(:map, 469), SynthBridge.param(:x, 9), SynthBridge.param(:y, 6),
                     dirs[SynthBridge.param(:dir, "up")] || 2, "Red")
SynthBridge.include_scenario("_endgame_party")
$game_switches[153] = true      # Silph Scope (map 457 E3)
[228, 191, 1130, 1131, 1173].each { |s| $game_switches[s] = false }
$PokemonBag.pbDeleteItem(:MASTERBALL) rescue nil
$Trainer.badges[4..7] = [false]*4 rescue nil
$game_map.need_refresh = true
