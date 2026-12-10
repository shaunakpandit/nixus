# Offload builds to thoth; falls back to building locally when thoth is unreachable.
# The host's sops file needs nixbuild_ssh_key: root's key, whose public half is in hosts/thoth/configuration.nix.
# test with sudo nix store info --store ssh-ng://hugh@<thoth ip>
{ config, ... }:
{
  imports = [ ./sops.nix ];

  sops.secrets.nixbuild_ssh_key = { };

  nix.distributedBuilds = true;
  # thoth fetches from caches itself instead of pulling everything through the laptop
  nix.settings.builders-use-substitutes = true;
  nix.buildMachines = [
    {
      hostName = config.var.homelab.thoth;
      sshUser = "hugh";
      sshKey = config.sops.secrets.nixbuild_ssh_key.path;
      protocol = "ssh-ng";
      system = "x86_64-linux";
      maxJobs = 8;
      supportedFeatures = [
        "nixos-test"
        "benchmark"
        "big-parallel"
        "kvm"
      ];
    }
  ];
  # Pins thoth's host key so root's non-interactive ssh doesn't stall on the fingerprint prompt.
  # Get it with `ssh-keyscan -t ed25519 <thoth ip>` (drop the leading IP),
  # or `cat /etc/ssh/ssh_host_ed25519_key.pub` on thoth.
  programs.ssh.knownHosts.thoth = {
    hostNames = [ config.var.homelab.thoth ];
    publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJg5rB28CPMtl44xAIjSkdyEuZlh99Iw5+LlM+5O6F/C root@nixos";
  };
}
