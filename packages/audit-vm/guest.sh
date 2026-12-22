# Runs inside the audit VM (default.nix). /job is what the host handed in; /results goes back to it.
mkdir -p /job /results/containers /run/ca
tar -x -C /job -f /dev/disk/by-id/virtio-job

ip link add sink type dummy
ip address add "$SINK/32" dev sink
ip link set sink up
for interface in br-+ docker0; do
  iptables -t nat -I PREROUTING -i "$interface" -p tcp ! -d "$CONTAINER_RANGE" -j REDIRECT --to-ports 8080
  iptables -t nat -I PREROUTING -i "$interface" -p udp --dport 53 ! -d "$CONTAINER_RANGE" -j REDIRECT --to-ports 53
done

mitmdump --flow-detail 0 --mode transparent --listen-port 8080 --set confdir=/run/ca --set upstream_cert=false \
  --set connection_strategy=lazy --scripts "$SINK_ADDON" > /results/sink.log 2>&1 &
tcpdump -i any -nn -U -w /results/capture.pcap "src net $CONTAINER_RANGE and not dst net $CONTAINER_RANGE" 2> /dev/null &
# Only processes in a PID namespace other than the VM's own, which means inside a container.
hostNamespace=$(readlink /proc/self/ns/pid | tr -dc 0-9)
bpftrace -e "tracepoint:syscalls:sys_enter_execve
  /curtask->nsproxy->pid_ns_for_children->ns.inum != $hostNamespace/
  { time(\"%H:%M:%S \"); printf(\"%s -> \", comm); join(args.argv); }" > /results/processes.log 2>&1 &

# An app started before the recorders are up would look quieter than it is. AUDIT_TIMEOUT ends a wait that never does.
until [[ -s /results/requests.jsonl && -f /run/ca/mitmproxy-ca-cert.pem ]] && grep -q Attached /results/processes.log; do sleep 1; done

for image in /job/images/*.tar; do docker load --input "$image"; done
cd /job
docker compose create --pull never

# Trust the sink's certificate before first start, so requests an app makes only once are readable too.
certificate=/run/ca/mitmproxy-ca-cert.pem
for container in $(docker compose ps --all --quiet); do
  docker cp --quiet "$certificate" "$container:/audit-ca.pem"
  for bundle in /etc/ssl/certs/ca-certificates.crt /etc/ssl/cert.pem /etc/pki/tls/certs/ca-bundle.crt; do
    docker cp --quiet --follow-link "$container:$bundle" /run/ca/bundle 2> /dev/null || continue
    cat "$certificate" >> /run/ca/bundle
    docker cp --quiet --follow-link /run/ca/bundle "$container:$bundle"
  done
  # Java keeps its own store. The image's own keytool edits a copy.
  store=$(docker run --rm --network none --user 0 --entrypoint sh --volume /run/ca:/ca \
    "$(docker inspect --format '{{.Image}}' "$container")" -c '
      keytool=$(command -v keytool) || exit 0
      store=$(dirname "$(readlink -f "$keytool")")/../lib/security/cacerts
      cp -L "$store" /ca/cacerts
      keytool -importcert -noprompt -alias audit -file /ca/mitmproxy-ca-cert.pem \
        -keystore /ca/cacerts -storepass changeit > /dev/null 2>&1
      echo "$store"') || true
  if [[ -n $store ]]; then docker cp --quiet --follow-link /run/ca/cacerts "$container:$store"; fi
done

started=true
docker compose up --detach --pull never || started=false
driven=true
bash /job/drive.sh > /results/drive.log 2>&1 || driven=false

for container in $(docker compose ps --all --quiet); do
  name=$(docker inspect --format '{{.Name}}' "$container" | tr -d /)
  process=$(docker inspect --format '{{.State.Pid}}' "$container")
  {
    echo "== state"; docker inspect --format '{{json .State}}' "$container"
    echo "== listening"; [[ $process = 0 ]] || nsenter --target "$process" --net ss -lntu
    echo "== processes"; docker top "$container" || true
    echo "== files changed outside volumes"; docker diff "$container"
    echo "== log"; docker logs "$container" 2>&1
  } > "/results/containers/$name.txt" 2>&1
done
sleep 2
cp /var/log/dns.log /results/dns.log
tcpdump -nn -q -r /results/capture.pcap 2> /dev/null \
  | sed -nE 's/.* (IP6?) ([^ ]+)\.[0-9]+ > ([^ ]+): (tcp|UDP|ICMP).*/\2 -> \3 \4/p' \
  | sort | uniq -c | sort -rn > /results/destinations.txt
if $started && $driven; then touch /results/completed; fi
