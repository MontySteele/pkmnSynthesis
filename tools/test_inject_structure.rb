#!/usr/bin/env ruby
# encoding: utf-8
# Tests for the page-structure features of inject_dialogue.rb:
# set_condition, append_pages and new_events, plus the exit status on
# structural errors and that --dry-run writes nothing.
#
# Usage: ruby tools/test_inject_structure.rb
# Builds a one-map data folder in a temp directory; touches nothing else.

require "json"
require "tmpdir"
require "fileutils"
require "open3"
require_relative "rpgmaker_stubs"

TOOL = File.join(__dir__, "inject_dialogue.rb")
$fails = 0
$count = 0

def check(name, ok, detail = nil)
  $count += 1
  if ok
    puts "  ok   #{name}"
  else
    $fails += 1
    puts "  FAIL #{name}#{detail ? " -- #{detail}" : ''}"
  end
end

def cmd(code, indent, params)
  c = RPG::EventCommand.new
  c.code = code
  c.indent = indent
  c.parameters = params
  c
end

def page(trigger, sw1, list)
  pg = RPG::Event::Page.new
  cd = RPG::Event::Page::Condition.new
  cd.switch1_valid = !sw1.nil?
  cd.switch1_id = sw1 || 1
  cd.switch2_valid = false
  cd.switch2_id = 1
  cd.variable_valid = false
  cd.variable_id = 1
  cd.variable_value = 0
  cd.self_switch_valid = false
  cd.self_switch_ch = "A"
  pg.condition = cd
  g = RPG::Event::Page::Graphic.new
  g.tile_id = 0; g.character_name = "rival"; g.character_hue = 0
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
  pg.through = false; pg.always_on_top = false
  pg.trigger = trigger
  pg.list = list
  pg
end

def make_map(dir)
  m = RPG::Map.new
  m.width = 20; m.height = 15
  ev = RPG::Event.new
  ev.id = 5; ev.name = "Rival"; ev.x = 3; ev.y = 4
  ev.pages = [
    page(3, 8, [cmd(101, 0, ["Hello."]), cmd(101, 0, ["Battle time."]), cmd(121, 0, [165, 165, 0]), cmd(0, 0, [])]),
    page(0, 165, [cmd(0, 0, [])]),
  ]
  m.events = { 5 => ev }
  File.binwrite(File.join(dir, "Map001.rxdata"), Marshal.dump(m))
end

def run(dir, changes, *flags)
  path = File.join(dir, "changes.json")
  File.write(path, JSON.generate(changes))
  out, status = Open3.capture2e("ruby", TOOL, dir, path, *flags)
  [out, status.exitstatus]
end

def load(dir)
  Marshal.load(File.binread(File.join(dir, "Map001.rxdata")))
end

GOOD = {
  "maps" => {
    "1" => {
      "events" => {
        "5" => {
          "pages" => {
            "1" => { "set_condition" => { "switch1_id" => 1160, "self_switch" => "B" } },
          },
          "append_pages" => [
            { "copy_from" => 0, "conditions" => { "switch1_id" => 1174, "switch2_id" => 584 },
              "dialogue_blocks" => [
                { "start_index" => 1, "type" => "text", "lines" => ["Path text."] },
                { "start_index" => 3, "type" => "insert_commands",
                  "commands" => [{ "code" => 121, "indent" => 0, "parameters" => [1160, 1160, 0] }] },
              ] },
            { "trigger" => 0, "conditions" => { "switch1_id" => 1160 }, "graphic" => { "character_name" => "" },
              "commands" => [] },
          ],
        },
      },
      "new_events" => {
        "9" => { "name" => "Marker", "x" => 7, "y" => 8,
                 "pages" => [{ "commands" => [{ "code" => 101, "indent" => 0, "parameters" => ["New."] }] },
                             { "copy_from" => { "event" => 5, "page" => 0 }, "conditions" => { "variable" => [341, 2] } }] },
      },
    },
  },
}.freeze

Dir.mktmpdir("inject_struct") do |dir|
  puts "Valid structure changes"
  make_map(dir)
  before = File.binread(File.join(dir, "Map001.rxdata"))
  out, code = run(dir, GOOD, "--dry-run")
  check("dry run exits 0", code == 0, out.lines.grep(/ERROR|Warning/).join.strip)
  check("dry run writes nothing", File.binread(File.join(dir, "Map001.rxdata")) == before)

  out, code = run(dir, GOOD)
  check("real run exits 0", code == 0, out.lines.grep(/ERROR|Warning/).join.strip)
  m = load(dir)
  ev = m.events[5]
  check("event 5 now has 4 pages", ev.pages.length == 4, ev.pages.length.to_s)
  c1 = ev.pages[1].condition
  check("set_condition sets switch 1 and self switch",
        c1.switch1_valid && c1.switch1_id == 1160 && c1.self_switch_valid && c1.self_switch_ch == "B")
  check("set_condition leaves absent keys alone", c1.switch2_valid == false && c1.variable_valid == false)
  p2 = ev.pages[2]
  check("copied page keeps trigger and graphic", p2.trigger == 3 && p2.graphic.character_name == "rival")
  check("copied page conditions replaced",
        p2.condition.switch1_id == 1174 && p2.condition.switch2_valid && p2.condition.switch2_id == 584)
  check("blocks apply at the copied page's indices",
        p2.list.map(&:code) == [101, 101, 121, 121, 0] && p2.list[1].parameters[0] == "Path text." &&
        p2.list[3].parameters[0] == 1160, p2.list.map { |c| [c.code, c.parameters] }.inspect)
  check("source page 0 is untouched", ev.pages[0].list.length == 4 && ev.pages[0].list[1].parameters[0] == "Battle time.")
  check("copy is deep (not shared with page 0)", !p2.list[0].equal?(ev.pages[0].list[0]))
  p3 = ev.pages[3]
  check("scratch page: list ends with a terminator",
        p3.list.length == 1 && p3.list[0].code == 0 && p3.list[0].indent == 0)
  check("scratch page: graphic override and condition",
        p3.graphic.character_name == "" && p3.condition.switch1_valid && p3.condition.switch1_id == 1160 && p3.trigger == 0)
  ne = m.events[9]
  check("new event created", ne && ne.id == 9 && ne.x == 7 && ne.y == 8 && ne.name == "Marker" && ne.pages.length == 2)
  check("new event page 0 from commands",
        ne && ne.pages[0].list.map(&:code) == [101, 0] && ne.pages[0].condition.switch1_valid == false)
  check("new event page 1 copied from another event, variable condition",
        ne && ne.pages[1].list.length == 4 && ne.pages[1].condition.variable_valid &&
        ne.pages[1].condition.variable_id == 341 && ne.pages[1].condition.variable_value == 2)
end

def expect_error(name, changes, pattern)
  Dir.mktmpdir("inject_struct") do |dir|
    make_map(dir)
    out, code = run(dir, changes)
    check("#{name}: exits non-zero", code != 0, "exit #{code}")
    check("#{name}: says why", out =~ pattern, out.lines.last(4).join.strip)
  end
end

puts "Structural errors"
expect_error("new_events id in use",
             { "maps" => { "1" => { "new_events" => { "5" => { "x" => 1, "y" => 1, "pages" => [{ "commands" => [] }] } } } } },
             /already exists/)
expect_error("new_events without position",
             { "maps" => { "1" => { "new_events" => { "12" => { "pages" => [{ "commands" => [] }] } } } } },
             /needs integer x, y/)
expect_error("copy_from missing page",
             { "maps" => { "1" => { "events" => { "5" => { "append_pages" => [{ "copy_from" => 7 }] } } } } },
             /copy_from event 5 page 7 does not exist/)
expect_error("unknown condition key",
             { "maps" => { "1" => { "events" => { "5" => { "pages" => { "0" => { "set_condition" => { "switch3_id" => 4 } } } } } } } },
             /unknown condition key/)
expect_error("bad self switch",
             { "maps" => { "1" => { "events" => { "5" => { "append_pages" => [{ "copy_from" => 0, "conditions" => { "self_switch" => "E" } }] } } } } },
             /self_switch must be A-D/)
expect_error("missing event",
             { "maps" => { "1" => { "events" => { "44" => { "pages" => { "0" => { "dialogue_blocks" => [] } } } } } } },
             /Event 44 not found/)
expect_error("missing map",
             { "maps" => { "2" => { "events" => {} } } },
             /not found, skipping map 2/)
expect_error("fuzzy hit (strict by default)",
             { "maps" => { "1" => { "events" => { "5" => { "pages" => { "0" => { "dialogue_blocks" => [
               { "start_index" => 2, "type" => "text", "lines" => ["x"] }] } } } } } } },
             /did not land on its exact index/)

expect_error("two blocks on one command",
             { "maps" => { "1" => { "events" => { "5" => { "pages" => { "0" => { "dialogue_blocks" => [
               { "start_index" => 0, "type" => "text", "lines" => ["a"] },
               { "start_index" => 2, "type" => "text", "lines" => ["b"] }] } } } } } } },
             /edit the same command|did not land/)

puts "Lenient mode"
Dir.mktmpdir("inject_struct") do |dir|
  make_map(dir)
  out, code = run(dir, { "maps" => { "1" => { "events" => { "5" => { "pages" => { "0" => { "dialogue_blocks" => [
    { "start_index" => 2, "type" => "text", "lines" => ["x"] }] } } } } } } }, "--lenient")
  check("--lenient lets a near miss through", code == 0, out.lines.last(3).join.strip)
end

puts ""
puts "#{$count - $fails}/#{$count} passed"
exit($fails.zero? ? 0 : 1)
