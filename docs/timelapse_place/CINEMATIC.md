# Video sinematik Before -> After

Bahan untuk video 15 sampai 30 detik yang membandingkan map awal dengan map sekarang. Claude tidak merekam atau merender videonya: klip direkam **manual** di Roblox Studio, lalu dirakit dengan FFmpeg di PC sendiri.

| Berkas | Isi |
|---|---|
| `scripts/cinematic_camera.luau` | Kamera sinematik untuk tujuh shot |
| `scripts/set_camera.luau` | Kamera diam, untuk frame Before dan After |
| `scripts/build_cinematic.ps1`, `.sh` | Merakit klip menjadi 16:9 dan 9:16 |
| `frames/cinematic/` | Klip dan gambar masukan (tidak masuk git) |
| `exports/` | Hasil video (tidak masuk git) |

## Shot list (versi 30 detik)

| Waktu | Berkas | Gerak kamera | Yang terlihat |
|---|---|---|---|
| 0:00 - 0:01,75 | `opening_before` | Diam | Pulau dari balok polos |
| 0:01,75 - 0:05 | `opening_after` | Wipe ke kiri selama 1,5 detik, lalu diam | Lembah, gunung, sungai dan muara, gradien autumn ke hijau |
| 0:05 - 0:07,5 | `yggdrasil` | Panning ke kanan sambil naik | Yggdrasil (89 stud) dengan Lumi di kakinya |
| 0:07,5 - 0:10 | `eggshop` | Panning ke kanan | Sarang telur berputar di tempat, Pipo di depan pintu |
| 0:10 - 0:12,5 | `garden` | Maju pelan | Taman batu tanpa pagar, segaris dengan sungai |
| 0:12,5 - 0:15 | `seedstore` | Maju di antara pagar terbuka | Seed Store di lokasi baru dengan Marrow |
| 0:15 - 0:23 | `arena` | Menyusuri jembatan, masuk gerbang | Koloseum tanpa tiang dan jendela, Kael di depan patung (21 stud) |
| 0:23 - 0:30 | `horizon` | Mundur dan naik; fade out di detik terakhir | Arena, hub, lalu cakrawala gunung |

Versi 15 detik memakai shot yang sama dengan kecepatan dua kali. Teks layar opsional, ditambahkan di aplikasi edit: "Before" dan "After" di pembuka, lalu "Work in progress" di penutup.

## 1. Mengambil frame Before dan After

Kedua gambar harus diambil dari kamera dan ukuran viewport yang sama persis, kalau tidak transisinya akan melompat.

1. **After:** di place utama, mode Edit, isi `SHOT = "opening"` di `set_camera.luau`, jalankan di Command Bar, lalu ambil tangkapan layar viewport. Simpan sebagai `frames/cinematic/opening_after.png`.
2. **Before:** di **salinan** place, buat ulang milestone `blockout` menurut bagian "Mengambil milestone lama" di `README.md`. Jalankan `set_camera.luau` yang sama, lalu simpan sebagai `opening_before.png`.
3. Samakan pencahayaan keduanya menurut `README.md`.

## 2. Merekam shot bergerak

1. Tekan **Play**, pastikan tampilan di sisi Client, lalu tempel seluruh isi `cinematic_camera.luau` di Command Bar dan tekan Enter.
2. Klik viewport sekali, lalu pakai tombolnya: **J** dan **L** memilih shot, **K** memutar atau menghentikan.
3. Rekam dengan OBS atau perekam lain, 60 FPS, minimal 1080p. Untuk versi 9:16 sebaiknya 1440p ke atas, karena hanya bagian tengah gambar yang dipakai. Rekam viewport saja, tanpa Explorer, Output, atau nama akun.
4. Kamera diam 1 detik di awal dan akhir tiap shot. Potong tepat saat kamera mulai bergerak; `-t` = lama shot ditambah 0,3 detik untuk transisi:

```bash
ffmpeg -ss 1.0 -i rekaman_eggshop.mkv -t 2.8 -an -c:v libx264 -crf 14 frames/cinematic/eggshop.mp4
```

Nama berkas harus sama dengan kolom "Berkas" di atas, dengan ekstensi `mp4`, `mkv`, `mov`, atau `png`. Gambar PNG juga boleh untuk shot bergerak; FFmpeg memberinya zoom pelan. Jadi video bisa dibuat seluruhnya dari tangkapan layar.

Skrip kamera hanya berjalan saat Play di Studio. Ia tidak memindahkan atau menyimpan apa pun, dan mengembalikan UI, prompt, kamera, dan karakter setelah tiap shot. Menjalankannya sekali lagi akan mencabutnya. **Jangan simpan di `src/` atau di dalam place**, karena akan ikut terkirim ke pemain.

## 3. Merakit video

Pasang FFmpeg dulu: `winget install Gyan.FFmpeg`, lalu buka terminal baru.

```powershell
# 16:9, 1920 x 1080, 60 FPS
powershell -ExecutionPolicy Bypass -File docs/timelapse_place/scripts/build_cinematic.ps1 -Format wide -Seconds 30
# 9:16, 1080 x 1920, 60 FPS, versi 15 detik dengan musik
powershell -ExecutionPolicy Bypass -File docs/timelapse_place/scripts/build_cinematic.ps1 -Format vertical -Seconds 15 -Music musik.mp3
```

```bash
bash docs/timelapse_place/scripts/build_cinematic.sh wide 30
bash docs/timelapse_place/scripts/build_cinematic.sh vertical 15 musik.mp3
```

Hasilnya `exports/cinematic_1080p60.mp4` dan `exports/cinematic_vertical_1080x1920_60.mp4`. Tambahkan `-Check` (PowerShell) atau `CHECK=1` di depan perintah (Bash) untuk menguji semua klip tanpa menulis video.

Hanya membandingkan dua gambar, 5 detik, tanpa skrip (jalankan dari `docs/timelapse_place`, setelah `mkdir exports`):

```bash
ffmpeg -loop 1 -framerate 60 -t 3.25 -i frames/cinematic/opening_before.png -loop 1 -framerate 60 -t 3.25 -i frames/cinematic/opening_after.png -filter_complex "[0:v]scale=1920:1080:force_original_aspect_ratio=increase,crop=1920:1080,setsar=1,format=yuv420p[a];[1:v]scale=1920:1080:force_original_aspect_ratio=increase,crop=1920:1080,setsar=1,format=yuv420p[b];[a][b]xfade=transition=wipeleft:duration=1.5:offset=1.75[out]" -map "[out]" -c:v libx264 -crf 18 -movflags +faststart exports/before_after_1080p60.mp4
```

Untuk 9:16, ganti kedua `1920:1080` menjadi `1080:1920` di `scale` dan `crop`.

## 4. Caption

**YouTube (iPasya)**

> **From Plain Blocks to a Living Island | Pet Dungeon Farm: Repeat Devlog**
> Pulau ini dulu cuma balok polos. Sekarang ada Yggdrasil setinggi 89 stud, taman batu, sungai yang mengalir dari lembah, dan koloseum terbuka. Bagian mana yang paling kamu suka?
> Masih dalam pengembangan, tampilan dapat berubah.
> #Roblox #RobloxDev #Devlog

**TikTok**

> Before: balok polos. After: pulau musim gugur dengan pohon yang tak pernah gugur 🍂🌳 Tunggu sampai masuk arenanya! #roblox #robloxdev #gamedev #beforeafter

**Instagram Reels**

> Satu pulau, dua wajah. 🍁➡️🌿
> Dari balok kosong menjadi rumah bagi Pipo, Marrow, Lumi, dan Kael. Geser ke mana dulu: taman, Egg Shop, atau arena?
> Pet Dungeon Farm: Repeat, masih dalam pengembangan.
> #robloxdev #indiegamedev #cozygames

Aturan isi di `NARRATION.md` tetap berlaku: jangan menyebut pasar antar-pemain, trade, cara data disimpan, ID, peluang undian, harga Robux, atau tanggal rilis. Musik harus berlisensi.

## 5. Checklist

**Sebelum merekam**

- [ ] FFmpeg terpasang (`ffmpeg -version`)
- [ ] Place utama sudah disimpan; versi lama hanya dibuat di salinan place
- [ ] `cinematic_camera.luau` tidak ada di `src/` atau di dalam place

**Masukan di `frames/cinematic/`**

- [ ] `opening_before` (dari salinan place)
- [ ] `opening_after` (kamera, ukuran viewport, dan pencahayaan sama dengan `opening_before`)
- [ ] `yggdrasil`
- [ ] `eggshop`
- [ ] `garden`
- [ ] `seedstore`
- [ ] `arena`
- [ ] `horizon`

**Hasil**

- [ ] Uji `-Check` lolos untuk `wide` dan `vertical`
- [ ] Objek utama tidak terpotong di versi 9:16
- [ ] Tidak ada UI, nama akun, atau jendela Studio yang ikut terekam
- [ ] Musik berlisensi, dan caption sesuai aturan di `NARRATION.md`
