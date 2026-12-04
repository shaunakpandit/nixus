# Screenshots and screen recordings bound to mango keys. Files land in ~/Pictures/Screenshots
# and ~/Videos/Recordings; screenshots also go to the clipboard. A record key stops a running recording.
{ pkgs, ... }:
let
  capture = pkgs.writeShellApplication {
    name = "capture";
    runtimeInputs = with pkgs; [
      grim
      slurp
      wf-recorder
      wl-clipboard
      jq
      libnotify
      procps
    ];
    text = ''
      stamp=$(date +%Y-%m-%d_%H-%M-%S)
      monitor() { mmsg get cursorpos | jq -r .monitor; }

      screenshot() {
        file="$HOME/Pictures/Screenshots/$stamp.png"
        mkdir -p "$(dirname "$file")"
        grim "$@" "$file"
        wl-copy < "$file"
        notify-send -a capture "Screenshot saved" "$file"
      }

      record() {
        if pgrep -x wf-recorder > /dev/null; then
          # SIGINT lets wf-recorder finish writing the mp4
          pkill -INT -x wf-recorder
          notify-send -a capture "Recording stopped"
          return
        fi
        file="$HOME/Videos/Recordings/$stamp.mp4"
        mkdir -p "$(dirname "$file")"
        notify-send -a capture "Recording" "$file"
        wf-recorder "$@" -f "$file"
      }

      case "''${1:-}" in
        screen) screenshot -o "$(monitor)" ;;
        region) screenshot -g "$(slurp)" ;;
        record-screen) record -o "$(monitor)" ;;
        record-region) record -g "$(slurp)" ;;
        *) echo "usage: capture screen|region|record-screen|record-region" >&2; exit 1 ;;
      esac
    '';
  };
in
{
  home.packages = [ capture ];

  # Once per press: a held key would start a recording per repeat.
  wayland.windowManager.mango.settings.bindn = [
    "NONE,Print,spawn,capture screen"
    "CTRL,Print,spawn,capture record-screen"
    "CTRL+SHIFT,4,spawn,capture region"
    "CTRL+SHIFT,5,spawn,capture record-region"
  ];
}
