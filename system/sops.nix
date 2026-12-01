{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
{
  imports = [ inputs.sops-nix.nixosModules.sops ];

  # Each host decrypts only its own file; recipients are set in .sops.yaml.
  # Secrets are decrypted at activation into /run/secrets (tmpfs), never the Nix store.
  sops.defaultSopsFile = ../secrets/${config.var.hostname}.yaml;
  # The admin key decrypts. /home must be on the root fs to be readable at boot.
  sops.age.keyFile = lib.mkDefault "/home/${config.var.username}/.config/sops/age/keys.txt";

  environment.systemPackages = with pkgs; [
    sops
    age
    ssh-to-age
  ];
}
