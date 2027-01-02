# Spesifikasi Pasar Coins (terkunci)

Status: kerangka. `MarketCatalog.Enabled = false`, belum ada remote, `MarketService`, titipan, atau panel.
Angka: `src/shared/Configs/MarketCatalog.luau`. Aturan server dan bentuk data: `src/server/Modules/MarketRules.luau`.

## Keputusan tetap

- Pasar hanya memakai Coins. Mythic dibuka lebih dulu; Ancient dan Demi-God 28 hari kemudian.
- Tidak ada penjualan pet antar-pemain dengan Robux, dan batas tidak dilonggarkan untuk transaksi di luar game.
- Robux hanya untuk kosmetik pasti (bukan acak) tanpa stat, lewat produk resmi: aura per musim, bingkai nama, dan efek mekar ritual.
- Akses tertutup selama PolicyService belum menjawab (`PolicyGuard.GetTradeError`).

## Harga pasti

Satu harga per jenis pet, sama untuk semua pemain. Penjual tidak memasukkan harga.

| Tier | Harga dasar | Harga tertinggi (Crystal Colossal) | Hard cap | Dijual? |
|---|---|---|---|---|
| Common | 20 | - | - | Tidak, hanya referensi |
| Uncommon | 80 | - | - | Tidak, hanya referensi |
| Rare | 250 | - | - | Tidak, hanya referensi |
| Mythic | 1.200 | 2.700 | 33.330 | Ya, hari pertama |
| Ancient | 8.000 | 18.000 | 100.000 | Ya, hari ke-28 |
| Demi-God | 140.000 | 315.000 | 333.330 | Ya, hari ke-28 |

- Harga = bulatkan naik ke 10 (dasar x mutasi x ukuran), paling tinggi sebesar hard cap.
- Mutasi: Dewlit 1,10; Sunburst dan Spore 1,15; Golden 1,30; Crystal 1,50. Ukuran: Giant 1,15; Colossal 1,50. Lainnya 1.
- Hard cap = batas hasil jual mingguan / 0,9. Dengan angka sekarang tidak ada harga yang menyentuhnya; fungsinya hanya pengaman jika harga diubah.
- Mythic tidak boleh di atas 1.320, dan Ancient harus = 6 x Mythic / 0,9. Ubah keduanya bersama-sama.
- Harga listing yang sudah terpasang tidak ikut berubah. Client mengirim harga yang tampil, dan server menolak dengan `PriceChanged` jika berbeda.
- Pantau per jenis pet: jika selalu habis atau selalu menumpuk, ubah harga di config, paling sering sekali per minggu.

## Batas

| | Mythic | Ancient | Demi-God |
|---|---|---|---|
| Hasil jual bersih per minggu | 30.000 | 90.000 | 300.000 |
| Jual / beli per minggu | 10 / 5 | 3 / 3 | 1 / 1 |
| Pencairan hasil jual | Langsung | Langsung | Langsung; 72 jam jika bertanda anomali |

Batas dihitung saat listing dipasang dan mencakup listing yang masih aktif.

## Anti-sniping dan anonimitas

- Pembeli mengirim kelompok pet (spesies, mutasi, ukuran) dan harga tertinggi, tidak pernah Id listing. Server memilih yang termurah; harga yang sama dipilih acak.
- Pembeli tidak boleh ditagih lebih dari harga yang tampil.
- Listing terlihat setelah jeda acak: 1-5 menit, atau 10-60 menit untuk Demi-God, Golden, Crystal, dan Colossal. Penjual juga tidak diberi tahu waktu pastinya.
- Client hanya menerima `GetPublicView`. Jangan kirim UserId, nama penjual, Id listing, atau Id pet.
- Panel pasar tidak boleh punya kolom teks, pesan, kontak, atau tautan.

## Undian berkala Demi-God

Berlaku untuk semua Demi-God. Mythic dan Ancient tetap dibeli langsung. Belum ada di config; tambahkan bersama MarketService.

- Pembeli memasang satu pesanan untuk satu kelompok pet yang pasti (spesies, mutasi, ukuran). Coins-nya ditahan, bisa dibatalkan kapan saja sebelum undian, dan kembali penuh jika tidak menang. Jangan menawarkan "varian acak": itu bisa menjadi paid random item.
- Undian pukul 00:00, 06:00, 12:00, dan 18:00 UTC. Listing ikut setelah 24 jam di pool jika ada minimal 5 pesanan dari akun berbeda, atau setelah 72 jam berapa pun pesanannya.
- Semua pesanan punya peluang sama. Waktu datang, Robux, dan jumlah percobaan tidak berpengaruh.
- Listing Demi-God berlaku 96 jam (bukan `ListingDurationSec` 48 jam), supaya sempat melewati batas 72 jam. Pesanan berlaku 7 hari.
- Satu akun hanya boleh punya satu pesanan aktif dan satu listing Demi-God aktif.
- Layar hanya menampilkan jadwal undian berikutnya. Jangan tampilkan jumlah listing, jumlah pesanan, atau waktu listing masuk.
- Kuota tetap 1 jual dan 1 beli per minggu. Batas 300.000 Coins hanya pengaman dan tidak perlu tercapai.
- Sebelum dibuka, baca ulang aturan paid random items untuk undian jatah seperti ini.

## Alur `listing_<id>`

| Langkah | Isi | Jika server mati setelahnya |
|---|---|---|
| 1. Titip | Pet pindah ke titipan profil penjual, simpan | Key belum ada: tulis `Cancelled`, pet kembali |
| 2. Pasang | `UpdateAsync` menulis `Listed` | Tetap tayang |
| 3. Tahan | Coins pembeli ditahan di profil, simpan | Key bukan milik pembeli: Coins kembali |
| 4. Jual | `UpdateAsync` dengan `MarketRules.Sell` | Hasil dibaca ulang saat login |
| 5. Kirim | Pembeli: hapus tahanan dan terima pet (`GetDeliveredPet`) | Dilanjutkan saat login |
| 6. Cairkan | Penjual: ikuti "Pencairan atomik" di bawah | Dilanjutkan saat login |

- `State` hanya berubah sekali dari `Listed`. Jika DataStore gagal menjawab, hasilnya belum diketahui: jangan refund dulu.
- Menghapus titipan atau tahanan dan memberi hasilnya harus dalam satu perubahan profil tanpa yield.
- Titipan, tahanan, dan pemakaian mingguan disimpan di profil. Naikkan `SCHEMA_VERSION` ke 12 saat menambahkannya (versi 11 dipakai upgrade rumah).
- Hasil jual tidak dihitung dalam batas Coins harian, tetapi harus dicatat di batas mingguan pasar.

### Pool Demi-God

`market_pool_<kelompok>` berisi `Listings`, `Orders`, `Matches` (listing -> pesanan), dan `Closed` (pesanan dan listing yang sudah selesai atau batal).

- Untuk Demi-God, key ini penentu pemenangnya; `listing_<id>` mencatat hasilnya. Satu `UpdateAsync` memasangkan listing dengan pesanan dan menghapus keduanya dari daftar, jadi satu pesanan tidak bisa menang dua kali.
- Pesanan baru masuk pool setelah tahanan Coins di profil tersimpan ("Ok").
- Membatalkan pesanan atau listing selalu lewat pool dulu. Jika sudah ada di `Matches`, pembatalan ditolak.
- Server mana pun boleh menjalankan undian yang jatuh tempo dan mengulang penulisan `Matches` ke `listing_<id>`. Hasilnya sama walau diulang.
- `PayoutAt` dihitung dari waktu undian, bukan dari waktu `listing_<id>` berhasil ditulis.
- MemoryStore hanya boleh dipakai sebagai indeks tampilan. Isinya bisa hilang, jadi jangan dijadikan penentu.

### Pencairan atomik

Field baru `listing_<id>.PayoutState`, diisi "Pending" saat terjual dan hanya berubah sekali:

| Dari | Ke | Syarat | Akibat |
|---|---|---|---|
| Pending | Released | Waktu sudah lewat `PayoutAt` dan tidak `IsFrozen` | Penjual boleh menerima Coins |
| Pending | Withheld | Keputusan pemeriksa | Coins tidak dibayar; titipan ditutup |

1. `UpdateAsync` pada `listing_<id>`: ubah Pending menjadi Released. Jika sudah Released, anggap berhasil.
2. Dalam satu perubahan profil tanpa yield: hapus titipan `<id>`, lalu tambah Coins. Titipan yang sudah tidak ada berarti sudah dibayar.
3. Simpan profil. Jika server mati sebelum tersimpan, titipan masih ada dan langkah 1 diulang saat login.

- Antrean klaim adalah daftar titipan di profil penjual, bukan key terpisah. Key antrean terpisah menambah satu tempat lagi yang bisa tidak sinkron.
- `IsFrozen` hanya boleh diubah selama Pending. Setelah Released, pembekuan ditolak dan dicatat sebagai terlambat.
- Status "Error" berarti belum diketahui: jangan bayar, refund, atau hapus apa pun. Ulangi dengan jeda 2, 4, 8, sampai 60 detik; sisanya saat login berikutnya.
- Jawaban yang hilang setelah tulisan masuk harus dianggap berhasil: `listing_<id>` berstatus Sold dengan pesanan yang sama adalah kemenangan, bukan "sudah terjual".
- Baca status lewat `UpdateAsync`, bukan `GetAsync`, karena `GetAsync` bisa mengembalikan data dari cache.
- Bekuan tidak pernah cair sendiri. Beri peringatan ke pemeriksa jika lebih dari 7 hari.
- Titipan yang ditahan tidak dihapus oleh reset mingguan, migrasi, atau batas jumlah.
- Nama key paling panjang 50 karakter. `market_owners_` ditambah GUID tepat 50, jadi jangan diperpanjang.

## Penahanan dan audit

- `Pet.MarketHoldUntil`: pet yang dibeli tidak bisa dijual di pasar selama 7 hari. Pet tetap bisa dipakai, di-fuse, atau dikonversi.
- `listing_<id>` adalah log audit permanen: UserId, pet, harga, waktu, `Flags`, dan `IsFrozen`.
- `RepeatPair`: pasangan akun yang sama, arah mana pun, 3 penjualan atau lebih dalam 30 hari (`market_pair_<a>_<b>`).
- `RareReturned`: pet langka kembali ke pemilik lama (`market_owners_<petId>`).
- `AuditUnavailable`: riwayat gagal dibaca. Diperlakukan seperti tanda lain.
- Tanda tidak membatalkan penjualan. Di Demi-God, tanda apa pun menunda pencairan 72 jam (`FlaggedPayoutDelaySec`); pemeriksa mengisi `IsFrozen = true` untuk menahannya lebih lama. Penjual hanya melihat "Payment under review", tanpa alasan.
- Coins yang sudah cair tidak bisa ditarik otomatis, jadi tanda harus dihitung sebelum `MarketRules.Sell`.
- Setiap tulisan DataStore menyertakan UserId penjual dan pembeli, supaya permintaan penghapusan data bisa dilayani.

## Penyerapan Coins dan telemetry

Pasar hanya memindahkan Coins dan membakar 10%. Yang benar-benar menyerap Coins: bibit Coins, Gacha, dan ramuan. Quest Toma, Fuse, dan kosmetik Robux tidak memakai Coins.

- Jangan menaikkan pajak untuk menyerap surplus: 6 Mythic = 0,9 x 1 Ancient ikut rusak.
- Sink cadangan: dekorasi kebun permanen dengan Coins, tanpa stat dan tidak bisa dijual, 5.000-60.000 Coins. Dibuat hanya jika telemetry menunjukkan surplus.
- Catat Coins masuk dan keluar dengan `AnalyticsService:LogEconomyEvent` sebelum pasar dibuka. Hasil jual dan pembelian pet adalah transfer, jadi beri jenis transaksi sendiri dan hitung hanya pajaknya sebagai sink.

| Parameter per minggu | Wajar | Tindakan jika di luar |
|---|---|---|
| Coins terpakai / Coins didapat (tanpa transfer pasar) | 0,85-1,05 | Di bawah 0,85 selama 2 minggu: buka dekorasi |
| Median saldo pemain berumur 30 hari ke atas | Di bawah 126.000 | Di atasnya: sama |
| Listing terjual sebelum kedaluwarsa, per kelompok | 50-90% | Di atas 90%: harga naik; di bawah 50%: turun |
| Pesanan per undian Demi-God | 5 ke atas | Di bawahnya: perpanjang waktu tunggu |
| Penjualan bertanda anomali | Di bawah 2% | Di atasnya: periksa sebelum mengubah harga |
| Pencairan Pending lewat waktu | 0 | Hentikan listing baru, periksa |

Angka batas ini perkiraan awal. Ubah satu parameter per minggu. Mythic tetap maksimal 1.320.

## Wajib lolos sebelum `Enabled = true`

- [ ] Server dimatikan setelah tiap langkah 1-6: jumlah pet dan Coins tetap benar
- [ ] Dua pembeli serentak: satu menang, satu menerima Coins kembali
- [ ] Jawaban DataStore hilang setelah tulisan masuk, di tiap langkah: tidak ada refund atau bayar ganda
- [ ] Server mati di antara Released dan penyimpanan profil: Coins masuk tepat sekali saat login
- [ ] Pencairan dipanggil dari dua server atau dua kali serentak: dibayar sekali
- [ ] `IsFrozen` diubah bersamaan dengan pencairan: salah satu menang, tidak pernah keduanya
- [ ] Bertanda: 72 jam kurang 1 detik ditolak, tepat 72 jam cair; Withheld tidak pernah cair
- [ ] Riwayat audit gagal dibaca: menjadi `AuditUnavailable` dan ditahan
- [ ] Pembatalan pesanan atau listing bersamaan dengan undian: pet dan Coins tetap utuh
- [ ] Dua server menjalankan undian yang sama: satu pemenang per listing, satu kemenangan per pesanan
- [ ] Titipan Pending melewati reset mingguan dan migrasi versi data
- [ ] Batas jumlah dan hasil jual tidak bisa dilewati dengan banyak listing aktif atau pergantian minggu
- [ ] Respons ke client diperiksa: tidak ada identitas penjual
- [ ] `RepeatPair`, `RareReturned`, dan `IsFrozen` diuji dengan DataStore asli
- [ ] Terms of Use Roblox dibaca ulang
