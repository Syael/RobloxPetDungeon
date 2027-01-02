# Merakit frames/<shot>/*.png menjadi .mp4 1080p dengan crossfade.
# Pakai: powershell -ExecutionPolicy Bypass -File build_timelapse.ps1 -Shot aerial -Fps 30
param(
	[ValidatePattern('^[a-z0-9_]+$')][string]$Shot = 'aerial',
	[ValidateSet(30, 60)][int]$Fps = 30,
	[double]$Hold = 4,
	[double]$Fade = 0.5,
	[string]$Ffmpeg = 'ffmpeg'
)
$ErrorActionPreference = 'Stop'

function Format-Number([double]$Value) {
	# Selalu titik desimal, walaupun Windows memakai koma
	$Value.ToString('0.###', [Globalization.CultureInfo]::InvariantCulture)
}

if ($Fade -le 0 -or $Hold -le 2 * $Fade) { throw 'Crossfade harus lebih dari 0 dan kurang dari setengah durasi frame.' }
if (-not (Get-Command $Ffmpeg -ErrorAction SilentlyContinue)) { throw 'FFmpeg tidak ditemukan; pasang dulu atau isi -Ffmpeg.' }

$root = Split-Path -Parent $PSScriptRoot
$frameDir = Join-Path $root "frames\$Shot"
$frames = @()
if (Test-Path $frameDir) { $frames = @(Get-ChildItem -Path $frameDir -Filter '*.png' -File | Sort-Object Name) }
if ($frames.Count -eq 0) { throw "Tidak ada PNG di $frameDir" }

$holdText = Format-Number $Hold
$fadeText = Format-Number $Fade
$inputs = @()
$filter = ''
for ($i = 0; $i -lt $frames.Count; $i++) {
	$inputs += @('-loop', '1', '-framerate', "$Fps", '-t', $holdText, '-i', $frames[$i].FullName)
	$filter += "[${i}:v]scale=1920:1080:force_original_aspect_ratio=decrease:flags=lanczos,pad=1920:1080:(ow-iw)/2:(oh-ih)/2:color=0x2B2118,setsar=1,fps=$Fps,format=yuv420p,settb=AVTB[v$i];"
}
$last = 'v0'
for ($i = 1; $i -lt $frames.Count; $i++) {
	$offset = Format-Number ($i * ($Hold - $Fade))
	$filter += "[$last][v$i]xfade=transition=fade:duration=${fadeText}:offset=$offset[x$i];"
	$last = "x$i"
}
$filter += "[$last]format=yuv420p[out]"

$outDir = Join-Path $root 'out'
New-Item -ItemType Directory -Force $outDir | Out-Null
$output = Join-Path $outDir "timelapse_${Shot}_${Fps}fps.mp4"
$arguments = @('-hide_banner', '-loglevel', 'error', '-y') + $inputs + @(
	'-filter_complex', $filter, '-map', '[out]',
	'-r', "$Fps", '-c:v', 'libx264', '-preset', 'medium', '-crf', '18', '-movflags', '+faststart', $output
)
& $Ffmpeg @arguments
if ($LASTEXITCODE -ne 0) { throw "FFmpeg gagal (kode $LASTEXITCODE)." }
Write-Output "Selesai: $($frames.Count) frame -> $output"
