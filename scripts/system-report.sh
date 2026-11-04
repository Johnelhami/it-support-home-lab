#!/usr/bin/env bash
# system-report.sh - one-command inventory of a Linux machine.
# Usage: bash system-report.sh > system-report.txt
# Review the output and remove anything personal before sharing it.

set -u

section() {
  printf '\n===== %s =====\n' "$1"
}

run() {
  # $1 = title, rest = command
  local title="$1"
  shift
  section "$title"
  if command -v "$1" >/dev/null 2>&1; then
    "$@" 2>&1 || printf '(command returned an error: %s)\n' "$*"
  else
    printf '(not available: %s)\n' "$1"
  fi
}

section "System report"
printf 'Generated: %s\n' "$(date --iso-8601=seconds 2>/dev/null || date)"

run "Operating system" cat /etc/os-release
run "Kernel" uname -srm
run "Hostname" hostnamectl
run "Uptime" uptime -p
run "Current user and groups" id
run "CPU" lscpu
run "Memory" free -h
run "Block devices" lsblk
run "Filesystem usage" df -h -x tmpfs -x devtmpfs
run "IP addresses" ip -br address
run "Routing table" ip route
run "DNS" resolvectl dns
run "Listening ports" ss -tuln
run "Failed services" systemctl --failed --no-pager
run "Firewall" ufw status
