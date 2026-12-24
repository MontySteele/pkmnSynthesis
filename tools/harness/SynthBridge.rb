# SynthBridge -- in-game half of the Synthesis play harness.
#
# Installed by tools/harness/synth.rb into Data/Scripts/998_SynthBridge/ so it
# loads after the engine and before 999_Main. It is completely inert unless the
# game is launched with SYNTH_BRIDGE_DIR set, so a normal launch is unaffected.
#
# When active it:
#   * skips the title screen and boots straight into a scenario script
#   * never writes save files (real saves in %APPDATA% are not touched)
#   * polls <dir>/cmd.txt every frame and answers in <dir>/resp.json
#   * injects virtual button presses through the Input module
#   * records script errors to <dir>/crash.txt before the engine dies
#
# Protocol: cmd.txt is "<id>\n<verb>\n<args...>". The reply is one JSON object
# {"id":..., "ok":..., "result":..., "obs":{...}} written atomically.

if ENV["SYNTH_BRIDGE_DIR"] && !ENV["SYNTH_BRIDGE_DIR"].empty?

module SynthBridge
  DIR        = ENV["SYNTH_BRIDGE_DIR"].gsub("\\", "/")
  CMD_PATH   = DIR + "/cmd.txt"
  RESP_PATH  = DIR + "/resp.json"
  CRASH_PATH = DIR + "/crash.txt"
  LOG_PATH   = DIR + "/bridge.log"
  ERRORS_PATH = DIR + "/errors.txt"
  SHOT_DIR   = DIR + "/shots"
  # Stand-in for %APPDATA%\infinitefusion: saves, errorlog and keybindings
  # resolve here, so the owner's real saves are never read or written.
  DATA_DIR   = DIR + "/appdata/"

  SETTLE_FRAMES  = 8     # consecutive "ready" frames before a reply is sent
  SETTLE_TIMEOUT = 1600  # frames to wait for the game to become ready (a double-battle turn can take ~800)
  PRESS_GAP      = 6     # frames between queued virtual presses
  WALK_STUCK     = 60    # frames without progress before a walk is abandoned

  DIRS = { "DOWN" => 2, "LEFT" => 4, "RIGHT" => 6, "UP" => 8 }
  DIR_NAMES = { 2 => "down", 4 => "left", 6 => "right", 8 => "up" }
  DELTA = { 2 => [0, 1], 4 => [-1, 0], 6 => [1, 0], 8 => [0, -1] }

  @frame = 0
  @queue = []
  @current = nil
  @pending = nil
  @vtrig = nil
  @vpress = nil
  @vdir = 0
  @text_windows = []
  @cmd_windows = []
  @battle = nil
  @battle_menu = nil
  @battle_paused = 0
  @in_tick = false
  @notes = []
  @shot_count = 0
  @booted = false

  class << self
    attr_accessor :battle, :battle_menu, :battle_paused, :party_screen
    attr_reader :frame

    # ------------------------------------------------------------------ util
    def log(msg)
      File.open(LOG_PATH, "a") { |f| f.puts("[#{@frame}] #{msg}") }
    rescue Exception
    end

    def crash(e, where)
      File.open(CRASH_PATH, "a") { |f| f.puts(error_text(e, where)); f.puts("-----") }
    rescue Exception
    end

    def error_text(e, where)
      text = "where: #{where}\nclass: #{e.class}\nmessage: #{e.message}\n"
      text + "backtrace:\n" + (e.backtrace || [])[0, 15].join("\n") + "\n"
    end

    # A script error the game survives (it would normally pop a modal box and
    # carry on, e.g. PBDebug.logonerr around move effects). Recorded, not fatal.
    def nonfatal(e, where)
      File.open(ERRORS_PATH, "a") { |f| f.puts(error_text(e, where)); f.puts("-----") }
      @notes << "script error (game continued; real player would see an error popup): #{e.class}: #{e.message.to_s[0, 200]}"
    rescue Exception
    end

    def note(msg)
      @notes << msg
    end

    # Runs the scene loop that 999_Main would run, so an uncaught error is
    # written to crash.txt and the process exits instead of blocking on
    # mkxp-z's modal error box (nobody is there to dismiss it).
    def run_scenes
      begin
        $scene.main until $scene.nil?
      rescue Exception => e
        raise if e.is_a?(SystemExit)
        crash(e, e.class.to_s == "Reset" ? "soft reset (F12)" : "uncaught error in scene loop")
        log("fatal #{e.class}: #{e.message}; exiting")
        Process.exit!(3)
      end
    end

    def json(o)
      case o
      when nil then "null"
      when true, false then o.to_s
      when Integer then o.to_s
      when Float then (o.nan? || o.infinite?) ? "null" : o.to_s
      when Symbol then json(o.to_s)
      when String
        s = o.dup.force_encoding("UTF-8")
        s = s.scrub("?") if s.respond_to?(:scrub)
        '"' + s.gsub(/[\\"\x00-\x1f]/) { |c|
          case c
          when "\\" then "\\\\"
          when '"' then "\\\""
          when "\n" then "\\n"
          when "\r" then "\\r"
          when "\t" then "\\t"
          else format("\\u%04x", c.ord)
          end
        } + '"'
      when Array then "[" + o.map { |v| json(v) }.join(",") + "]"
      when Hash then "{" + o.map { |k, v| json(k.to_s) + ":" + json(v) }.join(",") + "}"
      else json(o.to_s)
      end
    end

    def clean_text(t)
      s = t.to_s.dup
      s.gsub!(/<[^>]*>/, "")
      s.gsub!(/\\[A-Za-z]+\[[^\]]*\]/, "")
      s.gsub!(/\\[A-Za-z!.|^<>]/, "")
      s.gsub!(/[\001\002]/, "")
      s.gsub!(/\s*\n\s*/, " ")
      s.strip
    end

    # ----------------------------------------------------------- registries
    def register_text(w)
      @text_windows << w
    end

    def register_cmd(w)
      @cmd_windows << w
    end

    def alive?(w)
      !w.disposed?
    rescue Exception
      false
    end

    def prune
      @text_windows.reject! { |w| !alive?(w) }
      @cmd_windows.reject! { |w| !alive?(w) }
    end

    def visible_texts
      @text_windows.select { |w|
        alive?(w) && w.visible && w.text && !clean_text(w.text).empty? rescue false
      }
    end

    def active_cmd_window
      @cmd_windows.reverse.find { |w|
        alive?(w) && w.visible && w.active && w.respond_to?(:commands) && w.commands && !w.commands.empty? rescue false
      }
    end

    # ---------------------------------------------------------------- state
    def interpreter_running?
      pbMapInterpreterRunning?
    rescue Exception
      false
    end

    def free_roam?
      return false unless $scene.is_a?(Scene_Map)
      return false if @battle
      return false if interpreter_running?
      return false if $game_player.moving?
      return false if $game_temp.player_transferring
      return false if $game_temp.message_window_showing
      return false unless visible_texts.empty?
      true
    rescue Exception
      false
    end

    def mode
      return "battle_menu" if @battle_menu
      return "choice" if active_cmd_window
      return "party" if @party_screen
      texts = visible_texts
      if @battle
        return "battle_message" if @battle_paused > 0 && texts.none? { |w| w.busy? rescue false }
        return "battle_busy"
      end
      unless texts.empty?
        w = texts.last
        busy = (w.busy? rescue false)
        pausing = (w.pausing? rescue false)
        return "message" if pausing || !busy
        return "message_typing"
      end
      return "map" if free_roam?
      "busy"
    end

    def ready?(m = mode)
      %w[battle_menu choice party battle_message message map].include?(m)
    end

    # ---------------------------------------------------------- observation
    def tile_walkable?(x, y)
      return false unless $game_map.valid?(x, y)
      [2, 4, 6, 8].any? { |d| $game_map.passable?(x, y, d) }
    rescue Exception
      false
    end

    def event_info(ev)
      { "id" => ev.id, "name" => ev.name, "x" => ev.x, "y" => ev.y,
        "graphic" => (ev.character_name rescue ""),
        "through" => (ev.through rescue false) }
    end

    def observe_map
      return nil unless $game_map && $game_player
      px, py = $game_player.x, $game_player.y
      events = $game_map.events.values.select { |ev|
        (ev.x - px).abs <= 9 && (ev.y - py).abs <= 7
      }
      visible = events.select { |ev| !(ev.character_name rescue "").to_s.empty? }
      followers = ($PokemonTemp.dependentEvents.realEvents rescue []) || []
      rows = []
      ((py - 6)..(py + 6)).each do |y|
        row = ""
        ((px - 8)..(px + 8)).each do |x|
          if !$game_map.valid?(x, y)
            row << " "
          elsif x == px && y == py
            row << "@"
          elsif followers.any? { |ev| ev && ev.x == x && ev.y == y }
            row << "F"
          elsif visible.any? { |ev| ev.x == x && ev.y == y }
            row << "E"
          elsif events.any? { |ev| ev.x == x && ev.y == y } && tile_walkable?(x, y)
            row << "t"
          elsif tile_walkable?(x, y)
            row << "."
          else
            row << "#"
          end
        end
        rows << row
      end
      { "id" => $game_map.map_id, "name" => ($game_map.name rescue "?"),
        "width" => $game_map.width, "height" => $game_map.height,
        "x" => px, "y" => py, "facing" => DIR_NAMES[$game_player.direction],
        "event_running" => interpreter_running?,
        "grid_origin" => [px - 8, py - 6], "grid" => rows,
        "events" => events.sort_by { |ev| ev.id }.map { |ev| event_info(ev) } }
    rescue Exception => e
      { "error" => "#{e.class}: #{e.message}" }
    end

    def observe_battle
      return nil unless @battle
      b = @battle
      out = { "battlers" => [] }
      b.battlers.each do |bt|
        next unless bt
        out["battlers"] << {
          "index" => bt.index,
          "side" => (bt.opposes? ? "foe" : (b.pbOwnedByPlayer?(bt.index) ? "you" : "partner")),
          "name" => bt.name, "level" => bt.level, "hp" => bt.hp, "max_hp" => bt.totalhp,
          "status" => bt.status.to_s, "fainted" => bt.fainted?
        }
      end
      out["opponents"] = (b.opponent || []).map { |t| t.full_name rescue t.name } rescue []
      if @battle_menu
        m = @battle_menu
        cw = m[:cw]
        menu = { "kind" => m[:kind], "battler" => m[:battler], "cursor" => (cw.index rescue nil) }
        if m[:kind] == "fight"
          bt = b.battlers[m[:battler]]
          menu["options"] = bt.moves.map { |mv|
            "#{mv.name} (#{mv.type}, PP #{mv.pp}/#{mv.total_pp})"
          }
        elsif m[:kind] == "target"
          # options[i] is battler index i; nil = not a valid target
          menu["options"] = m[:options].each_with_index.map { |t, i|
            next nil if t.nil?
            side = b.battlers[i] && b.battlers[i].opposes? ? "foe" : (i == m[:battler] ? "self" : "ally")
            "#{t.to_s.empty? ? '(fainted)' : t} (#{side})"
          }
          menu["multi"] = m[:multi]
        else
          menu["options"] = m[:options]
        end
        out["menu"] = menu
      end
      out
    rescue Exception => e
      { "error" => "#{e.class}: #{e.message}" }
    end

    def observe
      m = mode
      obs = { "frame" => @frame, "mode" => m, "ready" => ready?(m),
              "scene" => $scene.class.to_s }
      obs["texts"] = visible_texts.map { |w| clean_text(w.text) }.uniq
      sp = speaker
      obs["speaker"] = sp if sp && !obs["texts"].empty? && !@battle
      last = visible_texts.last
      if last && (last.busy? rescue false) && (last.pausing? rescue false)
        obs["more_pages"] = true   # long message: C shows the next page of the same text
      end
      cw = active_cmd_window
      if cw
        obs["choice"] = { "options" => cw.commands.map { |c| clean_text(c) }, "cursor" => cw.index }
      end
      if @party_screen && !cw
        ps = @party_screen
        obs["party_screen"] = { "options" => (ps.synth_slots rescue []), "cursor" => (ps.synth_cursor rescue nil) }
      end
      obs["battle"] = observe_battle if @battle
      obs["map"] = observe_map unless @battle
      if $Trainer
        obs["party"] = $Trainer.party.map { |p|
          "#{p.name} L#{p.level} #{p.hp}/#{p.totalhp}"
        } rescue []
      end
      if $PokemonGlobal
        partner = $PokemonGlobal.partner rescue nil
        obs["partner"] = partner[1].to_s if partner
        followers = ($PokemonGlobal.dependentEvents || []).map { |d| d[8].to_s } rescue []
        obs["followers"] = followers unless followers.empty?
      end
      unless @notes.empty?
        obs["notes"] = @notes.dup
        @notes.clear
      end
      obs
    rescue Exception => e
      { "frame" => @frame, "mode" => "error", "error" => "#{e.class}: #{e.message}" }
    end

    # -------------------------------------------------------- virtual input
    def vtrig?(b)
      !@vtrig.nil? && b == @vtrig
    end

    def vpress?(b)
      (!@vpress.nil? && b == @vpress)
    end

    def vdir
      @vdir
    end

    def button_const(name)
      case name.upcase
      when "C", "USE", "A_BUTTON" then Input::USE
      when "B", "BACK" then Input::BACK
      when "A", "ACTION" then Input::ACTION
      when "UP" then Input::UP
      when "DOWN" then Input::DOWN
      when "LEFT" then Input::LEFT
      when "RIGHT" then Input::RIGHT
      else nil
      end
    end

    def dir_of_button(b)
      return 2 if b == Input::DOWN
      return 4 if b == Input::LEFT
      return 6 if b == Input::RIGHT
      return 8 if b == Input::UP
      0
    end

    def turn_player(d)
      case d
      when 2 then $game_player.turn_down
      when 4 then $game_player.turn_left
      when 6 then $game_player.turn_right
      when 8 then $game_player.turn_up
      end
    end

    # Breadth-first path over the current map. Returns a list of directions.
    def find_path(tx, ty)
      sx, sy = $game_player.x, $game_player.y
      return [] if sx == tx && sy == ty
      prev = { [sx, sy] => nil }
      frontier = [[sx, sy]]
      goal = nil
      target_open = false
      until frontier.empty? || prev.size > 6000
        x, y = frontier.shift
        [2, 4, 6, 8].each do |d|
          nx, ny = x + DELTA[d][0], y + DELTA[d][1]
          next if prev.key?([nx, ny])
          if nx == tx && ny == ty
            if ($game_player.passable?(x, y, d) rescue false)
              prev[[nx, ny]] = [x, y, d]
              goal = [nx, ny]
              target_open = true
            else
              goal = [x, y]            # stop beside a blocked target
              @face_after = d
            end
            break
          end
          next unless ($game_player.passable?(x, y, d) rescue false)
          prev[[nx, ny]] = [x, y, d]
          frontier << [nx, ny]
        end
        break if goal
      end
      return nil unless goal
      @face_after = nil if target_open
      path = []
      node = goal
      while prev[node]
        x, y, d = prev[node]
        path.unshift(d)
        node = [x, y]
      end
      path
    end

    # ------------------------------------------------------------- commands
    def poll
      return unless File.exist?(CMD_PATH)
      raw = File.open(CMD_PATH, "rb") { |f| f.read }
      File.delete(CMD_PATH)
      lines = raw.force_encoding("UTF-8").split("\n", 3)
      id = lines[0].to_s.strip
      verb = lines[1].to_s.strip
      args = lines[2].to_s
      @pending = { :id => id, :verb => verb, :ok => true, :result => nil,
                   :wait => 0, :ready_for => 0 }
      begin
        dispatch(verb, args)
      rescue Exception => e
        @pending[:ok] = false
        @pending[:result] = "#{e.class}: #{e.message}"
        @queue.clear
        @current = nil
      end
    end

    def dispatch(verb, args)
      case verb
      when "observe"
        @pending[:immediate] = true
      when "press"
        args.split.each do |tok|
          name, times = tok.split("x", 2)
          # allow "DOWNx3"; a bare name containing x is not expected
          b = button_const(name)
          raise "unknown button #{name}" unless b
          (times ? times.to_i : 1).times { @queue << [:press, b] }
        end
      when "wait"
        @queue << [:wait, [[args.to_i, 1].max, 2000].min]
      when "walk"
        tx, ty = args.split.map { |v| v.to_i }
        @face_after = nil
        path = find_path(tx, ty)
        raise "no path to (#{tx},#{ty})" unless path
        @queue << [:walk, path, @face_after] unless path.empty? && !@face_after
      when "face"
        d = DIRS[args.strip.upcase]
        raise "unknown direction #{args}" unless d
        @queue << [:face, d]
      when "hold"
        # Hold a direction for N frames (default 20). The engine only moves,
        # or bumps into a player-touch event such as a door, once a direction
        # has been held for more than frame_rate/20 frames; `press` is one frame.
        name, n = args.split
        d = DIRS[name.to_s.upcase]
        raise "unknown direction #{name}" unless d
        @queue << [:hold, d, [[(n || 20).to_i, 1].max, 400].min]
      when "choose"
        n = args.to_i
        if @battle_menu
          opts = (observe_battle["menu"]["options"] rescue nil) || []
          if @battle_menu[:kind] == "target" && @battle_menu[:multi]
            # spread move: every listed battler is hit; just confirm
          else
            raise "option #{n} out of range" if n < 0 || n >= opts.length
            raise "option #{n} is not selectable" if opts[n].nil?
            if @battle_menu[:kind] == "fight"
              mv = @battle.battlers[@battle_menu[:battler]].moves[n] rescue nil
              raise "move slot #{n} is empty" unless mv && mv.id
            end
            @battle_menu[:cw].index = n
          end
        elsif (cw = active_cmd_window)
          raise "option #{n} out of range" if n < 0 || n >= cw.commands.length
          cw.index = n
        elsif @party_screen
          slots = @party_screen.synth_slots
          n = slots.length - 1 if n >= slots.length - 1   # Cancel
          raise "party slot #{n} is empty" if n < 0 || slots[n].nil?
          @party_screen.synth_select(n)
        else
          raise "no menu or choice is open"
        end
        @queue << [:wait, 3]
        @queue << [:press, Input::USE]
      when "shot"
        Dir.mkdir(SHOT_DIR) unless File.directory?(SHOT_DIR)
        @shot_count += 1
        path = format("%s/shot_%04d.png", SHOT_DIR, @shot_count)
        if Graphics.respond_to?(:screenshot)
          Graphics.screenshot(path)
        else
          bmp = Graphics.snap_to_bitmap
          bmp.to_file(path)
          bmp.dispose
        end
        @pending[:result] = path
        @pending[:immediate] = true
      when "speed"
        Graphics.frame_rate = [[args.to_i, 20].max, 240].min
        @pending[:result] = Graphics.frame_rate
        @pending[:immediate] = true
      when "eval"
        @pending[:result] = eval(args, TOPLEVEL_BINDING).inspect
        @pending[:immediate] = true
      else
        raise "unknown verb #{verb}"
      end
    end

    def reply
      body = { "id" => @pending[:id], "ok" => @pending[:ok],
               "result" => @pending[:result], "obs" => observe }
      tmp = RESP_PATH + ".tmp"
      File.open(tmp, "wb") { |f| f.write(json(body)) }
      File.delete(RESP_PATH) if File.exist?(RESP_PATH)
      File.rename(tmp, RESP_PATH)
      @pending = nil
    end

    # Advances the queued virtual input by one frame.
    def step_queue
      @vtrig = nil
      @vpress = nil
      @vdir = 0
      @current ||= @queue.shift
      return unless @current
      kind = @current[0]
      case kind
      when :press
        @current[2] ||= 0
        if @current[2] == 0
          @vtrig = @current[1]
          @vpress = @current[1]
          @vdir = dir_of_button(@current[1])
        end
        @current[2] += 1
        @current = nil if @current[2] > PRESS_GAP
      when :wait
        @current[1] -= 1
        @current = nil if @current[1] <= 0
      when :hold
        if interpreter_running? || $game_temp.message_window_showing || @battle
          @current = nil          # an event started: let go, as a player would
        else
          @vdir = @current[1]
          @vpress = [nil, nil, Input::DOWN, nil, Input::LEFT, nil, Input::RIGHT, nil, Input::UP][@current[1]]
          @current[2] -= 1
          @current = nil if @current[2] <= 0
        end
      when :face
        if $game_player.moving?
          # wait
        else
          turn_player(@current[1])
          @current = nil
        end
      when :walk
        path = @current[1]
        st = (@current[3] ||= { :stuck => 0, :from => nil })
        if interpreter_running? || $game_temp.message_window_showing || @battle ||
           !$scene.is_a?(Scene_Map) || $game_temp.player_transferring
          @notes << "walk interrupted (an event or scene change started)" unless path.empty?
          @current = nil
        elsif $game_player.moving?
          st[:stuck] = 0
        elsif path.empty?
          turn_player(@current[2]) if @current[2]
          @current = nil
        else
          pos = [$game_player.x, $game_player.y]
          if st[:from] && pos != st[:from]
            path.shift
            st[:from] = nil
            st[:stuck] = 0
          end
          if path.empty?
            # handled next frame
          else
            st[:from] ||= pos
            @vdir = path[0]
            @vpress = [nil, nil, Input::DOWN, nil, Input::LEFT, nil, Input::RIGHT, nil, Input::UP][path[0]]
            st[:stuck] += 1
            if st[:stuck] > WALK_STUCK
              @notes << "walk blocked at (#{pos[0]},#{pos[1]})"
              @current = nil
            end
          end
        end
      end
    end

    def tick
      return if @in_tick
      @in_tick = true
      begin
        @frame += 1
        prune if @frame % 120 == 0
        step_queue
        if @pending
          if @pending[:immediate]
            reply
          elsif @queue.empty? && @current.nil?
            @pending[:wait] += 1
            if ready?
              @pending[:ready_for] += 1
            else
              @pending[:ready_for] = 0
            end
            reply if @pending[:ready_for] >= SETTLE_FRAMES || @pending[:wait] > SETTLE_TIMEOUT
          end
        else
          poll
        end
      rescue Exception => e
        log("tick error #{e.class}: #{e.message}\n#{(e.backtrace || [])[0, 6].join("\n")}")
        if @pending
          @pending[:ok] = false
          @pending[:result] = "bridge error #{e.class}: #{e.message}"
          @pending[:immediate] = true
        end
        @queue.clear
        @current = nil
      ensure
        @in_tick = false
      end
    end

    # ------------------------------------------------------------- scenario
    # Evaluates another file from the scenarios folder (shared setup).
    def include_scenario(name)
      dir = File.dirname(ENV["SYNTH_SCENARIO"].to_s.gsub("\\", "/"))
      path = "#{dir}/#{name}.rb"
      eval(File.read(path), TOPLEVEL_BINDING, path)
    end

    # Scenario parameter from `embark --param key=value` (env SYNTH_PARAM_KEY).
    # The default's type decides the conversion (Integer / true-false / String).
    def param(key, default)
      v = ENV["SYNTH_PARAM_#{key.to_s.upcase}"]
      return default if v.nil? || v.empty?
      case default
      when Integer then Integer(v)
      when true, false then %w[1 true on yes].include?(v.downcase)
      else v
      end
    end

    # Starts a fresh game directly on the given map, skipping the intro.
    def new_game(map_id, x, y, dir = 2, name = "Red")
      $game_temp.common_event_id = 0 if $game_temp
      $PokemonTemp.begunNewGame = true
      $scene = Scene_Map.new
      SaveData.load_new_game_values
      $MapFactory = PokemonMapFactory.new(map_id)
      $game_player.moveto(x, y)
      $game_player.instance_variable_set(:@direction, dir)
      $game_player.refresh
      $PokemonEncounters = PokemonEncounters.new
      $PokemonEncounters.setup($game_map.map_id)
      pbChangePlayer(0)
      $Trainer.name = name
      $Trainer.outfit = 0
      (setupStartingOutfit() rescue log("setupStartingOutfit failed: #{$!.message}"))
      $game_map.autoplay
      $game_map.update
      # What the load screen's "New Game" does right after Game.start_new
      # (052_AddOns/MultiSaves.rb). Without it fusion sprites crash in battle.
      initialize_alt_sprite_substitutions()
    end

    def boot
      path = ENV["SYNTH_SCENARIO"].to_s.gsub("\\", "/")
      log("boot scenario=#{path}")
      begin
        raise "SYNTH_SCENARIO not set or missing: #{path}" unless File.file?(path)
        eval(File.read(path), TOPLEVEL_BINDING, path)
        $scene = Scene_Map.new unless $scene.is_a?(Scene_Map)
      rescue Exception => e
        crash(e, "scenario #{path}")
        log("scenario failed; exiting")
        Process.exit!(2)
      end
      @booted = true
      File.open(DIR + "/ready.txt", "w") { |f| f.puts(@frame) }
      log("scenario ready")
      run_scenes
    end

    # Records which event a speech bubble was aimed at (or that it missed).
    def bubble_called(interp, value)
      ev = nil
      if value.is_a?(Integer) && value > 0
        ev = ($game_map.events[value] rescue nil)
      elsif value == 0 && interp.respond_to?(:get_character)
        ev = (interp.get_character(0) rescue nil)
      end
      if ev
        nm = ev.respond_to?(:name) ? ev.name.to_s : ""
        @speaker = "#{nm.empty? ? 'unnamed' : nm} (event #{ev.id})"
      elsif value == -1
        @speaker = "player"
      else
        @speaker = "MISSING event #{value}"
        @notes << "speech bubble aimed at event #{value}, which does not exist on map #{$game_map.map_id}; the message shows without a bubble"
      end
    rescue Exception
    end

    def message_closed
      @speaker = nil
    end

    def speaker
      @speaker
    end
  end
end

# ---------------------------------------------------------------- engine hooks

module Input
  class << self
    alias synth_orig_update update
    alias synth_orig_press? press?
    alias synth_orig_trigger? trigger?
    alias synth_orig_repeat? repeat?
    alias synth_orig_dir4 dir4
    alias synth_orig_dir8 dir8

    def update
      synth_orig_update
      SynthBridge.tick
    end

    def press?(b)
      SynthBridge.vpress?(b) || synth_orig_press?(b)
    end

    def trigger?(b)
      SynthBridge.vtrig?(b) || synth_orig_trigger?(b)
    end

    def repeat?(b)
      SynthBridge.vtrig?(b) || synth_orig_repeat?(b)
    end

    def dir4
      d = SynthBridge.vdir
      d != 0 ? d : synth_orig_dir4
    end

    def dir8
      d = SynthBridge.vdir
      d != 0 ? d : synth_orig_dir8
    end
  end
end

class Window_AdvancedTextPokemon
  alias synth_orig_initialize initialize
  def initialize(*args)
    synth_orig_initialize(*args)
    SynthBridge.register_text(self)
  end
end

class Window_UnformattedTextPokemon
  alias synth_orig_initialize initialize
  def initialize(*args)
    synth_orig_initialize(*args)
    SynthBridge.register_text(self)
  end
end

class Window_DrawableCommand
  alias synth_orig_initialize initialize
  def initialize(*args)
    synth_orig_initialize(*args)
    SynthBridge.register_cmd(self)
  end
end

class PokeBattle_Battle
  alias synth_orig_pbStartBattle pbStartBattle
  def pbStartBattle
    SynthBridge.battle = self
    synth_orig_pbStartBattle
  ensure
    SynthBridge.battle = nil
    SynthBridge.battle_menu = nil
    SynthBridge.battle_paused = 0
  end
end

class PokeBattle_Scene
  # Each hook restores the menu that was open before it, because menus nest:
  # target selection runs inside the fight menu's block.
  alias synth_orig_pbCommandMenuEx pbCommandMenuEx
  def pbCommandMenuEx(idxBattler, texts, mode = 0)
    prev = SynthBridge.battle_menu
    SynthBridge.battle_menu = { :kind => "command", :battler => idxBattler,
                                :options => texts[1..-1], :cw => @sprites["commandWindow"] }
    synth_orig_pbCommandMenuEx(idxBattler, texts, mode)
  ensure
    SynthBridge.battle_menu = prev
  end

  alias synth_orig_pbFightMenu pbFightMenu
  def pbFightMenu(idxBattler, megaEvoPossible = false, &block)
    prev = SynthBridge.battle_menu
    SynthBridge.battle_menu = { :kind => "fight", :battler => idxBattler,
                                :cw => @sprites["fightWindow"] }
    synth_orig_pbFightMenu(idxBattler, megaEvoPossible, &block)
  ensure
    SynthBridge.battle_menu = prev
  end

  alias synth_orig_pbChooseTarget pbChooseTarget
  def pbChooseTarget(idxBattler, target_data, visibleSprites = nil)
    prev = SynthBridge.battle_menu
    texts = (pbCreateTargetTexts(idxBattler, target_data) rescue [])
    SynthBridge.battle_menu = { :kind => "target", :battler => idxBattler,
                                :options => texts, :multi => (target_data.num_targets != 1),
                                :cw => @sprites["targetWindow"] }
    synth_orig_pbChooseTarget(idxBattler, target_data, visibleSprites)
  ensure
    SynthBridge.battle_menu = prev
  end

  alias synth_orig_pbDisplayPausedMessage pbDisplayPausedMessage
  def pbDisplayPausedMessage(msg)
    SynthBridge.battle_paused += 1
    synth_orig_pbDisplayPausedMessage(msg)
  ensure
    SynthBridge.battle_paused -= 1
  end
end

# Party screen (in battle for switching/fainting, and from the pause menu):
# lets observe list the slots and `choose N` pick one (N = 6 or more = Cancel).
class PokemonParty_Scene
  alias synth_orig_pbChoosePokemon pbChoosePokemon
  def pbChoosePokemon(switching = false, initialsel = -1, canswitch = 0)
    prev = SynthBridge.party_screen
    SynthBridge.party_screen = self
    synth_orig_pbChoosePokemon(switching, initialsel, canswitch)
  ensure
    SynthBridge.party_screen = prev
  end

  def synth_slots
    slots = (@party || []).map { |pk|
      next nil unless pk
      "#{pk.name} L#{pk.level} HP #{pk.hp}/#{pk.totalhp}#{pk.fainted? ? ' FAINTED' : ''}#{pk.egg? ? ' (egg)' : ''}"
    }
    slots += [nil] * (Settings::MAX_PARTY_SIZE - slots.length) if slots.length < Settings::MAX_PARTY_SIZE
    slots << "Cancel"
    slots
  end

  def synth_cursor
    @activecmd
  end

  def synth_select(n)
    @activecmd = n
    for i in 0...(Settings::MAX_PARTY_SIZE + 1)
      @sprites["pokemon#{i}"].selected = (i == n) if @sprites["pokemon#{i}"]
    end
  end
end

class Interpreter
  alias synth_orig_execute_script execute_script
  def execute_script(script)
    synth_orig_execute_script(script)
  rescue Exception => e
    unless e.is_a?(SystemExit) || e.class.to_s == "Reset"
      SynthBridge.crash(e, "event script on map #{$game_map ? $game_map.map_id : '?'} event #{@event_id}: #{script}")
    end
    raise
  end
end

# The original prints a modal message box (and logs to %APPDATA%). Record it
# instead; the callers (PBDebug.logonerr, pbCriticalCode) carry on afterwards.
def pbPrintException(e)
  SynthBridge.nonfatal(e, "pbPrintException")
end

alias synth_orig_pbCallBub pbCallBub
def pbCallBub(status = 0, value = 0, always_down = false, always_up = false)
  SynthBridge.bubble_called(self, value)
  synth_orig_pbCallBub(status, value, always_down, always_up)
end

alias synth_orig_pbDisposeMessageWindow pbDisposeMessageWindow
def pbDisposeMessageWindow(msgwindow)
  SynthBridge.message_closed
  synth_orig_pbDisposeMessageWindow(msgwindow)
end

# Point every save-folder lookup at the lane instead of %APPDATA%.
Dir.mkdir(SynthBridge::DATA_DIR) unless File.directory?(SynthBridge::DATA_DIR)
module System
  def self.data_directory
    SynthBridge::DATA_DIR
  end
end
module SaveData
  [:FILE_PATH, :SAVE_DIR].each do |c|
    next unless const_defined?(c, false)
    remove_const(c)
  end
  FILE_PATH = SynthBridge::DATA_DIR + "Game.rxdata"
  SAVE_DIR  = SynthBridge::DATA_DIR.chomp("/")
end

# Never write saves while the bridge is driving the game.
module Game
  class << self
    def save(*_args, **_kw)
      true
    end
  end
end

module SaveData
  class << self
    def save_to_file(*_args)
      nil
    end
  end
end

def pbEmergencySave; end

def pbChooseLanguage
  0
end

# Replace the title screen with the scenario boot.
class Scene_Intro
  def main
    SynthBridge.boot
  end
end

SynthBridge.log("bridge loaded")

end
