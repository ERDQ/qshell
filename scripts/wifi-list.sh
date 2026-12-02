#!/usr/bin/env bash
# wifi-list.sh
# ---- Wi-Fi tab (windows/controlcenter/CcWifiPage.qml): list of networks + saved profiles, and actions (nmcli) ----
# Output: "K:<saved profile name>" lines, then "N:<in-use>:<signal>:<security>:<ssid>" lines (ssid last: it may contain colons).
nmcli -t -f NAME,TYPE connection show 2>/dev/null | sed -n 's/:802-11-wireless$//p' | sed 's/^/K:/'
nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID dev wifi list --rescan no 2>/dev/null | sed 's/^/N:/'
