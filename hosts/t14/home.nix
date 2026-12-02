{ config, lib, ... }:
let
  c = config.lib.stylix.colors;
  barOpacity = 0.93;
in
{
  imports = [
    ./variables.nix
    ../../home/profiles/desktop.nix
    ../../home/nightlight.nix
    ../../home/tradingview.nix
    ../../home/games/chess.nix
    ../../home/vnc.nix
  ];

  mytools.gowifi.enable = true;
  mytools.gostartools.enable = true;

  # Translucent windows and bar; mango blurs behind both (blur, blur_layer).
  wayland.windowManager.mango.settings = {
    focused_opacity = 0.93;
    unfocused_opacity = 0.87;
    # clichat as a tall narrow window: sizes <= 1 are fractions of the monitor; no offsets means centered
    window_rule = [ "is_named_scratchpad:1,width:0.2,height:0.6,title:clichat-scratch" ];
  };
  # mangobar colors are #RRGGBBAA; appended so it overrides the shared #bar rules.
  xdg.configFile."mangobar/style.css".text =
    let
      alpha = lib.toLower (lib.toHexString (builtins.floor (barOpacity * 255)));
    in
    lib.mkAfter ''
      #bar {
        background: #${c.base00}${alpha};
      }
      #bar.sel {
        background: #${c.base00}${alpha};
      }
    '';

  home.stateVersion = "25.11";
}
