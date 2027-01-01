# The Rex servers (home/rexServers.nix) as hosts on this Mac, for both the rex CLI and the app.
# By default each is reached by its tailnet name; home/personalTailnet.nix sets other URLs.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  # A stable id per name, so a rebuild doesn't make the app see new servers.
  uuid =
    name:
    let
      hash = lib.toUpper (builtins.hashString "sha256" name);
      part = start: length: builtins.substring start length hash;
    in
    "${part 0 8}-${part 8 4}-${part 12 4}-${part 16 4}-${part 20 12}";
  # The record shape the app saves for a host added with Add Remote Host; it fills in lastHostID and lastInstanceID.
  appServers = pkgs.writeText "rex-servers.json" (
    builtins.toJSON {
      formatVersion = 1;
      records = map (host: {
        id = uuid host.name;
        inherit (host) name;
        icon = "globe";
        locators = [ host.url ];
        preferredURL = host.url;
        acceptsAnonymousClients = false;
      }) config.rexHosts;
    }
  );
in
{
  options.rexHosts = lib.mkOption {
    description = "Rex servers to list as hosts, each with a name and a url.";
    type = lib.types.listOf (lib.types.attrsOf lib.types.str);
    default = map (name: {
      inherit name;
      url = "http://${name}:7297";
    }) (import ./rexServers.nix);
  };

  config = {
    # For the rex CLI (`rex -S thoth`), which asks the server; the app never reads these and keeps its own list below.
    programs.rex.config = lib.concatMapStrings (host: ''
      rex.host{ label = "${host.name}", endpoints = { "${host.url}" } }
    '') config.rexHosts;

    # The app's server list is JSON stored as binary data, which targets.darwin.defaults can't write.
    # This replaces the list, so hosts added in the app go away at the next rebuild. Rex reads it at launch, so a
    # newly declared server shows after Rex restarts; a running Rex may save its older list first, and the next rebuild rewrites it.
    home.activation.rexServers = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run /usr/bin/defaults write com.superlogical.rex RexSync.servers -data "$(/usr/bin/xxd -p ${appServers} | /usr/bin/tr -d '\n')"
    '';
  };
}
