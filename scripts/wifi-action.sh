#!/usr/bin/env bash
# wifi-action.sh
# Env: WIFI_ACT = rescan | up | open | connectpw | disconnect | forget, WIFI_SSID, WIFI_PASS (the password goes in through stdin, never on a command line)
case "$WIFI_ACT" in
  rescan) timeout 15 nmcli dev wifi rescan >/dev/null 2>&1; exit 0;;
  up) timeout 35 nmcli --wait 30 connection up id "$WIFI_SSID" >/dev/null 2>&1;;
  open) timeout 35 nmcli --wait 30 dev wifi connect "$WIFI_SSID" >/dev/null 2>&1;;
  connectpw) printf "%s\n" "$WIFI_PASS" | timeout 45 nmcli --ask --wait 40 dev wifi connect "$WIFI_SSID" >/dev/null 2>&1;;
  disconnect) d=$(nmcli -t -f DEVICE,TYPE dev 2>/dev/null | awk -F: '$2=="wifi"{print $1; exit}'); [ -n "$d" ] && nmcli dev disconnect "$d" >/dev/null 2>&1;;
  forget) nmcli connection delete id "$WIFI_SSID" >/dev/null 2>&1;;
esac
