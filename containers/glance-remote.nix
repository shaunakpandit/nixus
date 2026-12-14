_:

# Endpoints for thoth's glance (containers/monitoring.nix) to read this host's stats and containers.
{
  systemd.services.docker-glance-agent.serviceConfig.SuccessExitStatus = [ 143 ];

  virtualisation.oci-containers.containers = {
    glance-agent = {
      image = "glanceapp/agent:latest";
      pull = "always";
      # The container's / is overlayfs on the host root, so it reports the host's root disk.
      environment = {
        HIDE_MOUNTPOINTS_BY_DEFAULT = "true";
        MOUNTPOINTS = "/";
      };
      ports = [ "27973:27973" ];
      # The agent has no signal handler, and as the container's PID 1 the kernel won't let SIGTERM kill it,
      # so Go's runtime exits 2 and every `docker stop` failed the unit. Docker's init forwards SIGTERM,
      # and 143 (killed by SIGTERM) is a clean stop; a Go panic still exits 2 and restarts.
      extraOptions = [ "--init" ];
    };

    # Read-only Docker API (container list only) instead of exposing the socket itself.
    docker-socket-proxy = {
      image = "tecnativa/docker-socket-proxy:latest";
      pull = "always";
      environment.CONTAINERS = "1";
      ports = [ "2375:2375" ];
      volumes = [ "/var/run/docker.sock:/var/run/docker.sock:ro" ];
    };
  };
}
