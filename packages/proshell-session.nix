# proshell in a headless sway (mango needs a GPU), with PipeWire and a small Plex: every part that
# needs no hardware is used once. The output has what grim saw, and what went wrong in `failures`.
{
  lib,
  runCommand,
  makeFontsConf,
  makeDesktopItem,
  writeText,
  writeShellScript,
  proshell,
  sway-unwrapped,
  grim,
  wtype,
  libnotify,
  dbus,
  mesa,
  ibm-plex,
  pipewire,
  wireplumber,
  sox,
  gawk,
  python3,
  cliphist,
  wl-clipboard,
}:
let
  marker = makeDesktopItem {
    name = "marker";
    desktopName = "Marker";
    exec = "touch /build/started";
  };
  # The m4pro's panel.
  swayConfig = writeText "sway.conf" ''
    output HEADLESS-1 resolution 3456x2160 scale 1.675 background #30343c solid_color
    default_border none
  '';
  settings = writeText "config.toml" ''
    searches = [{ name = "Web", url = "web:{}" }]
    [motion]
    bob = 0.0
    [bar]
    notch = 220
    [[pickers]]
    name = "Repos"
    list = "printf 'me/shell\\tA box\\tone\\nme/dots\\t\\ttwo\\n'"
    open = "echo \"$1\" > /build/opened"
    [equalizer.profiles]
    bell = { preamp = -6.0, bands = [{ frequency = 1000.0, gain = 12.0, q = 1.0 }] }
    [music]
    server = "http://127.0.0.1:32400"
    token_file = "/build/home/token"
  '';
  light = writeText "light.toml" ''
    [colors]
    background = "#ffffff"
    foreground = "#000000"
  '';
  # The speakers of the m4pro: what programs see is a filter chain itself, and plays into a sink that
  # comes and goes.
  voicing = writeText "voicing.conf" ''
    context.spa-libs = {
      audio.convert.* = audioconvert/libspa-audioconvert
      support.* = support/libspa-support
    }
    context.modules = [
      { name = libpipewire-module-protocol-native }
      { name = libpipewire-module-client-node }
      { name = libpipewire-module-adapter }
      { name = libpipewire-module-filter-chain
        args = {
          filter.graph = { nodes = [ { type = builtin name = copy label = copy } ] }
          audio.channels = 2
          audio.position = [ FL FR ]
          capture.props = { node.name = voicing media.class = Audio/Sink priority.session = 1000 }
          playback.props = { node.name = voicing.out target.object = speakers node.passive = true }
        }
      }
    ]
  '';
  # As much of Plex as one album needs.
  plex = writeText "plex.py" ''
    import http.server, json

    album = {"type": "album", "key": "/album", "title": "Tones", "parentTitle": "Sox"}
    track = {"type": "track", "key": "/track", "title": "Sine", "grandparentTitle": "Sox",
             "duration": 20000, "Media": [{"Part": [{"key": "/long.wav"}]}]}
    lists = {
        "/library/sections": {"Directory": [{"type": "artist", "key": "1"}]},
        "/library/sections/1/all": {"Metadata": [album]},
        "/album": {"Metadata": [track]},
    }

    class Plex(http.server.SimpleHTTPRequestHandler):
        def do_GET(self):
            path = self.path.split("?")[0]
            if self.headers.get("X-Plex-Token") != "secret":
                self.send_error(401)
            elif path in lists:
                body = json.dumps({"MediaContainer": lists[path]}).encode()
                self.send_response(200)
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)
            else:
                super().do_GET()

    http.server.HTTPServer(("127.0.0.1", 32400), Plex).serve_forever()
  '';
  session = writeShellScript "session" ''
    set -uo pipefail
    fail() { echo "$1" | tee -a "$out/failures" >&2; }
    await() { for _ in $(seq 100); do "$@" > /dev/null 2>&1 && return; sleep 0.1; done; fail "Waited in vain: $*"; }
    # For `same`, the bar counts only with the timer, as the rest of it changes on its own.
    look() {
      sleep "''${2:-1}"; grim "$out/$1.png"
      grim -t ppm -g '0,45 2063x1244' "$1.below"; grim -t ppm -g '330,4 300x36' "$1.timer"
    }
    # A new keyboard needs a moment before its keys count.
    press() { wtype -s 300 "$@" -s 100; }
    same() { cmp -s "$1.''${3:-below}" "$2.''${3:-below}"; }

    pipewire 2> "$out/pipewire.log" &
    await test -S "$XDG_RUNTIME_DIR/pipewire-0"
    wireplumber 2> "$out/wireplumber.log" &
    pipewire-pulse 2> "$out/pulse.log" &
    await test -S "$XDG_RUNTIME_DIR/pulse/native"
    pipewire -c ${voicing} 2> "$out/voicing.log" &
    sway -c ${swayConfig} 2> "$out/sway.log" &
    await test -S "$XDG_RUNTIME_DIR/wayland-1"
    export WAYLAND_DISPLAY=wayland-1
    proshell 2> "$out/proshell.log" &
    box=$!
    await test -S "$XDG_RUNTIME_DIR/proshell-wayland-1.sock"
    proshell equalizer run 2> "$out/equalizer.log" &

    look empty
    proshell toggle; look clock
    same empty clock && fail "The box does not open."
    press j; look system
    press k; press h; look mixer
    press l; press -k space; look all
    press -k space; press /mark; look search
    press -k Return; look started
    [ -e /build/started ] || fail "Typing a name and Enter does not start the program."
    same empty started || fail "The box does not go away."

    # The rows are complete as soon as a letter is typed.
    proshell launcher; sleep 1; press m
    grim -t ppm -g '780,470 500x120' soon; look letter
    grim -t ppm -g '780,470 500x120' late
    cmp -s soon late || fail "The results take longer than a tenth of a second."
    proshell close
    proshell launcher repos; sleep 1; press dots; look repos
    press -k Return; sleep 0.5
    [ "$(cat /build/opened)" = two ] || fail "A picker does not open what was chosen."

    notify-send -a Test "A title" "And a body" || fail "No notifications."
    look notification
    same empty notification && fail "A notification does not show."
    proshell dismiss; look dismissed
    same empty dismissed || fail "A dismissed notification stays."

    proshell pomodoro; look timer
    same empty timer timer && fail "The timer does not show."
    proshell pomodoro stop; look stopped
    same empty stopped timer || fail "A stopped timer stays."

    ticks() { awk '{ print $14 + $15 }' /proc/$box/stat; }
    before=$(ticks); sleep 3; after=$(ticks)
    echo "$((after - before)) ticks in 3 seconds" > "$out/idle"
    [ $((after - before)) -le 1 ] || fail "Closed, it used $((after - before)) ticks in 3 seconds."

    # How loud a tone of 1000 Hz comes out of the speakers, in decibels.
    sox -q -n -r 48000 -c 2 tone.wav synth 3 sine 1000 gain -20
    pw-play tone.wav & sleep 1
    pw-link -l > "$out/links-loop"
    grep -A9 '^voicing.out:' "$out/links-loop" | grep -q -- '-> proshell' \
      && fail "The speakers play into the equalizer, which plays into them."
    kill %%
    pw-cli create-node adapter '{ factory.name=support.null-audio-sink node.name=speakers
      media.class=Audio/Sink/Internal object.linger=true audio.position=[FL FR] }' > /dev/null
    sleep 1
    loudness() {
      pw-play tone.wav & sleep 1
      # Linked by hand: WirePlumber would let it listen in front of the equalizer.
      pw-record --target 0 -P '{ node.name = ear }' "$1.wav" &
      sleep 0.3
      for side in FL FR; do pw-link "speakers:monitor_$side" "ear:input_$side"; done
      sleep 1
      pw-link -l > "$out/links-$1"
      kill -INT %%; wait
      sox "$1.wav" -n trim 0.5 0.7 stat 2>&1 | awk '/RMS.*amplitude/ { printf "%.1f", 20 * log($3) / log(10) }'
    }
    flat=$(loudness flat)
    proshell equalizer bell; sleep 0.5
    bell=$(loudness bell)
    echo "flat $flat dB, bell $bell dB" > "$out/loudness"
    awk "BEGIN { exit !(($bell) - ($flat) > 5.5 && ($bell) - ($flat) < 6.5) }" \
      || fail "The profile makes $flat dB into $bell dB, not 6 dB more."
    pw-cli enum-params proshell.equalizer Props > "$out/equalizer" 2>&1

    printf first | cliphist store; printf second | cliphist store
    proshell clipboard; look clipboard
    press -M ctrl j -m ctrl; press -k Return; sleep 0.5
    [ "$(timeout 2 wl-paste)" = first ] || fail "Ctrl+j and Enter do not copy the second clip."

    proshell recorder; look recorder
    press -k Return; sleep 3
    proshell recorder; press -k Return; sleep 1
    proshell close
    video=$(echo "$HOME"/Videos/Recordings/*.mp4)
    [ "$(head -c 8 "$video" | tail -c 4)" = ftyp ] || fail "There is no recording."

    sox -q -n -r 48000 -c 2 long.wav synth 20 sine 440 gain -20
    python3 ${plex} 2> "$out/plex.log" &
    sleep 1
    proshell music; look music
    press -k Return; look album
    press -k Return; sleep 2
    proshell close; proshell song; look song
    grep -q "GET /long.wav.* 20" "$out/plex.log" || fail "mpv does not fetch the track."
    grep -lz secret /proc/[0-9]*/cmdline 2>/dev/null && fail "The token is in the arguments of a program."
    proshell close

    ln -sf ${light} "$HOME/.config/proshell/config.toml"; sleep 1
    proshell toggle; look light
    [ "$(grim -t ppm -g '826,515 1x1' - | tail -c 3 | od -An -tx1)" = " ff ff ff" ] \
      || fail "New settings are not read."
    kill $(jobs -p)
  '';
in
runCommand "proshell-session"
  {
    nativeBuildInputs = [
      proshell
      sway-unwrapped
      grim
      wtype
      libnotify
      dbus
      pipewire
      wireplumber
      sox
      gawk
      python3
      cliphist
      wl-clipboard
    ];
    FONTCONFIG_FILE = makeFontsConf { fontDirectories = [ ibm-plex ]; };
    __EGL_VENDOR_LIBRARY_FILENAMES = "${mesa}/share/glvnd/egl_vendor.d/50_mesa.json";
    LIBGL_DRIVERS_PATH = "${mesa}/lib/dri";
    LIBGL_ALWAYS_SOFTWARE = "1";
    WLR_BACKENDS = "headless";
    WLR_RENDERER = "pixman";
    WLR_LIBINPUT_NO_DEVICES = "1";
    XDG_DATA_DIRS = "${marker}/share";
    meta.platforms = lib.platforms.linux;
  }
  ''
    mkdir -p $out run home/.config/proshell
    export XDG_RUNTIME_DIR=$PWD/run HOME=$PWD/home
    chmod 700 run
    ln -s ${settings} home/.config/proshell/config.toml
    echo secret > home/token
    timeout 180 dbus-run-session --config-file=${dbus}/share/dbus-1/session.conf ${session} || echo "It did not end." >> $out/failures
  ''
