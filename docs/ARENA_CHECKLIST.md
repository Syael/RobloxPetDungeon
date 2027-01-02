# Checklist arena (koloseum semi-terbuka)

Yang bertanda [x] sudah diuji di Roblox Studio. Ulangi jika tabel `HALL` atau salah satu modul `ARENA_*` berubah.

## Modul

- [x] Setiap modul punya `RootAnchor`, 4 socket, dan `HitFrame`
- [x] Sambungan dinding, atap lengkung, dan gerbang tanpa celah yang terlihat
- [ ] Ganti satu modul dengan mesh dari `ServerStorage.MapAssets`: posisi dan collision tetap pas
- [x] Tinggi dinding 3 baris: patung tetap dominan di dalam, Yggdrasil tetap tertinggi dari hub
- [x] Tanpa tiang dan jendela; atap memakai batu yang sama dengan dinding
- [x] Patung tepat di pusat lantai arena (0, -230)

- [x] Patung tetap bernuansa emas dan wajah Kael terbaca di bawah matahari (`ClockTime` 14,5)

## Kamera dan jalan (mode ponsel dan desktop)

- [x] Di depan Kael dan di samping patung, 8 arah, zoom 12,5 dan 60: karakter tidak tertutup
- [x] Zoom terjauh (128) dari atas: kamera boleh keluar lewat bukaan; karakter tertutup di 1 dari 16 arah
- [x] Masuk dan keluar lewat jembatan, dan mengelilingi patung; tembok dan patung menahan pemain
- [x] Melompat terus ke tembok, anglo, dan sisi gerbang: pemain tidak bisa keluar
- [x] Titik teleport Arena berada di lantai, bukan di atap
- [ ] Putar dan zoom kamera dengan mouse di desktop
- [x] Teleport "Arena" lewat peta

## Prompt dan tampilan

- [x] Prompt "Open Arena" Kael muncul dari depan, kiri, dan kanan
- [x] Ponsel tegak dan mendatar: patung, Kael, dan pintu keluar terbaca
- [x] Dari gerbang hub, Yggdrasil tetap dominan
- [ ] Cahaya di arena saat Sunburst, Rain, dan Spore Night

## Output dan performa

- [x] Tidak ada error atau warning saat Play
- [x] 60 FPS di PC ini
- [ ] FPS dan panas di ponsel sungguhan
