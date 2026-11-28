# encoding: utf-8
#!/usr/bin/env ruby
# tools/validate_paths.rb
#
# Story-path validator. Injects ALL dialogue_changes/*.json (build order) into
# an in-memory copy of the ORIGINAL maps, records where every block lands, and
# then checks that the story the JSON describes is the story the game will run.
#
# Usage:
#   ruby tools/validate_paths.rb <game_root_dir> [--changes DIR] [--plan FILE] [--verbose]
#
#   <game_root_dir> must contain .originals/ (untouched maps, as the build keeps
#   them) and Data/ (support files: MapInfos, System, CommonEvents, Tilesets,
#   map_connections.dat, town_map.dat, trainers.dat, trainer_types.dat, Scripts/).
#   Nothing is written to it.
#
# Checks (each failure names the map/event/page and the JSON file):
#   inject      a block failed, missed its exact index (fuzzy match), landed on a
#               command another block inserted, collided with another block on
#               the same command, sits inside a replace_commands range, or two
#               files edit one page
#   shape       switch conditionals without their ON/OFF parameter, unbalanced
#               111/412 or 102/404, indent jumps, a list not ending at indent 0
#   script      injected scripts that do not parse, undefined PBTrainers::
#               constants, pbTrainerBattle trainers missing from trainers.dat
#               event ids (pbCallBub, $game_map.events[N], eventID=) the map lacks
#   reach       story events that no transfer can reach with switch 825 ON
#               (walking, Surf/Waterfall over water terrain tags, Dive links)
#   shadow      an edited page that a higher page of the same event always beats
#   cond        an edited page whose conditions nothing can satisfy
#   registry    Synthesis switches (1126-1201) / variables (>= 334) read but never
#               set, missing from docs/switch_variable_plan.md, retired, or set on
#               maps the plan does not list
#   variant     a "_variant": GIOVANNI/OAK block not inside the matching 1131 branch
#   beat        a required story beat without a 1131 branch holding text on both sides
#   masterball  a Master Ball grant outside an "if 1173 OFF, set 1173" guard, or a
#               path (1131 ON / OFF) with no guarded grant: the game has exactly one
#   epilogue    an epilogue page (epilogue.json) not gated on its path's switches
#               (1175/1177 Oak, 1176/1180 Giovanni), a missing epilogue event, the
#               Hall of Fame starting the wrong path's state, or Mewtwo narration
#               outside a 1175/1176 branch
#   autorun     an injected early exit (115) inside an autorun page that has not
#               changed the page's condition first (freezes the player)
#   escape      text with stray escapes the message box shows literally
#   boxlen      a mod text box that wraps to 4+ rows in the 2-row message window
#               (the game's font widths and wrap rule; see the check)
#
# Items listed in KNOWN_OPEN are reported but do not fail the run. Keep that list
# short and explained; an entry that no longer fires is reported as stale.

require_relative "rpgmaker_stubs"
require_relative "inject_dialogue"
require "json"
require "set"
require "stringio"

REPO = File.expand_path("..", __dir__)

# ─── Story facts the checks rely on ──────────────────────────────────────────

SYNTH_SWITCHES = (1126..1201)
SYNTH_VAR_MIN = 334
PATH_SWITCH = 1131
LIVE_SWITCH = 825 # "V 5.1": the intro (Map 295 E4) turns it ON in every new game

# Beats that must branch on the path switch, with text on both sides.
# [map, event, page, description]
REQUIRED_BEATS = [
  [757, 10, 0, "Silph 11F: Blue after the fork"],
  [221, 2, 0, "Blaine gym"],
  [171, 7, 0, "Route 22 rival, pre-League (Encounter 10)"],
  [171, 7, 1, "Route 22 rival, post-battle"],
  [318, 3, 0, "Lance"], [318, 3, 1, "Lance rematch"], [318, 3, 2, "Lance postgame"],
  [318, 3, 3, "Lance postgame 2"], [318, 3, 4, "Lance hard mode"],
  [328, 2, 0, "Champion pre-battle"], [328, 2, 1, "Champion rematch pre-battle"],
  [328, 2, 4, "Champion hard mode"], [328, 2, 5, "Champion post-battle"],
  [328, 2, 6, "Champion rematch post-battle"],
  [187, 13, 0, "Mansion Blaine"],
  [85, 92, 0, "Viridian Giovanni"], [85, 92, 1, "Viridian Giovanni re-talk"],
  [341, 2, 0, "Hall of Fame Oak"],
]

# Edited events that are story events even though their pages do not touch a
# Synthesis ID yet.
STORY_EVENTS = {
  [472, 76] => "Fuchsia rival (Encounter 9)",
  [472, 77] => "Fuchsia rival, second carrier",
}

# The reachability flood fill reads tile passability only. Rooms whose way in is
# opened at runtime (a puzzle that changes tiles, a script) look sealed to it.
# Each entry was checked by hand; say how.
REACH_ASSUME = {
  [24, 2] => "Vermilion Gym: Surge sits behind the trash-can barrier, which the puzzle opens at runtime",
}

# Known, explained, open items: "check|key" => reason.
KNOWN_OPEN = {
  "cond|8,12,1|selfD" => "Vanilla: Nugget Bridge recruiter P1 needs self switch D, which nothing in 6.4.5 sets (the live recruiter is E16). cerulean_city.json also sets 1134 on the live E16 P0, so no story effect; the E12 P1 text is dead.",
}
# Boxes still four rows long after the 2026-11-28 split pass: wording for the owner.
BOXLEN_ONE_SENTENCE = "One sentence (or a verse/joke whose lines belong together): no sentence boundary to split at without rewording. Owner to reword or accept."
BOXLEN_HALF = "Split once at its best sentence boundary; this half is still 4 rows (one long sentence, or a third box would be needed). Owner to reword or accept."
[
  "boxlen|314,17,2|He protec, he attac, but most ", "boxlen|314,17,2|He protec, he attack, but most",
  "boxlen|105,43,0|It takes a tremendous amount o", "boxlen|105,43,1|It takes a tremendous amount o",
  "boxlen|106,5,0|According to my field data, th", "boxlen|401,2,0|I saw a lot of Rockets loiteri",
  "boxlen|469,16,0|\\C[1]Where first moonlight bat", "boxlen|469,17,0|\\C[1]Where first moonlight bat",
].each { |k| KNOWN_OPEN[k] = BOXLEN_ONE_SENTENCE }
[
  "boxlen|6,2,0|2. Monitor local trainers to i", "boxlen|181,24,0|Mewtwo responds to speech. Nov",
  "boxlen|481,5,0|Hidden ability Pokémon rarely ", "boxlen|318,3,0|My \\V[5]s are not simply stron",
  "boxlen|318,3,1|My \\V[5]s are not simply stron", "boxlen|318,3,2|My \\V[5]s are not simply stron",
  "boxlen|318,3,3|My \\V[5]s are not simply stron", "boxlen|318,3,4|My Dragons are not simply stro",
  "boxlen|469,8,0|Beat my team using only \\V[2]-", "boxlen|409,21,0|Don't mess with bikers. We run",
  "boxlen|825,24,2|There's also a \\C[1]Johto\\C[0]", "boxlen|825,24,3|There's also a \\C[1]Johto\\C[0]",
].each { |k| KNOWN_OPEN[k] = BOXLEN_HALF }

# ─── Arguments ────────────────────────────────────────────────────────────────

args = ARGV.dup
verbose = args.delete("--verbose")
opt = lambda do |name|
  i = args.index(name)
  next nil unless i
  v = args[i + 1]
  args.slice!(i, 2)
  v
end
changes_dir = opt.call("--changes") || File.join(REPO, "dialogue_changes")
plan_file = opt.call("--plan") || File.join(REPO, "docs", "switch_variable_plan.md")
game_dir = args[0] || abort("Usage: ruby tools/validate_paths.rb <game_root_dir> [--changes DIR] [--plan FILE] [--verbose]")
orig_dir = File.join(game_dir, ".originals")
data_dir = File.join(game_dir, "Data")
abort("#{orig_dir} not found: validate against untouched maps, never injected ones") unless File.directory?(orig_dir)
abort("#{data_dir} not found") unless File.directory?(data_dir)

module GameData
  class TrainerType; end unless const_defined?(:TrainerType, false)
  class Trainer; end unless const_defined?(:Trainer, false)
  class Species; end unless const_defined?(:Species, false)
end

def load_marshal(path)
  File.exist?(path) ? Marshal.load(File.binread(path)) : nil
end

# Some .dat files hold classes the stubs do not define; create them on demand.
def load_marshal_loose(path)
  return nil unless File.exist?(path)
  Marshal.load(File.binread(path))
rescue ArgumentError, TypeError => e
  if e.message =~ /undefined class\/module ([\w:]+)/
    parts = $1.split("::")
    mod = Object
    parts.each do |p|
      mod = mod.const_defined?(p, false) ? mod.const_get(p) : mod.const_set(p, Class.new)
    end
    retry
  end
  nil
end

# ─── Findings ────────────────────────────────────────────────────────────────

$findings = [] # [check, key, message]
def fail!(check, key, msg)
  $findings << [check, key, msg]
end
$warnings = []
def warn!(msg)
  $warnings << msg
end

# ─── Injection with landing records ──────────────────────────────────────────

class TrackCtx < InjectContext
  attr_reader :orig_index, :landed, :page_files, :variant_cmds, :edited_pages, :block_count

  def initialize(dir)
    super(dir, true)
    @orig_index = {}.compare_by_identity # command => [map, ev, page, original index]
    @landed = Hash.new { |h, k| h[k] = [] }.compare_by_identity # command => [[file, start]]
    @page_files = Hash.new { |h, k| h[k] = [] } # [map, ev, page] => [file]
    @variant_cmds = [] # [loc, block, command]
    @edited_pages = Set.new
    @block_count = 0
  end

  def map(map_id)
    fresh = !@maps.key?(map_id)
    m = super
    if fresh && m
      m.events.each do |eid, ev|
        ev.pages.each_with_index do |pg, pi|
          pg.list.each_with_index { |c, i| @orig_index[c] = [map_id, eid, pi, i] }
        end
      end
    end
    m
  end

  def log(msg); end

  # Copied pages keep their source page's original indices for the landing checks.
  def page_added(loc, page, source)
    return unless source
    _, m, e, p = loc
    page.list.each_with_index { |cmd, i| @orig_index[cmd] = [m, e, p, i] }
  end

  def before_page(loc, list, blocks)
    file, m, e, p = loc
    key = [m, e, p]
    @edited_pages << key
    @page_files[key] << file unless @page_files[key].include?(file)
    @block_count += blocks.length
    where = "#{file} #{describe_loc(loc)}"
    ranges = blocks.select { |b| b["type"] == "replace_commands" }.map { |b| [b["start_index"], b["end_index"]] }
    ranges.combination(2) do |(a1, a2), (b1, b2)|
      fail!("inject", "overlap|#{key.join(',')}|#{a1}|#{b1}", "#{where}: replace ranges #{a1}..#{a2} and #{b1}..#{b2} overlap") if a1 <= b2 && b1 <= a2
    end
    blocks.each do |b|
      s = b["start_index"]
      next if b["type"] == "replace_commands"
      ranges.each do |r1, r2|
        inside = b["type"] == "insert_commands" ? (s > r1 && s <= r2) : (s >= r1 && s <= r2)
        next unless inside
        fail!("inject", "inrange|#{key.join(',')}|#{s}", "#{where}: #{b["type"]} block @#{s} lies inside replace_commands #{r1}..#{r2}; it is applied and then deleted")
      end
    end
  end

  def text_landed(loc, block, list, idx)
    cmd = list[idx]
    file, m, e, p = loc
    oi = @orig_index[cmd]
    where = "#{file} #{describe_loc(loc)}"
    if oi.nil?
      fail!("inject", "oninsert|#{m},#{e},#{p}|#{block["start_index"]}", "#{where}: #{block["type"]} block @#{block["start_index"]} landed on a command another block inserted")
    elsif oi[3] != block["start_index"]
      fail!("inject", "fuzzy|#{m},#{e},#{p}|#{block["start_index"]}", "#{where}: #{block["type"]} block @#{block["start_index"]} missed its index and fuzzy-matched original command #{oi[3]}")
    end
    @landed[cmd] << [file, block["start_index"]]
    @variant_cmds << [loc, block, cmd] if block["_variant"]
  end
end

ctx = TrackCtx.new(orig_dir)
json_files = Dir.glob(File.join(changes_dir.tr("\\", "/"), "*.json")).sort
abort("No JSON files in #{changes_dir}") if json_files.empty?
all_changes = {}
json_files.each do |f|
  fn = File.basename(f)
  changes = JSON.parse(File.read(f, :encoding => "UTF-8"))
  all_changes[fn] = changes
  captured = StringIO.new
  saved = $stderr
  $stderr = captured
  begin
    stats = apply_changes(changes, ctx, fn)
  ensure
    $stderr = saved
  end
  captured.string.each_line do |l|
    next unless l =~ /Warning|Error/
    next if l =~ /ERROR: .*(did not land|edit the same command)/ # reported with more detail below
    fail!("inject", "warn|#{fn}|#{l.strip}", "#{fn}: #{l.strip}")
  end
end
ctx.landed.each do |cmd, hits|
  next unless hits.length > 1
  oi = ctx.orig_index[cmd]
  fail!("inject", "collide|#{oi && oi[0, 3].join(',')}|#{hits.map(&:last).join('+')}",
        "#{hits.map(&:first).uniq.join(', ')} Map%03d E%s P%s: blocks %s all edit original command %s; only the last one survives" %
          [oi[0], oi[1], oi[2], hits.map { |h| "@#{h[1]}" }.join(" "), oi[3]])
end
ctx.page_files.each do |(m, e, p), files|
  fail!("inject", "twofiles|#{m},#{e},#{p}", "Map%03d E%d P%d is edited by %s; indices of the later file are shifted" % [m, e, p, files.join(" and ")]) if files.length > 1
end

INJ = ctx.maps
$orig_cache = {}
def orig_map(dir, id)
  $orig_cache[id] ||= load_marshal(File.join(dir, "Map%03d.rxdata" % id))
end

# The vanilla page an edited page started from: itself, the page an appended
# page was copied from, or an empty page for one built from scratch.
EMPTY_PAGE = Struct.new(:list).new([])
def orig_page(dir, ctx, m, e, p)
  if ctx.page_sources.key?([m, e, p])
    src = ctx.page_sources[[m, e, p]]
    return src ? orig_map(dir, m).events[src[0]].pages[src[1]] : EMPTY_PAGE
  end
  orig_map(dir, m).events[e].pages[p]
end

# ─── Helpers over command lists ──────────────────────────────────────────────

# Script text of command i (joins 355 + 655 continuation lines), or nil.
def script_at(list, i)
  c = list[i]
  if c.code == 355
    s = c.parameters[0].to_s.dup
    j = i + 1
    while list[j] && list[j].code == 655
      s << "\n" << list[j].parameters[0].to_s
      j += 1
    end
    s
  elsif c.code == 111 && c.parameters[0] == 12
    c.parameters[1].to_s
  end
end

def scripts_of(list)
  out = []
  list.each_index { |i| s = script_at(list, i); out << [i, s] if s }
  out
end

# The conditional branches enclosing command i: [[cond_index, :then|:else], ...]
def enclosing(list, i)
  out = []
  want = list[i].indent
  j = i - 1
  while j >= 0 && want > 0
    c = list[j]
    if c.indent == want - 1
      if c.code == 111
        out << [j, :then]
        want -= 1
      elsif c.code == 411
        k = j - 1
        k -= 1 while k >= 0 && !(list[k].code == 111 && list[k].indent == c.indent)
        out << [k, :else] if k >= 0
        j = k
        want -= 1
      elsif [402, 403].include?(c.code) || c.code == 601 || c.code == 602 || c.code == 603
        want -= 1
      elsif ![412, 404, 604].include?(c.code)
        want -= 1
      end
    end
    j -= 1
  end
  out
end

def shape_problems(list)
  probs = []
  stack = []
  prev = 0
  list.each_with_index do |c, i|
    if c.code == 111 && c.parameters[0] == 0 && ![0, 1].include?(c.parameters[2])
      probs << "c#{i}: switch conditional #{c.parameters.inspect} has no ON/OFF parameter (the interpreter reads it as OFF)"
    end
    if c.code == 111 && c.parameters[0] == 1 && c.parameters.length < 5
      probs << "c#{i}: variable conditional #{c.parameters.inspect} is missing parameters"
    end
    probs << "c#{i}: indent jumps from #{prev} to #{c.indent}" if c.indent > prev + 1
    prev = c.indent
    case c.code
    when 111, 102 then stack << [c.code, c.indent, i]
    when 412, 404
      opener = c.code == 412 ? 111 : 102
      top = stack.last
      if top && top[0] == opener && top[1] == c.indent
        stack.pop
      else
        probs << "c#{i}: #{c.code} without a matching #{opener} at indent #{c.indent}"
      end
    end
  end
  stack.each { |code, ind, i| probs << "c#{i}: #{code} at indent #{ind} is never closed" }
  probs << "list does not end with code 0 at indent 0" unless list.last && list.last.code == 0 && list.last.indent == 0
  probs
end

def cond_atoms(pg)
  c = pg.condition
  a = []
  a << [:sw, c.switch1_id] if c.switch1_valid
  a << [:sw, c.switch2_id] if c.switch2_valid
  a << [:var, c.variable_id, c.variable_value] if c.variable_valid
  a << [:self, c.self_switch_ch] if c.self_switch_valid
  a
end

def cond_text(pg)
  t = cond_atoms(pg).map { |x| x[0] == :var ? "var#{x[1]}>=#{x[2]}" : (x[0] == :sw ? "sw#{x[1]}" : "self#{x[1]}") }
  t.empty? ? "(none)" : t.join(" ")
end

# ─── Load support data ───────────────────────────────────────────────────────

infos = load_marshal(File.join(data_dir, "MapInfos.rxdata")) || {}
system = load_marshal(File.join(data_dir, "System.rxdata"))
common_events = (load_marshal(File.join(data_dir, "CommonEvents.rxdata")) || []).compact
map_name = lambda { |id| infos[id] ? infos[id].name.to_s.dup.force_encoding("UTF-8") : "?" }
map_chain = lambda do |id|
  names = []
  seen = 0
  while id && infos[id] && seen < 10
    names << infos[id].name.to_s.dup.force_encoding("UTF-8")
    id = infos[id].parent_id
    seen += 1
  end
  names
end

all_map_ids = Dir.glob(File.join(orig_dir.tr("\\", "/"), "Map[0-9]*.rxdata")).map { |f| File.basename(f)[/\d+/].to_i }.sort
# Injected view of every map (originals for maps the JSON does not touch).
final_map = lambda { |id| INJ[id] || orig_map(orig_dir, id) }

scripts_dir = File.join(data_dir, "Scripts")
ruby_scripts = Dir.glob(File.join(scripts_dir.tr("\\", "/"), "**", "*.rb")).reject { |f| f.include?("998_SynthBridge") }
ruby_src = ruby_scripts.map { |f| File.binread(f).force_encoding("UTF-8").scrub }.join("\n")
consts = {}
ruby_src.scan(/^\s*([A-Z][A-Z0-9_]+)\s*=\s*(\d+)\s*$/) { consts[$1] = $2.to_i }

# ─── Census of switches / variables / self switches (injected game) ──────────

sw_set_on = Hash.new { |h, k| h[k] = [] }  # id => [[map, ev, page]]
sw_set_off = Hash.new { |h, k| h[k] = [] }
sw_read = Hash.new { |h, k| h[k] = [] }
var_set = Hash.new { |h, k| h[k] = [] }
var_read = Hash.new { |h, k| h[k] = [] }
self_set = Set.new # [map, ev, letter]
generic_self = Set.new(["A"]) # letters some script sets for arbitrary events (trainers)

scan_list = lambda do |list, where, map_id, ev_id|
  list.each_with_index do |c, i|
    pr = c.parameters
    case c.code
    when 121
      (pr[0]..pr[1]).each { |s| (pr[2] == 0 ? sw_set_on : sw_set_off)[s] << where }
    when 122
      (pr[0]..pr[1]).each { |v| var_set[v] << where }
    when 123
      self_set << [map_id, ev_id, pr[0]] if pr[1] == 0 && ev_id
    when 111
      sw_read[pr[1]] << where if pr[0] == 0
      var_read[pr[1]] << where if pr[0] == 1
      var_read[pr[3]] << where if pr[0] == 1 && pr[2] == 1
    end
    s = script_at(list, i)
    next unless s
    s.scan(/\$game_switches\[\s*(\w+)\s*\]\s*=\s*(true|false)/) do |id, val|
      n = id =~ /\A\d+\z/ ? id.to_i : consts[id]
      (val == "true" ? sw_set_on : sw_set_off)[n] << where if n
    end
    s.scan(/\$game_switches\[\s*(\d+)\s*\](?!\s*=[^=])/) { |id| sw_read[id[0].to_i] << where }
    s.scan(/\$game_variables\[\s*(\d+)\s*\]\s*(?:[+\-*\/]?=)(?!=)/) { |id| var_set[id[0].to_i] << where }
    s.scan(/\$game_variables\[\s*(\d+)\s*\](?!\s*[+\-*\/]?=[^=])/) { |id| var_read[id[0].to_i] << where }
    s.scan(/pbSetSelfSwitch\(\s*(@event_id|\d+)\s*,\s*["']([A-D])["']\s*,\s*true/) do |eid, letter|
      self_set << [map_id, eid == "@event_id" ? ev_id : eid.to_i, letter]
    end
    s.scan(/\$game_self_switches\[\[\s*([^,\]]+)\s*,\s*([^,\]]+)\s*,\s*["']([A-D])["']\s*\]\]\s*=\s*true/) do |m, e, letter|
      mid = m =~ /\A\d+\z/ ? m.to_i : map_id
      eid = e =~ /\A\d+\z/ ? e.to_i : (e.include?("event_id") ? ev_id : nil)
      eid ? self_set << [mid, eid, letter] : generic_self << letter
    end
  end
end

all_map_ids.each do |mid|
  m = final_map.call(mid)
  next unless m
  m.events.each do |eid, ev|
    ev.pages.each_with_index do |pg, pi|
      where = [mid, eid, pi]
      cond_atoms(pg).each do |a|
        sw_read[a[1]] << where if a[0] == :sw
        var_read[a[1]] << where if a[0] == :var
      end
      scan_list.call(pg.list, where, mid, eid)
    end
  end
end
common_events.each { |ce| scan_list.call(ce.list, [:ce, ce.id, 0], nil, nil) }
ruby_src.scan(/\$game_switches\[\s*(\w+)\s*\]\s*=\s*true/) do |id|
  n = id[0] =~ /\A\d+\z/ ? id[0].to_i : consts[id[0]]
  sw_set_on[n] << [:script] if n
end
ruby_src.scan(/\$game_variables\[\s*(\w+)\s*\]\s*[+\-]?=(?!=)/) do |id|
  n = id[0] =~ /\A\d+\z/ ? id[0].to_i : consts[id[0]]
  var_set[n] << [:script] if n
end
ruby_src.scan(/pbSetSelfSwitch\([^,]+,\s*["']([A-D])["']\s*,\s*true/) { |l| generic_self << l[0] }

def where_s(w)
  w[0] == :ce ? "CE#{w[1]}" : (w[0] == :script ? "Scripts" : "M#{w[0]} E#{w[1]} P#{w[2]}")
end

# ─── Check: conditional shape and scripts on every edited page ───────────────

pbtrainers = File.join(scripts_dir, "049_Compatibility", "PBTrainers.rb")
known_pbt = File.exist?(pbtrainers) ? File.read(pbtrainers).scan(/^\s*([A-Z]\w*)\s*=/).flatten.to_set : nil
trainer_types = load_marshal_loose(File.join(data_dir, "trainer_types.dat"))
trainers = load_marshal_loose(File.join(data_dir, "trainers.dat"))
added_trainers = File.exist?(File.join(REPO, "tools", "add_trainer.rb")) ?
  File.read(File.join(REPO, "tools", "add_trainer.rb")).scan(/^key\s*=\s*\[:(\w+),\s*"([^"]+)",\s*(\d+)\]/).map { |t, n, v| [t.to_sym, n, v.to_i] } : []
warn!("trainers.dat not loadable; trainer keys not checked") unless trainers

page_of = lambda { |maps, m, e, p| (mm = maps.call(m)) && mm.events[e] && mm.events[e].pages[p] }

ctx.edited_pages.each do |m, e, p|
  next if m == :ce
  pg = INJ[m].events[e].pages[p]
  opg = orig_page(orig_dir, ctx, m, e, p)
  key = "#{m},#{e},#{p}"
  where = "Map%03d E%d P%d (%s)" % [m, e, p, ctx.page_files[[m, e, p]].join(", ")]
  orig_probs = shape_problems(opg.list).map { |x| x.sub(/\Ac\d+: /, "") }
  shape_problems(pg.list).each do |pr|
    next if orig_probs.include?(pr.sub(/\Ac\d+: /, ""))
    fail!("shape", "#{key}|#{pr.sub(/\Ac\d+: /, '')}", "#{where}: #{pr}")
  end
  orig_scripts = scripts_of(opg.list).map(&:last).to_set
  scripts_of(pg.list).each do |i, s|
    next if orig_scripts.include?(s)
    if defined?(RubyVM::InstructionSequence)
      begin
        RubyVM::InstructionSequence.compile(s)
      rescue SyntaxError => ex
        fail!("script", "#{key}|parse|#{s[0, 40]}", "#{where} c#{i}: script does not parse: #{s.inspect[0, 120]} (#{ex.message.lines.first.to_s.strip[0, 100]})")
      end
    end
    s.scan(/PBTrainers::(\w+)/).flatten.each do |cst|
      fail!("script", "#{key}|pbt|#{cst}", "#{where} c#{i}: PBTrainers::#{cst} is not defined (NameError when this runs)") if known_pbt && !known_pbt.include?(cst)
    end
    # Event references must name an event on this map (807 had no E21/E29:
    # pbRemoveDependency(nil) crashed after the fork battle).
    refs = s.scan(/pbCallBub(?:Up|Down)?\(\s*\d+\s*,\s*(\d+)/).flatten +
           s.scan(/\$game_map\.events\[\s*(\d+)\s*\]/).flatten +
           s.scan(/\beventID\s*=\s*(\d+)/).flatten +
           s.scan(/pbAddDependency2\(\s*(\d+)/).flatten +
           s.scan(/get_character\(\s*(\d+)\s*\)/).flatten
    refs.map(&:to_i).uniq.each do |eid|
      next if eid == 0 # 0 = this event / player in get_character
      next if INJ[m].events.key?(eid)
      fail!("script", "#{key}|evref|#{eid}", "#{where} c#{i}: refers to event #{eid}, which Map%03d does not have (nil when this runs): #{s.inspect[0, 80]}" % m)
    end
    if s =~ /pbTrainerBattle\(\s*(:\w+|PBTrainers::\w+)\s*,\s*"([^"]+)"(?:\s*,[^,]*,[^,]*,\s*(\d+))?/
      tref, tname, ver = $1, $2, ($3 || 0).to_i
      tsym = tref.sub(/\A(:|PBTrainers::)/, "").to_sym
      tkey = [tsym, tname, ver]
      if trainer_types && trainer_types.respond_to?(:key?) && !trainer_types.key?(tsym)
        fail!("script", "#{key}|ttype|#{tsym}", "#{where} c#{i}: trainer type #{tsym} is not in trainer_types.dat")
      elsif trainers && trainers.respond_to?(:key?) && !trainers.key?(tkey) && !added_trainers.include?(tkey)
        fail!("script", "#{key}|trainer|#{tkey.inspect}", "#{where} c#{i}: trainer #{tkey.inspect} is in neither trainers.dat nor tools/add_trainer.rb")
      end
    end
  end
  # Autorun safety: an injected early exit must follow a condition change or transfer.
  if pg.trigger == 3
    pg.list.each_with_index do |c, i|
      next unless c.code == 115 && !ctx.orig_index.key?(c)
      j = i - 1
      safe = false
      while j >= 0 && pg.list[j].indent >= c.indent
        cc = pg.list[j]
        safe = true if [121, 122, 123, 201].include?(cc.code) && pg.list[j].indent == c.indent
        j -= 1
      end
      fail!("autorun", "#{key}|#{i}", "#{where} c#{i}: early exit in an autorun page without first changing its condition; the page restarts every frame") unless safe
    end
  end
end

# ─── Check: escapes the message box would show literally ─────────────────────
# Replays the substitutions pbMessageDisplay makes (Data/Scripts/007_Objects and
# windows/011_Messages.rb), in its order. Any backslash left afterwards is shown
# on screen as-is (e.g. a JSON "\\u2014" that should have been a dash).
FALLBACK_MESSAGE_CODES = [
  /\\sign\[[^\]]*\]/i, /\\\\/, /\\1/, /\\n\[[1-8]\]/i, /\\pn/i, /\\pm/i, /\\n/i,
  /\\\[[0-9a-f]{8}\]/i, /\\pg/i, /\\pog/i, /\\b/i, /\\r/i, /\\[Ww]\[[^\]]*\]/,
  /\\[Cc]\[[0-9]+\]/, /\\v\[[0-9]+\]/i, /\\l\[[0-9]+\]/i,
  /\\(?:f|ff|ts|cl|me|se|wt|wtnp|ch)\[[^\]]*\]|\\(?:g|cn|pt|ft|hs|wd|wm|op|cl|wu|\.|\||!|\^)/i,
]
# The game's own tokenizer: every regex pbMessageDisplay substitutes, and the
# control-code splitter, read from the game scripts in order. Falls back to the
# copy above (with a warning) if the file has moved or changed shape.
def game_message_codes(scripts_dir)
  f = Dir.glob(File.join(scripts_dir.tr("\\", "/"), "**", "*Messages.rb")).find { |x| File.read(x, :encoding => "UTF-8").include?("def pbMessageDisplay(") }
  return nil unless f
  src = File.read(f, :encoding => "UTF-8").scrub
  body = src[/def pbMessageDisplay\(.*?\n  textchunks\.push\(text\)/m]
  return nil unless body
  rxs = []
  body.each_line do |l|
    if l =~ /\btext\.gsub!\((\/(?:\\.|[^\/\\])*\/[imx]*)/
      rxs << $1
    elsif l =~ /\bwhile text\[(\/(?:\\.|[^\/\\])*\/[imx]*)\]/
      rxs << $1
    end
  end
  codes = rxs.map { |lit| eval(lit) rescue nil }.compact # literals from the game's own source
  codes.length >= 15 ? codes : nil
end
MESSAGE_CODES = game_message_codes(scripts_dir) || begin
  warn!("could not read pbMessageDisplay's escapes from the game scripts; using the built-in copy")
  FALLBACK_MESSAGE_CODES
end
message_leftover = lambda do |t|
  r = t.dup
  MESSAGE_CODES.each { |rx| r = r.gsub(rx, "") }
  r
end
ctx.edited_pages.each do |m, e, p|
  next if m == :ce
  pg = INJ[m].events[e].pages[p]
  opg = orig_page(orig_dir, ctx, m, e, p)
  orig_texts = opg.list.select { |c| [101, 401, 102].include?(c.code) }.map { |c| c.parameters[0] }.flatten.map(&:to_s).to_set
  pg.list.each_with_index do |c, i|
    next unless [101, 401, 102].include?(c.code)
    texts = c.code == 102 ? c.parameters[0] : [c.parameters[0]]
    texts.each do |t|
      t = t.to_s
      next if orig_texts.include?(t)
      bad = nil
      bad = "a control character" if t =~ /[\x00-\x08\x0b-\x1f]/
      left = message_leftover.call(t)
      bad ||= "a stray escape #{left[/\\.?/]}" if left.include?("\\")
      fail!("escape", "#{m},#{e},#{p}|#{t[0, 30]}", "Map%03d E%d P%d c%d (%s): %s, shown literally: %s" % [m, e, p, i, ctx.page_files[[m, e, p]].join(", "), bad, t.inspect]) if bad
    end
  end
end

# ─── Check: boxes too long for the message window ────────────────────────────
# The speech-bubble window (SpeechBubbles.rb: 512 x 102, frlgtextskin) shows two
# rows of text. The engine joins a 101 and its 401s with spaces and re-wraps them
# to the window (a "\n" in a line is a hard break); every row past the second
# costs a pause and a one-row scroll. Vanilla boxes are at most three rows 98% of
# the time, so a mod box that needs four or more rows fails; split it into two
# boxes at a sentence boundary. Rows are counted with the game's own wrap rule
# (getFormattedText: a word moves down when x + 2 > 444) and the per-character
# widths of its message font (Power Green 29, read in-game with text_size). The
# count matched the game's own wrap for all 4,813 mod boxes of 2026-11-28.
BOX_ROWS_MAX = 3
BOX_TEXT_WIDTH = 444
BOX_CHAR_W = [6, 6, 8, 18, 12, 12, 12, 6, 6, 8, 12, 12, 6, 12, 6, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 6, 6, 12, 14, 12, 12,
              18, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 14, 12, 12, 12, 12, 12, 12, 12, 12, 12, 8, 12, 8, 12, 12,
              8, 12, 12, 12, 12, 12, 12, 12, 12, 6, 10, 12, 6, 12, 12, 12, 12, 12, 10, 12, 12, 12, 12, 12, 12, 12, 12, 8, 6, 8, 14].freeze # " ".."~"; others 12
box_rows = lambda do |t|
  t = t.gsub(/\\pn/i, "Red").gsub(/\\v\[(\d+)\]/i) { $1 == "12" ? "Blue" : "Bulbasaur" } # typical names
  t = t.gsub(/\\n/i, "\n").gsub(/\\[a-z]+\[[^\]]*\]/i, "").gsub(/\\[.|!^<>]/, "")
  rows = 0
  t.split("\n", -1).each do |para|
    rows += 1
    x = 0
    para.split(/(\s+)/).each do |tok|
      next if tok.empty?
      w = tok.each_char.sum { |ch| (o = ch.ord) >= 32 && o <= 126 ? BOX_CHAR_W[o - 32] : 12 }
      if tok =~ /\A\s+\z/
        x += w
        next
      end
      if x > 0 && x + w + 2 > BOX_TEXT_WIDTH
        rows += 1
        x = 0
      end
      x += w
    end
  end
  rows
end
box_text = lambda do |list, i|
  msg = list[i].parameters[0].to_s.dup
  j = i + 1
  while list[j] && list[j].code == 401
    t = list[j].parameters[0].to_s
    msg << " " if t != "" && msg[-1] != " "
    msg << t
    j += 1
  end
  msg
end
ctx.edited_pages.each do |m, e, p|
  next if m == :ce
  pg = INJ[m].events[e].pages[p]
  opg = orig_page(orig_dir, ctx, m, e, p)
  orig_boxes = opg.list.each_index.select { |i| opg.list[i].code == 101 }.map { |i| box_text.call(opg.list, i) }.to_set
  pg.list.each_with_index do |c, i|
    next unless c.code == 101
    t = box_text.call(pg.list, i)
    next if orig_boxes.include?(t)
    r = box_rows.call(t.dup.force_encoding("UTF-8"))
    next if r <= BOX_ROWS_MAX
    fail!("boxlen", "#{m},#{e},#{p}|#{t[0, 30].tr("\n", " ")}","Map%03d E%d P%d c%d (%s): %d rows (window shows 2; max %d): %s" % [m, e, p, i, ctx.page_files[[m, e, p]].join(", "), r, BOX_ROWS_MAX, t[0, 70].inspect])
  end
end


# ─── Check: page shadowing and unsatisfiable conditions ──────────────────────

intro = orig_map(orig_dir, 295)
always_on = Set.new
if intro && intro.events[4]
  intro.events[4].pages[0].list.each do |c|
    always_on << c.parameters[0] if c.code == 121 && c.indent == 0 && c.parameters[2] == 0 && c.parameters[0] == c.parameters[1]
  end
end
always_on.select! { |s| sw_set_off[s].empty? }
always_on << LIVE_SWITCH if sw_set_off[LIVE_SWITCH].empty?

implied = lambda do |q_atom, p_atoms|
  p_atoms.any? { |a| a == q_atom || (q_atom[0] == :var && a[0] == :var && a[1] == q_atom[1] && a[2] >= q_atom[2]) } ||
    (q_atom[0] == :sw && always_on.include?(q_atom[1]))
end

edited_events = Hash.new { |h, k| h[k] = Set.new }
ctx.edited_pages.each { |m, e, p| edited_events[[m, e]] << p unless m == :ce }

# Story events: edited events whose injected pages touch Synthesis IDs, the
# required beats, and STORY_EVENTS. Problems there fail the run; the same
# problems on other edited events are dead text and only summarised.
synth_touch = lambda do |pg|
  pg.list.any? do |c|
    pr = c.parameters
    (c.code == 121 && SYNTH_SWITCHES.include?(pr[0])) || (c.code == 122 && pr[0] >= SYNTH_VAR_MIN) ||
      (c.code == 111 && pr[0] == 0 && SYNTH_SWITCHES.include?(pr[1])) || (c.code == 111 && pr[0] == 1 && pr[1] >= SYNTH_VAR_MIN)
  end
end
story = Set.new
edited_events.each { |(m, e), pages| story << [m, e] if pages.any? { |p| synth_touch.call(INJ[m].events[e].pages[p]) } }
REQUIRED_BEATS.each { |m, e, _p, _d| story << [m, e] }
STORY_EVENTS.each_key { |k| story << k }
dead_pages = [] # [check, message] for non-story events
story_fail = lambda do |m, e, check, key, msg|
  story.include?([m, e]) ? fail!(check, key, msg) : dead_pages << [check, msg]
end

edited_events.each do |(m, e), pages|
  ev = INJ[m].events[e]
  pages.each do |p|
    pg = ev.pages[p]
    patoms = cond_atoms(pg)
    where = "Map%03d E%d P%d (%s)" % [m, e, p, ctx.page_files[[m, e, p]].join(", ")]
    ((p + 1)...ev.pages.length).each do |q|
      qa = cond_atoms(ev.pages[q])
      next unless qa.all? { |a| implied.call(a, patoms) }
      why = qa.empty? ? "has no conditions" : "needs only #{cond_text(ev.pages[q])}, which #{qa.all? { |a| patoms.include?(a) } ? 'this page also needs' : 'is always ON in a new game'}"
      story_fail.call(m, e, "shadow", "#{m},#{e},#{p}", "#{where}: never runs; page #{q} #{why} and outranks it")
      break
    end
    patoms.each do |a|
      case a[0]
      when :self
        next if generic_self.include?(a[1]) || self_set.include?([m, e, a[1]])
        story_fail.call(m, e, "cond", "#{m},#{e},#{p}|self#{a[1]}", "#{where}: needs self switch #{a[1]}, which nothing sets for this event")
      when :sw
        next if sw_set_on[a[1]].any? || always_on.include?(a[1])
        story_fail.call(m, e, "cond", "#{m},#{e},#{p}|sw#{a[1]}", "#{where}: needs switch #{a[1]}, which nothing turns ON")
      when :var
        next if var_set[a[1]].any?
        story_fail.call(m, e, "cond", "#{m},#{e},#{p}|var#{a[1]}", "#{where}: needs variable #{a[1]} >= #{a[2]}, which nothing sets")
      end
    end
  end
end

# ─── Check: reachability through the transfer graph ──────────────────────────

class Table
  def dims
    @dims ||= @raw.unpack("l<5")
  end
  def vals
    @vals ||= @raw[20..-1].unpack("s<*")
  end
  def at(x, y = 0, z = 0)
    d = dims
    vals[x + y * d[1] + z * d[1] * d[2]]
  end
end
module RPG
  class Tileset
    attr_accessor :id, :name, :passages, :priorities, :terrain_tags
  end
end
tilesets = load_marshal_loose(File.join(data_dir, "Tilesets.rxdata")) || []

SURF_TAGS = [5, 6, 7, 8, 9, 17].freeze
passable_cache = {}
passable = lambda do |m, mid|
  passable_cache[mid] ||= begin
    ts = tilesets[m.tileset_id]
    grid = Array.new(m.width) { Array.new(m.height, true) }
    if ts && ts.passages && m.data
      m.width.times do |x|
        m.height.times do |y|
          ok = true
          [2, 1, 0].each do |z|
            t = m.data.at(x, y, z)
            next if t.nil? || t == 0
            if ts.passages.at(t) & 0x0f == 0x0f
              ok = false
              break
            end
            break if ts.priorities.at(t) == 0
          end
          # Surf (and Waterfall): water tiles block walking but not the
          # player, who has the field moves well before any story event that
          # sits behind water (Cerulean Cave). Terrain tags from
          # 011_TerrainTag.rb: DeepWater 5, WaterCurrent 6, Water 7,
          # Waterfall 8, WaterfallCrest 9, StillWater 17.
          if !ok && ts.terrain_tags
            ok = [0, 1, 2].any? { |z| t = m.data.at(x, y, z); t && t > 0 && SURF_TAGS.include?(ts.terrain_tags.at(t)) }
          end
          grid[x][y] = ok
        end
      end
    end
    grid
  end
end

# Transfers out of one event page, with branches that need switch 825 OFF dropped.
SCRIPT_TRANSFER = /(?:pbTransferUnderwater|pbTransferSurfing|pbTransferSurfingNoFade|pbTransfer\w*|pbWarp\w*)\(\s*(\d+)\s*(?:,\s*(\d+)\s*,\s*(\d+))?/
transfers_of = lambda do |list|
  out = []
  list.each_with_index do |c, i|
    dead = enclosing(list, i).any? do |ci, side|
      cc = list[ci]
      next false unless cc && cc.code == 111 && cc.parameters[0] == 0 && cc.parameters[1] == LIVE_SWITCH
      wants_on = cc.parameters[2] == 0
      (side == :then) != wants_on
    end
    next if dead
    if c.code == 201 && c.parameters[0] == 0
      out << [c.parameters[1], c.parameters[2], c.parameters[3]]
    elsif (s = script_at(list, i))
      s.scan(SCRIPT_TRANSFER) { |mm, x, y| out << [mm.to_i, x && x.to_i, y && y.to_i] }
    end
  end
  out
end

reached = Hash.new { |h, k| h[k] = Set.new }
whole = Set.new
queue = []
seed = lambda { |mid, x, y| queue << [mid, x, y] }
seed.call(system.start_map_id, system.start_x, system.start_y) if system
common_events.each { |ce| transfers_of.call(ce.list).each { |t| seed.call(*t) } }
conns = load_marshal_loose(File.join(data_dir, "map_connections.dat")) || []
town = load_marshal_loose(File.join(data_dir, "town_map.dat")) || []
town.compact.each { |r| (r[2] || []).each { |pt| seed.call(pt[4], pt[5], pt[6]) if pt[4] } }
ruby_src.scan(/(?:new_map_id\s*=\s*|pbTransfer\w*\(\s*|pbWarp\w*\(\s*)(\d+)/) { |mm| seed.call(mm[0].to_i, nil, nil) }
conn_by_map = Hash.new { |h, k| h[k] = [] }
conns.each do |a|
  conn_by_map[a[0]] << [a[3], a[4]]
  conn_by_map[a[3]] << [a[0], a[1]]
end
# Dive (map_metadata.dat DiveMap): surface <-> underwater, no event involved.
dive_by_map = Hash.new { |h, k| h[k] = [] }
(load_marshal_loose(File.join(data_dir, "map_metadata.dat")) || {}).each do |mid, md|
  d = md.instance_variable_get(:@dive_map_id) rescue nil
  next unless d.is_a?(Integer) && mid.is_a?(Integer)
  dive_by_map[mid] << d
  dive_by_map[d] << mid
end
done_events = Set.new
until queue.empty?
  mid, x, y = queue.shift
  m = final_map.call(mid)
  next unless m
  grid = passable.call(m, mid)
  fresh = []
  if x.nil? || x < 0 || y < 0 || x >= m.width || y >= m.height
    next if whole.include?(mid)
    whole << mid
    m.width.times { |xx| m.height.times { |yy| fresh << [xx, yy] if reached[mid].add?([xx, yy]) } }
  else
    next if reached[mid].include?([x, y])
    reached[mid] << [x, y]
    fresh << [x, y]
    stack = [[x, y]]
    until stack.empty?
      cx, cy = stack.pop
      [[1, 0], [-1, 0], [0, 1], [0, -1]].each do |dx, dy|
        nx, ny = cx + dx, cy + dy
        next if nx < 0 || ny < 0 || nx >= m.width || ny >= m.height
        next unless grid[nx][ny]
        next unless reached[mid].add?([nx, ny])
        fresh << [nx, ny]
        stack << [nx, ny]
      end
    end
  end
  next if fresh.empty?
  conn_by_map[mid].each do |other, edge|
    om = final_map.call(other)
    next unless om
    tiles = case edge
            when "N" then (0...om.width).map { |xx| [xx, 0] }
            when "S" then (0...om.width).map { |xx| [xx, om.height - 1] }
            when "W" then (0...om.height).map { |yy| [0, yy] }
            else (0...om.height).map { |yy| [om.width - 1, yy] }
            end
    tiles.each { |t| seed.call(other, *t) unless reached[other].include?(t) }
  end
  dive_by_map[mid].each { |other| seed.call(other, nil, nil) unless whole.include?(other) }
  m.events.each do |eid, ev|
    next if done_events.include?([mid, eid])
    near = reached[mid].include?([ev.x, ev.y]) ||
           [[1, 0], [-1, 0], [0, 1], [0, -1], [2, 0], [-2, 0], [0, 2], [0, -2]].any? { |dx, dy| reached[mid].include?([ev.x + dx, ev.y + dy]) } ||
           ev.pages.any? { |pg| [3, 4].include?(pg.trigger) }
    next unless near
    done_events << [mid, eid]
    ev.pages.each { |pg| transfers_of.call(pg.list).each { |t| seed.call(*t) } }
  end
end
event_reachable = lambda { |mid, eid| done_events.include?([mid, eid]) || REACH_ASSUME.key?([mid, eid]) }

dead = Hash.new(0)
edited_events.each do |(m, e), pages|
  next if event_reachable.call(m, e)
  n = pages.sum { |p| 1 }
  if story.include?([m, e])
    twins = all_map_ids.select { |k| k != m && map_name.call(k) == map_name.call(m) && reached.key?(k) }
    fail!("reach", "#{m},#{e}", "Map%03d E%d (%s, %s): story event that no transfer reaches with switch %d ON%s" %
      [m, e, map_name.call(m), ctx.page_files.select { |k, _| k[0] == m && k[1] == e }.values.flatten.uniq.join(", "), LIVE_SWITCH,
       twins.empty? ? "" : "; reachable map(s) with the same name: #{twins.join(', ')}"])
  else
    dead[m] += n
  end
end
dead_blocks = Hash.new(0)
all_changes.each do |_fn, ch|
  (ch["maps"] || {}).each do |ms, md|
    m = ms.to_i
    (md["events"] || {}).each do |es, ed|
      next if event_reachable.call(m, es.to_i)
      (ed["pages"] || {}).each_value { |pd| dead_blocks[m] += (pd["dialogue_blocks"] || []).length }
    end
  end
end

# ─── Check: Synthesis switch/variable registry ───────────────────────────────

plan = {} # [:sw|:var, id] => {name:, set:, status:, row:}
if File.exist?(plan_file)
  kind = :sw
  header = nil
  File.readlines(plan_file, :encoding => "UTF-8").each do |l|
    kind = :var if l =~ /^##\s+Variables/
    kind = :sw if l =~ /^##\s+/ && l !~ /Variables/
    next unless l.start_with?("|")
    cols = l.strip.sub(/\A\|/, "").sub(/\|\z/, "").split("|").map(&:strip)
    if cols[0] =~ /\AID\z/i
      header = cols.map(&:downcase)
      next
    end
    next unless cols[0] =~ /\A(?:(Switch|Variable)\s+)?(\d+)\z/
    k = $1 ? ($1 == "Switch" ? :sw : :var) : kind
    id = $2.to_i
    row = { :name => cols[1].to_s.delete("`"), :row => l.strip }
    if header
      si = header.index { |h| h =~ /set/ }
      st = header.index { |h| h =~ /status/ }
      row[:set] = cols[si] if si
      row[:status] = st ? cols[st].to_s.downcase : ""
    end
    row[:status] ||= ""
    plan[[k, id]] = row
  end
else
  fail!("registry", "noplan", "#{plan_file} not found")
end

synth_ids = []
(sw_set_on.keys | sw_set_off.keys | sw_read.keys).each { |s| synth_ids << [:sw, s] if s.is_a?(Integer) && SYNTH_SWITCHES.include?(s) }
(var_set.keys | var_read.keys).each { |v| synth_ids << [:var, v] if v.is_a?(Integer) && v >= SYNTH_VAR_MIN }
GENERIC_WORDS = %w[the and map town city gym route road house floor room left right with from rival player dialogue]
synth_ids.sort.each do |k, id|
  label = k == :sw ? "Switch #{id}" : "Variable #{id}"
  setters = k == :sw ? (sw_set_on[id] + sw_set_off[id]) : var_set[id]
  readers = k == :sw ? sw_read[id] : var_read[id]
  row = plan[[k, id]]
  if row.nil?
    fail!("registry", "#{k}#{id}|undocumented", "#{label}: used (set at #{setters.map { |w| where_s(w) }.uniq.join(', ')}; read at #{readers.map { |w| where_s(w) }.uniq.join(', ')}) but not in #{File.basename(plan_file)}")
    next
  end
  if row[:status].include?("retired")
    fail!("registry", "#{k}#{id}|retired", "#{label} (#{row[:name]}) is retired in the plan but still used at #{(setters + readers).map { |w| where_s(w) }.uniq.join(', ')}")
  end
  if setters.empty? && readers.any?
    msg = "#{label} (#{row[:name]}) is read at #{readers.map { |w| where_s(w) }.uniq.join(', ')} but nothing sets it"
    row[:status].include?("planned") ? warn!(msg + " (planned in the plan doc)") : fail!("registry", "#{k}#{id}|readnoset", msg)
  end
  set_maps = setters.map(&:first).select { |x| x.is_a?(Integer) }.uniq.sort
  next if set_maps.empty?
  doc_maps = row[:set].to_s.scan(/Map\s+(\d+)/).flatten.map(&:to_i)
  if doc_maps.any?
    extra = set_maps - doc_maps
    fail!("registry", "#{k}#{id}|setter", "#{label} (#{row[:name]}): set on Map #{extra.join(', ')}, but the plan says it is set on Map #{doc_maps.join(', ')}") if extra.any?
  else
    hint = "#{row[:set]} #{row[:name]}".downcase.scan(/[a-z]{4,}/) - GENERIC_WORDS
    set_maps.each do |sm|
      chain = map_chain.call(sm).join(" ").downcase
      next if hint.any? { |w| chain.include?(w) }
      fail!("registry", "#{k}#{id}|setter|#{sm}", "#{label} (#{row[:name]}, plan: #{row[:set] || 'no setter listed'}): set on Map #{sm} (#{map_chain.call(sm).join(' < ')}), which the plan does not describe")
    end
  end
end

# ─── Check: _variant blocks sit inside the matching path branch ──────────────

ctx.variant_cmds.each do |loc, block, cmd|
  v = block["_variant"].to_s.upcase
  want = v.include?("GIOVANNI") ? :giovanni : (v.include?("OAK") ? :oak : nil)
  next unless want
  file, m, e, p = loc
  list = m == :ce ? nil : INJ[m].events[e].pages[p].list
  next unless list
  i = list.index { |c| c.equal?(cmd) }
  next unless i
  side = nil
  enclosing(list, i).each do |ci, s|
    c = list[ci]
    next unless c.code == 111 && c.parameters[0] == 0 && c.parameters[1] == PATH_SWITCH
    on = (s == :then) == (c.parameters[2] == 0)
    side = on ? :giovanni : :oak
    break
  end
  next if side == want
  fail!("variant", "#{m},#{e},#{p}|#{block["start_index"]}",
        "#{file} Map%03d E%d P%d @%d: marked _variant %s but %s" % [m, e, p, block["start_index"], block["_variant"],
          side ? "sits in the #{side.to_s.upcase} branch" : "is not inside any switch #{PATH_SWITCH} branch, so every player sees it"])
end

# ─── Check: required story beats branch on the path ──────────────────────────

REQUIRED_BEATS.each do |m, e, p, desc|
  pg = page_of.call(final_map, m, e, p)
  unless pg
    fail!("beat", "#{m},#{e},#{p}", "Map%03d E%d P%d (%s): page does not exist" % [m, e, p, desc])
    next
  end
  list = pg.list
  ok = list.each_index.any? do |i|
    c = list[i]
    next false unless c.code == 111 && c.parameters[0] == 0 && c.parameters[1] == PATH_SWITCH
    j = i + 1
    then_text = false
    else_text = false
    j += 1 while j < list.length && !(list[j].indent == c.indent && [411, 412].include?(list[j].code)) && !(then_text ||= list[j].code == 101) && true
    j = i + 1
    while j < list.length && !(list[j].indent == c.indent && [411, 412].include?(list[j].code))
      then_text = true if list[j].code == 101
      j += 1
    end
    if list[j] && list[j].code == 411
      j += 1
      while j < list.length && !(list[j].indent == c.indent && list[j].code == 412)
        else_text = true if list[j].code == 101
        j += 1
      end
    end
    then_text && else_text
  end
  fail!("beat", "#{m},#{e},#{p}", "Map%03d E%d P%d (%s): no switch %d branch with text on both sides; both paths see the same scene" % [m, e, p, desc, PATH_SWITCH]) unless ok
end

# ─── Check: exactly one Master Ball per path ─────────────────────────────────
#
# Owner decision: one Master Ball. Every grant must sit inside "if 1173 OFF"
# and set 1173 in that branch, so at most one can ever run; and each path
# (switch 1131 ON / OFF) must have at least one such grant.

MB_SWITCH = 1173
MB_GRANT = /(pbItemBall|pbReceiveItem|pbStoreItem|pbAddItem|pbStoreItemOrPC|pbPurchaseItem|storeItem)\s*\(\s*(PBItems::MASTERBALL|:MASTERBALL)\b/
mb_paths = { :giovanni => [], :oak => [] }
mb_lists = []
all_map_ids.each do |m|
  mp = final_map.call(m)
  next unless mp && mp.respond_to?(:events)
  mp.events.each { |e, ev| ev.pages.each_with_index { |pg, p| mb_lists << ["Map%03d E%d P%d" % [m, e, p], pg.list] } }
end
common_events.each { |ce| mb_lists << ["CommonEvent #{ce.id}", ce.list] }
mb_lists.each do |where, list|
  list.each_index do |i|
    s = script_at(list, i)
    s = "item #{list[i].parameters.inspect}" if list[i].code == 126 && list[i].parameters[0] == 1 # Change Items: Master Ball is item 1
    next unless s && (s =~ MB_GRANT || s.start_with?("item [1, 0"))
    encl = enclosing(list, i)
    guard = encl.find { |ci, side| c = list[ci]; c.code == 111 && c.parameters[0] == 0 && c.parameters[1] == MB_SWITCH && c.parameters[2] == 1 && side == :then }
    sets = guard && begin
      gi = guard[0]
      j = gi + 1
      found = false
      while j < list.length && !(list[j].indent == list[gi].indent && [411, 412].include?(list[j].code))
        found = true if list[j].code == 121 && list[j].parameters[0] <= MB_SWITCH && list[j].parameters[1] >= MB_SWITCH && list[j].parameters[2] == 0
        j += 1
      end
      found
    end
    unless guard && sets
      fail!("masterball", "#{where}|#{i}", "#{where} c#{i}: gives a Master Ball outside an \"if #{MB_SWITCH} OFF ... set #{MB_SWITCH} ON\" guard; the game has exactly one (#{s.strip[0, 60]})")
      next
    end
    side = encl.find { |ci, _| c = list[ci]; c.code == 111 && c.parameters[0] == 0 && c.parameters[1] == PATH_SWITCH }
    if side.nil?
      mb_paths[:giovanni] << where
      mb_paths[:oak] << where
    else
      on = list[side[0]].parameters[2] == 0
      giov = (side[1] == :then) == on
      mb_paths[giov ? :giovanni : :oak] << where
    end
  end
end
mb_paths.each do |path, wh|
  fail!("masterball", "none|#{path}", "the #{path == :giovanni ? 'Giovanni' : 'Oak'} path has no guarded Master Ball grant") if wh.empty?
end

# ─── Check: the epilogue is path-gated (epilogue.json, draft v2 A-F) ──────────
#
# Oak-path state: 1175 (started at the Hall of Fame when 1131 is OFF) and 1177
# (Oak's lab scene done). Giovanni-path state: 1176 (started when 1131 is ON)
# and 1180 (after the closing line at the cave). 1178 (Mewtwo fought) and 1179
# (epilogue closed) are shared and never gate a page on their own.

EPI_OAK_SW = [1175, 1177]
EPI_GIO_SW = [1176, 1180]
EPI_ALL_SW = (1175..1180).to_a
EPI_EVENTS = {
  # [map, event] => :oak / :giovanni / :mixed (pages of both paths)
  [77, 7] => :mixed, [551, 7] => :mixed, [552, 7] => :mixed, [593, 7] => :mixed, [659, 7] => :mixed,
  [42, 45] => :oak, [42, 46] => :giovanni, [106, 16] => :giovanni,
}
EPI_NARRATION = [324, 2, 0] # Mewtwo: narration must sit inside a 1175 / 1176 branch

EPI_EVENTS.each do |(m, e), want|
  mp = final_map.call(m)
  ev = mp && mp.events[e]
  unless ev
    fail!("epilogue", "#{m},#{e}", "Map%03d E%d: epilogue event missing (epilogue.json)" % [m, e])
    next
  end
  ev.pages.each_with_index do |pg, p|
    ids = cond_atoms(pg).select { |a| a[0] == :sw }.map { |a| a[1] }
    next unless (ids & EPI_ALL_SW).any? || EPI_EVENTS[[m, e]] != :mixed
    shown = !pg.graphic.character_name.to_s.empty? || pg.list.any? { |c| c.code == 101 }
    oak = (ids & EPI_OAK_SW).any?
    gio = (ids & EPI_GIO_SW).any?
    where = "Map%03d E%d P%d" % [m, e, p]
    if oak && gio
      fail!("epilogue", "#{m},#{e},#{p}|both", "#{where}: page needs both an Oak-path and a Giovanni-path switch (#{cond_text(pg)})")
    elsif shown && !oak && !gio
      fail!("epilogue", "#{m},#{e},#{p}|ungated", "#{where}: epilogue page is not gated on a path switch (#{cond_text(pg)})") unless EPI_EVENTS[[m, e]] == :mixed && (ids & EPI_ALL_SW).empty?
    elsif want != :mixed && shown && (want == :oak ? gio : oak)
      fail!("epilogue", "#{m},#{e},#{p}|path", "#{where}: #{want} epilogue event shown on the other path (#{cond_text(pg)})")
    end
  end
end

# The Hall of Fame starts the right state on each side of the 1131 branch.
hof = page_of.call(final_map, 341, 2, 0)
if hof
  starts = { 1175 => nil, 1176 => nil }
  hof.list.each_with_index do |c, i|
    next unless c.code == 121 && starts.key?(c.parameters[0]) && c.parameters[2] == 0
    side = enclosing(hof.list, i).find { |ci, _| x = hof.list[ci]; x.code == 111 && x.parameters[0] == 0 && x.parameters[1] == PATH_SWITCH }
    starts[c.parameters[0]] = side && (((side[1] == :then) == (hof.list[side[0]].parameters[2] == 0)) ? :giovanni : :oak)
  end
  fail!("epilogue", "hof|1175", "Map341 E2 P0: must set 1175 in the 1131 OFF branch (got #{starts[1175].inspect})") unless starts[1175] == :oak
  fail!("epilogue", "hof|1176", "Map341 E2 P0: must set 1176 in the 1131 ON branch (got #{starts[1176].inspect})") unless starts[1176] == :giovanni
end

# Mewtwo narration: every message except the vanilla ones sits in a 1175/1176 branch.
nm, ne, np = EPI_NARRATION
npg = page_of.call(final_map, nm, ne, np)
if npg
  vanilla = (orig_map(orig_dir, nm).events[ne].pages[np].list.select { |c| c.code == 101 }.map { |c| c.parameters[0] } rescue [])
  npg.list.each_with_index do |c, i|
    next unless c.code == 101 && !vanilla.include?(c.parameters[0])
    gated = enclosing(npg.list, i).any? { |ci, side| x = npg.list[ci]; x.code == 111 && x.parameters[0] == 0 && [1175, 1176].include?(x.parameters[1]) && x.parameters[2] == 0 && side == :then }
    fail!("epilogue", "#{nm},#{ne},#{np}|#{i}", "Map%03d E%d P%d c%d: epilogue narration outside a 1175/1176 branch: %s" % [nm, ne, np, i, c.parameters[0][0, 40]]) unless gated
  end
end

# ─── Check: Map 77 lab text is ported to the alternate starter labs ──────────
#
# Johto/Hoenn/Sinnoh/custom-starter players see labs 551/552/593/659 instead of
# Map 77. A Map 77 text block whose original text has an exact whole-block twin
# in one of those labs must have a text block at every twin (any JSON), unless
# pallet_town_labs.json lists it in "_unported" (ambiguous: left to the owner).

LAB_ALTS = [551, 552, 593, 659]
lab_text = lambda do |list, i|
  c = list[i]
  next nil unless c && c.code == 101
  t = [c.parameters[0].to_s]
  j = i + 1
  while list[j] && list[j].code == 401
    t << list[j].parameters[0].to_s
    j += 1
  end
  t
end
lab_json = json_files.to_h { |f| [f, (JSON.parse(File.read(f, encoding: "UTF-8")) rescue {})] }
covered = Hash.new { |h, k| h[k] = {} }
open_ports = {}
lab_json.each do |f, d|
  (d["_unported"] || []).each { |u| open_ports[[u["from"], u["lab"].to_i]] = true }
  LAB_ALTS.each do |lab|
    ((d["maps"] || {})[lab.to_s] || {}).fetch("events", {}).each do |e, ev|
      (ev["pages"] || {}).each do |p, pg|
        (pg["dialogue_blocks"] || []).each { |b| covered[lab][[e.to_i, p.to_i, b["start_index"]]] = true if b["type"] == "text" }
      end
    end
  end
end
m77 = orig_map(orig_dir, 77)
lab_maps = LAB_ALTS.to_h { |l| [l, orig_map(orig_dir, l)] }
lab_index = LAB_ALTS.to_h do |l|
  idx = Hash.new { |h, k| h[k] = [] }
  (lab_maps[l] ? lab_maps[l].events : {}).each do |e, ev|
    ev.pages.each_with_index { |pg, p| pg.list.each_index { |i| t = lab_text.call(pg.list, i); idx[t] << [e, p, i] if t } }
  end
  [l, idx]
end
lab_json.each_value do |d|
  ((d["maps"] || {})["77"] || {}).fetch("events", {}).each do |e, ev|
    (ev["pages"] || {}).each do |p, pg|
      (pg["dialogue_blocks"] || []).each do |b|
        next unless b["type"] == "text" && m77
        page = m77.events[e.to_i] && m77.events[e.to_i].pages[p.to_i]
        t = page && lab_text.call(page.list, b["start_index"])
        next unless t
        src = "Map 77 E#{e} P#{p} @#{b["start_index"]}"
        LAB_ALTS.each do |lab|
          twins = lab_index[lab][t]
          missing = twins.reject { |k| covered[lab][k] }
          next if missing.empty? || open_ports[[src, lab]]
          where = missing.map { |x| "E%d P%d @%d" % x }.join(', ')
          if missing.size == twins.size
            fail!("labs", "#{src}|#{lab}", "#{src}: original text has an exact twin in Map #{lab} (#{where}) with no ported block: #{t.join(' ')[0, 50]}")
          else # ported to some twins; the other copies (flavour objects) still show vanilla text
            warn!("labs: Map #{lab} #{where} still vanilla (\"#{t.join(' ')[0, 40]}\"); Map 77 has several mod texts for it")
          end
        end
      end
    end
  end
end

# ─── Report ───────────────────────────────────────────────────────────────────

puts "=== validate_paths: #{json_files.length} JSON files, #{ctx.block_count} blocks, #{ctx.edited_pages.length} pages, originals from #{orig_dir} ==="
puts "Reachable maps: #{reached.keys.length} of #{all_map_ids.length} (switch #{LIVE_SWITCH} ON; always-ON switches: #{always_on.to_a.sort.join(', ')})"
if dead_blocks.any?
  puts "\nDead targets (edited events no transfer reaches; not story events): #{dead_blocks.length} maps, #{dead_blocks.values.sum} blocks"
  dead_blocks.sort.each do |m, n|
    twins = all_map_ids.select { |k| k != m && map_name.call(k) == map_name.call(m) }
    tw = twins.map { |t| "#{t}#{reached.key?(t) ? '(live)' : '(dead)'}#{INJ.key?(t) ? '[mod]' : '[no mod]'}" }
    puts "  Map%03d %-26s %4d blocks  twins: %s" % [m, map_name.call(m)[0, 26], n, tw.empty? ? "-" : tw.join(" ")]
  end if verbose || dead_blocks.length <= 60
end
unless dead_pages.empty?
  puts "\nDead text on non-story events (page shadowed or unsatisfiable): #{dead_pages.length} pages#{verbose ? '' : ' (--verbose lists them)'}"
  dead_pages.each { |c, msg| puts "  [#{c}] #{msg}" } if verbose
end
unless $warnings.empty?
  puts "\nWarnings:"
  $warnings.each { |w| puts "  #{w}" }
end
open_hits = Set.new
real = []
$findings.uniq { |c, k, _| [c, k] }.each do |check, key, msg|
  ko = KNOWN_OPEN["#{check}|#{key}"]
  if ko
    open_hits << "#{check}|#{key}"
    puts "KNOWN OPEN [#{check}] #{msg}\n    -> #{ko}" if verbose
  else
    real << [check, msg]
  end
end
stale = KNOWN_OPEN.keys.reject { |k| open_hits.include?(k) }
puts "\nKnown-open items: #{open_hits.length} (see KNOWN_OPEN in this file#{verbose ? '' : '; --verbose lists them'})"
stale.each { |k| puts "  STALE known-open entry (no longer fires, remove it): #{k}" }
by = real.group_by(&:first)
by.each do |check, items|
  puts "\n[#{check}] #{items.length}"
  items.each { |_, msg| puts "  FAIL #{msg}" }
end
puts
if real.empty? && stale.empty?
  puts "RESULT: PASS"
  exit 0
else
  puts "RESULT: FAIL (#{real.length} findings#{stale.empty? ? '' : ", #{stale.length} stale known-open entries"})"
  exit 1
end
