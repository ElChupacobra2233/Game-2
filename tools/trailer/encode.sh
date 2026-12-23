#!/usr/bin/env bash
# Usage: encode.sh path/to/raw path/to/audio path/to/output.mp4
set -eu
frames="$1"
audio="$2"
out="$3"
test "$(find "$frames" -name '*.png' | wc -l)" -eq 1440
# Players take a picture of this size for BT.709. Without the filter reds turn orange.
ffmpeg -hide_banner -loglevel error -y -framerate 24 -i "$frames/%05d.png" \
  -i "$audio/trailer_full.wav" -i "$audio/trailer.srt" \
  -map 0:v:0 -map 1:a:0 -map 2:s:0 -metadata:s:s:0 language=eng \
  -metadata title="High Water Hotline • The Wrong Time" \
  -metadata comment="Private development footage. In-engine cameras and condensed call audio." \
  -vf "scale=out_color_matrix=bt709:out_range=tv" \
  -colorspace bt709 -color_primaries bt709 -color_trc bt709 \
  -c:v libx264 -preset medium -threads 3 -crf 17 -pix_fmt yuv420p -movflags +faststart \
  -c:a aac -b:a 256k -ar 48000 -c:s mov_text -disposition:s:0 default "$out"
ffprobe -v error -show_entries format=duration:stream=codec_name,width,height,nb_frames "$out"
ffmpeg -v error -i "$out" -f null -
