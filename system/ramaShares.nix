# Mounts rama's Samba shares (system/nas.nix) at ~/Rama/<share>, on first access.
# rama's LAN address works away from home too: rama advertises it as a tailscale subnet route.
# The host's sops file needs rama_smb_credentials, a cifs credentials file:
#   rama_smb_credentials: |
#     username=icarus
#     password=<the password set with smbpasswd on rama>
{ config, ... }:
let
  inherit (config.var) username homelab;
  home = config.users.users.${username}.home;
  share = name: {
    device = "//${homelab.rama}/${name}";
    fsType = "cifs";
    options = [
      "credentials=${config.sops.secrets.rama_smb_credentials.path}"
      "uid=${username}"
      "gid=users"
      # Mount on access and drop when idle, so boot and suspend never wait on an unreachable rama.
      "noauto"
      "x-systemd.automount"
      "x-systemd.idle-timeout=10min"
      "x-systemd.mount-timeout=10s"
      "_netdev"
    ];
  };
in
{
  imports = [ ./sops.nix ];

  # Root-only: mount.cifs reads it as root.
  sops.secrets.rama_smb_credentials = { };

  fileSystems."${home}/Rama/media" = share "media";
  fileSystems."${home}/Rama/documents" = share "documents";

  # Otherwise systemd creates ~/Rama as root.
  systemd.tmpfiles.rules = [ "d ${home}/Rama 0755 ${username} users -" ];
}
