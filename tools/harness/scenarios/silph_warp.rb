# Scenario: the real route into Silph Co. 11F. The player stands on Silph 7F
# (map 665) beside the warp pad (event 4 "P" at (4,8)) with the state a real
# player has there: switch 825 ON (set by the new-game intro), no partner yet
# (Blue joins on 11F), Rocket still in the building. Step onto the pad and see
# where it goes and what the Giovanni scene shows.
#
#   embark --scenario silph_warp
#   embark --scenario silph_warp --param map=665 --param x=5 --param y=8 --param dir=left
#
# Params: map/x/y/dir = start tile (default: 7F, one tile right of the pad, facing
# left, so `act press LEFT` or `act walk 4 8` steps onto it).

dirs = { "down" => 2, "left" => 4, "right" => 6, "up" => 8 }
map = SynthBridge.param(:map, 665)
x   = SynthBridge.param(:x, 5)
y   = SynthBridge.param(:y, 8)
d   = dirs[SynthBridge.param(:dir, "left")] || 8
SynthBridge.new_game(map, x, y, d, "Red")
SynthBridge.include_scenario("_silph_party")

$game_variables[112] = 7        # Silph floor
# Blue has not met you on 11F yet; Giovanni's 11F scene has not run.
$game_switches[222] = false
$game_switches[232] = false
$game_switches[628] = false
$game_switches[629] = false
$game_map.need_refresh = true
