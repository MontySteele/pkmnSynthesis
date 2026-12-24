# Scenario: Silph Co. 11F boardroom with Blue already partnered, standing where
# the 7F warp pad lands (10,15), a walk away from Giovanni's room and the fork
# (event 4; at (18,22) on map 807, (18,20) on map 757).
#
#   embark --scenario silph_fork                    # map 807 (where the fork is injected today)
#   embark --scenario silph_fork --param map=757    # after the fork is ported to 757
#
# This is a harness/fork-commands proof, not the real route: in shipped data
# the 7F pad goes to map 757 (switch 825 ON), and 807's elevator and 10F entry
# area (top of the map) has no walkable path to the boardroom. Maps 757 and 807
# have identical tiles. The real route is the silph_warp scenario.
#
# State set (mirrors map 757 after Blue joins at (18,27), event 29 page 0):
#   * partner Blue registered (party 18 + var 7); follower = dependent event 29
#     of map 757 with common event 76; switch 628 ON, 629 OFF, 232 ON
#   * switch 222 ("Saffron-giovanni") ON on 807 only: 807 has no tiles that set
#     it, so the Giovanni/chairman cutscene (event 8) autoruns on arrival; on
#     757 the floor tiles (18,25)/(19,25) set it as you walk in, so it stays OFF
# Nothing calls the fork event directly; the player has to walk into it.

map = SynthBridge.param(:map, 807)
SynthBridge.new_game(map, 10, 15, 2, "Red")
SynthBridge.include_scenario("_silph_party")

$game_variables[112] = 11       # Silph floor
$game_switches[283] = true      # used the 7F warp pad (map 665 event 4)
$game_switches[222] = (map != 757)
$game_switches[232] = true      # Blue's 11F meeting has happened
$game_switches[629] = false
$game_switches[628] = true      # Blue following

pbRegisterPartner(PBTrainers::RIVAL1, "Blue", 18 + $game_variables[7])
blue = [757, 29, map, 10, 14, 2,
        "gary_oak_overworld_bw_completed_by_malice936-d5ruwuc", 0, "Blue", 76]
$PokemonGlobal.dependentEvents.push(blue)
$PokemonTemp.dependentEvents = nil   # rebuilt from $PokemonGlobal on next access
$game_map.need_refresh = true
