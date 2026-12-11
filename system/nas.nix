# SMB shares of the data pool, reachable over the tailnet only.
# Samba keeps its own password db. One-time: sudo smbpasswd -a <user>
{ config, ... }:
let
  inherit (config.var) username;
  share = path: {
    inherit path;
    "valid users" = username;
    "read only" = "no";
  };
in
{
  services.samba = {
    enable = true;
    settings = {
      # Tailscale's CGNAT range; the firewall below only opens 445 on tailscale0 anyway.
      global."hosts allow" = "100.64.0.0/255.192.0.0 127.0.0.1";
      media = share "/data/media" // {
        # Group-writable so the arr services (group media) can rename what you drop in.
        "force group" = "media";
        "create mask" = "0664";
        "directory mask" = "0775";
      };
      documents = share "/data/documents";
    };
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 445 ];

  systemd.tmpfiles.rules = [ "d /data/documents 0700 ${username} users -" ];
}
