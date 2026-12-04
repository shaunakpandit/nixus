# Read-only evidence sweep for the system-audit skill.
#   bash collect.sh [since] [repo]         full sweep (since defaults to "14 days ago", repo to ~/dev/nixus)
#   bash collect.sh timeline PATTERN [since]   hourly counts of one journal pattern
since=${1:-14 days ago}

section() { printf '\n===== %s\n' "$1"; }
# The journal's own error when it can't be read is evidence too, so stderr stays visible.
journal() { journalctl --no-pager -q -o short-iso --since "$since" "$@"; }

if [ "${1:-}" = timeline ]; then
  since=${3:-14 days ago}
  journal -g "$2" | cut -c1-13 | uniq -c
  exit
fi
repo=${2:-$HOME/dev/nixus}

section "host"
hostname
uptime
uname -r

section "boots (UNCLEAN: the journal didn't end with a shutdown; a crash, hang or power cut)"
for offset in $(journalctl --list-boots --no-pager -q | awk '{print $1}' | tail -20); do
  last=$(journalctl -b "$offset" --no-pager -q -o short-iso -n 1)
  case $offset:$last in 0:*) state=running ;; *"Journal stopped"*) state=clean ;; *) state=UNCLEAN ;; esac
  printf '%4s %-7s %s\n' "$offset" "$state" "${last:0:180}"
done

section "power configuration"
cat /proc/cmdline
echo "mem_sleep: $(cat /sys/power/mem_sleep 2>/dev/null)  disk: $(cat /sys/power/disk 2>/dev/null)"
swapon --show
cat /etc/systemd/sleep.conf /etc/systemd/logind.conf 2>/dev/null
grep -hE 'Preserve|TemporaryFile|S0ix|DynamicPower' /proc/driver/nvidia/params 2>/dev/null
grep -h '^options' /etc/modprobe.d/*.conf 2>/dev/null

section "sleep cycles, kernel side (lines logged during a sleep carry the time it began)"
journal _TRANSPORT=kernel -g 'PM: (suspend (entry|exit)|hibernation: Allocated|Image)|ACPI: PM: \(supports|not been configured for suspend|Lost display|Flip event timeout|Xid'

section "sleep requests (who asked, which verb ran, when it came back)"
journal -g 'requested from client|The system will|Performing sleep operation|returned from sleep operation|Power key|Suspend key|Lid (closed|opened)'

section "crashes, hangs and OOM"
journal -g 'terminated abnormally|segfault|Oops|BUG:|soft lockup|blocked for more than|hung_task|Out of memory|oom-kill|watchdog: '

section "failing units (count, unit)"
journal -o cat -g 'Failed with result' | sort | uniq -c | sort -rn | head -30

section "recurring warnings (digits folded to N; count, message)"
journalctl --no-pager -q --since "$since" -p warning -o cat | sed -E 's/[0-9]+/N/g' | sort | uniq -c | sort -rn | head -60

section "commits in the window"
git -C "$repo" log --since "$since" --format='%h %ad %s' --date=format:'%m-%d %H:%M' 2>&1 | head -150
