#!/bin/bash
# build_and_launch.sh — Clone game data, get mkxp-z, inject dialogue, and launch.
#
# Usage:
#   ./build_and_launch.sh              # Full setup + launch
#   ./build_and_launch.sh --inject     # Re-inject dialogue only (clones the pinned game first if missing; no mkxp build)
#   ./build_and_launch.sh --launch     # Launch only (skip clone/build/inject)
#   ./build_and_launch.sh --build-only # Clone + get mkxp-z, don't launch
#   ./build_and_launch.sh --dry-run    # Preview injection without modifying files
#   ./build_and_launch.sh --mobile     # Package injected game for Android (JoiPlay)
#
# Prerequisites (Ubuntu/Debian):
#   sudo apt install git build-essential cmake meson autoconf automake libtool \
#     pkg-config ruby bison zlib1g-dev libbz2-dev xorg-dev libgl1-mesa-dev \
#     libasound2-dev libpulse-dev xxd
#
# On Fedora:
#   sudo dnf install git @development-tools gcc g++ libstdc++-static cmake meson \
#     autoconf automake libtool pkg-config ruby bison zlib-devel bzip2-devel \
#     xorg-x11-server-devel libXext-devel mesa-libGL-devel alsa-lib-devel \
#     pulseaudio-libs-devel perl-FindBin vim-common

set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
GAME_DIR="$PROJECT_DIR/game_data"
MKXP_DIR="$PROJECT_DIR/mkxp-z"
MKXP_BIN=""
DATA_DIR="$GAME_DIR/Data"

# Detect Windows (Git Bash, MSYS2, Cygwin)
IS_WINDOWS=false
if [[ "${OS:-}" == "Windows_NT" ]] || [[ "$(uname -s)" == MINGW* ]] || [[ "$(uname -s)" == MSYS* ]] || [[ "$(uname -s)" == CYGWIN* ]]; then
  IS_WINDOWS=true
fi

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

info()  { echo -e "${CYAN}[INFO]${NC} $1"; }
ok()    { echo -e "${GREEN}[OK]${NC} $1"; }
warn()  { echo -e "${YELLOW}[WARN]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

# ─── Step 1: Clone game data ─────────────────────────────────────────────────

# The mod's map indices are written against this exact upstream commit. A newer
# upstream moves event commands and breaks injection, so the clone is pinned and
# fetched by sha. Keep in sync with play.bat and .github/workflows/validate.yml.
GAME_REPO="https://github.com/infinitefusion/infinitefusion-e18"
GAME_COMMIT="064a09664aca2e83e28dff436fa37fff72236481"

clone_game() {
  if [ -d "$GAME_DIR/Data" ]; then
    if [ -d "$GAME_DIR/.git" ]; then
      local have
      have=$(git -C "$GAME_DIR" rev-parse HEAD)
      if [ "$have" != "$GAME_COMMIT" ]; then
        warn "game_data is at ${have:0:8}, not the pinned ${GAME_COMMIT:0:8}; injection may fail."
        warn "To re-pin: git -C game_data fetch --depth 1 origin $GAME_COMMIT && git -C game_data checkout $GAME_COMMIT"
      fi
    fi
    ok "Game data already present at $GAME_DIR"
    return
  fi

  info "Cloning Pokemon Infinite Fusion game data at ${GAME_COMMIT:0:8}..."
  mkdir -p "$GAME_DIR"
  git -C "$GAME_DIR" init -q
  git -C "$GAME_DIR" remote add origin "$GAME_REPO"
  git -C "$GAME_DIR" fetch --depth 1 origin "$GAME_COMMIT" || error "Could not fetch $GAME_COMMIT from $GAME_REPO."
  git -C "$GAME_DIR" checkout -q FETCH_HEAD || error "Could not check out $GAME_COMMIT."
  ok "Game data cloned at ${GAME_COMMIT:0:8}."
}

# ─── Step 2: Build mkxp-z ────────────────────────────────────────────────────

check_build_deps() {
  local missing=()
  for cmd in git cmake meson ruby pkg-config autoconf automake libtool bison; do
    if ! command -v "$cmd" &>/dev/null; then
      missing+=("$cmd")
    fi
  done

  if [ ${#missing[@]} -gt 0 ]; then
    error "Missing build dependencies: ${missing[*]}
Install them with:
  Ubuntu/Debian: sudo apt install git build-essential cmake meson autoconf automake libtool pkg-config ruby bison zlib1g-dev libbz2-dev xorg-dev libgl1-mesa-dev libasound2-dev libpulse-dev xxd
  Fedora:        sudo dnf install git @development-tools gcc g++ libstdc++-static cmake meson autoconf automake libtool pkg-config ruby bison zlib-devel bzip2-devel xorg-x11-server-devel libXext-devel mesa-libGL-devel alsa-lib-devel pulseaudio-libs-devel perl-FindBin vim-common"
  fi
}

download_mkxp() {
  # Try to download a prebuilt mkxp-z release
  local bin_dir="$PROJECT_DIR/mkxp-z-bin"
  mkdir -p "$bin_dir"

  info "Attempting to download prebuilt mkxp-z..."
  local release_url="https://api.github.com/repos/mkxp-z/mkxp-z/releases/latest"
  local download_url

  if command -v curl &>/dev/null; then
    download_url=$(curl -s "$release_url" 2>/dev/null \
      | grep -oP '"browser_download_url":\s*"\K[^"]*linux[^"]*' \
      | head -1)
  elif command -v wget &>/dev/null; then
    download_url=$(wget -qO- "$release_url" 2>/dev/null \
      | grep -oP '"browser_download_url":\s*"\K[^"]*linux[^"]*' \
      | head -1)
  fi

  if [ -z "$download_url" ]; then
    warn "Could not find prebuilt mkxp-z release for Linux."
    return 1
  fi

  info "Downloading: $download_url"
  local archive="$bin_dir/mkxp-z-release.tar.gz"
  if command -v curl &>/dev/null; then
    curl -L -o "$archive" "$download_url" 2>/dev/null
  else
    wget -O "$archive" "$download_url" 2>/dev/null
  fi

  if [ ! -f "$archive" ]; then
    warn "Download failed."
    return 1
  fi

  info "Extracting..."
  tar xzf "$archive" -C "$bin_dir" 2>/dev/null || {
    # Try .zip if tar fails
    unzip -o "$archive" -d "$bin_dir" 2>/dev/null || {
      warn "Could not extract downloaded archive."
      rm -f "$archive"
      return 1
    }
  }
  rm -f "$archive"

  # Find the extracted binary
  local found
  found=$(find "$bin_dir" -name "mkxp-z*" -type f -executable 2>/dev/null | head -1)
  if [ -n "$found" ]; then
    ok "Downloaded mkxp-z: $found"
    return 0
  fi

  # Maybe it's not marked executable yet
  found=$(find "$bin_dir" -name "mkxp-z*" -type f 2>/dev/null | head -1)
  if [ -n "$found" ]; then
    chmod +x "$found"
    ok "Downloaded mkxp-z: $found"
    return 0
  fi

  warn "Downloaded archive but no mkxp-z binary found inside."
  return 1
}

build_mkxp_from_source() {
  check_build_deps

  if [ ! -d "$MKXP_DIR" ]; then
    info "Cloning mkxp-z..."
    git clone https://github.com/mkxp-z/mkxp-z "$MKXP_DIR"
  fi

  info "Building mkxp-z dependencies (this may take a while)..."
  cd "$MKXP_DIR/linux"
  make

  info "Building mkxp-z..."
  source vars.sh
  cd "$MKXP_DIR"
  meson setup build --bindir=. --prefix="$MKXP_DIR/dist"
  cd build
  ninja
  ninja install

  cd "$PROJECT_DIR"
}

build_mkxp() {
  # On Windows, the game runs natively via Game.exe — no mkxp-z needed
  if $IS_WINDOWS; then
    ok "Windows detected — Game.exe will be used directly (no mkxp-z needed)"
    return
  fi

  # Check if we already have a usable binary
  if find_mkxp_binary; then
    ok "mkxp-z binary already available: $MKXP_BIN"
    return
  fi

  # Try downloading a prebuilt binary first
  if download_mkxp && find_mkxp_binary; then
    ok "Using downloaded mkxp-z: $MKXP_BIN"
    return
  fi

  # Fall back to building from source
  warn "Prebuilt download failed. Attempting to build from source..."
  if build_mkxp_from_source && find_mkxp_binary; then
    ok "mkxp-z built successfully: $MKXP_BIN"
    return
  fi

  # Nothing worked — give clear instructions
  echo ""
  echo -e "${RED}═══════════════════════════════════════════════${NC}"
  echo -e "${RED}  Could not obtain mkxp-z${NC}"
  echo -e "${RED}═══════════════════════════════════════════════${NC}"
  echo ""
  echo "mkxp-z is the open-source RGSS player needed to run the game on Linux."
  echo ""
  echo "Options:"
  echo "  1. Download manually from: https://github.com/mkxp-z/mkxp-z/releases"
  echo "     Place the binary at: $PROJECT_DIR/mkxp-z-bin/mkxp-z"
  echo "     Then run: ./build_and_launch.sh --launch"
  echo ""
  echo "  2. Use Wine instead:"
  echo "     sudo apt install wine"
  echo "     ./build_and_launch.sh --launch"
  echo ""
  echo "  3. Fix build dependencies and retry:"
  echo "     ./build_and_launch.sh"
  echo ""
  exit 1
}

find_mkxp_binary() {
  # Search for the mkxp-z binary in common locations
  for candidate in \
    "$MKXP_DIR/dist/mkxp-z" \
    "$MKXP_DIR/dist/mkxp-z.x86_64" \
    "$MKXP_DIR/build/mkxp-z" \
    "$MKXP_DIR/build/mkxp-z.x86_64" \
    "$PROJECT_DIR/mkxp-z-bin/mkxp-z" \
    "$PROJECT_DIR/mkxp-z-bin/mkxp-z.x86_64"; do
    if [ -x "$candidate" ]; then
      MKXP_BIN="$candidate"
      return 0
    fi
  done

  # Also check if the user placed a binary somewhere
  local found
  found=$(find "$PROJECT_DIR" -maxdepth 3 -name "mkxp-z*" -type f -executable 2>/dev/null | head -1)
  if [ -n "$found" ]; then
    MKXP_BIN="$found"
    return 0
  fi

  return 1
}

# ─── Step 3: Back up + inject dialogue ────────────────────────────────────────

inject_dialogue() {
  if [ ! -d "$DATA_DIR" ]; then
    info "Game data not found at $DATA_DIR; cloning the pinned upstream first."
    clone_game
  fi

  # Remove encrypted archive so game reads loose Data/ files.
  # RPG Maker XP packages data into Game.rgssad — if present, Game.exe
  # reads from it instead of the individual .rxdata files we modify.
  for archive in "$GAME_DIR"/Game.rgssad "$GAME_DIR"/Game.rgss2a "$GAME_DIR"/Game.rgss3a; do
    if [ -f "$archive" ]; then
      info "Renaming $(basename "$archive") so game reads loose Data files..."
      mv "$archive" "${archive}.bak"
    fi
  done

  local changes_dir="$PROJECT_DIR/dialogue_changes"
  local changes_files=("$changes_dir"/*.json)

  if [ ${#changes_files[@]} -eq 0 ] || [ ! -e "${changes_files[0]}" ]; then
    warn "No dialogue change files found in $changes_dir. Skipping injection."
    return
  fi

  backup_originals
  restore_originals

  # Add Synthesis trainer entries (e.g., Archer v1 for Silph fork)
  if [ -f "$PROJECT_DIR/tools/add_trainer.rb" ]; then
    info "Adding Synthesis trainer entries..."
    ruby "$PROJECT_DIR/tools/add_trainer.rb" "$GAME_DIR" || error "add_trainer.rb failed."
  fi

  # Inject each changes file; any failure stops the build. The marker is set
  # first, so a half-injected Data/ is never mistaken for originals later.
  touch "$DATA_DIR/$INJECTED_MARKER"
  local failed=0
  for changes_file in "${changes_files[@]}"; do
    info "Injecting: $(basename "$changes_file")"
    if ! ruby "$PROJECT_DIR/tools/inject_dialogue.rb" "$DATA_DIR" "$changes_file"; then
      warn "Injection failed: $(basename "$changes_file")"
      failed=$((failed + 1))
    fi
  done
  [ "$failed" -eq 0 ] || error "$failed dialogue file(s) failed to inject. The game was not left in a playable state; fix the JSON and run --inject again."

  ok "Dialogue injection complete."
}

# ─── Originals: back up once, refuse injected data, restore before injecting ──
#
# Everything injection or add_trainer.rb writes is backed up: every map, the
# common events and the three trainer files. A file is only accepted as an original if it
# is unmodified (git checkout of the pinned commit) and no injection marker is
# present; injected data is never copied into .originals.

INJECTED_MARKER=".synthesis_injected"
BACKUP_FILES_GLOB=("Map[0-9]*.rxdata" "CommonEvents.rxdata" "trainers.dat" "trainers_expert.dat" "trainers_remix.dat")

is_pristine() {
  # $1 = file name inside Data/
  if [ -d "$GAME_DIR/.git" ]; then
    git -C "$GAME_DIR" diff --quiet HEAD -- "Data/$1"
  else
    [ ! -f "$DATA_DIR/$INJECTED_MARKER" ]
  fi
}

backup_originals() {
  local backup_dir="$GAME_DIR/.originals"
  mkdir -p "$backup_dir"
  local added=0 refused=0 f name
  for pat in "${BACKUP_FILES_GLOB[@]}"; do
    for f in "$DATA_DIR"/$pat; do
      [ -f "$f" ] || continue
      name=$(basename "$f")
      [ -f "$backup_dir/$name" ] && continue
      if is_pristine "$name"; then
        cp "$f" "$backup_dir/$name" || error "Could not back up $name."
        added=$((added + 1))
      else
        warn "Not backing up $name: it is already modified (injected data is not an original)."
        refused=$((refused + 1))
      fi
    done
  done
  if [ "$refused" -gt 0 ]; then
    error "$refused file(s) in $DATA_DIR are modified and have no original in $backup_dir. Restore them first: git -C game_data checkout -- Data   (then run --inject again)."
  fi
  [ "$added" -gt 0 ] && ok "Backed up $added original file(s) to $backup_dir"
  return 0
}

restore_originals() {
  local backup_dir="$GAME_DIR/.originals"
  info "Restoring original files before injection..."
  local bak n=0
  for bak in "$backup_dir"/*.rxdata "$backup_dir"/trainers*.dat; do
    [ -f "$bak" ] || continue
    cp "$bak" "$DATA_DIR/$(basename "$bak")" || error "Could not restore $(basename "$bak")."
    n=$((n + 1))
  done
  [ "$n" -gt 0 ] || error "No originals in $backup_dir; cannot inject safely."
  rm -f "$DATA_DIR/$INJECTED_MARKER"
}

# ─── Step 4: Generate mkxp.json config ───────────────────────────────────────

generate_config() {
  local config_path="$GAME_DIR/mkxp.json"

  # Only generate if not already present or if ours is newer
  cat > "$config_path" << 'MKXP_CONFIG'
{
    "rgssVersion": 1,
    "gameFolder": ".",
    "anyAltToggleFS": false,
    "smoothScaling": true,
    "smoothScalingMipmaps": false,
    "enableBlitting": true,
    "integerScaling": {
        "active": false,
        "hires": false
    },
    "fixedFramerate": 0,
    "frameSkip": true,
    "syncToRefreshrate": false,
    "solidFonts": false,
    "subImageFix": true,
    "enableHires": false,
    "textInputIndications": "PasswordEntry",
    "gameControllerDBPath": "",
    "SE.sourceCount": 6,
    "BGM.volume": 1.0,
    "SFX.volume": 1.0,
    "customScript": "",
    "preloadScript": [],
    "RTP": [],
    "fontSub": [],
    "rubyLoadpath": [".", "lib"],
    "JITEnable": false,
    "dumpAtlas": false,
    "windowTitle": "Pokemon: Synthesis",
    "fixedAspectRatio": true,
    "defScreenW": 512,
    "defScreenH": 384,
    "screenScaling": 1.5,
    "manualFolderScan": false,
    "pathCache": true,
    "useScriptNames": false,
    "encryptedGraphics": false,
    "encryptedAudio": false,
    "midiSoundFont": "",
    "vsync": true
}
MKXP_CONFIG

  ok "Generated mkxp.json at $config_path"
}

# ─── Step 5: Launch ──────────────────────────────────────────────────────────

launch_game() {
  # ── Windows: launch Game.exe directly ──
  if $IS_WINDOWS; then
    if [ -f "$GAME_DIR/Game.exe" ]; then
      info "Launching Pokemon: Synthesis via Game.exe..."
      cd "$GAME_DIR"
      start "" "Game.exe" 2>/dev/null || cmd //c start "" "Game.exe" 2>/dev/null || ./Game.exe
      return
    else
      error "Game.exe not found in $GAME_DIR. Re-run without flags to clone game data first."
    fi
  fi

  # ── Linux: use mkxp-z or Wine ──
  if ! find_mkxp_binary; then
    if command -v wine &>/dev/null && [ -f "$GAME_DIR/Game.exe" ]; then
      warn "mkxp-z binary not found. Falling back to Wine..."
      info "Launching with: wine Game.exe"
      cd "$GAME_DIR"
      wine Game.exe
      return
    fi

    error "No mkxp-z binary found and Wine is not available.

Options:
  1. Build mkxp-z:  ./build_and_launch.sh  (runs full setup including build)
  2. Use Wine:      sudo apt install wine && ./build_and_launch.sh --launch
  3. Manual binary: Download or build mkxp-z and place it in:
                    $PROJECT_DIR/mkxp-z-bin/mkxp-z"
  fi

  generate_config

  local log_file="$PROJECT_DIR/launch.log"

  info "Launching Pokemon: Synthesis..."
  info "Log file: $log_file"
  cd "$GAME_DIR"
  "$MKXP_BIN" 2>&1 | tee "$log_file"
  local exit_code=${PIPESTATUS[0]}

  if [ $exit_code -ne 0 ]; then
    echo ""
    warn "mkxp-z exited with code $exit_code. Check $log_file for details."
    echo ""
    echo "Common fixes:"
    echo "  1. Missing fonts — copy Windows Fonts/ to $GAME_DIR/Fonts/"
    echo "  2. Missing RGSS RTP — ensure the game's Audio/Graphics folders are complete"
    echo "  3. Try Wine instead: sudo apt install wine && ./build_and_launch.sh --launch"
    echo ""
    echo "Full log saved to: $log_file"
  fi
}

# ─── Mobile packaging (JoiPlay / Android) ─────────────────────────────────────

package_mobile() {
  if [ ! -d "$DATA_DIR" ]; then
    error "Game data not found. Run './build_and_launch.sh' first to clone and inject."
  fi

  local mobile_dir="$PROJECT_DIR/PokemonSynthesis_Mobile"
  local zip_name="PokemonSynthesis_Mobile.zip"

  info "Preparing mobile package..."

  # Clean previous mobile build
  rm -rf "$mobile_dir"
  mkdir -p "$mobile_dir"

  # Copy only what the game needs at runtime — skip build artifacts,
  # backups, .git, Windows binaries, and the encrypted archive
  # (Game.rgssad would override our injected dialogue).
  info "Copying game data..."
  cp -r "$GAME_DIR/Data"      "$mobile_dir/Data"
  cp -r "$GAME_DIR/Graphics"  "$mobile_dir/Graphics"  || error "Could not copy Graphics/ into the mobile package."
  cp -r "$GAME_DIR/Audio"     "$mobile_dir/Audio"     || error "Could not copy Audio/ into the mobile package."
  cp -r "$GAME_DIR/Fonts"     "$mobile_dir/Fonts"      2>/dev/null || true
  # Never ship the play-harness bridge (tools/harness) if a run left it behind
  [ -d "$mobile_dir/Data/Scripts/998_SynthBridge" ] && rm -rf "$mobile_dir/Data/Scripts/998_SynthBridge"
  rm -f "$mobile_dir/Data/$INJECTED_MARKER"

  # Copy Game.ini (required by JoiPlay to identify the game)
  [ -f "$GAME_DIR/Game.ini" ] && cp "$GAME_DIR/Game.ini" "$mobile_dir/"

  # Copy Game.exe (JoiPlay requires an .exe file as the "Executable" entry —
  # it doesn't run it, the RPG Maker XP plugin takes over, but it won't
  # recognize the game without one)
  [ -f "$GAME_DIR/Game.exe" ] && cp "$GAME_DIR/Game.exe" "$mobile_dir/"

  # Copy script archive if present (Scripts.rxdata holds RGSS scripts)
  [ -f "$DATA_DIR/Scripts.rxdata" ] && cp "$DATA_DIR/Scripts.rxdata" "$mobile_dir/Data/" 2>/dev/null || true

  # Patch scripts for JoiPlay compatibility (Ruby 2.0+ syntax → Ruby 1.9)
  # JoiPlay's RPG Maker XP plugin uses libmkxp19.so (Ruby 1.9) when
  # "Use Ruby 1.8" is OFF. 005_Deprecation.rb uses Ruby 2.0+ keyword args.
  # It only prints developer warnings, so replacing it with a no-op stub is safe.
  local deprecation_script="$mobile_dir/Data/Scripts/001_Technical/001_Debugging/005_Deprecation.rb"
  if [ -f "$deprecation_script" ]; then
    info "Patching 005_Deprecation.rb for JoiPlay compatibility..."
    cat > "$deprecation_script" << 'RUBY'
# Deprecation stub for JoiPlay compatibility.
# The original uses Ruby 2.0+ keyword args that JoiPlay's Ruby 1.8 cannot parse.
# This module only prints developer warnings — safe to stub out for players.
module Deprecation
  module_function
  def warn_method(method_name, removal_version = nil, alternative = nil); end
end

class Module
  private
  def deprecated_method_alias(name, aliased_method, *args)
    opts = args.last.is_a?(Hash) ? args.last : {}
    removal_in = opts[:removal_in]
    class_method = opts[:class_method] || false
    target = class_method ? self.class : self
    return unless target.method_defined?(aliased_method)
    target.define_method(name) do |*a|
      method(aliased_method).call(*a)
    end
  end
end
RUBY
  fi

  # Inject Ruby 2.x polyfills for methods not available in Ruby 1.9.
  # These methods are used extensively across the game scripts and cannot be
  # reliably transformed by regex. A polyfill that adds missing methods is safer
  # and handles every call site automatically.
  #
  # Audit findings (active, non-commented usage counts):
  #   Comparable#clamp — 45 calls (Ruby 2.4+)
  #   Integer#digits  —  1 call  (Ruby 2.1+)
  #
  # Note: Array#sample/shuffle/rotate are Ruby 1.9+ and available natively.
  # Fixnum polyfills are no longer needed (Ruby 1.9 String#[] returns a String).
  local polyfill_script="$mobile_dir/Data/Scripts/001_Technical/000_Ruby19_Polyfills.rb"
  info "Injecting Ruby 2.x polyfills..."
  cat > "$polyfill_script" << 'RUBY'
# Ruby 2.x polyfills for JoiPlay compatibility (targeting Ruby 1.9).
# Adds methods introduced in Ruby 2.x that the game scripts use.
# Each polyfill is guarded so it only activates when the method is missing.

# Comparable#clamp (Ruby 2.4+) — 45 usages
# Applied to Numeric since that covers Integer/Float which are the actual receivers.
unless 0.respond_to?(:clamp)
  class Numeric
    def clamp(min, max)
      return min if self < min
      return max if self > max
      self
    end
  end
end

# Integer#digits (Ruby 2.1+) — 1 usage
unless 0.respond_to?(:digits)
  class Integer
    def digits(base = 10)
      return [0] if self == 0
      n = self.abs
      result = []
      while n > 0
        n, remainder = n.divmod(base)
        result << remainder
      end
      result
    end
  end
end

# Private pb* method fix — RGSS (RPG Maker's runtime) does not enforce Ruby's
# method visibility rules. Game developers freely use `private` in class bodies
# (e.g. PokemonFusionScene has `private` on line 1 — every method is private)
# while still calling those methods with explicit receivers from outside the
# class. This works on desktop (mkxp-z mimics RGSS leniency) but crashes on
# JoiPlay's vanilla Ruby 1.9, which enforces standard visibility.
#
# 20 files across the game use bare `private` at the class level. Rather than
# patching each one, this hook makes all pb* methods (RPG Maker's naming
# convention for utility/game functions) public when defined — matching RGSS
# behavior so that scene.pbStartScreen(...), screen.pbShowPokedex(...), etc.
# all work regardless of where `private` appears in the class body.
class Module
  def method_added(name)
    return unless name.to_s[0, 2] == 'pb'
    public name
  rescue
  end
end

# Kernel.method_name polyfill — RGSS allows calling top-level methods via
# Kernel.pbMethod(), but mkxp's Ruby treats them as private. This handler
# intercepts those calls and uses send() to bypass the private restriction.
# Cannot be done via patcher because some game code uses Kernel.X inside
# def X to call the original (stripping Kernel. would cause infinite recursion).
class << Kernel
  def method_missing(sym, *args, &block)
    if respond_to?(sym, true)
      return __send__(sym, *args, &block)
    end
    super
  end
end

RUBY

  # Set mobile mode default: the game defaults on_mobile=false which uses
  # desktop viewport positioning that renders off-screen on JoiPlay/Android.
  # Patch the PokemonSystem initializer to default on_mobile=true.
  local options_script="$mobile_dir/Data/Scripts/016_UI/015_UI_Options.rb"
  if [ -f "$options_script" ]; then
    info "Setting default mobile mode for JoiPlay..."
    sed -i.bak 's/@on_mobile = false/@on_mobile = true/' "$options_script"
    sed -i.bak 's/@screensize = (Settings::SCREEN_SCALE \* 2).floor - 1/@screensize = 4/' "$options_script"
    rm -f "$options_script.bak"
  fi

  # Screen dimensions: keep the game's native 512x384 (don't patch Settings).
  # Patching to 640x480 broke battle backgrounds, transitions, and anything
  # with hardcoded 512x384 assumptions.
  #
  # Patch pbSetResizeFactor: the original calls Graphics.scale and Graphics.center
  # which cause viewport offset on JoiPlay (game content renders off-screen).
  # Keep the resize_screen call (may or may not work) but skip scale/center.
  local mkxp_compat="$mobile_dir/Data/Scripts/001_Technical/001_MKXP_Compatibility.rb"
  if [ -f "$mkxp_compat" ]; then
    info "Patching pbSetResizeFactor for JoiPlay (skip scale/center)..."
    ruby -e '
      lines = File.readlines(ARGV[0])
      out, skip = [], false
      lines.each do |l|
        if l =~ /^def pbSetResizeFactor/
          skip = true
          out << "def pbSetResizeFactor(factor)\n"
          out << "  if !$ResizeInitialized\n"
          out << "    Graphics.resize_screen(Settings::SCREEN_WIDTH, Settings::SCREEN_HEIGHT) rescue nil\n"
          out << "    $ResizeInitialized = true\n"
          out << "  end\n"
          out << "end\n"
          out << "\n"
          out << "# JoiPlay fix: Graphics.resize_screen(512,384) silently fails, leaving\n"
          out << "# Graphics.width/height at 640/480. Game code positions elements using\n"
          out << "# Graphics.height (e.g. y = Graphics.height - box_height), placing them\n"
          out << "# off-screen. Override to return Settings values for consistent 512x384.\n"
          out << "module Graphics\n"
          out << "  def self.width; Settings::SCREEN_WIDTH; end\n"
          out << "  def self.height; Settings::SCREEN_HEIGHT; end\n"
          out << "end\n"
        elsif skip
          skip = false if l =~ /^end/
        else
          out << l
        end
      end
      File.write(ARGV[0], out.join)
    ' "$mkxp_compat"
  fi

  # Fix IntroScreen.rb: the original game defines dispose/disposed?/wait methods
  # outside the GenOneStyle class (as top-level methods, i.e. private on Object).
  # This works in RGSS but causes "private method 'dispose' called for #<GenOneStyle>"
  # on mkxp19/mkxp30. Fix by reopening the class to define them as instance methods.
  local intro_script="$mobile_dir/Data/Scripts/052_AddOns/IntroScreen.rb"
  if [ -f "$intro_script" ]; then
    info "Fixing IntroScreen.rb GenOneStyle methods for mkxp compatibility..."
    cat >> "$intro_script" << 'RUBY'

# JoiPlay fix: re-open GenOneStyle to define instance methods that were
# mistakenly placed at top level (private on Object -> NoMethodError on mkxp).
class GenOneStyle
  def dispose
    Kernel.pbClearText()
    pbFadeOutAndHide(@sprites)
    pbDisposeSpriteHash(@sprites)
    @viewport.dispose
    @disposed = true
  end

  def disposed?
    return @disposed
  end

  def wait(frames)
    return if @skip
    frames.times do
      @currentFrame += 1
      updatePressStartAnimation(@currentFrame)
      @sprites["effect"].ox += @speed
      Graphics.update
      Input.update
      if continueKeyPressed?
        @skip = true
        return
      end
    end
  end
end
RUBY
  fi

  # Fix OverworldShadows.rb: @charbitmap is nil during initial sprite creation
  # (before the first update cycle sets it). The disposed? check crashes with
  # "private method 'disposed?' called for nil:NilClass".
  local shadow_script="$mobile_dir/Data/Scripts/052_AddOns/OverworldShadows.rb"
  if [ -f "$shadow_script" ]; then
    info "Fixing OverworldShadows.rb nil @charbitmap crash..."
    sed -i.bak 's/if @charbitmap\.disposed? || @character/if !@charbitmap || @charbitmap.disposed? || @character/' "$shadow_script"
    rm -f "$shadow_script.bak"
  fi

  # Fix OutfitsGameplayUtils.rb: refreshPlayerOutfit() is a top-level method
  # (private on Object), but putOnHat() calls it as $game_map.refreshPlayerOutfit()
  # which crashes on JoiPlay with "private method 'refreshPlayerOutfit' called
  # for #<Game_Map>". Remove the explicit receiver to match the other call sites.
  local outfit_utils="$mobile_dir/Data/Scripts/050_Outfits/utils/OutfitsGameplayUtils.rb"
  if [ -f "$outfit_utils" ]; then
    info "Fixing OutfitsGameplayUtils.rb private method call..."
    sed -i.bak 's/\$game_map\.refreshPlayerOutfit()/refreshPlayerOutfit()/' "$outfit_utils"
    rm -f "$outfit_utils.bak"
  fi

  # Fix LayeredClothes_Menus.rb: same pattern as above — display_outfit_preview()
  # is a top-level method (LayeredClothes.rb:332), but selectHat() line 197 calls
  # it as selector.display_outfit_preview() on an OutfitSelector instance.
  # The other 3 call sites in the same function correctly omit the receiver.
  local clothes_menus="$mobile_dir/Data/Scripts/050_Outfits/UI/LayeredClothes_Menus.rb"
  if [ -f "$clothes_menus" ]; then
    info "Fixing LayeredClothes_Menus.rb private method call..."
    sed -i.bak 's/selector\.display_outfit_preview()/display_outfit_preview()/' "$clothes_menus"
    rm -f "$clothes_menus.bak"
  fi

  # Fix ThreeBallDown transition crash: the animation pattern array has 8
  # entries (matching original 512/64=8 columns), but 640/64=10 columns causes
  # out-of-bounds nil access → "TypeError: coerce must return [x, y]".
  local transitions_script="$mobile_dir/Data/Scripts/009_Scenes/001_Transitions.rb"
  if [ -f "$transitions_script" ]; then
    info "Fixing ThreeBallDown transition for 640x480 resolution..."
    sed -i.bak 's/\[0,4,1,6,7,2,5,3\]\[j\]/[0,4,1,6,7,2,5,3][j % 8]/' "$transitions_script"
    sed -i.bak 's/(cy-i-1)\*8+\[0,4,1,6,7,2,5,3\]/(cy-i-1)*cx+[0,4,1,6,7,2,5,3]/' "$transitions_script"
    rm -f "$transitions_script.bak"
  fi

  # Patch Ruby 2.0+ syntax for JoiPlay's Ruby 1.9 runtime
  # (JoiPlay with "Use Ruby 1.8" OFF loads libmkxp19.so):
  #   - Safe navigation (&.) → conditional chains
  #   - Keyword args / double splat → options hash pattern
  #   - Leading-dot chains → joined lines
  #   - .match?, .to_h, chomp:true, Array#prepend → 1.9 equivalents
  #   - File.exists?/Dir.exists? → cross-version safe alternatives
  if [ -d "$mobile_dir/Data/Scripts" ]; then
    info "Patching Ruby 2.0+ syntax for JoiPlay compatibility..."
    ruby "$PROJECT_DIR/tools/patch_scripts_for_joiplay.rb" "$mobile_dir/Data/Scripts" || \
      warn "Script patching failed — mobile package may not work on JoiPlay"

    # Validate patched scripts for residual Ruby 2.0+ incompatibilities
    info "Validating patched scripts for Ruby 1.9 compatibility..."
    ruby "$PROJECT_DIR/tools/validate_ruby18_compat.rb" --post-patch "$mobile_dir/Data/Scripts" || \
      warn "Ruby 1.9 compatibility issues detected — review output above"
  fi

  # Include setup instructions
  cp "$PROJECT_DIR/MOBILE_SETUP.txt" "$mobile_dir/" 2>/dev/null || true

  # Remove things JoiPlay doesn't need that may have been copied
  rm -rf "$mobile_dir"/.git \
         "$mobile_dir"/.originals \
         "$mobile_dir"/*.dll \
         "$mobile_dir"/System \
         "$mobile_dir"/Game.rgssad \
         "$mobile_dir"/Game.rgss2a \
         "$mobile_dir"/Game.rgss3a \
         2>/dev/null || true

  # NOTE: Game.exe must remain in the package. JoiPlay only accepts
  # .exe/.sh/.py/.html as the "Executable" — it doesn't run the exe,
  # the RPG Maker XP plugin takes over.

  # Create the ZIP (use max compression)
  info "Creating $zip_name (this may take a minute)..."
  cd "$PROJECT_DIR"
  if command -v zip &>/dev/null; then
    zip -9 -r -q "$zip_name" "$(basename "$mobile_dir")"
  elif command -v powershell.exe &>/dev/null || command -v powershell &>/dev/null; then
    # Git Bash on Windows: use PowerShell's Compress-Archive
    local ps_src ps_dst
    ps_src="$(cygpath -w "$PROJECT_DIR/$(basename "$mobile_dir")")"
    ps_dst="$(cygpath -w "$PROJECT_DIR/$zip_name")"
    powershell.exe -NoProfile -Command \
      "Compress-Archive -Path '${ps_src}' -DestinationPath '${ps_dst}' -Force" || \
      error "PowerShell Compress-Archive failed"
  elif command -v tar &>/dev/null; then
    tar czf "${zip_name%.zip}.tar.gz" "$(basename "$mobile_dir")"
    zip_name="${zip_name%.zip}.tar.gz"
    warn "Created .tar.gz instead of .zip (install 'zip' for better Android compatibility)"
  else
    error "No zip, PowerShell, or tar found. Install zip or run on a system with PowerShell."
  fi

  # Clean up the staging directory
  rm -rf "$mobile_dir"

  local size
  size=$(du -h "$PROJECT_DIR/$zip_name" | cut -f1)
  echo ""
  ok "Mobile package created: $zip_name ($size)"
  echo ""
  echo "To play on Android:"
  echo "  1. Transfer $zip_name to the phone"
  echo "  2. Extract it to internal storage (NOT Google Drive or SD card)"
  echo "  3. Install JoiPlay + RPG Maker XP plugin from the Play Store"
  echo "  4. In JoiPlay, tap '+', set the executable to Game.exe, and"
  echo "     point the game folder to the extracted PokemonSynthesis_Mobile directory"
  echo ""
  echo "See MOBILE_SETUP.txt for detailed instructions."
}

# ─── Main ─────────────────────────────────────────────────────────────────────

main() {
  local mode="${1:-full}"

  case "$mode" in
    --inject)
      inject_dialogue
      ;;
    --launch)
      launch_game
      ;;
    --build-only)
      clone_game
      build_mkxp
      ;;
    --dry-run)
      clone_game
      info "Dry-run injection preview (against the originals, nothing is written):"
      backup_originals
      local tmp_data failed=0
      tmp_data=$(mktemp -d "${TMPDIR:-/tmp}/synthesis_dry.XXXXXX")
      cp "$DATA_DIR"/*.rxdata "$tmp_data"/
      cp "$GAME_DIR/.originals"/*.rxdata "$tmp_data"/
      for f in "$PROJECT_DIR/dialogue_changes"/*.json; do
        [ -f "$f" ] || continue
        ruby "$PROJECT_DIR/tools/inject_dialogue.rb" "$tmp_data" "$f" --dry-run || failed=$((failed + 1))
      done
      rm -rf "$tmp_data"
      [ "$failed" -eq 0 ] || error "$failed dialogue file(s) would fail to inject."
      ok "All dialogue files resolve cleanly."
      ;;
    --mobile)
      clone_game
      inject_dialogue
      package_mobile
      ;;
    *)
      echo "═══════════════════════════════════════════════"
      echo "  Pokemon: Synthesis — Build & Launch"
      echo "═══════════════════════════════════════════════"
      echo ""
      clone_game
      build_mkxp
      inject_dialogue
      launch_game
      ;;
  esac
}

main "$@"
