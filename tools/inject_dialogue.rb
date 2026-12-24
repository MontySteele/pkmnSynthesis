#!/usr/bin/env ruby
# inject_dialogue.rb — Injects modified dialogue back into .rxdata map files.
#
# Usage:
#   ruby inject_dialogue.rb <data_dir> <changes.json> [--dry-run] [--lenient]
#
# Arguments:
#   data_dir     - Path to the Data/ directory containing MapXXX.rxdata files
#   changes.json - JSON file with the same structure as extract_dialogue.rb output,
#                  containing only the entries you want to modify
#   --dry-run    - Preview changes without writing files
#
# The changes JSON should have the same structure as the extraction output.
# Only maps/events/pages/blocks present in the JSON will be modified.
# All other data is preserved exactly as-is.
#
# Block types:
#   text            — Modify existing Show Text (101) or pbMessage Script (355)
#                     at start_index. Provide "lines" array with new text.
#                     Automatically detects whether the game uses native Show Text
#                     or pbMessage script calls, and handles both transparently.
#   choices         — Modify existing Show Choices (102) at start_index.
#                     Provide "choices" array with new labels.
#   script_message  — Refused (exits non-zero); it did not escape quotes.
#   insert_commands — Insert new event commands BEFORE start_index.
#                     Provide "commands" array of {code, indent, parameters}.
#                     Supports any RPG Maker XP event command code:
#                       101/401 (Show Text), 102/402/404 (Choices),
#                       121 (Control Switches), 122 (Control Variables), etc.
#   replace_commands — Remove commands from start_index to end_index (inclusive),
#                      then insert new commands at that position.
#                      Provide "end_index", "commands" array.
#
# Page structure (spec formats under "Page structure" further down):
#   pages.N.set_condition  — change an existing page's conditions.
#   events.N.append_pages  — add pages after the last one (so they outrank it);
#                            copy_from deep-copies a vanilla page, and its
#                            dialogue_blocks use that page's indices.
#   maps.N.new_events      — add an event at an unused id.
#
# Exit status is 1 on any failure: a missing map, event or page, a block that
# could not be applied, a structural error, or (unless --lenient) a block that
# missed its exact index or two blocks that edit one command.

require "json"
require_relative "rpgmaker_stubs"

# Maximum distance to search when the exact index doesn't match
FUZZY_SEARCH_RANGE = 20

# Characters that RPG Maker XP's bitmap font cannot render (they display as []).
# Map each to a safe ASCII fallback.
UNICODE_REPLACEMENTS = {
  "\u2014" => "--",  # em dash
  "\u2013" => "-",   # en dash
  "\u2018" => "'",   # left single curly quote
  "\u2019" => "'",   # right single curly quote
  "\u201C" => "\"",  # left double curly quote
  "\u201D" => "\"",  # right double curly quote
  "\u2026" => "...", # ellipsis
}.freeze

def sanitize_text(str)
  UNICODE_REPLACEMENTS.each { |from, to| str = str.gsub(from, to) }
  str
end

# ─── Text command detection ──────────────────────────────────────────────────

def pb_message_call?(cmd)
  cmd && cmd.code == 355 &&
    cmd.parameters[0].to_s =~ /(?:Kernel\.)?(?:pbMessage|pbMsg)\s*\(/i
end

def text_command?(cmd)
  return false unless cmd
  cmd.code == 101 || pb_message_call?(cmd)
end

# Search near target_index for a text command (code 101 or pbMessage 355).
# Returns [actual_index, :show_text | :pb_message] or nil.
def find_text_command_near(command_list, target_index, range = FUZZY_SEARCH_RANGE)
  # Check exact index first
  if target_index >= 0 && target_index < command_list.length
    cmd = command_list[target_index]
    return [target_index, :show_text] if cmd.code == 101
    return [target_index, :pb_message] if pb_message_call?(cmd)
  end

  # Expand outward from target
  (1..range).each do |offset|
    [target_index - offset, target_index + offset].each do |idx|
      next if idx < 0 || idx >= command_list.length
      cmd = command_list[idx]
      return [idx, :show_text] if cmd.code == 101
      return [idx, :pb_message] if pb_message_call?(cmd)
    end
  end

  nil
end

# Search near target_index for a choice command (code 102).
def find_choice_command_near(command_list, target_index, range = FUZZY_SEARCH_RANGE)
  if target_index >= 0 && target_index < command_list.length
    return target_index if command_list[target_index].code == 102
  end

  (1..range).each do |offset|
    [target_index - offset, target_index + offset].each do |idx|
      next if idx < 0 || idx >= command_list.length
      return idx if command_list[idx].code == 102
    end
  end

  nil
end

# Search near target_index for a script command (code 355).
def find_script_command_near(command_list, target_index, range = FUZZY_SEARCH_RANGE)
  if target_index >= 0 && target_index < command_list.length
    return target_index if command_list[target_index].code == 355
  end

  (1..range).each do |offset|
    [target_index - offset, target_index + offset].each do |idx|
      next if idx < 0 || idx >= command_list.length
      return idx if command_list[idx].code == 355
    end
  end

  nil
end

# ─── Show Text (101/401) handling ────────────────────────────────────────────

def apply_show_text(command_list, start_idx, new_lines)
  new_lines = new_lines.map { |l| sanitize_text(l) }

  # Count existing continuation lines (401)
  old_line_count = 1
  j = start_idx + 1
  while j < command_list.length && command_list[j].code == 401
    old_line_count += 1
    j += 1
  end

  # Set the first line
  command_list[start_idx].parameters[0] = new_lines[0]

  if new_lines.length == old_line_count
    new_lines[1..].each_with_index do |line, li|
      command_list[start_idx + 1 + li].parameters[0] = line
    end
  elsif new_lines.length < old_line_count
    remove_count = old_line_count - new_lines.length
    new_lines[1..].each_with_index do |line, li|
      command_list[start_idx + 1 + li].parameters[0] = line
    end
    command_list.slice!(start_idx + new_lines.length, remove_count)
  else
    new_lines[1...old_line_count].each_with_index do |line, li|
      command_list[start_idx + 1 + li].parameters[0] = line
    end
    insert_at = start_idx + old_line_count
    indent = command_list[start_idx].indent
    new_lines[old_line_count..].each_with_index do |line, li|
      new_cmd = RPG::EventCommand.new
      new_cmd.code = 401
      new_cmd.indent = indent
      new_cmd.parameters = [line]
      command_list.insert(insert_at + li, new_cmd)
    end
  end

  true
end

# ─── pbMessage (355/655) handling ────────────────────────────────────────────

def apply_pb_message(command_list, start_idx, new_lines)
  new_lines = new_lines.map { |l| sanitize_text(l) }
  cmd = command_list[start_idx]
  existing = cmd.parameters[0].to_s

  # Detect the wrapper format from the existing command
  wrapper_prefix = if existing =~ /^(Kernel\.pbMessage\(_INTL\()/
                     $1
                   elsif existing =~ /^(pbMessage\(_INTL\()/
                     $1
                   elsif existing =~ /^(Kernel\.pbMessage\()/
                     $1
                   elsif existing =~ /^(pbMessage\()/
                     $1
                   else
                     "pbMessage(_INTL("
                   end

  # Determine closing based on prefix
  wrapper_suffix = if wrapper_prefix.include?("_INTL(")
                     "\"))"
                   else
                     "\")"
                   end

  # Count existing continuation lines (655)
  old_count = 1
  j = start_idx + 1
  while j < command_list.length && command_list[j].code == 655
    old_count += 1
    j += 1
  end

  # Join all new lines and wrap in pbMessage
  # Use \n for line breaks within the text box
  joined_text = new_lines.join("\\n")
  new_script = "#{wrapper_prefix}\"#{joined_text}#{wrapper_suffix}"

  # Replace: single 355 command with new text, remove extra 655s
  command_list[start_idx].parameters[0] = new_script
  if old_count > 1
    command_list.slice!(start_idx + 1, old_count - 1)
  end

  true
end

# ─── Block application functions ─────────────────────────────────────────────

def apply_text_block(command_list, block)
  target_idx = block["start_index"]
  new_lines = block["lines"]

  result = find_text_command_near(command_list, target_idx)

  unless result
    $stderr.puts "    Warning: No text command (101 or pbMessage) found near index #{target_idx}. Skipping."
    return false
  end

  actual_idx, cmd_type = result
  if actual_idx != target_idx
    $stderr.puts "    Note: Adjusted text index #{target_idx} -> #{actual_idx}"
  end

  case cmd_type
  when :show_text
    apply_show_text(command_list, actual_idx, new_lines)
  when :pb_message
    apply_pb_message(command_list, actual_idx, new_lines)
  end
  actual_idx
end

def apply_choice_block(command_list, block)
  target_idx = block["start_index"]
  new_choices = block["choices"].map { |c| sanitize_text(c) }
  new_cancel = block["cancel_type"]

  actual_idx = find_choice_command_near(command_list, target_idx)
  unless actual_idx
    $stderr.puts "    Warning: No choice command (102) found near index #{target_idx}. Skipping."
    return false
  end

  if actual_idx != target_idx
    $stderr.puts "    Note: Adjusted choice index #{target_idx} -> #{actual_idx}"
  end

  cmd = command_list[actual_idx]
  cmd.parameters[0] = new_choices
  cmd.parameters[1] = new_cancel if new_cancel
  actual_idx
end

def apply_script_message_block(command_list, block)
  target_idx = block["start_index"]
  new_lines = block["lines"].map { |l| sanitize_text(l) }

  actual_idx = find_script_command_near(command_list, target_idx)
  unless actual_idx
    $stderr.puts "    Warning: No script command (355) found near index #{target_idx}. Skipping."
    return false
  end

  if actual_idx != target_idx
    $stderr.puts "    Note: Adjusted script index #{target_idx} -> #{actual_idx}"
  end

  cmd = command_list[actual_idx]

  # Count existing continuation lines (655)
  old_line_count = 1
  j = actual_idx + 1
  while j < command_list.length && command_list[j].code == 655
    old_line_count += 1
    j += 1
  end

  # Replace first line
  command_list[actual_idx].parameters[0] = new_lines[0]

  if new_lines.length == old_line_count
    new_lines[1..].each_with_index do |line, li|
      command_list[actual_idx + 1 + li].parameters[0] = line
    end
  elsif new_lines.length < old_line_count
    remove_count = old_line_count - new_lines.length
    new_lines[1..].each_with_index do |line, li|
      command_list[actual_idx + 1 + li].parameters[0] = line
    end
    command_list.slice!(actual_idx + new_lines.length, remove_count)
  else
    new_lines[1...old_line_count].each_with_index do |line, li|
      command_list[actual_idx + 1 + li].parameters[0] = line
    end
    insert_at = actual_idx + old_line_count
    indent = command_list[actual_idx].indent
    new_lines[old_line_count..].each_with_index do |line, li|
      new_cmd = RPG::EventCommand.new
      new_cmd.code = 655
      new_cmd.indent = indent
      new_cmd.parameters = [line]
      command_list.insert(insert_at + li, new_cmd)
    end
  end

  actual_idx
end

def apply_insert_commands(command_list, block)
  insert_idx = block["start_index"]
  commands = block["commands"]

  unless commands.is_a?(Array) && commands.any?
    $stderr.puts "    Warning: insert_commands block has no commands. Skipping."
    return false
  end

  unless insert_idx >= 0 && insert_idx <= command_list.length
    $stderr.puts "    Warning: insert index #{insert_idx} out of range (0..#{command_list.length}). Skipping."
    return false
  end

  # Insert commands in reverse order so they end up in the correct sequence.
  # Inserting at the same index repeatedly pushes earlier insertions forward.
  commands.reverse_each do |cmd_data|
    new_cmd = RPG::EventCommand.new
    new_cmd.code = cmd_data["code"] || 0
    new_cmd.indent = cmd_data["indent"] || 0
    new_cmd.parameters = resolve_parameters(cmd_data["parameters"] || [])
    command_list.insert(insert_idx, new_cmd)
  end

  true
end

def resolve_parameter(param)
  # Handle special string placeholders for RPG Maker objects
  if param.is_a?(Hash)
    if param["type"] == "audio_file"
      audio = RPG::AudioFile.new
      audio.name = param["name"] || ""
      audio.volume = param["volume"] || 100
      audio.pitch = param["pitch"] || 100
      return audio
    end
  end
  param
end

def resolve_parameters(params)
  return params unless params.is_a?(Array)
  params.map { |p| resolve_parameter(p) }
end

def apply_replace_commands(command_list, block)
  start_idx = block["start_index"]
  end_idx = block["end_index"]
  commands = block["commands"]

  unless commands.is_a?(Array)
    $stderr.puts "    Warning: replace_commands block has no commands. Skipping."
    return false
  end

  unless start_idx >= 0 && end_idx >= start_idx && end_idx < command_list.length
    $stderr.puts "    Warning: replace range #{start_idx}..#{end_idx} out of bounds (0..#{command_list.length - 1}). Skipping."
    return false
  end

  # Remove the old commands
  remove_count = end_idx - start_idx + 1
  command_list.slice!(start_idx, remove_count)

  # Insert new commands at the same position (in reverse to maintain order)
  commands.reverse_each do |cmd_data|
    new_cmd = RPG::EventCommand.new
    new_cmd.code = cmd_data["code"] || 0
    new_cmd.indent = cmd_data["indent"] || 0
    new_cmd.parameters = resolve_parameters(cmd_data["parameters"] || [])
    command_list.insert(start_idx, new_cmd)
  end

  $stderr.puts "    Replaced commands #{start_idx}..#{end_idx} (#{remove_count} removed, #{commands.length} inserted)"
  true
end

# ─── Change processing (shared by the CLI and the validators) ─────────────────

BLOCK_SORT = lambda do |b|
  [-(b["start_index"] || 0), ["insert_commands", "replace_commands"].include?(b["type"]) ? 1 : 0]
end

# Loads and caches maps/common events from a data directory, and collects
# errors. Validators subclass it to observe where each block lands.
class InjectContext
  attr_reader :data_dir, :maps, :errors
  attr_accessor :strict

  def initialize(data_dir, strict = false)
    @data_dir = data_dir
    @maps = {}
    @common_events = nil
    @errors = []
    @strict = strict
  end

  def map_file(map_id)
    File.join(@data_dir, "Map%03d.rxdata" % map_id)
  end

  def map(map_id)
    return @maps[map_id] if @maps.key?(map_id)
    f = map_file(map_id)
    @maps[map_id] = File.exist?(f) ? Marshal.load(File.binread(f)) : nil
  end

  def common_events
    return @common_events if @common_events
    f = File.join(@data_dir, "CommonEvents.rxdata")
    @common_events = File.exist?(f) ? Marshal.load(File.binread(f)) : nil
  end

  def log(msg)
    $stderr.puts msg
  end

  # A result that differs from what the JSON asks for.
  def error(loc, msg)
    @errors << [loc, msg]
    log "    ERROR: #{msg}"
  end

  # Pages created by append_pages / new_events: [map, event, page] =>
  # [source_event, source_page] when copied, nil when built from scratch.
  def page_sources
    @page_sources ||= {}
  end

  # Hooks for validators. loc = [file, map_id or :ce, event_id, page_idx].
  # page_added: a page was appended (copy = the vanilla page it was copied from, or nil).
  def page_added(loc, page, source); end
  def before_page(loc, list, blocks); end
  def before_block(loc, block, list); end
  def text_landed(loc, block, list, actual_idx); end
  def after_page(loc, list); end
end

def describe_loc(loc)
  loc[1] == :ce ? "CommonEvent #{loc[2]}" : format("Map%03d E%s P%s", loc[1], loc[2], loc[3])
end

# Applies the dialogue_blocks of one page. Returns [applied, failed].
def apply_page_blocks(list, blocks, loc, ctx)
  applied = 0
  failed = 0
  hit = {}.compare_by_identity # command object -> start_index of the block that edited it
  ctx.before_page(loc, list, blocks)
  blocks.sort_by(&BLOCK_SORT).each do |block|
    ctx.before_block(loc, block, list)
    result = case block["type"]
             when "text" then apply_text_block(list, block)
             when "choices" then apply_choice_block(list, block)
             when "script_message"
               # The pbMessage-in-a-script path has no users and does not escape
               # quotes; refuse it rather than write something half-right.
               $stderr.puts "    Error: script_message blocks are not supported (start_index #{block["start_index"]})."
               false
             when "insert_commands" then apply_insert_commands(list, block)
             when "replace_commands" then apply_replace_commands(list, block)
             else
               $stderr.puts "  Warning: Unknown block type '#{block["type"]}'"
               false
             end
    if result.is_a?(Integer) # text/choices: the index the block really edited
      target = list[result]
      if result != block["start_index"] && ctx.strict
        ctx.error(loc, "#{describe_loc(loc)}: #{block["type"]} block @#{block["start_index"]} did not land on its exact index (landed on #{result})")
      end
      if hit.key?(target)
        ctx.error(loc, "#{describe_loc(loc)}: blocks @#{hit[target]} and @#{block["start_index"]} edit the same command; one overwrites the other") if ctx.strict
      end
      hit[target] = block["start_index"]
      ctx.text_landed(loc, block, list, result)
    end
    if result
      applied += 1
    else
      failed += 1
    end
  end
  ctx.after_page(loc, list)
  [applied, failed]
end

# ─── Page structure: set_condition, append_pages, new_events ─────────────────
#
# A condition spec is a hash; a key that is present is set, null clears it, a
# key that is absent keeps the page's (or the copied page's) value:
#   {"switch1_id": 1130, "switch2_id": null, "variable": [341, 2], "self_switch": "A"}
# ("variable" means variable >= value, as in the editor.)
#
# A page spec (append_pages entries, new_events pages):
#   {"copy_from": 0 | {"event": 76, "page": 0},   # a vanilla page, deep-copied
#    "trigger": 0-4, "conditions": {...}, "graphic": {"character_name": "", ...},
#    "commands": [...],                            # whole list (instead of copy)
#    "dialogue_blocks": [...]}                     # applied to the copied list,
#                                                  # at the copied page's indices
# copy_from always reads the page as it was before this file edited it.

COND_KEYS = %w[switch1_id switch2_id variable self_switch].freeze

def apply_condition_spec(page, spec, where)
  raise ArgumentError, "#{where}: conditions must be an object" unless spec.is_a?(Hash)
  unknown = spec.keys.reject { |k| k.start_with?("_") } - COND_KEYS
  raise ArgumentError, "#{where}: unknown condition key(s) #{unknown.join(', ')}" if unknown.any?
  c = page.condition
  if spec.key?("switch1_id")
    v = spec["switch1_id"]
    c.switch1_valid = !v.nil?
    c.switch1_id = v || 1
  end
  if spec.key?("switch2_id")
    v = spec["switch2_id"]
    c.switch2_valid = !v.nil?
    c.switch2_id = v || 1
  end
  if spec.key?("variable")
    v = spec["variable"]
    raise ArgumentError, "#{where}: variable must be [id, value] or null" unless v.nil? || (v.is_a?(Array) && v.length == 2)
    c.variable_valid = !v.nil?
    c.variable_id, c.variable_value = v ? v : [1, 0]
  end
  if spec.key?("self_switch")
    v = spec["self_switch"]
    raise ArgumentError, "#{where}: self_switch must be A-D or null" unless v.nil? || %w[A B C D].include?(v)
    c.self_switch_valid = !v.nil?
    c.self_switch_ch = v || "A"
  end
end

def build_command(cmd_data)
  new_cmd = RPG::EventCommand.new
  new_cmd.code = cmd_data["code"] || 0
  new_cmd.indent = cmd_data["indent"] || 0
  new_cmd.parameters = resolve_parameters(cmd_data["parameters"] || [])
  new_cmd
end

def blank_page
  pg = RPG::Event::Page.new
  pg.condition = RPG::Event::Page::Condition.new
  apply_condition_spec(pg, { "switch1_id" => nil, "switch2_id" => nil, "variable" => nil, "self_switch" => nil }, "blank")
  g = RPG::Event::Page::Graphic.new
  g.tile_id = 0; g.character_name = ""; g.character_hue = 0
  g.direction = 2; g.pattern = 0; g.opacity = 255; g.blend_type = 0
  pg.graphic = g
  pg.move_type = 0; pg.move_speed = 3; pg.move_frequency = 3
  mr = RPG::MoveRoute.new
  mr.repeat = true; mr.skippable = false
  mc = RPG::MoveCommand.new
  mc.code = 0; mc.parameters = []
  mr.list = [mc]
  pg.move_route = mr
  pg.walk_anime = true; pg.step_anime = false; pg.direction_fix = false
  pg.through = false; pg.always_on_top = false; pg.trigger = 0
  pg.list = [build_command({ "code" => 0, "indent" => 0, "parameters" => [] })]
  pg
end

# Builds one page from a spec. snapshot(event_id) returns that event's pages as
# they were before this file touched them. Returns [page, source or nil].
def build_page(spec, event_id, snapshot, where)
  src = spec["copy_from"]
  source = nil
  if src.nil?
    page = blank_page
  else
    se, sp = src.is_a?(Hash) ? [src["event"], src["page"]] : [event_id, src]
    pages = snapshot.call(se)
    raise ArgumentError, "#{where}: copy_from event #{se} page #{sp} does not exist" unless pages && pages[sp]
    page = Marshal.load(Marshal.dump(pages[sp]))
    source = [se, sp]
  end
  if spec["commands"]
    raise ArgumentError, "#{where}: give either copy_from with dialogue_blocks or commands, not both" if src && spec["commands"]
    page.list = spec["commands"].map { |c| build_command(c) }
    page.list << build_command({ "code" => 0, "indent" => 0, "parameters" => [] }) unless page.list.last && page.list.last.code == 0 && page.list.last.indent == 0
  end
  page.trigger = spec["trigger"] if spec.key?("trigger")
  apply_condition_spec(page, spec["conditions"], where) if spec["conditions"]
  (spec["graphic"] || {}).each do |k, v|
    next if k.start_with?("_")
    raise ArgumentError, "#{where}: unknown graphic key #{k}" unless page.graphic.respond_to?("#{k}=")
    page.graphic.send("#{k}=", v)
  end
  [page, source]
end

# Applies a whole changes hash (one JSON file). Returns a stats hash.
def apply_changes(changes, ctx, file_label = "")
  stats = { :modifications => 0, :failures => 0, :maps_modified => [], :ce_modified => false }
  struct_error = lambda do |loc, msg|
    ctx.error(loc, msg)
  end

  (changes["maps"] || {}).each do |map_id_str, map_changes|
    next if map_id_str.start_with?("_")
    map_id = map_id_str.to_i
    map = ctx.map(map_id)
    unless map
      ctx.log "Warning: #{ctx.map_file(map_id)} not found, skipping map #{map_id}"
      stats[:failures] += 1
      next
    end
    ctx.log "Processing Map#{"%03d" % map_id} (#{map_changes["name"] || "?"})..."
    modified = false

    # Pages as they were before this file edited them, for copy_from.
    snap = {}
    snapshot = lambda do |eid|
      next snap[eid] if snap.key?(eid)
      snap[eid] = map.events[eid] && Marshal.load(Marshal.dump(map.events[eid].pages))
    end
    specs = (map_changes["events"] || {}).values.flat_map { |ec| ec["append_pages"] || [] } +
            (map_changes["new_events"] || {}).values.flat_map { |ne| ne["pages"] || [] }
    specs.each do |sp|
      src = sp["copy_from"]
      next if src.nil?
      eid = src.is_a?(Hash) ? src["event"] : nil
      eid ? snapshot.call(eid) : nil
    end
    (map_changes["events"] || {}).each { |eid, ec| snapshot.call(eid.to_i) if ec["append_pages"] }

    # Adds one page to an event and applies its dialogue_blocks.
    add_page = lambda do |event, event_id, spec, where|
      begin
        page, source = build_page(spec, event_id, snapshot, where)
      rescue ArgumentError => ex
        struct_error.call([file_label, map_id, event_id, event.pages.length], ex.message)
        stats[:failures] += 1
        next
      end
      idx = event.pages.length
      event.pages << page
      loc = [file_label, map_id, event_id, idx]
      ctx.page_sources[[map_id, event_id, idx]] = source
      ctx.page_added(loc, page, source)
      ctx.log "  Event #{event_id}: added page #{idx}#{source ? " (copy of E#{source[0]} P#{source[1]})" : ''}"
      stats[:modifications] += 1
      modified = true
      blocks = spec["dialogue_blocks"] || []
      if blocks.any?
        ok, bad = apply_page_blocks(page.list, blocks, loc, ctx)
        stats[:modifications] += ok
        stats[:failures] += bad
      end
    end

    (map_changes["events"] || {}).each do |event_id_str, event_changes|
      next if event_id_str.start_with?("_")
      event_id = event_id_str.to_i
      event = map.events[event_id]
      unless event
        ctx.log "  Warning: Event #{event_id} not found in map #{map_id}"
        stats[:failures] += 1
        next
      end

      (event_changes["pages"] || {}).each do |page_idx_str, page_changes|
        page_idx = page_idx_str.to_i
        page = event.pages[page_idx]
        unless page
          ctx.log "  Warning: Page #{page_idx} not found for event #{event_id}"
          stats[:failures] += 1
          next
        end
        if page_changes["set_condition"]
          begin
            apply_condition_spec(page, page_changes["set_condition"], "Map#{map_id} E#{event_id} P#{page_idx}")
            stats[:modifications] += 1
            modified = true
          rescue ArgumentError => ex
            struct_error.call([file_label, map_id, event_id, page_idx], ex.message)
            stats[:failures] += 1
          end
        end
        ok, bad = apply_page_blocks(page.list, page_changes["dialogue_blocks"] || [], [file_label, map_id, event_id, page_idx], ctx)
        stats[:modifications] += ok
        stats[:failures] += bad
        modified = true if ok > 0
      end

      (event_changes["append_pages"] || []).each_with_index do |spec, n|
        add_page.call(event, event_id, spec, "Map#{map_id} E#{event_id} append_pages[#{n}]")
      end
    end

    (map_changes["new_events"] || {}).each do |event_id_str, ne|
      next if event_id_str.start_with?("_")
      event_id = event_id_str.to_i
      if map.events.key?(event_id)
        struct_error.call([file_label, map_id, event_id, 0], "Map#{map_id}: new_events #{event_id} already exists (#{map.events[event_id].name}); pick a free id")
        stats[:failures] += 1
        next
      end
      unless ne["x"].is_a?(Integer) && ne["y"].is_a?(Integer) && (ne["pages"] || []).any?
        struct_error.call([file_label, map_id, event_id, 0], "Map#{map_id}: new_events #{event_id} needs integer x, y and at least one page")
        stats[:failures] += 1
        next
      end
      ev = RPG::Event.new
      ev.id = event_id
      ev.name = ne["name"] || "EV%03d" % event_id
      ev.x = ne["x"]
      ev.y = ne["y"]
      ev.pages = []
      map.events[event_id] = ev
      ctx.log "  Added event #{event_id} (#{ev.name}) at (#{ev.x},#{ev.y})"
      modified = true
      ne["pages"].each_with_index do |spec, n|
        add_page.call(ev, event_id, spec, "Map#{map_id} new_events #{event_id} pages[#{n}]")
      end
    end
    stats[:maps_modified] << map_id if modified
  end

  ce_changes = changes["common_events"] || {}
  if ce_changes.any?
    ces = ctx.common_events
    if ces
      ctx.log "Processing CommonEvents..."
      ce_changes.each do |ce_id_str, ce_change|
        ce_id = ce_id_str.to_i
        ce = ces.find { |c| c && c.id == ce_id }
        unless ce
          ctx.log "  Warning: Common event #{ce_id} not found"
          stats[:failures] += 1
          next
        end
        ok, bad = apply_page_blocks(ce.list, ce_change["dialogue_blocks"] || [], [file_label, :ce, ce_id, 0], ctx)
        stats[:modifications] += ok
        stats[:failures] += bad
        stats[:ce_modified] = true if ok > 0
      end
    else
      ctx.log "Warning: CommonEvents.rxdata not found"
      stats[:failures] += ce_changes.length
    end
  end
  stats
end

# ─── Main ────────────────────────────────────────────────────────────────────

def main
  args = ARGV.reject { |a| a.start_with?("--") }
  data_dir = args[0]
  changes_file = args[1]
  dry_run = ARGV.include?("--dry-run")
  # Strict is the default: a block that misses its exact index, or two blocks
  # that edit one command, is a failure. --lenient restores the old fuzzy
  # behaviour (warnings only) for experiments; never use it in a build.
  strict = !ARGV.include?("--lenient")

  unless data_dir && changes_file
    $stderr.puts "Usage: ruby inject_dialogue.rb <data_dir> <changes.json> [--dry-run] [--lenient]"
    exit 1
  end

  unless File.directory?(data_dir)
    $stderr.puts "Error: Data directory not found: #{data_dir}"
    exit 1
  end

  unless File.exist?(changes_file)
    $stderr.puts "Error: Changes file not found: #{changes_file}"
    exit 1
  end

  changes = JSON.parse(File.read(changes_file))
  # A dry run resolves every block against an in-memory copy exactly as a real
  # run would, and only skips writing the files.
  ctx = InjectContext.new(data_dir, strict)
  stats = apply_changes(changes, ctx, File.basename(changes_file))

  files_written = 0
  unless dry_run
    stats[:maps_modified].each do |map_id|
      File.binwrite(ctx.map_file(map_id), Marshal.dump(ctx.map(map_id)))
      files_written += 1
      $stderr.puts "  Written: #{ctx.map_file(map_id)}"
    end
    if stats[:ce_modified]
      path = File.join(data_dir, "CommonEvents.rxdata")
      File.binwrite(path, Marshal.dump(ctx.common_events))
      files_written += 1
      $stderr.puts "  Written: #{path}"
    end
  end

  failures = stats[:failures] + ctx.errors.length
  $stderr.puts ""
  $stderr.puts "=== Injection #{dry_run ? "(DRY RUN) " : ""}Complete ==="
  $stderr.puts "Modifications applied: #{stats[:modifications]}"
  $stderr.puts "Failures:              #{failures}"
  $stderr.puts "Files written:         #{files_written}" unless dry_run
  exit(failures > 0 ? 1 : 0)
end

main if $0 == __FILE__
