# MySQL 8.4 for local development, as a launchd agent (nix-darwin has no services.mysql).
# Localhost only, on 3307 (the work apps' DB_PORT), socket in /tmp. The data directory starts with
# no root password; the root password is state there (ALTER USER), never in this public repo.
{ config, pkgs, ... }:
let
  mysql = pkgs.mysql84;
  dataDir = "${config.users.users.${config.var.username}.home}/.local/share/mysql";
  # nixpkgs builds MySQL for Linux's /run/mysqld, which macOS doesn't have.
  socket = "/tmp/mysql.sock";
  port = "3307";
  myCnf = pkgs.writeText "my.cnf" ''
    [client]
    socket = ${socket}
    port = ${port}

    [mysqld]
    datadir = ${dataDir}
    socket = ${socket}
    port = ${port}
    mysqlx-socket = /tmp/mysqlx.sock
    bind-address = 127.0.0.1
    mysqlx-bind-address = 127.0.0.1
  '';
in
{
  homebrew.casks = [ "mysqlworkbench" ];

  # Read by every client, so `mysql -u root` finds the socket and port.
  environment.etc."my.cnf".source = myCnf;

  launchd.user.agents.mysql = {
    path = [
      mysql
      pkgs.coreutils
    ];
    script = ''
      if [ ! -d "${dataDir}/mysql" ]; then
        mkdir -p "${dataDir}"
        mysqld --defaults-file=${myCnf} --initialize-insecure
      fi
      # By store path, so a config change changes this script and launchd restarts mysqld.
      exec mysqld --defaults-file=${myCnf}
    '';
    serviceConfig = {
      KeepAlive = true;
      RunAtLoad = true;
      StandardErrorPath = "/tmp/mysql.log";
    };
  };
}
