# MySQL 8.4 for local development, as a launchd agent (nix-darwin has no services.mysql).
# Like Homebrew's mysql@8.4: localhost only, root without a password, socket in /tmp.
{ config, pkgs, ... }:
let
  mysql = pkgs.mysql84;
  dataDir = "${config.users.users.${config.var.username}.home}/.local/share/mysql";
  # nixpkgs builds MySQL for Linux's /run/mysqld, which macOS doesn't have.
  socket = "/tmp/mysql.sock";
in
{
  # Read by mysqld and every client, so `mysql -u root` finds the socket.
  environment.etc."my.cnf".text = ''
    [client]
    socket = ${socket}

    [mysqld]
    datadir = ${dataDir}
    socket = ${socket}
    mysqlx-socket = /tmp/mysqlx.sock
    bind-address = 127.0.0.1
    mysqlx-bind-address = 127.0.0.1
  '';

  launchd.user.agents.mysql = {
    path = [
      mysql
      pkgs.coreutils
    ];
    script = ''
      if [ ! -d "${dataDir}/mysql" ]; then
        mkdir -p "${dataDir}"
        mysqld --initialize-insecure
      fi
      exec mysqld
    '';
    serviceConfig = {
      KeepAlive = true;
      RunAtLoad = true;
      StandardErrorPath = "/tmp/mysql.log";
    };
  };
}
