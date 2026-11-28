# Scenario: the new-game intro from the edge of Pallet Town to Oak's lab.
# The naming, outfit and difficulty screens (maps 295/160) are custom UI the
# harness cannot drive, so this starts after them: no Pokemon, rival named,
# and the starter set chosen in Common Event 46 (map 160) set as CE46 sets it.
# Walk north onto the town edge (18..21,3): E12-15 set 898, Oak (E29) stops
# you and walks you to the lab (Map 77, or 659 for a custom starter).
#
#   --param set=kanto|johto|hoenn|sinnoh|kalos|custom   (default kanto)
#   custom: var 7 = the starter species (default Bulbasaur), as CE46 sets it
dirs = { "down" => 2, "left" => 4, "right" => 6, "up" => 8 }
SynthBridge.new_game(42, SynthBridge.param(:x, 20), SynthBridge.param(:y, 6),
                     dirs[SynthBridge.param(:dir, "up")] || 8, "Red")
set = SynthBridge.param(:set, "kanto")
$game_switches[825] = true        # "V 5.1": set by the new-game intro
$game_variables[12] = "Blue"      # rival's name, from the naming screen
{ "johto" => 884, "hoenn" => 885, "sinnoh" => 886, "kalos" => 888, "custom" => 883 }.each do |k, sw|
  $game_switches[sw] = (set == k)
end
if set == "custom"
  $game_variables[7] = SynthBridge.param(:starter, 1)
  $game_variables[5] = (PBSpecies.getName($game_variables[7]) rescue "Bulbasaur")
end
begin
  $PokemonSystem.bgmvolume = 0
  $PokemonSystem.sevolume = 0
rescue Exception
end
$game_map.need_refresh = true
