# Mounts Proton Drive at ~/ProtonDrive. Imported by system/protondrive.nix, which declares the secrets.
# rclone-config rewrites ~/.config/rclone/rclone.conf on every login, wiping hand-made remotes.
{
  config,
  osConfig,
  lib,
  pkgs,
  ...
}:
let
  secret = name: osConfig.sops.secrets.${name}.path;
  mountPoint = "${config.home.homeDirectory}/ProtonDrive";
  obscuredFields = [
    "password"
    "otp_secret_key"
  ];
in
{
  programs.rclone = {
    enable = true;
    remotes.protondrive = {
      config = {
        type = "protondrive";
        # A failed upload leaves a draft on Proton, and every later upload of that file fails with
        # "a draft exist" and retries forever from the VFS cache.
        replace_existing_draft = true;
      };
      secrets.username = secret "protondrive_username";
      mounts."" = {
        enable = true;
        inherit mountPoint;
        options.vfs-cache-mode = "full";
      };
    };
  };

  # rclone-config injects `secrets` without --obscure, so rclone guesses whether a password field is
  # already obscured. A base32 TOTP seed looks obscured, is stored raw, and the mount fails with
  # "Decoding of secret as base32 failed". Write the password fields here with --obscure instead.
  systemd.user.services.rclone-config.Service.ExecStartPost =
    pkgs.writeShellScript "protondrive-obscured-secrets" ''
      ${lib.getExe config.programs.rclone.package} config update protondrive config_refresh_token=false \
        password="$(cat ${secret "protondrive_password"})" \
        otp_secret_key="$(cat ${secret "protondrive_otp_secret"})" \
        --obscure --non-interactive
    '';

  # rclone can't unmount while readers are stuck in the mount, so a stopped daemon leaves it dead
  # ("Transport endpoint is not connected") and the module's `mkdir -p` fails every restart.
  # Detach it lazily once rclone exits; `-` because rclone usually unmounted it already.
  systemd.user.services."rclone-mount:@protondrive".Service.ExecStopPost =
    "-/run/wrappers/bin/fusermount3 -uz ${mountPoint}";

  assertions = [
    {
      assertion =
        lib.intersectLists obscuredFields (lib.attrNames config.programs.rclone.remotes.protondrive.secrets)
        == [ ];
      message = "home/protondrive.nix: set password and otp_secret_key in the --obscure ExecStartPost, not programs.rclone secrets, which stores a base32 OTP seed unobscured and breaks the mount.";
    }
  ];
}
