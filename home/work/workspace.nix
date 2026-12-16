# `tm` in Rex (home/shell/tmux.nix runs this there): a tab per checkout of Thea, each a full-height
# pane on the left and two stacked on the right, all three in that checkout.
{ config, pkgs, ... }:
{
  home.packages = [
    (pkgs.writeShellApplication {
      name = "rex-workspace";
      runtimeInputs = [
        config.programs.rex.package
        pkgs.jq
      ];
      text = ''
        # Already open: switch to it, as `tmux new -A` attaches.
        if rex focus thea > /dev/null 2>&1; then exit 0; fi

        tab() {
          local label=$1 directory=$2 focus=$3 left right
          left="$(rex window new "$label" -c "$directory" --focus="$focus" --json | jq -er '.block_ids[0]')"
          right="$(rex split -b "$left" --split=right -c "$directory" --focus=false --json | jq -er '.block_ids[0]')"
          rex split -b "$right" --split=below -c "$directory" --focus=false --json > /dev/null
        }

        tab thea "$HOME/GitHub/Thea" true
        tab thea2 "$HOME/GitHub/ClaudeThea/Thea" false
        tab thea3 "$HOME/GitHub/ClaudeThea/Thea2" false
      '';
    })
  ];
}
