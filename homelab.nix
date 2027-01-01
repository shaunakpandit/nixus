# LAN addresses, available everywhere as config.var.homelab.<name>
{
  # The whole home network, for services that treat every LAN device as local
  lan = "192.168.4.0/22";
  thoth = "192.168.4.28";
  rama = "192.168.4.29";
  d4080 = "192.168.4.30";
  # d4080's wired NIC; ssh sends its Wake-on-LAN packet here (home/shell/shell.nix)
  d4080Mac = "a8:a1:59:f1:70:d7";
  t14 = "192.168.4.22";
  pihole = "192.168.4.25";
  piholePort = 8089;
  traefik = "192.168.4.26";
}
