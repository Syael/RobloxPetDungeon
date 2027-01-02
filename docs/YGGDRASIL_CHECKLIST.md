# Checklist Yggdrasil

Pohon: `Workspace.Hub.Props.PROP_Yggdrasil`. Collision, penanda, dan efek: `MapBlockout.Props.PROP_YggdrasilBase`, dari tabel `YGGDRASIL` di `BuildLayout.luau`.
Yang bertanda [x] sudah diuji di Roblox Studio. Ulangi daftar ini jika mesh atau tabelnya berubah.

## Pemasangan

- [x] `PrimaryPart` = `RootAnchor`, 4 socket, dan `HitFrame` tersambung
- [x] Mesh `CanCollide` dan `CanQuery` = true (`PreciseConvexDecomposition`), `CanTouch` = false
- [x] `BuildLayout.luau` berjalan tanpa error, `Blockout` hilang, NPC dan bangunan tidak bergeser

## Warna

- [x] Daun tampak hijau, bukan oranye atau toska; pohon lain bernuansa musim gugur
- [x] Rumput hijau, garis cahaya, dan papan "Yggdrasil" terlihat dari titik spawn
- [x] Uji tint autumn seluruh hub (tabel di bawah); sakelarnya sudah dikembalikan
- [ ] Warna tetap hijau saat cuaca Sunburst, Rain, dan Spore Night

### Uji KeepEvergreen dengan tint autumn (2 Januari 2027)

Warna rata-rata satu bidang tajuk pada tangkapan layar Studio dari titik yang sama. Atribut `KeepEvergreen` tetap ada di ketiganya; yang diubah hanya sakelar di tabel `SEASON`.

| Keadaan | `RespectExclusion` | `AutumnPass` | RGB tajuk | Hue |
|---|---|---|---|---|
| Normal | true | 0 | 78, 144, 81 | 123 (hijau) |
| Tint autumn, Yggdrasil dikecualikan | true | 1 | 78, 127, 61 | 105 (hijau, sedikit hangat) |
| Tint autumn, pengecualian diabaikan | false | 1 | 72, 65, 16 | 53 (zaitun kusam) |

- Tint mengalikan tekstur, jadi daun hijau menjadi zaitun gelap, bukan oranye. Kulit kayu dan pot batu ikut merah, karena mesh-nya hanya punya satu tekstur.
- Pergeseran hue dari 123 ke 105 berasal dari `VFX_ColorCorrection`, yang mengenai seluruh layar dan tidak bisa mengecualikan satu objek.
- Kesimpulan: pertahankan `RespectExclusion = true` dan `AutumnPass = 0`. Yggdrasil autumn butuh tekstur baru, bukan tint.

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
