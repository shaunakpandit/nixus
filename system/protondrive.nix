# Mounts Proton Drive at ~/ProtonDrive (home/protondrive.nix).
# The host's sops file needs protondrive_username, protondrive_password and protondrive_otp_secret.
{ config, ... }:
let
  owned.owner = config.var.username;
in
{
  imports = [ ./sops.nix ];

  sops.secrets = {
    protondrive_username = owned;
    protondrive_password = owned;
    protondrive_otp_secret = owned;
  };

  home-manager.users.${config.var.username}.imports = [ ../home/protondrive.nix ];
}
