#!/usr/bin/env bash
# net-check.sh - layered network check for a Linux client.
# Runs checks from the bottom of the stack up and stops guessing:
# the first FAIL shows which layer to investigate.
# Usage: bash net-check.sh [test-hostname]

set -u

TARGET_HOST="${1:-example.com}"
TARGET_IP="1.1.1.1"
FIRST_FAIL=""
PASS_COUNT=0
FAIL_COUNT=0

result() {
  # $1 = step name, $2 = 0 for pass / non-zero for fail, $3 = detail, $4 = hint on fail
  if [ "$2" -eq 0 ]; then
    printf '[PASS] %-24s %s\n' "$1" "$3"
    PASS_COUNT=$((PASS_COUNT + 1))
  else
    printf '[FAIL] %-24s %s\n' "$1" "$3"
    if [ -z "$FIRST_FAIL" ]; then
      # Only the first failure gets a hint: later failures are usually
      # caused by it, so their hints would point in the wrong direction.
      printf '       -> %s\n' "$4"
      FIRST_FAIL="$1"
    else
      printf '       -> (probably caused by the earlier failure; fix that first)\n'
    fi
    FAIL_COUNT=$((FAIL_COUNT + 1))
  fi
}

echo "== Network check: $(hostname) at $(date '+%Y-%m-%d %H:%M:%S') =="

# 1. IPv4 address on a non-loopback interface
ADDR="$(ip -4 -o address show scope global 2>/dev/null | awk '{print $2" "$4}' | head -n 1)"
if [ -n "$ADDR" ]; then rc=0; else rc=1; fi
result "1. IPv4 address" "$rc" "${ADDR:-none}" \
  "Check the adapter/cable, then DHCP (is the DHCP server running and enabled?)."

# 2. Default route
GW="$(ip -4 route show default 2>/dev/null | awk '/default/ {print $3; exit}')"
if [ -n "$GW" ]; then rc=0; else rc=1; fi
result "2. Default gateway" "$rc" "${GW:-none}" \
  "No default route: DHCP gave no router option, or static config is wrong."

# 3. Gateway reachable
if [ -n "$GW" ] && ping -c 2 -W 2 "$GW" >/dev/null 2>&1; then rc=0; else rc=1; fi
result "3. Gateway reachable" "$rc" "ping ${GW:-?}" \
  "Router down, wrong network segment, or the router blocks ping."

# 4. Internet by IP (no DNS involved)
if ping -c 2 -W 3 "$TARGET_IP" >/dev/null 2>&1; then rc=0; else rc=1; fi
result "4. Internet by IP" "$rc" "ping $TARGET_IP" \
  "Router WAN is down or upstream connection/firewall is blocking."

# 5. DNS resolution
DNS_SERVER="$(resolvectl status 2>/dev/null | awk -F': ' '/Current DNS Server/ {print $2; exit}')"
[ -z "$DNS_SERVER" ] && DNS_SERVER="$(awk '/^nameserver/ {print $2; exit}' /etc/resolv.conf 2>/dev/null)"
RESOLVED="$(getent hosts "$TARGET_HOST" 2>/dev/null | awk '{print $1; exit}')"
if [ -n "$RESOLVED" ]; then rc=0; else rc=1; fi
result "5. DNS resolution" "$rc" "$TARGET_HOST -> ${RESOLVED:-no answer} (DNS ${DNS_SERVER:-unknown})" \
  "Internet works but names don't: DNS server down or wrong DNS setting."

# 6. HTTPS
if command -v curl >/dev/null 2>&1; then
  CODE="$(curl -s -o /dev/null -m 6 -w '%{http_code}' "https://$TARGET_HOST" 2>/dev/null)"
  if [ -n "$CODE" ] && [ "$CODE" != "000" ]; then rc=0; else rc=1; fi
  result "6. HTTPS request" "$rc" "https://$TARGET_HOST -> HTTP ${CODE:-000}" \
    "Lower layers OK: check firewall rules, proxy settings or the site itself."
else
  printf '[SKIP] %-24s curl not installed (sudo apt install curl)\n' "6. HTTPS request"
fi

echo "== Summary: $PASS_COUNT passed, $FAIL_COUNT failed =="
if [ -n "$FIRST_FAIL" ]; then
  echo "== Start troubleshooting at: $FIRST_FAIL =="
  exit 1
fi
exit 0
