#!/usr/bin/env bash
# Merakit frames/cinematic/<shot>.(mp4|mkv|mov|png) menjadi video 60 FPS di exports/.
# Pakai: build_cinematic.sh [wide|vertical] [15-30 detik] [berkas musik]
# CHECK=1 = hanya menguji seluruh proses, tanpa menulis video
set -euo pipefail
export LC_ALL=C

format="${1:-wide}"
seconds="${2:-30}"
music="${3:-}"
ffmpeg="${FFMPEG:-ffmpeg}"
fail() { echo "ERROR: $*" >&2; exit 1; }

case "$format" in
	wide) w=1920 h=1080 name=cinematic_1080p60.mp4 ;;
	vertical) w=1080 h=1920 name=cinematic_vertical_1080x1920_60.mp4 ;;
	*) fail "format harus wide atau vertical" ;;
esac
[[ "$seconds" =~ ^[0-9]+([.][0-9]+)?$ ]] && awk "BEGIN { exit !($seconds >= 15 && $seconds <= 30) }" || fail "durasi harus 15 sampai 30 detik"
command -v "$ffmpeg" >/dev/null || fail "FFmpeg tidak ditemukan; pasang dulu atau isi variabel FFMPEG"
# Path musik dihitung dari folder asal, sebelum pindah folder
if [[ -n "$music" ]]; then
	[[ -f "$music" ]] || fail "musik tidak ditemukan: $music"
	music="$(cd "$(dirname "$music")" && pwd)/$(basename "$music")"
fi
cd "$(dirname "${BASH_SOURCE[0]}")/.."

# Durasi dalam versi 30 detik; versi lebih pendek mempercepat semuanya dengan perbandingan yang sama
shots=(opening_before opening_after yggdrasil eggshop garden seedstore arena horizon)
lengths=(1.75 3.25 2.5 2.5 2.5 2.5 8 7)
fades=(1.5 0.3 0.3 0.3 0.3 0.3 0.3 0) # transisi ke shot berikutnya
factor=$(awk "BEGIN { printf \"%.6f\", $seconds / 30 }")

inputs=()
filter=""
missing=()
start=0
for i in "${!shots[@]}"; do
	shot="${shots[$i]}"
	file=""
	for ext in mp4 mkv mov png; do
		if [[ -f "frames/cinematic/$shot.$ext" ]]; then file="frames/cinematic/$shot.$ext"; break; fi
	done
	if [[ -z "$file" ]]; then missing+=("$shot"); continue; fi
	length=$(awk "BEGIN { printf \"%.3f\", (${lengths[$i]} + ${fades[$i]}) * $factor }")
	fit="setsar=1,format=yuv420p,settb=AVTB"
	if [[ "$file" == *.png ]]; then
		if [[ "$shot" == opening_* ]]; then # Before dan After harus diam supaya tetap sejajar
			inputs+=(-loop 1 -framerate 60 -t "$length" -i "$file")
			filter+="[$i:v]scale=$w:$h:force_original_aspect_ratio=increase:flags=lanczos,crop=$w:$h,fps=60,$fit[v$i];"
		else # zoom pelan 6%; dihitung di ukuran dua kali lipat supaya tidak bergetar
			frames=$(awk "BEGIN { printf \"%d\", $length * 60 + 1 }")
			inputs+=(-i "$file")
			filter+="[$i:v]scale=$((w * 2)):$((h * 2)):force_original_aspect_ratio=increase:flags=lanczos,crop=$((w * 2)):$((h * 2)),zoompan=z='1+0.06*on/$frames':x='iw/2-iw/zoom/2':y='ih/2-ih/zoom/2':d=$frames:s=${w}x${h}:fps=60,$fit[v$i];"
		fi
	else
		inputs+=(-i "$file")
		filter+="[$i:v]setpts=(PTS-STARTPTS)*$factor,fps=60,scale=$w:$h:force_original_aspect_ratio=increase:flags=lanczos,crop=$w:$h,tpad=stop_mode=clone:stop_duration=$length,trim=duration=$length,setpts=PTS-STARTPTS,$fit[v$i];"
	fi
done
(( ${#missing[@]} == 0 )) || fail "belum ada di frames/cinematic/: ${missing[*]}"

last="v0"
for (( i = 1; i < ${#shots[@]}; i++ )); do
	start=$(awk "BEGIN { printf \"%.3f\", $start + ${lengths[$((i - 1))]} * $factor }")
	fade=$(awk "BEGIN { printf \"%.3f\", ${fades[$((i - 1))]} * $factor }")
	kind=fade
	(( i > 1 )) || kind=wipeleft
	filter+="[$last][v$i]xfade=transition=$kind:duration=$fade:offset=$start[x$i];"
	last="x$i"
done
end=$(awk "BEGIN { printf \"%.3f\", $seconds - 1 }")
filter+="[$last]fade=t=out:st=$end:d=1,format=yuv420p[out]"

audio=(-an)
if [[ -n "$music" ]]; then
	inputs+=(-stream_loop -1 -i "$music")
	filter+=";[${#shots[@]}:a]atrim=duration=$seconds,afade=t=in:d=0.5,afade=t=out:st=$end:d=1[music]"
	audio=(-map "[music]" -c:a aac -b:a 192k)
fi
target=(-c:v libx264 -preset medium -crf 18 -movflags +faststart "exports/$name")
if [[ "${CHECK:-}" == 1 ]]; then target=(-f null -); else mkdir -p exports; fi

"$ffmpeg" -hide_banner -loglevel error -stats -y "${inputs[@]}" -filter_complex "$filter" -map "[out]" "${audio[@]}" -t "$seconds" -r 60 "${target[@]}"
if [[ "${CHECK:-}" == 1 ]]; then echo "Lolos uji: $format, $seconds detik"; else echo "Selesai: $(pwd)/exports/$name"; fi
