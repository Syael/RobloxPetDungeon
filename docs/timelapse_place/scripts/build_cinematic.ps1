# Merakit frames/cinematic/<shot>.(mp4|mkv|mov|png) menjadi video 60 FPS di exports/.
# Pakai: powershell -ExecutionPolicy Bypass -File build_cinematic.ps1 -Format wide -Seconds 30
# -Check = hanya menguji seluruh proses, tanpa menulis video
param(
	[ValidateSet('wide', 'vertical')][string]$Format = 'wide',
	[ValidateRange(15, 30)][double]$Seconds = 30,
	[string]$Music = '',
	[string]$Ffmpeg = 'ffmpeg',
	[switch]$Check
)
$ErrorActionPreference = 'Stop'

function Format-Number([double]$Value) {
	# Selalu titik desimal, walaupun Windows memakai koma
	$Value.ToString('0.######', [Globalization.CultureInfo]::InvariantCulture)
}

if (-not (Get-Command $Ffmpeg -ErrorAction SilentlyContinue)) { throw 'FFmpeg tidak ditemukan; pasang dulu atau isi -Ffmpeg.' }
if ($Music -and -not (Test-Path -LiteralPath $Music -PathType Leaf)) { throw "Musik tidak ditemukan: $Music" }
if ($Format -eq 'wide') { $w = 1920; $h = 1080; $name = 'cinematic_1080p60.mp4' }
else { $w = 1080; $h = 1920; $name = 'cinematic_vertical_1080x1920_60.mp4' }

# Durasi dalam versi 30 detik; versi lebih pendek mempercepat semuanya dengan perbandingan yang sama
$shots = @('opening_before', 'opening_after', 'yggdrasil', 'eggshop', 'garden', 'seedstore', 'arena', 'horizon')
$lengths = @(1.75, 3.25, 2.5, 2.5, 2.5, 2.5, 8, 7)
$fades = @(1.5, 0.3, 0.3, 0.3, 0.3, 0.3, 0.3, 0) # transisi ke shot berikutnya
$factor = $Seconds / 30
$factorText = Format-Number $factor

$root = Split-Path -Parent $PSScriptRoot
$inputs = @()
$missing = @()
$filter = ''
$fit = 'setsar=1,format=yuv420p,settb=AVTB'
$w2 = $w * 2
$h2 = $h * 2
for ($i = 0; $i -lt $shots.Count; $i++) {
	$shot = $shots[$i]
	$file = $null
	foreach ($ext in 'mp4', 'mkv', 'mov', 'png') {
		$path = Join-Path $root "frames\cinematic\$shot.$ext"
		if (Test-Path -LiteralPath $path) { $file = $path; break }
	}
	if (-not $file) { $missing += $shot; continue }
	$length = ($lengths[$i] + $fades[$i]) * $factor
	$lengthText = Format-Number $length
	if ($file.EndsWith('.png')) {
		if ($shot.StartsWith('opening_')) {
			# Before dan After harus diam supaya tetap sejajar
			$inputs += @('-loop', '1', '-framerate', '60', '-t', $lengthText, '-i', $file)
			$filter += "[${i}:v]scale=${w}:${h}:force_original_aspect_ratio=increase:flags=lanczos,crop=${w}:${h},fps=60,$fit[v$i];"
		} else {
			# Zoom pelan 6%; dihitung di ukuran dua kali lipat supaya tidak bergetar
			$frames = [int][Math]::Floor($length * 60 + 1)
			$inputs += @('-i', $file)
			$filter += "[${i}:v]scale=${w2}:${h2}:force_original_aspect_ratio=increase:flags=lanczos,crop=${w2}:${h2},zoompan=z='1+0.06*on/$frames':x='iw/2-iw/zoom/2':y='ih/2-ih/zoom/2':d=${frames}:s=${w}x${h}:fps=60,$fit[v$i];"
		}
	} else {
		$inputs += @('-i', $file)
		$filter += "[${i}:v]setpts=(PTS-STARTPTS)*$factorText,fps=60,scale=${w}:${h}:force_original_aspect_ratio=increase:flags=lanczos,crop=${w}:${h},tpad=stop_mode=clone:stop_duration=$lengthText,trim=duration=$lengthText,setpts=PTS-STARTPTS,$fit[v$i];"
	}
}
if ($missing.Count -gt 0) { throw "Belum ada di frames/cinematic/: $($missing -join ', ')" }

$last = 'v0'
$start = 0.0
for ($i = 1; $i -lt $shots.Count; $i++) {
	$start += $lengths[$i - 1] * $factor
	$fadeText = Format-Number ($fades[$i - 1] * $factor)
	$startText = Format-Number $start
	$kind = if ($i -eq 1) { 'wipeleft' } else { 'fade' }
	$filter += "[$last][v$i]xfade=transition=${kind}:duration=${fadeText}:offset=$startText[x$i];"
	$last = "x$i"
}
$endText = Format-Number ($Seconds - 1)
$secondsText = Format-Number $Seconds
$filter += "[$last]fade=t=out:st=${endText}:d=1,format=yuv420p[out]"

$audio = @('-an')
if ($Music) {
	$inputs += @('-stream_loop', '-1', '-i', (Resolve-Path -LiteralPath $Music).Path)
	$filter += ";[$($shots.Count):a]atrim=duration=$secondsText,afade=t=in:d=0.5,afade=t=out:st=${endText}:d=1[music]"
	$audio = @('-map', '[music]', '-c:a', 'aac', '-b:a', '192k')
}
$outDir = Join-Path $root 'exports'
$output = Join-Path $outDir $name
if ($Check) { $target = @('-f', 'null', '-') }
else {
	New-Item -ItemType Directory -Force $outDir | Out-Null
	$target = @('-c:v', 'libx264', '-preset', 'medium', '-crf', '18', '-movflags', '+faststart', $output)
}
$arguments = @('-hide_banner', '-loglevel', 'error', '-y') + $inputs + @('-filter_complex', $filter, '-map', '[out]') + $audio + @('-t', $secondsText, '-r', '60') + $target
& $Ffmpeg @arguments
if ($LASTEXITCODE -ne 0) { throw "FFmpeg gagal (kode $LASTEXITCODE)." }
if ($Check) { Write-Output "Lolos uji: $Format, $secondsText detik" } else { Write-Output "Selesai: $output" }
