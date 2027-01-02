# Timelapse pembangunan hub

Bahan untuk video singkat perkembangan map Pet Dungeon Farm: Repeat. Claude **tidak merekam video Studio**: frame diambil **manual** sebagai PNG di Roblox Studio, lalu dirakit dengan FFmpeg.

| Berkas | Isi |
|---|---|
| `manifest.json` | Daftar milestone, urutan, sumber, dan status frame |
| `NARRATION.md` | Draf narasi dan aturan isi |
| `scripts/set_camera.luau` | Posisi kamera tetap, untuk Command Bar Studio |
| `scripts/build_timelapse.ps1`, `.sh` | Merakit PNG menjadi `.mp4` |
| `CINEMATIC.md` | Video sinematik Before -> After: shot list, rekaman, FFmpeg, dan caption |
| `frames/`, `out/` | PNG dan hasil video; tidak masuk git, jadi simpan cadangan frame sendiri |

## Aturan pengambilan frame

**Kamera**

- Mode Edit, bukan Play. Jalankan `set_camera.luau` tepat sebelum tiap pengambilan, lalu jangan sentuh viewport.
- Posisi dan FOV (70, kecuali `opening` 60) hanya ada di `set_camera.luau`. Jangan diubah di tengah seri; jika harus, ambil ulang seluruh shot itu.
- Ukuran viewport sama untuk semua frame, sebaiknya 1920 x 1080. Rasio lain diberi bingkai warna gelap, tidak dipotong.
- Sembunyikan seleksi, grid, dan gizmo. Jangan sampai Explorer, Output, atau nama akun ikut terfoto.

**Pencahayaan**

- Samakan di semua frame, termasuk milestone lama: `ClockTime` 14.5, Atmosphere `Density` 0.24, `Haze` 0.6, dan `Glare` 0.1, ColorCorrection `Contrast` 0.08 dan `Saturation` 0.03, tanpa DepthOfField.
- Kualitas render Studio tetap di satu tingkat, bukan Automatic.
- Tunggu sekitar 5 detik sampai tekstur termuat penuh.

**Penamaan**

`frames/<shot>/<urutan>_<milestone>_<shot>.png`, misalnya `frames/aerial/050_landmark_scale_aerial.png`

- Urutan 3 digit, kelipatan 10, supaya frame tambahan bisa disisipkan (055).
- Huruf kecil, tanpa spasi. Skrip mengurutkan menurut nama, jadi milestone yang belum ada boleh dilewati.
- Tangkapan ponsel (100) boleh ditaruh di shot mana pun sebagai penutup.

## Mengambil milestone lama

1. Buat salinan place (**File > Save to File As**). Jangan lakukan di place utama, karena `BuildLayout.luau` mengganti seluruh `MapBlockout`.
2. Untuk milestone yang punya `commit`, ambil versi lamanya: `git show <commit>:BuildLayout.luau > lama.luau`, lalu jalankan isinya di Command Bar salinan itu.
3. Sembunyikan Model di `Workspace.Hub` yang saat itu belum ada. Model itu tidak ikut berubah oleh skrip.
   - Sejak 2 Januari 2027 nama dan folder Explorer berubah. `BuildLayout.luau` lama mencari nama lama, jadi di salinan place itu kembalikan dulu isi `Workspace.Hub` dan `ServerStorage.MapAssets` menurut tabel di `docs/NAMING_SHEET.md` bagian 8.
4. Milestone tanpa `commit` tidak punya versi sendiri di git. Cara membuatnya ada di `recreate` pada manifest.

## Merakit video

Butuh [FFmpeg](https://ffmpeg.org/download.html) 4.3 atau lebih baru. Di Windows: `winget install Gyan.FFmpeg`, lalu buka terminal baru.

```powershell
powershell -ExecutionPolicy Bypass -File docs/timelapse_place/scripts/build_timelapse.ps1 -Shot aerial -Fps 30
```

```bash
bash docs/timelapse_place/scripts/build_timelapse.sh aerial 60
```

| Pilihan | PowerShell | Bash | Bawaan |
|---|---|---|---|
| Shot | `-Shot` | argumen 1 | `aerial` |
| FPS (30 atau 60) | `-Fps` | argumen 2 | 30 |
| Lama tiap frame, detik | `-Hold` | argumen 3 | 4 |
| Lama crossfade, detik | `-Fade` | argumen 4 | 0.5 |
| Lokasi FFmpeg | `-Ffmpeg` | variabel `FFMPEG` | `ffmpeg` di PATH |

Hasilnya `out/timelapse_<shot>_<fps>fps.mp4`, 1920 x 1080, H.264, tanpa suara. Gambarnya diam, jadi 60 FPS hanya membuat crossfade lebih halus; 30 FPS sudah cukup.
