#!/usr/bin/env ruby
# synth.rb -- host-side client for the Synthesis play harness.
#
#   ruby tools/harness/synth.rb embark --scenario silph_fork [--lane N] [--param map=757 ...]
#   ruby tools/harness/synth.rb observe            [--lane N] [--json]
#   ruby tools/harness/synth.rb act press C        [--lane N] [--json]
#   ruby tools/harness/synth.rb act walk 18 20 | act face up | act hold up 20 | act choose 1
#   ruby tools/harness/synth.rb act wait 60 | act speed 60
#   ruby tools/harness/synth.rb shot               [--lane N]
#   ruby tools/harness/synth.rb eval '<ruby>'      [--lane N]   (admin only)
#   ruby tools/harness/synth.rb teardown           [--lane N]
#
# The lane can also be chosen with SYNTH_LANE. See tools/harness/README.md.

require "json"
require "fileutils"
require "rbconfig"

module Synth
  ROOT        = File.expand_path("../..", __dir__)
  GAME_DIR    = File.join(ROOT, "game_data")
  GAME_EXE    = File.join(GAME_DIR, "Game.exe")
  BRIDGE_SRC  = File.join(__dir__, "SynthBridge.rb")
  BRIDGE_DIR  = File.join(GAME_DIR, "Data", "Scripts", "998_SynthBridge")
  BRIDGE_DST  = File.join(BRIDGE_DIR, "SynthBridge.rb")
  SCENARIOS   = File.join(__dir__, "scenarios")
  HARNESS_DIR = File.join(ROOT, ".harness")

  BOOT_TIMEOUT = 300   # seconds; first boot compiles data and is slow
  CMD_TIMEOUT  = 90    # seconds for one command to settle

  class Failure < StandardError; end

  module_function

  def windows?
    RbConfig::CONFIG["host_os"] =~ /mswin|mingw|cygwin/
  end

  def lane_dir(lane)
    File.join(HARNESS_DIR, "lane#{lane}")
  end

  def pid_file(lane)
    File.join(lane_dir(lane), "pid.txt")
  end

  def read_pid(lane)
    f = pid_file(lane)
    File.file?(f) ? File.read(f).to_i : nil
  end

  def norm(path)
    File.expand_path(path.to_s).tr("\\", "/").downcase
  end

  # Full executable path of a running pid, or nil when it is not running.
  def exe_path(pid)
    return nil unless pid && pid > 0
    if windows?
      out = `powershell -NoProfile -NonInteractive -Command "$p = Get-Process -Id #{pid.to_i} -ErrorAction SilentlyContinue; if ($p) { $p.Path }"`
      out = out.to_s.strip
      out.empty? ? nil : out
    else
      File.readlink("/proc/#{pid}/exe") rescue nil
    end
  end

  def alive?(pid)
    return false unless pid && pid > 0
    Process.kill(0, pid)
    true
  rescue Errno::ESRCH, Errno::EPERM, RangeError
    false
  end

  # The pid is ours only if it still runs this repo's game_data/Game.exe.
  def our_game?(pid)
    path = exe_path(pid)
    path && norm(path) == norm(GAME_EXE)
  end

  # Kill the recorded pid of a lane, after checking it really is our game.
  def kill_lane(lane, quiet: false)
    pid = read_pid(lane)
    return "no recorded game for lane #{lane}" unless pid
    unless alive?(pid)
      File.delete(pid_file(lane)) rescue nil
      return "game pid #{pid} (lane #{lane}) already exited"
    end
    unless our_game?(pid)
      # a game that just exited by itself (crash handler) can still answer kill(0) briefly
      8.times { break unless alive?(pid); sleep 0.25 }
      unless alive?(pid)
        File.delete(pid_file(lane)) rescue nil
        return "game pid #{pid} (lane #{lane}) exited by itself"
      end
      return "pid #{pid} is no longer #{GAME_EXE} (pid reused?); left alone"
    end
    if windows?
      system("taskkill", "/PID", pid.to_s, "/F", out: File::NULL, err: File::NULL)
    else
      Process.kill(:KILL, pid) rescue nil
    end
    20.times { break unless alive?(pid); sleep 0.25 }
    if alive?(pid)
      "FAILED to kill game pid #{pid} (lane #{lane})"
    else
      File.delete(pid_file(lane)) rescue nil
      "killed game pid #{pid} (lane #{lane})"
    end
  end

  def other_live_lanes(except)
    Dir.glob(File.join(HARNESS_DIR, "lane*")).map { |d| d[/lane(\d+)\z/, 1].to_i }
       .reject { |l| l == except }.select { |l| alive?(read_pid(l)) && our_game?(read_pid(l)) }
  end

  # --------------------------------------------------------------- embark
  def embark(scenario, lane, params = {})
    scen = File.join(SCENARIOS, scenario.end_with?(".rb") ? scenario : "#{scenario}.rb")
    raise Failure, "no scenario #{scen}" unless File.file?(scen)
    raise Failure, "no game at #{GAME_EXE}" unless File.file?(GAME_EXE)
    if alive?(read_pid(lane)) && our_game?(read_pid(lane))
      raise Failure, "lane #{lane} already has a running game (pid #{read_pid(lane)}); run teardown first"
    end
    busy = other_live_lanes(lane)
    unless busy.empty? || ENV["SYNTH_ALLOW_PARALLEL"] == "1"
      raise Failure, "lane(s) #{busy.join(', ')} already running a game; one at a time (set SYNTH_ALLOW_PARALLEL=1 to override)"
    end
    ensure_gitignore
    dir = lane_dir(lane)
    FileUtils.rm_rf(dir)
    FileUtils.mkdir_p(dir)
    FileUtils.mkdir_p(BRIDGE_DIR)
    FileUtils.cp(BRIDGE_SRC, BRIDGE_DST)

    env = { "SYNTH_BRIDGE_DIR" => dir.tr("\\", "/"), "SYNTH_SCENARIO" => scen.tr("\\", "/") }
    params.each { |k, v| env["SYNTH_PARAM_#{k.upcase}"] = v }
    File.write(File.join(dir, "params.txt"), params.map { |k, v| "#{k}=#{v}\n" }.join) unless params.empty?
    out = File.join(dir, "stdout.txt")
    opts = { chdir: GAME_DIR, out: out, err: [:child, :out], in: File::NULL }
    opts[:new_pgroup] = true if windows?
    opts[:pgroup] = true unless windows?
    pid = Process.spawn(env, GAME_EXE, **opts)
    Process.detach(pid)
    File.write(pid_file(lane), pid.to_s)
    log_line(lane, "embark scenario=#{scenario} pid=#{pid}")

    ready = File.join(dir, "ready.txt")
    deadline = Time.now + BOOT_TIMEOUT
    until File.file?(ready)
      check_crash!(lane)
      unless alive?(pid)
        raise Failure, "game exited during boot (pid #{pid}).#{tail_info(lane)}"
      end
      if Time.now > deadline
        msg = kill_lane(lane)
        raise Failure, "no ready.txt after #{BOOT_TIMEOUT}s; #{msg}.#{tail_info(lane)}"
      end
      sleep 0.5
    end
    send_cmd(lane, "wait", "5")
  end

  def ensure_gitignore
    gi = File.join(ROOT, ".gitignore")
    text = File.file?(gi) ? File.read(gi) : ""
    return if text.lines.any? { |l| l.strip == ".harness/" }
    sep = text.empty? || text.end_with?("\n") ? "" : "\n"
    File.open(gi, "a") { |f| f.write("#{sep}\n# Play harness lanes (tools/harness)\n.harness/\n") }
  end

  def log_line(lane, msg)
    File.open(File.join(lane_dir(lane), "client.log"), "a") { |f| f.puts("#{Time.now.strftime('%H:%M:%S')} #{msg}") }
  rescue StandardError
  end

  def tail_info(lane)
    s = ""
    log = File.join(lane_dir(lane), "bridge.log")
    s += "\nbridge.log (last lines):\n" + File.readlines(log).last(8).join if File.file?(log)
    out = File.join(lane_dir(lane), "stdout.txt")
    s += "\ngame stdout (last lines):\n" + File.readlines(out).last(8).join if File.file?(out) && File.size(out) > 0
    s
  end

  # Crash: report crash.txt plainly and make sure the game is gone.
  def check_crash!(lane)
    f = File.join(lane_dir(lane), "crash.txt")
    return unless File.file?(f) && File.size(f) > 0
    text = File.read(f)
    msg = kill_lane(lane)
    raise Failure, "GAME CRASHED (lane #{lane}). crash.txt:\n#{text}\n#{msg}"
  end

  # --------------------------------------------------------------- command
  def send_cmd(lane, verb, args = "", timeout: CMD_TIMEOUT)
    dir = lane_dir(lane)
    pid = read_pid(lane)
    raise Failure, "lane #{lane} has no game; run embark first" unless pid
    check_crash!(lane)
    raise Failure, "game pid #{pid} (lane #{lane}) is not running.#{tail_info(lane)}" unless alive?(pid)
    id = "#{Time.now.to_i}-#{rand(1_000_000)}"
    resp = File.join(dir, "resp.json")
    File.delete(resp) if File.file?(resp)
    tmp = File.join(dir, "cmd.tmp")
    File.binwrite(tmp, "#{id}\n#{verb}\n#{args}")
    File.rename(tmp, File.join(dir, "cmd.txt"))
    log_line(lane, "-> #{verb} #{args}")
    if verb == "wait"
      timeout = [timeout, args.to_i / 20 + 30].max
    end
    deadline = Time.now + timeout
    loop do
      if File.file?(resp)
        body = (JSON.parse(File.read(resp, encoding: "UTF-8")) rescue nil)
        if body && body["id"] == id
          File.delete(resp) rescue nil
          log_line(lane, "<- ok=#{body['ok']} mode=#{body.dig('obs', 'mode')}")
          return body
        end
      end
      check_crash!(lane)
      unless alive?(pid)
        raise Failure, "game exited without a crash report (pid #{pid}).#{tail_info(lane)}"
      end
      if Time.now > deadline
        msg = kill_lane(lane)
        raise Failure, "NO REPLY after #{timeout}s to '#{verb} #{args}' while the game was still running " \
                       "(likely a modal error box or a hang). #{msg}.#{tail_info(lane)}"
      end
      sleep 0.1
    end
  end

  # --------------------------------------------------------------- render
  def render(body)
    out = []
    unless body["ok"]
      out << "ERROR: #{body['result']}"
    end
    if body["ok"] && !body["result"].nil?
      out << "result: #{body['result']}"
    end
    o = body["obs"] || {}
    out << "mode: #{o['mode']}#{o['ready'] ? '' : ' (not settled)'}  scene: #{o['scene']}  frame: #{o['frame']}"
    out << "error: #{o['error']}" if o["error"]
    (o["texts"] || []).each { |t| out << "text: #{t}" }
    out << "speaker: #{o['speaker']}" if o["speaker"]
    out << "(more pages: the box shows part of this text; press C for the next page)" if o["more_pages"]
    if (c = o["choice"])
      out << "choice (cursor #{c['cursor']}):"
      c["options"].each_with_index { |opt, i| out << "  [#{i}]#{i == c['cursor'] ? '>' : ' '} #{opt}" }
    end
    if (ps = o["party_screen"])
      out << "party screen (cursor #{ps['cursor']}); choose N picks a slot:"
      ps["options"].each_with_index { |opt, i| out << "  [#{i}]#{i == ps['cursor'] ? '>' : ' '} #{opt}" unless opt.nil? }
    end
    if (b = o["battle"])
      out << "battle error: #{b['error']}" if b["error"]
      out << "battle vs: #{(b['opponents'] || []).join(', ')}" unless (b["opponents"] || []).empty?
      (b["battlers"] || []).each do |bt|
        st = bt["status"].to_s
        st = "" if st == "NONE" || st == "0"
        out << "  ##{bt['index']} #{bt['side'].ljust(7)} #{bt['name']} L#{bt['level']} HP #{bt['hp']}/#{bt['max_hp']}#{st.empty? ? '' : ' ' + st}#{bt['fainted'] ? ' FAINTED' : ''}"
      end
      if (m = b["menu"])
        out << "battle menu: #{m['kind']} for battler ##{m['battler']} (cursor #{m['cursor']}):"
        out << "  (spread move: all listed battlers are hit; choose any listed index to confirm)" if m["multi"]
        (m["options"] || []).each_with_index do |opt, i|
          next if opt.nil?
          out << "  [#{i}]#{i == m['cursor'] && !m['multi'] ? '>' : ' '} #{opt}"
        end
      end
    end
    if (m = o["map"])
      if m["error"]
        out << "map error: #{m['error']}"
      else
        out << "map #{m['id']} \"#{m['name']}\" #{m['width']}x#{m['height']}  you at (#{m['x']},#{m['y']}) facing #{m['facing']}#{m['event_running'] ? '  [event running]' : ''}"
        ox, oy = m["grid_origin"]
        out << "grid origin (#{ox},#{oy}); @ you, F follower, E event with graphic, t invisible event, . walkable, # blocked"
        m["grid"].each_with_index { |row, i| out << format("%3d %s", oy + i, row) }
        evs = m["events"] || []
        unless evs.empty?
          out << "nearby events: " + evs.map { |e|
            nm = e["name"].to_s.empty? ? "" : " #{e['name']}"
            "#{e['id']}#{nm}@(#{e['x']},#{e['y']})#{e['graphic'].to_s.empty? ? '' : '*'}"
          }.join(", ")
        end
      end
    end
    out << "party: #{o['party'].join(' | ')}" if o["party"] && !o["party"].empty?
    out << "partner: #{o['partner']}" if o["partner"]
    out << "followers: #{o['followers'].join(', ')}" if o["followers"]
    (o["notes"] || []).each { |n| out << "note: #{n}" }
    out.join("\n")
  end

  def teardown(lane)
    msgs = [kill_lane(lane)]
    others = other_live_lanes(lane)
    if others.empty?
      FileUtils.rm_rf(BRIDGE_DIR)
      msgs << "removed bridge from game_data"
    else
      msgs << "bridge left in game_data: lane(s) #{others.join(', ')} still running"
    end
    msgs.join("\n")
  end

  # --------------------------------------------------------------- main
  def main(argv)
    args = argv.dup
    json = !args.delete("--json").nil?
    lane = (ENV["SYNTH_LANE"] || 1).to_i
    if (i = args.index("--lane"))
      lane = args[i + 1].to_i
      args.slice!(i, 2)
    end
    timeout = CMD_TIMEOUT
    if (i = args.index("--timeout"))
      timeout = args[i + 1].to_i
      args.slice!(i, 2)
    end
    cmd = args.shift
    body = nil
    case cmd
    when "embark"
      i = args.index("--scenario")
      raise Failure, "embark needs --scenario NAME" unless i && args[i + 1]
      params = {}
      args.each_with_index do |a, j|
        next unless a == "--param"
        k, v = args[j + 1].to_s.split("=", 2)
        raise Failure, "--param needs KEY=VALUE" unless k && v && k =~ /\A\w+\z/
        params[k] = v
      end
      body = embark(args[i + 1], lane, params)
    when "observe"
      body = send_cmd(lane, "observe", "", timeout: timeout)
    when "act"
      verb = args.shift
      raise Failure, "act needs a verb: press, wait, walk, face, hold, choose, speed" unless verb
      raise Failure, "use the eval command, not act eval" if verb == "eval"
      body = send_cmd(lane, verb, args.join(" "), timeout: timeout)
    when "shot"
      body = send_cmd(lane, "shot", "", timeout: timeout)
    when "eval"
      body = send_cmd(lane, "eval", args.join(" "), timeout: timeout)
    when "teardown"
      puts teardown(lane)
      return 0
    else
      puts File.read(__FILE__).lines.take_while { |l| l.start_with?("#") }.drop(1).map { |l| l.sub(/^# ?/, "") }.join
      return cmd.nil? ? 0 : 1
    end
    puts(json ? JSON.pretty_generate(body) : render(body))
    body["ok"] ? 0 : 1
  rescue Failure => e
    puts e.message
    2
  end
end

exit(Synth.main(ARGV)) if $PROGRAM_NAME == __FILE__
