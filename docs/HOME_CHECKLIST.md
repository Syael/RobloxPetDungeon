# Upgrade rumah pemain

Status: kerangka. `HomeCatalog.Enabled = false`, semua Game Pass ID 0, dan prefab tier 2-4 masih blockout.
`HomeCatalog.Enabled` terpisah dari `MarketCatalog.Enabled` (pasar Coins); mengaktifkan yang satu tidak membuka yang lain.

## Tier

Hanya kosmetik. Harga masih nilai sementara.

| Tier | Nama | Prefab | Tinggi | Coins | Robux (acuan) | Yang didapat |
|---|---|---|---|---|---|---|
| 1 | Seedkeeper's House | `PLT_SeedkeepersHouse` | 22,3 | Gratis | - | Rumah awal |
| 2 | Harvest Cottage | `PLT_HarvestCottage` | 23,5 | 12.000 | 99 | Lentera teras |
| 3 | Grove Manor | `PLT_GroveManor` | 28 | 36.000 | 249 | Lentera, kotak bunga, 1 bangku |
| 4 | Golden Bough Lodge | `PLT_GoldenBoughLodge` | 33,2 | 90.000 | 449 | Menara lentera, kotak bunga, 2 bangku |

- Coins: tier harus dibeli berurutan. Robux: Game Pass, boleh langsung ke tier mana pun, dan membuka semua tier di bawahnya.
- Tier yang sudah dimiliki bisa dipakai bergantian (`Profile.HomeStyle`; 0 = selalu tertinggi).

## Aturan server

- Client hanya mengirim nomor tier atau nama pass. Harga, kepemilikan, urutan, dan jarak diperiksa server.
- Ketukan ganda: tombol terkunci selama permintaan berjalan, remote berjeda 1 detik, dan tier yang sudah dimiliki ditolak tanpa memotong Coins.
- Coins dan `HomeTier` berubah dalam satu langkah (`ProfileStore.BuyHomeTier`) dan tersimpan dalam satu tulisan, jadi tidak ada keadaan "Coins hilang, rumah tidak ada". Jika simpan gagal, autosave mengulang. Jangan menambah pengembalian Coins manual.
- Kepemilikan pass disimpan Roblox, tidak di profil, jadi tidak ada receipt yang perlu diproses.
- Rumah baru ditukar setelah tidak ada pemain di dalam atau di tangganya.
- Prefab yang hilang atau tidak lolos `HomeModels.GetProblem` tidak bisa dibeli (`HomeUnavailable`). Prefab beratribut `Placeholder` hanya berlaku di Studio.

## Mengganti blockout dengan mesh

1. Ikuti kerangka di awal `BuildHomes.luau`: pivot di tengah alas, depan -Z, pintu di X = 2,5, paling besar 40 x 30 x 36 stud, skala 1.
2. Taruh di `ServerStorage.MapAssets.Homes` dengan nama yang sama, tanpa atribut `Placeholder`, `ModelStreamingMode` Atomic.
3. Jangan pakai hijau segar di atap; warna itu milik Yggdrasil.

## Menguji di Studio

Beri atribut `HomePreview` = true pada Workspace untuk membuka alur aktif tanpa mengubah `Enabled`. Atribut ini diabaikan di game asli. Hapus setelah selesai.

**Flag mati**

- [x] Rumah tier 1 tetap berdiri, tanpa prompt dan panel
- [x] `BuyHomeTier` dan `SetHomeStyle` ditolak (`HomeClosed`); Coins tetap
- [ ] `PromptPurchase` untuk pass rumah ditolak dengan `HomeClosed` (sekarang berhenti lebih dulu di `ProductUnavailable`, karena ID 0)

**Flag aktif, Coins**

- [x] Ditolak: terlalu jauh, Coins kurang, lompat tier, argumen tidak valid, tier belum dimiliki
- [x] Lima permintaan serentak hanya memotong Coins sekali; pembelian ulang ditolak
- [x] Beli tier 2, 3, 4; pilih tier 1 lagi; pivot rumah tidak berubah
- [x] Pemain di tangga: penukaran menunggu sampai ia menjauh
- [x] Lepas dan muat ulang profil (penyimpanan memori): tier dan Coins utuh
- [x] Play -> Stop -> Play dengan `UseDataStoreInStudio` aktif: migrasi versi 10 ke 11, tier, pilihan, dan Coins utuh, juga setelah flag dimatikan lagi
- [ ] DataStore gagal menyimpan, lalu autosave berhasil

**Flag aktif, Robux** (setelah Game Pass dibuat dan ID-nya diisi)

- [x] ID 0: tombol "Coming soon"
- [ ] Beli, batal, dan beli dua kali; rumah muncul tanpa masuk ulang
- [ ] Pass tier 3 tanpa tier 2; lalu tier 4 dengan Coins
- [ ] Masuk ulang: kepemilikan pass terbaca

**Map dan tampilan**

- [x] `HomeModels.GetProblem` lolos untuk keempat rumah
- [x] Titik teleport Home tetap mengenai jalan saat rumah tier 2 berdiri
- [x] Jalan masuk dan keluar tier 4 di desktop
- [x] Panel di desktop dan simulator Galaxy A06, tegak dan mendatar
- [ ] Teleport Home dari peta dan prompt keenam NPC, untuk tiap tier
- [ ] Jalan masuk, duduk di bangku, dan kamera di dalam rumah untuk tiap tier, dalam mode ponsel
- [ ] Streaming: rumah muncul utuh saat didekati dari arena
- [ ] FPS dan memori di ponsel sungguhan, dengan mesh jadi
- [x] Output bersih

## Sebelum `Enabled = true`

- [ ] Mesh jadi untuk tier 2-4 dan semua kotak di atas tercentang
- [ ] Harga Coins ditinjau lagi; Game Pass dibuat dengan harga acuan
