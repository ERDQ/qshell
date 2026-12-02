#!/usr/bin/env bash
# update-run.sh
t="$SRV_TARGET"
if [ -z "$t" ] || [ "$t" = "local" ]; then
  label="this machine"
  out=$(sudo -n pacman -Syu --noconfirm 2>&1); rc=$?
else
  label="$t"
  out=$(ssh -o BatchMode=yes -o ConnectTimeout=8 -o ServerAliveInterval=15 "$t" "sudo -n pacman -Syu --noconfirm" 2>&1); rc=$?
fi
if [ $rc -eq 0 ]; then
  notify-send -a Pacman "System updated" "$label: pacman -Syu finished successfully"
elif printf '%s' "$out" | grep -qi "password is required\|a terminal is required"; then
  notify-send -a Pacman -u critical "Update needs sudo rights" "$label: allow passwordless sudo for /usr/bin/pacman (sudoers.d)"
else
  notify-send -a Pacman -u critical "Update failed" "$label: $(printf '%s' "$out" | tail -n1 | cut -c1-120)"
fi
