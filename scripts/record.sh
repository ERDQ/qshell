#!/usr/bin/env bash
# record.sh
mkdir -p "$REC_DIR" && cd "$REC_DIR" || exit 1
f="clip_$(date +%F_%T).mp4"
sleep 0.8
__NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia gpu-screen-recorder $REC_ARGS -o "$f"
if [ -s "$f" ]; then
  wl-copy --type text/uri-list "file://$PWD/$f" && notify-send -a Recorder -i media-record "Kayıt" "Panoya kopyalandı"
else
  notify-send -a Recorder -u critical -i dialog-error "Kayıt başarısız" "Dosya oluşturulamadı"
fi
