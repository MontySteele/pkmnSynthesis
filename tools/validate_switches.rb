# encoding: utf-8
#!/usr/bin/env ruby
# tools/validate_switches.rb
#
# Checks that the base game never touches the Synthesis ID ranges:
# switches 1126-1201 and variables 334 and up (docs/switch_variable_plan.md).
#
# It scans the ORIGINAL game data, never injected maps: game_root/.originals
# for every map and CommonEvents.rxdata it holds, Data/ for files missing there
# (refused if Data/ is marked as injected). Covered: page conditions, Control
# Switches/Variables (121/122), conditional branches (111), scripts (355/655
# and script conditions) using $game_switches[N], $game_variables[N],
# pbSet/pbGet(N), common events, System.rxdata names, and the Ruby scripts in
# Data/Scripts.
#
# Usage: ruby tools/validate_switches.rb <game_root_dir>
# Exit status 1 on any collision or on data it cannot read.

require_relative 'rpgmaker_stubs'
require 'set'

game_dir = ARGV[0] || abort("Usage: ruby tools/validate_switches.rb <game_root_dir>")
data_dir = File.join(game_dir, "Data")
orig_dir = File.join(game_dir, ".originals")

SW_RANGE = 1126..1201
VAR_MIN = 334
INJECTED_MARKER = ".synthesis_injected"

errors = []
used = Hash.new { |h, k| h[k] = [] } # "switch 1130" => [where]

# Original copy of a Data file, or nil.
source_for = lambda do |name|
  o = File.join(orig_dir, name)
  next o if File.exist?(o)
  d = File.join(data_dir, name)
  next nil unless File.exist?(d)
  if File.exist?(File.join(data_dir, INJECTED_MARKER))
    errors << "#{name}: not in .originals and Data/ is injected; cannot check it"
    next nil
  end
  d
end

sw_hit = lambda { |id, where| used["switch #{id}"] << where if id.is_a?(Integer) && SW_RANGE.include?(id) }
var_hit = lambda { |id, where| used["variable #{id}"] << where if id.is_a?(Integer) && id >= VAR_MIN }
range_hit = lambda do |a, b, where, kind|
  next unless a.is_a?(Integer) && b.is_a?(Integer)
  if kind == :sw
    ([a, SW_RANGE.first].max..[b, SW_RANGE.last].min).each { |i| sw_hit.(i, where) }
  else
    ([a, VAR_MIN].max..b).each { |i| var_hit.(i, where) }
  end
end
script_hits = lambda do |s, where|
  s.scan(/\$game_switches\[\s*(\d+)\s*\]/) { sw_hit.($1.to_i, where + " (script)") }
  s.scan(/\$game_variables\[\s*(\d+)\s*\]/) { var_hit.($1.to_i, where + " (script)") }
  s.scan(/\bpb(?:Set|Get)\(\s*(\d+)/) { var_hit.($1.to_i, where + " (script)") }
end

scan_list = lambda do |list, where|
  list.each_with_index do |cmd, ci|
    w = "#{where} c#{ci}"
    pr = cmd.parameters
    case cmd.code
    when 121 then range_hit.(pr[0], pr[1], w, :sw)
    when 122
      range_hit.(pr[0], pr[1], w, :var)
      var_hit.(pr[4], w + " (operand)") if pr[3] == 1
    when 111
      case pr[0]
      when 0 then sw_hit.(pr[1], w)
      when 1
        var_hit.(pr[1], w)
        var_hit.(pr[3], w) if pr[2] == 1
      when 12 then script_hits.(pr[1].to_s, w)
      end
    when 355, 655 then script_hits.(pr[0].to_s, w)
    end
  end
end

map_names = Set.new
Dir.glob(File.join(orig_dir.tr("\\", "/"), "Map[0-9]*.rxdata")).each { |f| map_names << File.basename(f) }
Dir.glob(File.join(data_dir.tr("\\", "/"), "Map[0-9]*.rxdata")).each { |f| map_names << File.basename(f) }
errors << "no map files under #{game_dir}" if map_names.empty?

map_names.sort.each do |name|
  path = source_for.(name) or next
  map_id = name[/\d+/].to_i
  begin
    data = Marshal.load(File.binread(path))
  rescue => e
    errors << "#{name}: #{e.class}: #{e.message}"
    next
  end
  next unless data.respond_to?(:events) && data.events
  data.events.each do |eid, ev|
    ev.pages.each_with_index do |page, pi|
      where = "Map%03d E%d P%d" % [map_id, eid, pi]
      c = page.condition
      sw_hit.(c.switch1_id, where + " (page condition)") if c.switch1_valid
      sw_hit.(c.switch2_id, where + " (page condition)") if c.switch2_valid
      var_hit.(c.variable_id, where + " (page condition)") if c.variable_valid
      scan_list.(page.list, where) if page.list
    end
  end
end

if (ce_path = source_for.("CommonEvents.rxdata"))
  begin
    Marshal.load(File.binread(ce_path)).compact.each do |ce|
      sw_hit.(ce.switch_id, "CommonEvent #{ce.id} (trigger switch)") if ce.trigger.to_i > 0
      scan_list.(ce.list, "CommonEvent #{ce.id}")
    end
  rescue => e
    errors << "CommonEvents.rxdata: #{e.class}: #{e.message}"
  end
else
  errors << "CommonEvents.rxdata not found" unless errors.any? { |x| x.start_with?("CommonEvents") }
end

scripts = Dir.glob(File.join(data_dir.tr("\\", "/"), "Scripts", "**", "*.rb")).reject { |f| f.include?("998_SynthBridge") }
scripts.each do |f|
  src = File.binread(f).force_encoding("UTF-8").scrub
  src.each_line.with_index do |line, n|
    next if line =~ /^\s*#/
    script_hits.(line, "#{f.sub(/.*Scripts\//, 'Scripts/')}:#{n + 1}")
  end
end

sys_path = File.join(data_dir, "System.rxdata")
if File.exist?(sys_path)
  begin
    sys = Marshal.load(File.binread(sys_path))
    (sys.switches || []).each_with_index do |nm, i|
      used["switch #{i}"] << "System.rxdata name #{nm.to_s.strip.inspect}" if SW_RANGE.include?(i) && nm.to_s.strip != ""
    end
    (sys.variables || []).each_with_index do |nm, i|
      used["variable #{i}"] << "System.rxdata name #{nm.to_s.strip.inspect}" if i >= VAR_MIN && nm.to_s.strip != ""
    end
  rescue => e
    errors << "System.rxdata: #{e.class}: #{e.message}"
  end
end

puts "=== Synthesis ID collision report (base game, originals) ==="
puts "Ranges: switches #{SW_RANGE.first}-#{SW_RANGE.last}, variables #{VAR_MIN}+"
puts "Scanned: #{map_names.length} maps, common events, #{scripts.length} scripts"
if used.empty?
  puts "CLEAR - the base game uses no Synthesis switch or variable"
else
  used.keys.sort_by { |k| [k[0], k[/\d+/].to_i] }.each do |k|
    puts "COLLISION #{k}:"
    used[k].first(10).each { |u| puts "  #{u}" }
    puts "  ... #{used[k].length - 10} more" if used[k].length > 10
  end
end
errors.each { |e| puts "ERROR: #{e}" }
exit((used.empty? && errors.empty?) ? 0 : 1)
