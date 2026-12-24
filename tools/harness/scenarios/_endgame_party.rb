# Shared setup for the story-path scenarios (included, not a scenario itself):
# a strong party so battles finish quickly, badges, the Silph fork already
# resolved on the path chosen by --param path=oak|giovanni (default oak), and
# sound muted. Scenarios add the state their own scene needs on top.
#
#   path=oak       1130 ON, 1131 OFF
#   path=giovanni  1130 ON, 1131 ON, the one Master Ball in the bag (1173 ON),
#                  as the Archer branch at Silph leaves it
#   badges=N       badges 0..N-1 (default 8)
#   weak=1         one level-5 Pokemon instead (to lose a battle cheaply)

SYNTH_PATH = SynthBridge.param(:path, "oak")
if SynthBridge.param(:weak, false)
  pbAddPokemonSilent(:MAGIKARP, 5)
else
  [[:ARCANINE, 100], [:DRAGONITE, 100], [:GYARADOS, 100],
   [:ALAKAZAM, 100], [:MACHAMP, 100], [:GENGAR, 100]].each do |sp, lv|
    pbAddPokemonSilent(sp, lv)
  end
end
$Trainer.party.each { |pk| pk.heal }
SynthBridge.param(:badges, 8).times { |i| $Trainer.badges[i] = true }
$Trainer.money = 50000
$Trainer.has_pokedex = true if $Trainer.respond_to?(:has_pokedex=)
$game_variables[7] = 0          # starter choice -> rival party variant 0
$game_variables[12] = "Blue"    # rival's name (\V[12]), set by the intro
$game_switches[96] = true       # Pallet opening scene done (hides map 42 E3)

# Silph Co. is over on either path.
$game_switches[825] = true      # "V 5.1": set by the new-game intro
$game_switches[228] = true      # Giovanni gone (Silph)
$game_switches[191] = true      # Rocket gone from Saffron
$game_switches[1130] = true     # fork chosen
$game_switches[1131] = (SYNTH_PATH == "giovanni")
if SYNTH_PATH == "giovanni"
  $PokemonBag.pbStoreItem(:MASTERBALL)
  $game_switches[1173] = true   # the one Ball has been handed out
end

begin
  $PokemonSystem.bgmvolume = 0
  $PokemonSystem.sevolume = 0
rescue Exception
end
