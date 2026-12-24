# Scenario: the postgame epilogue (dialogue_changes/epilogue.json), started at
# the stage a player would have reached. Hall of Fame done (sw12) and the
# path's epilogue switch set as the Hall of Fame sets it: 1175 (Oak path) or
# 1176 (Giovanni path). The one Master Ball is in the bag on both paths.
#
#   --param path=oak|giovanni
#   --param stage=start   just after the credits (nothing seen yet)
#   --param stage=lab     Oak path: Oak's lab scene done (1177 ON)
#   --param stage=after   the cave is done (1178 ON; Oak path also 1177)
#   --param stage=closed  Oak's closing line done as well (1179 ON; Giovanni path 1180 ON, 1176 OFF;
#                         Oak path 1175/1177 OFF)
#   --param map=/x=/y=/dir=  start tile (default: Pallet Town, in front of the lab)
#
# Places: Pallet 42 (lab door E20 (31,17), rival E45 (29,19), rival by the sea
# E46 (22,23)); cave entrance 106 (Oak E16 at (52,18)); Mewtwo 324 E2 (12,6).
dirs = { "down" => 2, "left" => 4, "right" => 6, "up" => 8 }
SynthBridge.new_game(SynthBridge.param(:map, 42), SynthBridge.param(:x, 31), SynthBridge.param(:y, 19),
                     dirs[SynthBridge.param(:dir, "up")] || 8, "Red")
SynthBridge.include_scenario("_endgame_party")
stage = SynthBridge.param(:stage, "start")

$game_switches[11] = true
$game_switches[12] = true                   # Hall of Fame (map 341 E2)
unless $game_switches[1173]                 # Oak path: the rival handed the Ball over at the Champion
  $PokemonBag.pbStoreItem(:MASTERBALL)
  $game_switches[1173] = true
end
$game_switches[1175] = (SYNTH_PATH == "oak")
$game_switches[1176] = (SYNTH_PATH == "giovanni")
$game_switches[1177] = (SYNTH_PATH == "oak" && %w[lab after].include?(stage))
$game_switches[1178] = %w[after closed].include?(stage)
$game_switches[1179] = false
$game_switches[1180] = false
if stage == "closed"                         # what Oak's closing page sets
  $game_switches[1175] = $game_switches[1176] = $game_switches[1177] = false
  $game_switches[1179] = true
  $game_switches[1180] = (SYNTH_PATH == "giovanni")
end
$game_map.need_refresh = true
