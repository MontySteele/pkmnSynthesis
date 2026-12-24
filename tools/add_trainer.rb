#!/usr/bin/env ruby
# tools/add_trainer.rb
#
# Adds the Silph Co. Archer (ROCKETEXEC_Archer "Archer" version 1, fought in
# silph_fork.json) to all three compiled trainer files, so each difficulty
# mode gets its own team instead of falling back to the normal one:
#
#   trainers.dat         normal  (Giovanni v4: 45/45/47/51, 1 Max Potion)
#   trainers_expert.dat  expert  (Giovanni v4: 44-48 x6, 4 Max Potions)
#   trainers_remix.dat   remix   (Giovanni v4: 45/45/46/50, 1 Max Potion)
#
# Each team is built from that mode's own Archer species and sits just under
# that mode's Giovanni v4 ace. The game stores every trainer twice, under its
# [type, name, version] key and under its integer id_number; both are written.
# Re-running is a no-op for a file that already has the entry.
#
# Usage:
#   ruby tools/add_trainer.rb <game_data_dir> [--dry-run]
#
# The game_data_dir should be the base game's root (containing Data/).

game_data_dir = ARGV[0] || abort("Usage: ruby tools/add_trainer.rb <game_data_dir> [--dry-run]")
dry_run = ARGV.include?("--dry-run")

# Stub GameData classes for Marshal deserialization
module GameData
  class TrainerType; end
  class Trainer
    attr_accessor :id, :id_number, :trainer_type, :real_name, :version, :items, :real_lose_text, :pokemon
    def initialize; end
  end
  class Species; end
end

KEY = [:ROCKETEXEC_Archer, "Archer", 1]
LOSE_TEXT = "You shouldn't have come here."

# file => [base Archer key in that file, items, team]
MODES = {
  "trainers.dat" => [
    [:ROCKETEXEC_Archer, "Archer", 0], [:MAXPOTION], [
      { species: :B57H228,  level: 46 },  # Primeape/Houndoom
      { species: :B168H110, level: 46 },  # Ariados/Weezing
      { species: :B229H208, level: 48 },  # Houndoom/Steelix (ace from v0)
      { species: :B24H89,   level: 50 },  # Arbok/Muk (anchor)
    ]],
  "trainers_expert.dat" => [
    [:ROCKETEXEC_M, "Archer", 0], [:MAXPOTION, :MAXPOTION], [
      { species: :B377H122, level: 46 },  # expert Archer v0 team
      { species: :B128H59,  level: 46 },
      { species: :B270H287, level: 47 },
      { species: :B24H89,   level: 47 },  # same anchor as normal
    ]],
  "trainers_remix.dat" => [
    [:ROCKETEXEC_M, "Archer", 0], [:MAXPOTION], [
      { species: :B121H68,  level: 45 },  # remix Archer v0 team
      { species: :B242H248, level: 45 },
      { species: :B273H465, level: 47 },
      { species: :B131H324, level: 49 },
    ]],
}

failed = false
MODES.each do |file, (base_key, items, team)|
  path = File.join(game_data_dir, "Data", file)
  unless File.exist?(path)
    warn "#{file}: not found at #{path}"
    failed = true
    next
  end
  data = Marshal.load(File.binread(path))
  if data.key?(KEY)
    puts "#{file}: #{KEY.inspect} already present (id #{data[KEY].id_number})"
    next
  end
  base = data[base_key]
  unless base
    warn "#{file}: base entry #{base_key.inspect} not found"
    failed = true
    next
  end
  trainer = Marshal.load(Marshal.dump(base))
  id_number = data.values.map(&:id_number).compact.max + 1
  ball = base.pokemon.first && base.pokemon.first[:poke_ball]
  trainer.id = KEY
  trainer.id_number = id_number
  trainer.trainer_type = KEY[0]
  trainer.real_name = KEY[1]
  trainer.version = KEY[2]
  trainer.items = items
  trainer.real_lose_text = LOSE_TEXT
  trainer.pokemon = team.map { |p| ball ? p.merge(poke_ball: ball) : p.dup }

  puts "#{file}: #{dry_run ? '[DRY RUN] would add' : 'adding'} #{KEY.inspect} id #{id_number}, items #{items.inspect}"
  puts "  " + trainer.pokemon.map { |p| "#{p[:species]} Lv.#{p[:level]}" }.join(", ")
  g4 = data[[:ROCKETBOSS, "Giovanni", 4]]
  puts "  (Giovanni v4: " + g4.pokemon.map { |p| "#{p[:species]} Lv.#{p[:level]}" }.join(", ") + ")" if g4
  next if dry_run

  data[KEY] = trainer
  data[id_number] = trainer
  File.binwrite(path, Marshal.dump(data))
end
exit(failed ? 1 : 0)
