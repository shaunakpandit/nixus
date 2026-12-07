# Work MacBook Pro (nix-darwin). First switch: README.md, "macOS".
{
  imports = [
    ./variables.nix
    ../../system/profiles/mac.nix
    ../../system/darwin/microsoft365.nix
    ../../system/darwin/docker.nix
    ../../system/darwin/mysql.nix
    ../../system/darwin/postgresql.nix
    ../../system/darwin/redis.nix
  ];

  system.stateVersion = 6;
}
