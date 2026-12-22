# Throwaway VM for the oss-audit skill: runs an untrusted app's containers and records what they do.
# It has no network card and shares no files with the host. The job goes in as a read-only disk, the results
# come out of a serial port, and everything the guest writes is discarded at shutdown.
#   nix run .#audit-vm -- <job directory> <results directory>    (AUDIT_MEMORY=8192 for more MiB, AUDIT_TIMEOUT=1h)
{ nixpkgs, pkgs }:
let
  inherit (pkgs) lib;
  scratchDisk = pkgs.runCommand "audit-vm-scratch.qcow2" {
    nativeBuildInputs = [ pkgs.qemu-utils ];
  } "qemu-img create -f qcow2 $out 40G";

  # Built once here; qemu-vm.nix's useNixStoreImage would rebuild gigabytes on every run. Timestamps are 1 as in
  # the real store: mitmproxy silently skips a script dated 0.
  storeImage = pkgs.runCommand "audit-vm-store.erofs" { nativeBuildInputs = [ pkgs.erofs-utils ]; } ''
    tar --create --absolute-names --verbatim-files-from --transform 'flags=rSh;s|/nix/store/||' \
      --files-from ${
        pkgs.closureInfo { rootPaths = [ guest.config.system.build.toplevel ]; }
      }/store-paths \
      | mkfs.erofs --quiet --force-uid=0 --force-gid=0 -T 1 -zlz4 --hard-dereference --tar=f $out
  '';

  # Containers live here, so any other destination, LAN ranges included, is an attempt to leave.
  containerRange = "172.31.0.0/16";
  sink = "198.18.0.1";

  guest = nixpkgs.lib.nixosSystem {
    inherit (pkgs.stdenv.hostPlatform) system;
    modules = [
      "${nixpkgs}/nixos/modules/virtualisation/qemu-vm.nix"
      {
        networking = {
          hostName = "audit-vm";
          firewall.enable = false;
          useDHCP = false;
        };
        system.stateVersion = lib.trivial.release;
        documentation.enable = false;

        virtualisation = {
          memorySize = 4096;
          cores = 4;
          graphics = false;
          diskImage = null;
          # The host's store would show the app every package and config file on this machine.
          mountHostNixStore = false;
          fileSystems."/nix/store" = {
            device = "/dev/disk/by-id/virtio-store";
            fsType = "erofs";
            options = [ "ro" ];
            neededForBoot = true;
          };
          sharedDirectories = lib.mkForce { };
          qemu.networkingOptions = lib.mkForce [ "-nic none" ];
          qemu.options = [
            "-sandbox on,obsolete=deny,elevateprivileges=deny,spawn=deny,resourcecontrol=deny"
            "-drive file=${storeImage},format=raw,readonly=on,if=none,id=store"
            "-device virtio-blk-pci,drive=store,serial=store"
            "-drive file=${scratchDisk},format=qcow2,snapshot=on,if=none,id=scratch"
            "-device virtio-blk-pci,drive=scratch,serial=scratch"
          ];
          fileSystems."/var/lib/docker" = {
            device = "/dev/disk/by-id/virtio-scratch";
            fsType = "ext4";
            autoFormat = true;
          };
          docker = {
            enable = true;
            daemon.settings = {
              dns = [ sink ];
              default-address-pools = [
                {
                  base = containerRange;
                  size = 24;
                }
              ];
              bip = "172.31.255.1/24";
            };
          };
        };

        # Every name resolves to the sink, so the app always gets far enough to show what it would send.
        services.dnsmasq = {
          enable = true;
          resolveLocalQueries = false;
          settings = {
            no-resolv = true;
            no-hosts = true;
            address = "/#/${sink}";
            # Answers AAAA with "none" instead of REFUSED, which makes some resolvers give up on the name.
            local = "/#/";
            log-queries = true;
            log-facility = "/var/log/dns.log";
          };
        };

        systemd.services.audit = {
          wantedBy = [ "multi-user.target" ];
          requires = [ "docker.service" ];
          after = [
            "docker.service"
            "dnsmasq.service"
          ];
          path = with pkgs; [
            bash
            bpftrace
            curl
            docker
            gnutar
            iproute2
            iptables
            jq
            mitmproxy
            tcpdump
            util-linux
          ];
          environment = {
            HOME = "/root";
            CONTAINER_RANGE = containerRange;
            SINK = sink;
            SINK_ADDON = "${./sink.py}";
          };
          serviceConfig = {
            Type = "oneshot";
            StandardOutput = "journal+console";
            StandardError = "journal+console";
          };
          script = builtins.readFile ./guest.sh;
          postStop = ''
            tar -c -C /results . > /dev/virtio-ports/results
            systemctl poweroff --no-block
          '';
        };
      }
    ];
  };
in
pkgs.writeShellApplication {
  name = "audit-vm";
  runtimeInputs = with pkgs; [
    gnutar
    skopeo
    yq-go
  ];
  text = ''
    job=$(realpath "$1")
    mkdir -p "$2"
    results=$(realpath "$2")
    [[ -f $job/compose.yaml && -f $job/drive.sh ]] || { echo "$job needs compose.yaml and drive.sh" >&2; exit 1; }
    [[ -z $(ls -A "$results") ]] || { echo "$results is not empty" >&2; exit 1; }

    # Downloads only; nothing in an image runs outside the VM. Every service needs a prebuilt image.
    mkdir -p "$job/images"
    yq -r '.services[].image' "$job/compose.yaml" | sort -u | while read -r image; do
      archive=$job/images/$(tr -c 'A-Za-z0-9._\n-' _ <<< "$image").tar
      # --insecure-policy skips only signature rules, which this machine has none of; digests are still checked.
      [[ -f $archive ]] || skopeo copy --insecure-policy --quiet "docker://$image" "docker-archive:$archive:$image"
    done
    tar -C "$job" -cf "$job.tar" .
    export TMPDIR=$results
    # -m alone is rejected: it has to match the size of the memory backend qemu-vm.nix sets up.
    memory=''${AUDIT_MEMORY:-4096}
    export QEMU_OPTS="-m $memory -object memory-backend-memfd,id=audit,size=''${memory}M -machine memory-backend=audit"
    # Lowest priority: the host may also be the network's DNS server.
    nice -n 19 timeout "''${AUDIT_TIMEOUT:-30m}" ${guest.config.system.build.vm}/bin/run-audit-vm-vm \
      -drive "file=$job.tar,format=raw,readonly=on,if=none,id=job" \
      -device virtio-blk-pci,drive=job,serial=job \
      -device virtio-serial \
      -chardev "file,id=results,path=$results/results.tar" \
      -device virtserialport,chardev=results,name=results \
      < /dev/null > "$results/console.log" 2>&1

    # The guest is untrusted: a link in its archive could point a later read at a host file.
    if tar -tvf "$results/results.tar" | grep -qv '^[-d]'; then
      echo "refusing results.tar: it holds something other than files and directories" >&2
      exit 1
    fi
    mkdir "$results/observed"
    tar -C "$results/observed" --no-same-owner --no-same-permissions -xf "$results/results.tar"
    # Empty logs from an app that never ran would look like a clean result.
    [[ -f $results/observed/completed ]] || { echo "the audit did not finish; see $results/console.log" >&2; exit 1; }
    ls -l "$results/observed"
  '';
}
