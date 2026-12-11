# SMB shares of the data pool, reachable from the LAN and the tailnet.
# Samba keeps its own password db. One-time: sudo smbpasswd -a <user>
{ config, ... }:
let
  inherit (config.var) username hostname homelab;
  # shortcut: assumes a /24 LAN ("192.168.4."); use a netmask here if the LAN ever grows.
  lanPrefix = builtins.head (builtins.match "(.*\\.)[0-9]+" homelab.${hostname});
  share = path: {
    inherit path;
    "valid users" = username;
    "read only" = "no";
  };
in
{
  services.samba = {
    enable = true;
    openFirewall = true;
    settings = {
      # The LAN, Tailscale's CGNAT range, and localhost; everything else is refused.
      global."hosts allow" = "${lanPrefix} 100.64.0.0/255.192.0.0 127.0.0.1";
      media = share "/data/media" // {
        # Group-writable so the arr services (group media) can rename what you drop in.
        "force group" = "media";
        "create mask" = "0664";
        "directory mask" = "0775";
      };
      documents = share "/data/documents";
    };
  };

  # Makes rama show up under Network in Windows Explorer.
  services.samba-wsdd = {
    enable = true;
    openFirewall = true;
  };

  systemd.tmpfiles.rules = [ "d /data/documents 0700 ${username} users -" ];
}
