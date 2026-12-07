# Redis for PHP (cache, sessions, queues; the extension is in home/work/dev.nix), as a launchd agent.
# A disposable dev cache, so nothing is saved to disk.
{
  services.redis = {
    enable = true;
    bind = "127.0.0.1";
    dataDir = null;
    extraConfig = ''save ""'';
  };
}
