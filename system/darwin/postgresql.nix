# PostgreSQL 16 for local development, as a launchd agent. Like Postgres.app: localhost only,
# every local connection trusted, superuser `postgres`.
{
  config,
  lib,
  pkgs,
  ...
}:
{
  services.postgresql = {
    enable = true;
    package = pkgs.postgresql_16;
    # The thea app's embedding tables use pgvector's vector type.
    extraPlugins = [ config.services.postgresql.package.pkgs.pgvector ];
    # No spaces: the module's start script leaves it unquoted.
    dataDir = "${config.users.users.${config.var.username}.home}/.local/share/postgresql/16";
    initdbArgs = [
      "--encoding=UTF8"
      "--locale=en_US.UTF-8"
    ];
    authentication = lib.mkForce ''
      local all all              trust
      host  all all 127.0.0.1/32 trust
      host  all all ::1/128      trust
    '';
    # nixpkgs builds PostgreSQL for Linux's /run/postgresql, which macOS doesn't have.
    settings.unix_socket_directories = "/tmp";
  };

  launchd.user.agents.postgresql.serviceConfig.StandardErrorPath = "/tmp/postgresql.log";

  # Where psql and other libpq clients look for the socket when no host is given.
  environment.variables.PGHOST = "/tmp";
}
