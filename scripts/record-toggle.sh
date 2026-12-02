#!/usr/bin/env bash
# record-toggle.sh
if pgrep -x gpu-screen-reco >/dev/null; then
  pkill -SIGINT -x gpu-screen-reco
else
  setsid -f bash "$REC_SCRIPT" >/dev/null 2>&1
fi
