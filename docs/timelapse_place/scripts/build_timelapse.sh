#!/usr/bin/env bash
# Merakit frames/<shot>/*.png menjadi .mp4 1080p dengan crossfade.
# Pakai: build_timelapse.sh [shot] [30|60] [detik per frame] [detik crossfade]
set -euo pipefail
export LC_ALL=C

shot="${1:-aerial}"
fps="${2:-30}"
hold="${3:-4}"
fade="${4:-0.5}"
ffmpeg="${FFMPEG:-ffmpeg}"

fail() { echo "ERROR: $*" >&2; exit 1; }

[[ "$shot" =~ ^[a-z0-9_]+$ ]] || fail "nama shot tidak valid: $shot"
[[ "$fps" == 30 || "$fps" == 60 ]] || fail "fps harus 30 atau 60"
number='^[0-9]+([.][0-9]+)?$'
[[ "$hold" =~ $number && "$fade" =~ $number ]] || fail "durasi harus angka, misalnya 4 atau 0.5"
awk "BEGIN { exit !($fade > 0 && $hold > 2 * $fade) }" || fail "crossfade harus lebih dari 0 dan kurang dari setengah durasi frame"
command -v "$ffmpeg" >/dev/null || fail "FFmpeg tidak ditemukan; pasang dulu atau isi variabel FFMPEG"

cd "$(dirname "${BASH_SOURCE[0]}")/.."
shopt -s nullglob
frames=("frames/$shot"/*.png)
count=${#frames[@]}
(( count > 0 )) || fail "tidak ada PNG di frames/$shot"

inputs=()
filter=""
for i in "${!frames[@]}"; do
	inputs+=(-loop 1 -framerate "$fps" -t "$hold" -i "${frames[$i]}")
	filter+="[$i:v]scale=1920:1080:force_original_aspect_ratio=decrease:flags=lanczos,pad=1920:1080:(ow-iw)/2:(oh-ih)/2:color=0x2B2118,setsar=1,fps=$fps,format=yuv420p,settb=AVTB[v$i];"
done
last="v0"
for (( i = 1; i < count; i++ )); do
	offset=$(awk "BEGIN { printf \"%.3f\", $i * ($hold - $fade) }")
	filter+="[$last][v$i]xfade=transition=fade:duration=$fade:offset=$offset[x$i];"
	last="x$i"
done
filter+="[$last]format=yuv420p[out]"

mkdir -p out
output="out/timelapse_${shot}_${fps}fps.mp4"
"$ffmpeg" -hide_banner -loglevel error -y "${inputs[@]}" -filter_complex "$filter" -map "[out]" \
	-r "$fps" -c:v libx264 -preset medium -crf 18 -movflags +faststart "$output"
echo "Selesai: $count frame -> $(pwd)/$output"
