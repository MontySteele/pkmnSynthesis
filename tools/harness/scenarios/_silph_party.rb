# Shared setup for the Silph Co. scenarios (included, not a scenario itself):
# the player a real run would bring to Silph Co. 7F-11F. Six Pokemon at level
# 52-55, six badges, some money, Hyper Potions, sound muted.

# --param weak=1: one level-5 Magikarp instead, to lose the fork battle cheaply.
party = [[:VENUSAUR, 55], [:PIDGEOT, 53], [:ALAKAZAM, 53],
         [:LAPRAS, 52], [:ARCANINE, 54], [:SNORLAX, 52]]
party = [[:MAGIKARP, 5]] if SynthBridge.param(:weak, false)
party.each do |sp, lv|
  pbAddPokemonSilent(sp, lv)
end
$Trainer.party.each { |pk| pk.heal }
6.times { |i| $Trainer.badges[i] = true }
$Trainer.money = 20000
$Trainer.has_pokedex = true if $Trainer.respond_to?(:has_pokedex=)
$PokemonBag.pbStoreItem(:HYPERPOTION, 5) rescue nil
$game_variables[7] = 0          # starter choice -> Blue's party 18

# Rocket still holds Silph; neither the fork nor Blue's 11F scene has happened.
$game_switches[191] = false     # ROCKET GONE - SAFFRON
$game_switches[228] = false     # Giovanni gone (Silph)
$game_switches[630] = false     # Saffron cutscene over
$game_switches[1130] = false    # Synthesis fork chosen
$game_switches[1131] = false    # Giovanni path
$game_switches[825] = true      # "V 5.1": set by the new-game intro (map 295) and on every Continue

# Quiet: nobody is at the machine.
begin
  $PokemonSystem.bgmvolume = 0
  $PokemonSystem.sevolume = 0
rescue Exception
end
