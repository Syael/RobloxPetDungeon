# Checklist Yggdrasil

Pohon: `Workspace.Hub.PROP_Yggdrasil`. Collision, penanda, dan efek: `MapBlockout.YggdrasilSlot`, dari tabel `YGGDRASIL` di `BuildLayout.luau`.
Yang bertanda [x] sudah diuji di Roblox Studio. Ulangi daftar ini jika mesh atau tabelnya berubah.

## Pemasangan

- [x] `PrimaryPart` = `RootAnchor`, 4 socket, dan `HitFrame` tersambung
- [x] Mesh `CanCollide` dan `CanQuery` = true (`PreciseConvexDecomposition`), `CanTouch` = false
- [x] `BuildLayout.luau` berjalan tanpa error, `Blockout` hilang, NPC dan bangunan tidak bergeser

## Warna

- [x] Daun tampak hijau, bukan oranye atau toska; pohon lain bernuansa musim gugur
- [x] Rumput hijau, garis cahaya, dan papan "Yggdrasil" terlihat dari titik spawn
- [ ] Warna tetap hijau saat cuaca Sunburst, Rain, dan Spore Night

## Jalan

- [x] Pot menahan dari 8 arah, termasuk dengan lompatan otomatis ponsel
- [x] Bisa mengelilingi pot; jalan ke kebun, Egg Shop, jembatan, dan gerbang tidak terhalang
- [x] Spawn aman dan prompt "Talk" Lumi muncul

## Kamera

- [x] Zoom bawaan di 8 titik sekitar pot: karakter tetap terlihat
- [x] Zoom jauh dari depan: karakter tidak tertutup tajuk
- [x] Zoom jauh dari seberang batang: kamera tidak masuk ke dalam akar
- [ ] Teleport "Town Plaza" lewat peta tidak memutar kamera

## Ponsel

- [x] Tegak dan mendatar: Lumi, HUD, dan saldo terbaca di depan pohon
- [ ] FPS dan panas di ponsel sungguhan
