#!/bin/sh
# Myrkul voice: the "subtle" layering recipe, picked by the owner on 2026-12-19.
# Usage: layer.sh input.mp3 output.ogg
# Two lower voices under the Lich voice, no whisper, a short tomb echo.
ffmpeg -hide_banner -loglevel error -y -i "$1" -filter_complex "
[0:a]asplit=3[a][b][c];
[b]rubberband=pitch=0.749:formant=preserved,adelay=18,volume=0.35[low];
[c]rubberband=pitch=0.561:formant=preserved,adelay=32,volume=0.18[lower];
[a][low][lower]amix=inputs=3:normalize=0,lowpass=f=10000,aecho=0.8:0.45:70|130:0.18|0.08,alimiter=limit=0.9,loudnorm=I=-16:TP=-1.5[out]" \
  -map "[out]" -ar 44100 "$2"
