#!/bin/bash
# Only run on the disposable lab API VM. Simulate a stale DNS entry locally.
set -eu
group=${TF_VAR_prefix}-network
target=${TF_VAR_prefix}sql3.database.windows.net
result=$(az vm run-command invoke -g "$group" -n api --command-id RunShellScript --scripts "export DB_HOST='$target'" "$(cat <<'GUEST'
set -eu
restore(){ sed -i '/# shortlist-dns-drill$/d' /etc/hosts; }
trap restore EXIT
test -f /opt/check.py
check(){
 getent ahostsv4 "$DB_HOST" | head -1
 curl -sS --max-time 6 -w ' HTTP %{http_code}\n' http://127.0.0.1:8080/
}
check
echo "192.0.2.1 $DB_HOST # shortlist-dns-drill" >> /etc/hosts
check
journalctl -u check.service --no-pager -n 10 | grep 'unexpected DNS answer' | tail -1 || true
restore
trap - EXIT
check
GUEST
)" --query 'value[0].message' -o tsv)
printf '%s\n' "$result"
test "$(printf '%s\n' "$result" | grep -c 'Private SQL network check passed HTTP 200')" -eq 2
grep -q 'Dependency unavailable HTTP 503' <<<"$result"
