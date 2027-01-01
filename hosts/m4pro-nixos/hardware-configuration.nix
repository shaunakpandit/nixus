# Placeholder until Aurora is installed. Replace this whole file with the installed /etc/nixos/machine.nix,
# which has this disk's IDs and system.stateVersion.
{
  system.preSwitchChecks.placeholderHardware = ''
    echo "hosts/m4pro-nixos/hardware-configuration.nix is a placeholder: replace it with /etc/nixos/machine.nix" >&2
    exit 1
  '';
}
