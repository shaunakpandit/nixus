# Lets Claude drive Rex: what `rex skill setup` installs (the skill, and the hook that tells Claude its pane).
# Loaded as a plugin, since setup would write the hook into settings.json: read-only on the hosts, and in
# claudebox, declaring the hook in Nix would replace the session hooks already there.
{ config, pkgs, ... }:
let
  manifest = pkgs.writeText "plugin.json" (
    builtins.toJSON {
      name = "rex";
      description = "Rex's own agent skill and session hook";
    }
  );
  plugin =
    pkgs.runCommandLocal "claude-rex-plugin" { nativeBuildInputs = [ config.programs.rex.package ]; }
      ''
        HOME=$TMPDIR CLAUDE_CONFIG_DIR=$out rex skill setup --agent claude
        install -D $out/settings.json $out/hooks/hooks.json
        rm $out/settings.json
        install -D ${manifest} $out/.claude-plugin/plugin.json
      '';
in
{
  home.file."${config.programs.claude-code.configDir}/skills/rex".source = plugin;
}
