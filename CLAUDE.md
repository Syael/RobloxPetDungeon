# Aturan Proyek

Nama resmi game: **Pet Dungeon Farm: Repeat** (alias: **PDF Repeat**).

Proyek Roblox yang kodenya disinkronkan ke Studio lewat Rojo.

## Struktur folder

Kode dan aset dipisah:

- `src/`: hanya kode Luau, dikelola Rojo.
- `assets/`: model, mesh, tekstur, dan file sumber aset. Tidak dipetakan di `default.project.json`.

| Folder | Lokasi di Roblox | Isi |
|---|---|---|
| `src/server` | `ServerScriptService` | Logika server |
| `src/shared` | `ReplicatedStorage` | ModuleScript yang dipakai server dan client |
| `src/client` | `StarterPlayer.StarterPlayerScripts` | Logika client |

- Subfolder menurut peran: `src/server/Services` (Script), `src/server/Modules`, `src/shared/Configs` (Constants dan semua katalog), `src/shared/Modules`, `src/client/UI`, dan `src/client/World` (petak, gerbang, teleport, prop melayang).
- Jangan buat folder `src/shared/Remotes`: `RemotesBootstrap` membuat `ReplicatedStorage.Remotes` saat runtime, dan nama ganda membuat client menunggu di folder yang salah.
- Susunan Workspace dan awalan nama (`BLD_`, `PROP_`, `ENV_`, `ARENA_`, `PLT_`, `NPC_`, `VFX_`) ada di `docs/NAMING_SHEET.md` bagian 8. `MapBlockout` dibuat ulang oleh `BuildLayout.luau`; model yang hanya ada di Studio harus di `Workspace.Hub`, `Workspace.PlayerPlots`, atau `Workspace.NPCs`.
- Jangan taruh aset di `src/` atau skrip di `assets/`.
- Jangan petakan `assets/` ke Rojo kecuali diminta.
- Ubah kode di `src/`, bukan di Studio. Perubahan di Studio bisa tertimpa saat sinkronisasi.
- Jangan taruh rahasia atau logika khusus server di `src/shared`, karena isinya terkirim ke client.
- Jangan buat file `init.*` langsung di `src/server`, `src/shared`, atau `src/client`. Rojo akan mencoba mengubah service tujuannya menjadi skrip. `init.*` di subfolder boleh.

Akhiran file:

- `.server.luau`: Script
- `.client.luau`: LocalScript
- `.luau`: ModuleScript

## Standar aset

Berlaku untuk setiap Model aset.

### Orientasi dan skala

- Bagian depan aset menghadap **-Z**, searah `RootAnchor.CFrame.LookVector`.
- Skala aset **(1, 1, 1)**. Terapkan skala di aplikasi 3D sebelum ekspor.
- Jika arah atau skala salah, perbaiki asetnya. Jangan menambal dengan offset rotasi atau pengali skala di kode.

### RootAnchor

- Setiap Model punya BasePart bernama `RootAnchor`.
- `Model.PrimaryPart` harus menunjuk ke `RootAnchor`.
- Pindahkan Model dengan `Model:PivotTo()`, bukan dengan mengubah posisi part satu per satu.

### Socket

Setiap Model punya 4 socket berupa `Attachment`, dengan nama persis:

| Nama | Kegunaan |
|---|---|
| `AuraOrigin` | Titik asal efek aura |
| `HeadSocket` | Titik pasang item kepala |
| `BackSocket` | Titik pasang item punggung |
| `WeaponSocket` | Titik pasang senjata |

- Nama peka huruf besar/kecil. Jangan diganti, disingkat, atau diduplikasi.
- Arah depan socket juga -Z.
- Pasang item dan efek melalui socket, bukan dengan offset yang ditulis langsung di kode.

### HitFrame

- Setiap Model punya BasePart bernama `HitFrame` sebagai area deteksi hit.
- `CanCollide = false`
- `Massless = true`
- Sambungkan ke `RootAnchor` dengan `WeldConstraint`. `Massless` tidak berpengaruh jika `HitFrame` menjadi root assembly-nya sendiri.

## Art Direction

Berlaku untuk semua aset 3D, ikon UI, dan prompt generator.

- **Gaya utama:** terinspirasi Seal Online, yaitu chibi (super-deformed) anime 3D yang cerah, hangat, dan ramah layar ponsel. Ambil gayanya saja; jangan menyalin karakter, logo, atau aset aslinya.
- **Proporsi:** rasio kepala dan badan 1:1 sampai 1:1,5. Bentuk bulat dan gemuk, mata besar ekspresif, siluet jelas dari jauh.
- **Tekstur:** hand-painted stylized dengan diffuse bersih, bukan realistis atau PBR berat. Warna lembut dan cerah.
- **Kontras:** objek aktif (pet, musuh, tanaman) harus menonjol dari latar belakang.
- **Palet hub dan kebun:** gradien musim menuju Yggdrasil: musim gugur di pinggir (rumput emas, daun oranye-merah), olive-sage di sekitar bangunan, dan hijau segar di tengah. Ditambah kayu hangat, krem, dan langit pastel.
- **Palet dungeon:** batu abu-abu hangat dan biru-ungu lembut, dengan cahaya kristal hangat atau emas.
- **Performa:** low sampai mid poly, animasi idle sederhana, hitbox NPC tidak solid.
- **Gaya UI:** Cozy Warm / Soft Fantasy, teks bahasa Inggris.

### Daftar aset NPC

| NPC | Peran | Wujud | Status |
|---|---|---|---|
| Lumi (`NPC_Guide_Lumi`) | Daily Quests dan Login 7 Hari | Roh Tunas Bercahaya hijau zamrud, membawa lentera kecil dari kayu dan emas serta tas selempang berisi gulungan misi | Terpasang sebagai "Lumi [Game Guide]" dengan prompt "Talk"; membuka LumiPanel (Login 7 Hari dan quest harian) |
| Marrow (`NPC_Seeds_Marrow`) | Bibit, di kios kebun | Petani bertopi jerami dengan celemek hijau | Terpasang sebagai "Marrow [Seed Store]" dengan prompt "Buy Seeds", yang membuka pemilih bibit di panel Garden |
| Pipo (`NPC_Pets_Pipo`) | Pet, di teras Egg Shop | Bertopi badut merah muda dengan rompi biru | Terpasang sebagai "Pipo [Egg & Gacha Keeper]" dengan prompt "Gacha & Pets", yang menawarkan Gacha atau tab Pets. Tekstur wajah rusak (area mata pecah), perlu diekspor ulang dari Tripo AI |
| Vespera (`NPC_Alchemist_Vespera`) | Fuse, di tengah bagian dalam Alchemy Shop dekat jalan ke gerbang dungeon | Berjubah ungu tua dengan tudung | Terpasang sebagai "Vespera [Alchemy Shop]" dengan prompt "Mix Potion", yang membuka AlchemyPanel (ramuan dan pintasan ke tab Fuse) |
| Kael (`NPC_Gladiator_Kael`) | Arena, di panggung tengah Arena, depan patung | Gladiator bertunik perunggu dengan jubah merah tua, membawa helm | Terpasang sebagai "Kael [Arena Guide]" dengan prompt "Open Arena", yang menawarkan teleport ke Arena sementara; duel 1v1 ditunda ke pasca-rilis |
| Toma (`NPC_QuestMaster_Toma`) | Quest Master, di depan `AdventurerBoard` | Petualang muda berkacamata pelindung di rambut, dengan ransel, papan catatan, dan gulungan misi | Terpasang sebagai "Toma [Quest Master]" dengan prompt "View Quests"; membuka QuestPanel |

- Keenam NPC ada di `Workspace.NPCs` (tinggi 5,6 stud) dengan `RootAnchor`, 4 socket, dan `HitFrame`. Nama Model memakai pola `NPC_<Peran>_<Nama>`, dengan mesh di `<Nama>Mesh.Body`. Nama itu dipakai `npcActions` di `src/client/Main.client.luau`, `NpcName` di `PotionCatalog` dan `LoginCatalog`, `Npcs` di `QuestCatalog`, serta `EntryNpc` di `AreaCatalog`, jadi jangan diganti di satu tempat saja.
- Nama dalam tanda kutip di tabel dipakai di dua tempat yang harus selalu sama: label di atas kepala (`NameTag` di `HeadSocket`, MaxDistance 40) dan `ObjectText` pada ProximityPrompt. Di `NameTag`, nama dan peran dipisah baris baru (`Pipo` lalu `[Egg & Gacha Keeper]`) supaya tidak terpotong di ponsel tegak; `ObjectText` tetap satu baris. Keduanya hanya ada di Studio.
- [Belum] Skala Model NPC masih diatur di Studio, dan file sumbernya belum ada di `assets/`. Perbaiki lewat ekspor ulang.

### Daftar monster dungeon (resmi)

11 monster dari 7 base mesh. Modelnya belum dibuat, dan kode dungeon belum memakai nama ini.

| Lantai | Monster biasa | Boss (wave terakhir di lantai kelipatan 5) |
|---|---|---|
| 1–5 | Gloom Slime, Pebble Imp | King Gloom Slime (5) |
| 6–10 | Pebble Imp, Lantern Wisp | Boulder Golem (10) |
| 11–15 | Lantern Wisp, Crystal Bat | Lantern Warden (15) |
| 16–20 | Crystal Bat, Dusk Slime | Crystal Golem (20) |
| 21–25 | Dusk Slime, Rune Imp | Astral Guardian (25) |

| Base mesh | Dipakai untuk | Pembeda |
|---|---|---|
| Slime | Gloom Slime, Dusk Slime, King Gloom Slime | Warna; King lebih besar dan bermahkota |
| Imp | Pebble Imp, Rune Imp | Tekstur batu biasa atau batu dengan rune menyala |
| Wisp | Lantern Wisp | - |
| Bat | Crystal Bat | - |
| Golem | Boulder Golem, Crystal Golem | Tekstur batu atau kristal |
| Warden | Lantern Warden | - |
| Guardian | Astral Guardian | - |

- Varian memakai mesh dan animasi yang sama. Perbedaan ukuran dibuat di aplikasi 3D sebelum ekspor, supaya skala aset tetap (1, 1, 1).
- Nama di atas sudah dikunci. Jangan menambah atau mengganti nama tanpa diminta.

## Checklist aset

- [ ] Depan menghadap -Z
- [ ] Skala (1, 1, 1)
- [ ] `PrimaryPart` = `RootAnchor`
- [ ] Ada `AuraOrigin`, `HeadSocket`, `BackSocket`, `WeaponSocket`
- [ ] `HitFrame`: `CanCollide = false`, `Massless = true`, tersambung ke `RootAnchor`
- [ ] File sumber ada di `assets/`, bukan `src/`

# ATURAN KERJA & EFISIENSI TOKEN
- Jangan memindai ulang, membaca, atau mengaudit seluruh proyek kecuali diminta secara eksplisit.
- Modul yang sudah selesai/terverifikasi (jangan disentuh atau di-review ulang tanpa izin):
  - ProfileStore, RemotesBootstrap, RemoteGuard
  - PlotService, GachaService, FuseService, DungeonService (25 lantai)
  - TradeService (RequestTrade, RespondTrade, SetTradeOffer sudah OK)
- Fokus HANYA pada file dan fungsi yang disebut di prompt.
- Lakukan edit parsial saja (jangan tulis ulang seluruh file jika tidak perlu).
- Jangan lakukan refactor di luar cakupan tugas.
- Jika menjalankan build/test (rojo build / runtime check), cukup laporkan ringkasan lolos atau baris error-nya saja; jangan tempel seluruh log panjang.
- Jawab singkat, langsung ke poin, tanpa penjelasan bertele-tele.

## Status Proyek

- UI Panel 1 & 2 (HUD, notifikasi, Gacha, Inventory, Garden) selesai dan lolos typecheck, rojo build, serta 28 simulasi klik.
- UI Panel 3 & 4 (TradePanel, DungeonPanel, ShopPanel, PetGrid) selesai dan lolos typecheck, rojo build, serta 66 simulasi klik.
- Pertarungan dungeon aktif: 3 wave per lantai, boss tiap 5 lantai, serangan balik musuh dengan prioritas Tank, dan run berakhir jika semua pet kalah. Tombol "Next Floor" menggantikan tombol Clear Floor khusus Studio.
- Pemilihan tim aktif: tab Team di InventoryPanel, remote `SetParty`, dan `PartyIds` di profil. Tim kosong diisi otomatis dengan pet ber-damage tertinggi.
- Cuaca aktif (`src/server/Modules/WeatherService.luau`): memengaruhi mutasi panen, waktu tumbuh bibit, dan damage pet tertentu.
- Ritual Demi-God aktif di PlotService: `DemiGodRitualSeed` (Astral Crown) siap dipanen setelah 24 jam penuh dan melewati Rain, Sunburst, dan SporeNight selama pemiliknya ada di server. Waktunya tidak bisa dipercepat (cuaca, pass, Dew Drop, Chrono Dew). Hasil panen murni 15% Demi-God / 85% Ancient, tanpa pity (keputusan pengguna). Syarat tanam: pernah mencapai lantai 15 (`MinFloor`) dan maksimal 2 pembelian per siklus mingguan (`WeeklyLimit`, dicatat di `Profile.WeeklySeedsBought` lewat `ProfileStore.BuyLimitedSeed`). Jangan naikkan syaratnya ke lantai 20: menurut simulasi, tim 3 Ancient tanpa mutasi berhenti di sekitar lantai 18. Progres disimpan di `Plot.RitualSteps` (gabungan bit di `SeedCatalog.RitualCheckpoints`).
- Penyimpanan: satu DataStore `PlayerSave_v1` (`player_<UserId>` dan `trade_<id>`), `SchemaVersion` 11 (versi 3: `DailyCoinsEarned` dan `DailyCoinDay`; versi 4: `WeeklyCoinPacksBought` dan `WeeklyShardPacksBought`; versi 5: `DailyShardsEarned`, `WeeklyMythicsReceived`, dan `HighestFloor`; versi 6: `ShowTitle` dan `AutoReplant`; versi 7: `HeldPurchases`; versi 8: `Seeds`, `Quests`, `Buffs`, dan `HubReturn`; versi 9: `Login`; versi 10: `WeeklySeedsBought`; versi 11: `HomeTier` dan `HomeStyle`).
- Ritual Demi-God (harga, batas 1 aktif, progres cuaca, panen, tampilan desktop dan ponsel) sudah diuji di Roblox Studio.
- [Selesai] Persistensi Play -> Stop -> Play di `PlayerSave_v1_Studio` sudah diuji di place yang di-publish (privat): seluruh profil termasuk `RitualSteps` utuh, dan lantai dungeon kembali ke 0.
- Dungeon (3 wave, boss lantai 5, keluar, dan kalah) serta panel Team dan Dungeon di desktop dan ponsel sudah diuji di Roblox Studio. Gacha, Fuse, Trade, dan Shop baru diuji lewat simulasi.
- Saldo (Coins, Essence, Shards) ada di bar atas Roblox (`ScreenInsets.TopbarSafeInsets`), supaya tidak tertutup daftar pemain bawaan. Nama mata uang selalu tampil utuh.
- Ikon mata uang: sumbernya `assets/icons/UI_Currency_Coins.png`, `UI_Currency_Essence.png`, dan `UI_Currency_Shards.png` (512 x 512, transparan), dengan warna tetap: Coins emas, Essence hijau toska, Shards ungu. Semua ikon dibuat lewat `src/client/UI/CurrencyIcon.luau` (HUD, Shop, Quest, Alchemy Shop, dan hadiah Dungeon), jadi jangan menulis Asset ID di tempat lain.
  - [Selesai] Ketiga gambar dan ketujuh ikon bibit sudah diunggah; ID-nya ada di `IMAGES` (`CurrencyIcon.luau` dan `SeedIcon.luau`). Yang diunggah adalah gambar asli 1024 x 1024 bermargin, bukan PNG di `assets/icons/`, jadi `X`, `Y`, dan `Size` memotong marginnya. Hitung ulang ketiganya jika gambar diunggah ulang.
- Teleport dari peta memindahkan kamera lewat `moveCamera` di `src/client/WorldMapUI.client.luau` (CameraType menjadi Scriptable selama dua frame). Jangan dihapus: tanpa itu, kamera ponsel berputar sampai sekitar 60 derajat setelah teleport jauh.
- Ikon bibit: `assets/icons/UI_Seed_<Id bibit>.png` (512 x 512, transparan), satu untuk tiap bibit di `SeedCatalog`. Semua dibuat lewat `src/client/UI/SeedIcon.luau` (pemilih bibit Marrow, daftar plot, detail tanaman, dan hadiah quest).
  - Isi gambar mengikuti nama bibit di game: `StarterSprout` Starter Sprout, `CommonSeed` Meadow Sprout, `UncommonSeed` Breeze Clover, `RareSeed` Azure Bud, `MythicSeed` Spore Lotus, `AncientSeed` Sunrelic Seed, `DemiGodRitualSeed` Astral Crown.
- Ekonomi bibit (harga Essence, nama botani, waktu tumbuh 12/24 jam, peluang 15%/85%, syarat lantai 15, dan batas 2 per minggu Astral Crown) sudah diuji di Roblox Studio, di desktop dan ponsel.
- Ekonomi Coins (harga, hadiah lantai, jual pet, batas harian, dan migrasi data versi 2 ke 3) sudah diuji di Roblox Studio, termasuk Play -> Stop -> Play.
- Trade 2 pemain (tukar, batal, konfirmasi bersamaan, keluar di tengah trade) dan pembatasan PolicyService sudah diuji di Roblox Studio dengan 2 client lokal. Trade dengan DataStore asli belum diuji. Client lokal Studio selalu berumur akun 0 hari, jadi untuk menguji trade turunkan `TradeMinAccountAge` sementara.
- **Keputusan arsitektur kebun:** pulau pribadi solo, 1 server = 1 pemain (Max Players = 1). Tidak ada 15 area kebun terpisah atau kebun bersama yang dirender di client. Area kebun di pulau berisi 15 petak (5 x 3, atribut `PlotIndex` 1–15, sama dengan `Constants.MaxUnlockedPlots`), dan ke depannya pemain bisa menjelajah, membangun, dan mendekorasi kebunnya sendiri.
- [Selesai] Penerapan keputusan itu: Max Players place ini di Roblox dan `Constants.MaxPlots` (jumlah pemain per server) sama-sama 1. Keduanya harus selalu sama. Jumlah petak tanam diatur terpisah lewat `Constants.MaxUnlockedPlots` (15).
- Petak kebun di map menampilkan data plot pemain (`src/client/World/GardenPlots.luau`, tag `GardenPlot`): terkunci, kosong, 3 tahap (Sprout, Growing mulai 50% waktu tumbuh, Ready), dan pop singkat saat naik tahap. Bentuknya di `World/PlotVisuals.luau`, dibuat di client; Part petak dari `BuildLayout.luau` hanya disembunyikan di client.
  - Mengganti bentuk bawaan dengan mesh: taruh Model di `ReplicatedStorage.GardenModels` (hanya ada di Studio) bernama `PLT_Bed_Standard`, `PLT_Bed_Premium`, `PLT_Crop_Sprout`, `PLT_Crop_Growing`, `PLT_Crop_Ready`, atau `PLT_Crop_Ready_<Id bibit>`, dengan pivot di tengah alas. Part tanah bedeng harus bernama `Soil`, karena warnanya diubah menurut keadaan tanah. Jalur ini belum diuji dengan mesh asli.
  - Menanam, menyiram, memeriksa, dan memanen dilakukan di petaknya lewat satu prompt, klik, atau tap (`World/PlotInteraction.luau`). Panel Garden dari menu hanya info dan pemilih bibit; bibit terpilih ada di atribut Player `SelectedSeed` (client, per sesi). Marrow dan Quick Menu hanya memilih bibit, pembayaran terjadi saat menanam.
  - Atribut `PlotTier` pada petak (`Standard` untuk 1–9, `Premium` untuk 10–15 dari ekspansi Robux) hanya mengubah tampilan: warna kayu, tutup tiang kuningan, dan kilau siap panen; ukuran Part petak tetap sama dan server tidak membaca atribut ini.
  - Kilau siap panen hanya ada di petak Premium. Kilau dan cipratan air mati lewat tombol "Garden FX" di panel Garden (berlaku per sesi, tidak disimpan) atau setelan Reduced Motion di Roblox.
  - Penyiraman: remote `WaterCrop` di PlotService, angka di `SeedCatalog.Watering` (nilai sementara: basah 20 menit, tumbuh 20% lebih cepat selama basah). Percepatannya langsung dipotong dari `ReadyAt`, dan `Plot.WateredUntil` ikut disimpan supaya petak tidak bisa disiram ulang dengan keluar-masuk server. Gratis, dan tidak berlaku untuk ritual. Di map lewat prompt, klik, atau tap, hanya saat petak butuh air; di panel lewat detail tanaman, jika pemain di dekat petaknya.
- Masuk dungeon hanya lewat gerbang (`src/client/World/DungeonPortal.luau`, tag `DungeonPortal`): prompt "Enter Dungeon" atau berjalan menembus cahayanya. Gerbangnya di (0, 0, 176), di ujung selatan pulau pada sumbu plaza (X = 0), menghadap lurus ke Yggdrasil (0, 0, 0) lewat satu jalan batu (`PortalRoad`). Jalan itu diapit Alchemy Shop milik Vespera (`MapBlockout.Buildings.BLD_AlchemyShopLot`, 62, 0, 116) di timur dan `AdventurerBoard` (-30, 0, 116) di barat. Lingkaran sihir di (0, 0, 116), tepat di tengah perempatan, sudah final: jangan dipindah. Gambar `Bundaran perempatan.jpeg` menjadi acuan letak lingkaran, tetapi tidak lagi untuk Vespera dan gazebo. Modelnya (`Workspace.Hub.Buildings.BLD_DungeonGate`) hanya ada di Studio, jadi pindahkan terpisah jika `POS.Portal` di `BuildLayout.luau` berubah. Tombol Dungeon di menu hanya tampil selama run berjalan.
- `MapBlockout.Buildings.BLD_AdventurerBoardLot` (-30, 0, 116), pengganti gazebo, adalah pos quest sekali klaim, serta Weekly Quest dan Event nanti: papan kayu selebar 15,9 stud yang menghadap lingkaran sihir (mesh-nya `MapBlockout.Buildings.BLD_AdventurerBoard`). Toma [Quest Master] (`Workspace.NPCs.NPC_QuestMaster_Toma`, tinggi 5,6 stud, skala mesh 5,6) berdiri di `QuestNpcSpot` (-24, 0.5, 116) menghadap lingkaran sihir, dan teleport "Adventurer Board" mendarat di (-16, 116) menghadap Toma. Fitur quest dasarnya sudah ada (lihat Fase 3). Quest harian ada di Lumi.
- Rumah pemain, Seedkeeper's House (`Workspace.PlayerPlots.PLT_SeedkeepersHouse`), sudah terpasang dan lolos uji di Roblox Studio (jalan masuk dan keluar, collision, kamera, teleport "Home"). Ukurannya 38 x 22,27 x 27,53 stud (7.996 tris, skala 1) di (-94.7, 0.4, 116), rotasi 0, pintu menghadap -Z ke jalan dan kebun. Kavlingnya 42 x 32 (`MapBlockout.PlayerPlots.PLT_HomeLot`), dengan tangga segaris jalan di X = -92.
  - Model beserta `RootAnchor`, 4 socket, `HitFrame`, dan collision-nya hanya ada di Studio, jadi pindahkan terpisah jika `POS.Home` di `BuildLayout.luau` berubah. File sumber di `assets/fbx/` hanya berisi mesh dan tekstur.
  - Mesh-nya `CanCollide = false`; collision memakai Part `Collision*`. Jangan pakai collision otomatis dari mesh, karena lantainya menjadi miring dan pintunya tertutup sebagian. Lima Part `CollisionWall*` sengaja buram dan tersembunyi di dalam tebal dinding, supaya kamera tidak menembus rumah. Atap tanpa collision.
  - [Belum] Fungsi rumah: bagian dalamnya masih kosong dan belum ada interaksi selain upgrade di bawah.
- Upgrade rumah (kosmetik, 4 tier, Coins atau Game Pass): baru kerangka, `HomeCatalog.Enabled = false`, terpisah dari `MarketCatalog.Enabled`. Aturan, daftar uji, dan syarat pembukaan ada di `docs/HOME_CHECKLIST.md`.
  - Data di `src/shared/Configs/HomeCatalog.luau`; aturan di `HomeRules`, pemeriksaan dan penukaran Model di `HomeModels`, remote `BuyHomeTier` dan `SetHomeStyle` di `HomeService`. Game Pass lewat `PromptPurchase` seperti pass lain; jangan pakai Developer Product.
  - Prefab tier 2-4 di `ServerStorage.MapAssets.Homes`, blockout dari `BuildHomes.luau` (terpisah dari `BuildLayout.luau`). Atribut `Placeholder` membuatnya tidak bisa dipakai di game asli.
  - Untuk menguji alur aktif di Studio, beri Workspace atribut `HomePreview` = true, lalu hapus lagi.
- Alchemy Shop (`Workspace.Hub.Buildings.BLD_AlchemyShop`, Alchemist Tower) sudah terpasang dan lolos uji di Roblox Studio (jalan masuk dan keluar, collision, kamera, prompt, titik teleport), termasuk tampilan ponsel di simulator. Ukurannya 51,1 x 42,5 x 84 stud di (62, 0.4, 116), pintu menghadap lingkaran sihir (-X). Kavlingnya 56 x 48 (`AlchemyShopLot` di `MapBlockout.Buildings.BLD_AlchemyShopLot`), dan lantai dalamnya di Y = 3,58.
  - Model beserta `RootAnchor`, 4 socket, `HitFrame`, dan collision-nya hanya ada di Studio, jadi pindahkan terpisah jika `POS.AlchemyShop` di `BuildLayout.luau` berubah. Mesh-nya `CanCollide = false`; collision memakai Part `Collision*`. Lima `CollisionWall*`, `CollisionCorner*`, `CollisionDoorLintel`, dan `CollisionCeiling` sengaja buram dan tersembunyi di dalam tebal dinding, supaya kamera tidak menembus menara. Atap tanpa collision.
  - Vespera (65, 3.58, 116) berdiri di ruang dalam dan menghadap pintu. Prompt-nya ada di Attachment `PromptPoint` 4 stud di depannya (jarak 12), jadi terjangkau mulai dari teras. Teleport "Alchemy Shop" mendarat di (52, 116), di teras depan pintu.
  - Penerangannya 2 lampu botol ramuan di pilar kiri dan kanan pintu (ungu dan biru toska, SpotLight ke teras), dibuat di `BuildLayout.luau`. Jangan pakai lentera hangat di sini.
  - [Belum] Tekstur dan mesh `Workspace.Hub.Buildings.BLD_AlchemyShop` (51,1 x 42,5 x 84 stud) masih versi sementara: impor mentah dari Tripo AI, 19.999 tris (batas 8.000), dengan tekstur sumber 1024 px (sekitar 7 piksel per stud), jadi buram dari dekat. UV tidak melar. Re-bake saja tidak menambah detail; perlu ekspor ulang dari Tripo dengan tekstur minimal 2K, lalu dibersihkan dan diekspor sebagai `.glb` setinggi 84 stud. Jangan impor `assets/glb/BLD_AlchemyShop.glb` yang sekarang, karena tingginya masih 56 stud.
- Egg Shop (`Workspace.Hub.Buildings.BLD_EggShop`) sudah terpasang dan lolos uji di Roblox Studio (jalan masuk dan keluar, collision, kamera, prompt, titik teleport, serta tampilan ponsel di simulator). Ukurannya 44,2 x 30 x 32,7 stud (8.000 tris, skala 1, tekstur 2048 px) di (115, 0.4, -50), pintu menghadap jalan (+Z). Kavlingnya 48 x 36 (`EggShopLot` di `MapBlockout.Buildings.BLD_EggShopLot`), dan terasnya di Y = 2,97.
  - Model beserta `RootAnchor`, 4 socket, `HitFrame`, dan collision-nya hanya ada di Studio, jadi pindahkan terpisah jika `POS.EggShop` di `BuildLayout.luau` berubah. File sumber di `assets/glb/BLD_EggShop.glb` hanya berisi mesh dan tekstur.
  - Mesh-nya `CanCollide = false`; collision memakai Part `Collision*`. `CollisionWall*`, `CollisionRoom*`, `CollisionDoorLintel`, dan `CollisionCeiling` sengaja buram dan tersembunyi di dalam tebal dinding, supaya kamera tidak menembus bangunan. Atap tanpa collision.
  - Pipo (115, 2.95, -43) berdiri di teras, tepat di tengah depan pintu, dan bisa dilewati. Teleport "Pipo [Egg & Gacha Keeper]" mendarat di (115, -38.6) menghadap Pipo.
  - Satu `PROP_EggNest` (skala 1,5, tanpa collision) melayang di tengah bubungan atapnya (115, -55,7) sebagai penanda toko: diam di tempat dan berputar halus pada sumbu Y, 12 detik per putaran. Posisinya dihitung dari kotak pembatas bangunan dikurangi teras depan. Putarannya di `src/client/World/FloatingProps.client.luau` (tag `FloatingProp`, atribut `SpinPeriod`, waktu server, mati saat Reduced Motion); di mode Edit sarang diam. Jangan taruh lagi sarang telur di tanah.
  - [Belum] Ruang dalamnya masih kosong dan gelap.
- Seed Store (`Workspace.Hub.Buildings.BLD_SeedStore`), kios Marrow, sudah terpasang di Roblox Studio. Ukurannya 19,1 x 22,5 x 16,6 stud (8.000 tris, tekstur 2048 px) di (-118, 0, -86), di bekas taman, meja menghadap kebun (+Z). Kavlingnya 24 x 20 (`MapBlockout.Buildings.BLD_SeedStoreLot.SeedStoreLot`), dan Marrow berdiri di dalam, di belakang meja, di (-118, 1.8, -84.3). Marrow harus ikut dipindah jika tokonya dipindah. Jalan ke kebun lurus di X = -118, diapit pagar terbuka (potongan dengan celah 8 stud); titik teleport kebun (-125, -21.5) ada di jalan itu.
  - Tidak ada lagi batas jarak dari toko ke kebun: Marrow hanya membuka pemilih bibit, jadi tokonya boleh dijauhkan.
  - Prompt Marrow ada di Attachment `PromptPoint` di depan meja, karena garis pandang ke badannya terhalang meja.
  - Marrow berdiri di atas pijakan kayu setinggi 1,8 stud (`MapBlockout.Buildings.BLD_SeedStoreLot.SeedStoreStep`), karena meja setinggi 4,97 stud menutupi wajahnya jika ia berdiri di lantai.
  - [Belum] Skala 1,25 diatur di Studio (`Model:ScaleTo`); file `.glb` masih setinggi 18 stud. Perbaiki lewat ekspor ulang setinggi 22,5 stud.
  - Model beserta `RootAnchor`, 4 socket, `HitFrame`, dan collision-nya hanya ada di Studio, jadi pindahkan terpisah jika `POS.FarmStall` di `BuildLayout.luau` berubah. File sumber di `assets/glb/BLD_SeedStore.glb` hanya berisi mesh dan tekstur.
  - Mesh-nya `CanCollide = false`; collision memakai Part `Collision*`. Dinding dan tiangnya sengaja buram dan tersembunyi di dalam mesh, supaya kamera tidak menembus kios. Atap tanpa collision. `CollisionCounter` harus menerus sampai lantai: jika ada celah di bawah meja, karakter otomatis memanjatnya.
  - Aset di Roblox (104388123321933) diunggah dengan arah terbalik, jadi mesh-nya diputar 180 derajat di dalam Model. File `.glb` sudah dibetulkan; putaran itu tidak diperlukan lagi jika mesh diimpor ulang.
- Taman terbuka (`MapBlockout.Garden.ENV_GardenCircle`, beradius 42 stud di `POS.Garden` (118, 0, 38)) ada di antara Egg Shop dan Alchemy Shop, tanpa pagar: dua cincin lantai batu dengan cincin rumput di antaranya, `PROP_Fountain` (skala 1,5) di tengah, dan jalan ke plaza serta Egg Shop. Warna batunya (`COLOR.GardenStone`) mengikuti pot Yggdrasil dan dipakai juga di tepi sungai. Sumbu plaza, air mancur, dan muara sengaja segaris; jangan taruh pohon di sana. Jangan dibesarkan lagi: kavling Alchemy Shop tinggal 19 stud dari tepinya.
- Partikel lingkungan (daun jatuh di taman dan jalan Seed Store, kabut di muara) dibuat `src/client/World/AmbientFx.client.luau` dari Part bertag `AmbientFx` (atribut `AmbientKind` dan `AmbientDistance`): hanya di client, menyala menurut jarak kamera, dan mati saat Reduced Motion.
- Air hub memakai Part, bukan Terrain, jadi `WaterColor` dan `WaterReflectance` tidak berpengaruh. Warnanya diatur `COLOR.Water` dan `COLOR.River`.
- 10 prop map (`PROP_Fountain`, `PROP_EggNest`, `PROP_WoodFence`, `ENV_AutumnBush`, `ENV_AutumnTree`, `PROP_ArenaBrazier`, `PROP_BridgeRailing`, `PROP_ArenaWall`, `PROP_ArenaStatue`, `BLD_AdventurerBoard`) sudah terpasang dan lolos uji jalan, collision, kamera dekat tembok, dan tampilan ponsel (tegak dan mendatar) di Roblox Studio. Template-nya di `ServerStorage.MapAssets`, hanya ada di Studio; `BuildLayout.luau` menyalinnya dan berhenti sebelum menghapus map jika ada yang hilang.
  - Air mancur, patung, dan papan disalin lengkap dengan `RootAnchor`, socket, dan `HitFrame`. Prop yang berulang hanya disalin mesh-nya (`Body`), supaya jumlah Instance tetap kecil.
  - Pagar, pagar jembatan, anglo, dan patung memakai collision kotak dari mesh. Mesh tembok arena tidak solid; collision-nya Part `Core` di dalam modul dinding. Pohon memakai collision bentuk mesh (`Default`) ditambah silinder `TreeCollision`. Air mancur dan papan memakai Part tak terlihat, ditambah `CameraBlocker` buram di dalam mesh supaya kamera tidak menembusnya. Semak bisa ditembus.
  - Di ponsel, karakter melompat otomatis dan bisa naik ke permukaan setinggi sekitar 9 stud. Penahan yang tidak boleh dilewati harus minimal 12 stud, tegak, dan tanpa pijakan (`TreeCollision`, `BridgeGuard`). Uji collision dalam mode ponsel juga. Pagar kebun, air mancur, dan anglo sengaja tetap bisa dilompati.
  - Importer Roblox memutar mesh 180 derajat: depan aset di file `.glb` harus **+Z** supaya menjadi -Z di Roblox. File di `assets/glb/` sudah begitu; template yang sekarang diimpor dari versi lama, jadi `Body`-nya diputar 180 derajat.
  - `CollisionFidelity` tidak bisa diubah lewat properti di skrip; buat ulang mesh-nya dengan `AssetService:CreateMeshPartAsync`.
- Arena adalah koloseum semi-terbuka (`MapBlockout.Arena.ARENA_Hall`, tabel `HALL` dan bagian "AULA ARENA" di `BuildLayout.luau`) dari 3 modul berulang: `ARENA_Wall`, `ARENA_Gate`, dan `ARENA_RoofBay`. Tanpa tiang dan jendela. Atapnya dinding yang diteruskan melengkung ke dalam dengan mesh `PROP_ArenaWall` yang sama (`HALL.Roof`), terbuka di tengah selebar 102 stud, puncaknya 52 stud. Dindingnya 3 baris (`HALL.Courses`). Jangan dinaikkan ke 4: bayangan atap menutupi Kael dan kaki patung (`ClockTime` 14,5).
  - Patung diterangi matahari ditambah `ARENA_Dais.VFX_StatueLight`, lampu hangat dari arah pintu supaya warnanya tetap emas.
  - Kael (0, 1.3, -219) berdiri di depan patung, di tingkat 1 panggung, dan menghadap pintu. Posisinya hanya ada di Studio.
  - Mengganti modul dengan mesh: taruh Model bernama sama di `ServerStorage.MapAssets` (lengkap dengan rig dan collision), lalu jalankan `BuildLayout.luau`. Titik asal dan ukurannya tertulis di atas tiap fungsi `build*`.
  - `Core`, `Jamb`, `Lintel`, dan `Panel` harus tetap solid dan buram: itulah penahan pemain, kamera, dan matahari. `WallGuard` tak terlihat menjaga kaki karakter tidak masuk ke pelipit batu. Lampu di dalam memakai `Shadows = false` dengan jangkauan yang berhenti di sekitar tembok.
  - Teleport Arena mencari lantai dari Y = 10 (`GROUND_RAY_TOP` di `WorldMapUI`). Jangan dinaikkan, karena pemain bisa mendarat di atap.
- Lembah (`MapBlockout.Environment.ENV_Valley`, tabel `VALLEY` di `BuildLayout.luau`): dua lapis gunung redup (`ENV_Mountains`), sungai dan muara di timur (`ENV_River`, di luar pulau, segaris plaza dan taman), dan tiga baris bukit di seberang air, dari emas ke cokelat redup, dengan pohon autumn tanpa `applySeason`. Tepi pulau dan sudut kavling dihaluskan `MapBlockout.Environment.ENV_NaturalEdge` (batu, akar, gundukan rumput). Semuanya hiasan: tidak solid dan tidak memengaruhi kamera.
  - Kaki bukit harus lebih jauh dari zoom kamera terjauh (128 stud) dari pantai, tetapi baris pertama jangan dijauhkan: di simulator Galaxy A06, objek yang berjarak sekitar 600 stud lebih tidak digambar.
  - [Belum] Batu dan bukit masih elipsoid polos; ganti dengan mesh jika asetnya sudah ada.
- Semua Part di `MapBlockout` dikunci (`Locked`, di akhir `BuildLayout.luau`), supaya map tidak terseret mouse di Studio. Jika tanah dan bangunan terpisah, periksa dulu `ENV_Plaza.SpawnLocation`: posisinya harus (0, 0.8, 50).
- Ketajaman visual diatur bagian "KETAJAMAN VISUAL" di `BuildLayout.luau`: Atmosphere Density 0,24, Haze 0,6, dan Glare 0,1, ColorCorrection Contrast 0,08 dan Saturation 0,03, DepthOfField mati. `LightingStyle` tetap Soft dengan `PrioritizeLightingQuality`; `Lighting.Technology` sudah usang, jangan dipakai.
- Gradien musim hub diatur tabel `SEASON` di `BuildLayout.luau`, menurut jarak ke Yggdrasil: `CenterSpring` sampai 93 stud, `MidTransition` sampai 156, lalu `OuterAutumn` (tercatat di atribut `SeasonZone` pada pohon dan semak). Daun diwarnai `applySeason` lewat `SurfaceAppearance` bernama `SeasonTint`, tanpa tekstur baru; tanah lewat lapisan `SeasonGround` yang tidak solid. Pakai `applySeason` untuk pohon dan semak baru.
- Tengah plaza (0, 0, 0) adalah Yggdrasil (`Workspace.Hub.Props.PROP_Yggdrasil`), sudah terpasang dan lolos uji di Roblox Studio (jalan, kamera, prompt Lumi, ponsel tegak dan mendatar). Ukurannya 83,1 x 89,4 x 64,9 stud (7.955 tris, tekstur 2048 px) di (0, 0.6, 0), depan menghadap spawn (+Z). Pot batunya beradius 29,3 stud, hanya 4,7 stud dari Lumi, jadi jangan dibesarkan lagi.
  - Skala landmark ada di `LANDMARK_SCALE` di `BuildLayout.luau`: Yggdrasil 1,5, patung arena 1,75 (21 stud, tepat di pusat arena, Z = -230), dan pohon latar 1,3 (30 stud). Script itu juga membesarkan Model Yggdrasil di `Workspace.Hub.Props`.
  - [Belum] Skala itu diatur di Studio; file `.glb` masih ukuran asli. Perbaiki lewat ekspor ulang jika ukurannya sudah final.
  - **Daunnya sengaja hijau** (pohon abadi, pusat gradien musim). Jangan diberi warna autumn: `YggdrasilLeaf`, `YggdrasilGrass`, dan `YggdrasilGlow` di `BuildLayout.luau` tetap hijau, dan Model-nya bertanda atribut `KeepEvergreen`. Skrip tint apa pun nanti harus melewati Model dengan atribut itu. Tint seluruh layar lewat `ColorCorrectionEffect` tidak bisa mengecualikan satu objek, jadi `VFX_ColorCorrection` harus tetap tipis.
  - Model beserta `RootAnchor`, 4 socket, dan `HitFrame` hanya ada di Studio; mesh-nya memakai collision `PreciseConvexDecomposition` dengan `CanCollide` dan `CanQuery` = true. Jangan dimatikan: tanpa itu, kamera masuk ke dalam akar saat zoom jauh. Sisanya dibuat `BuildLayout.luau` di `MapBlockout.Props.PROP_YggdrasilBase` dari tabel `YGGDRASIL`: `Collision` (buram di dalam mesh, ditambah `PlanterWall` tak terlihat), `Landmark` (rumput hijau, garis cahaya, dan papan nama "The Evergreen Source"), dan `VFX_Yggdrasil` (cahaya kristal, 6 lentera, daun jatuh).
  - Sakelar uji di tabel `SEASON`: `RespectExclusion` (normalnya true) dan `AutumnPass` (normalnya 0). Jangan disimpan dalam nilai lain: dengan `KeepEvergreen` diabaikan, tajuk menjadi zaitun kusam, dan kulit kayu serta pot batunya ikut merah, karena mesh-nya hanya punya satu tekstur.
  - Daftar uji dan angka warnanya di `docs/YGGDRASIL_CHECKLIST.md`.
- **Trade ditunda ke pasca-rilis**, karena butuh 2 pemain di server yang sama. Tombol dan panelnya dimatikan lewat `TRADE_ENABLED` di `src/client/Main.client.luau`; kode UI dan TradeService tetap ada. Nanti memakai place terpisah berkapasitas 2 pemain.
- **Fase 3** sudah diuji di Roblox Studio (desktop, ponsel, dan Play -> Stop -> Play). Angka hadiah, harga, dan durasi masih nilai sementara.
  - Bibit gratis (`Profile.Seeds`) hanya didapat dari quest dan Login 7 Hari, dan dipakai sebelum membayar. Membeli bibit tetap langsung saat menanam di petaknya.
  - Jarak diperiksa server lewat `Modules/Proximity.luau`: tanam, siram, panen, dan speedup dalam `Constants.PlotRange` (14) dari tepi petak yang diminta, bukan petak terdekat (`TooFarFromPlot`); quest, ramuan, teleport, dan memulai run dungeon (dari Part bertag `DungeonPortal`) dalam `Constants.InteractRange`.
  - Quest: daftar di `QuestCatalog`, remote `AcceptQuest` dan `ClaimQuest`. Progres hanya dicatat server (`ProfileStore.ReportQuestEvent` dan `CompleteFloor`). Coins quest harian ikut batas harian; quest sekali klaim dibayar penuh di luar batas itu. NPC pemberi tiap quest ada di field `NpcName`: Lumi untuk harian, Toma untuk mingguan dan sekali klaim. Quest mingguan Mythic Tribute (3 Mythic pilihan pemain menjadi 1 Sunrelic Seed) memakai remote `TurnInPets` dan `ProfileStore.TurnInQuestPets`; statusnya dihapus `resetWeeklyIfDue`.
  - Login 7 Hari: hadiah dan aturan di `LoginCatalog`, remote `ClaimLogin` tanpa argumen, progres di `Profile.Login`. Sekali per hari UTC di dekat Lumi, berulang setelah hari 7, dan hari yang terlewat tidak mengulang putaran. Dibayar penuh di luar batas harian dan tanpa Essence. Sudah diuji di Roblox Studio (klaim ganda, ganti hari, migrasi versi 8 ke 9, Play -> Stop -> Play, desktop dan ponsel).
  - Ramuan: daftar di `PotionCatalog`, remote `BuyPotion`. WalkSpeed hanya diatur `RoyalKeeperService`.
  - Teleport antar area hanya lewat `Modules/AreaTravel.luau`, dengan tujuan di `AreaCatalog`. Map asli dihubungkan dengan Part bertag `AreaSpawn` dan atribut `AreaId`, atau dengan mengisi `PlaceId`. Selama `PlaceId` Dungeon 0, gerbang tetap membuka panel Dungeon. Pindah ke place lain belum diuji.

## Catatan Teknis

- [Selesai] Validasi lantai masuk di `EnterDungeon` sudah dikunci: hanya menerima `startFloor` kosong atau 1, lainnya ditolak dengan `InvalidFloor`.
- [Selesai] `ClearFloor` hanya diterima setelah semua wave kalah dan minimal 20 detik sejak lantai dimulai.
- [Selesai] Lima modifier lantai berefek di DungeonService, dengan angka di `Constants.FloorModifiers`: Frenzy (musuh +12% ATK), Fortified (musuh -15% damage diterima), Haste (serangan musuh 15% lebih cepat), Thorns (5% damage kembali ke penyerang), Regeneration (musuh pulih 2% HP maksimal tiap 5 detik). Urutannya tetap per nomor lantai, jadi lantai boss selalu Regeneration. Teks di panel dibuat dari angka yang sama (`Catalog.ModifierText`). `Battle.Revision` dipakai client untuk mengabaikan keadaan lama, karena HP musuh bisa naik.
- [Selesai] Semua skill 27 pet memakai satu format: daftar `Skills` di `PetCatalog.CombatStats`, dengan efek berupa angka (`SkillEffects`) yang dijalankan DungeonService. Teks skill di UI dibuat otomatis dari angka yang sama (`Catalog.SkillText`), jadi jangan menulis deskripsi skill secara manual. Efek baru butuh tiga hal: field di `SkillEffects`, logikanya di DungeonService, dan teksnya di `Catalog.SkillText`. Efek tim, Coins, dan Shards tidak menumpuk (dipakai yang terbesar); bonus Coins dan Shards tetap tunduk pada batas harian. Crit, armor, dan racun sengaja tidak ada sebelum rilis.
- [Selesai] Skill kedua Demi-God (pasif): Solstice Momentum (Solstice Fox), Verdant Canopy (Verdant Dragon, heal 3% tiap 10 detik), dan Eclipse Rebirth (Eclipse Phoenix, sekali per lantai).
- [Selesai] Kelas Tank menerima damage lebih kecil (`TankReduction`): 20% untuk Common sampai Rare, 25% untuk Support/Tank (Mist Axolotl dan Lotus Koi), 30% untuk Jade Turtle.
- [Selesai] Fuse (`Constants.FuseRecipes`): 4 Mythic + 4 Essence + 600 Shards atau 6 Mythic + 1.500 Shards menjadi 1 Ancient; mutasi diwariskan jika semua bahan bermutasi sama. 5 Ancient menjadi Demi-God tetap 13% tanpa pity dan tanpa warisan mutasi; jika gagal, 1 Ancient dan 300 Shards kembali. Jangan naikkan ke 20% jika Ancient bisa dibeli di pasar, karena ritual akan kalah.
- [Belum] Pasar Coins lintas server: baru kerangka, `Enabled = false`. Spesifikasinya terkunci di `docs/MARKET_SPEC.md` (batas, anonimitas, penahanan, audit, alur `listing_<id>`, dan daftar uji sebelum dibuka). Angka di `src/shared/Configs/MarketCatalog.luau`, aturan server di `src/server/Modules/MarketRules.luau`. MarketService, titipan, log audit, dan UI pasar belum ada. Mythic dibuka lebih dulu; Ancient dan Demi-God 28 hari kemudian. Harga pasti per jenis pet (Mythic 1.200, Ancient 8.000, Demi-God 140.000, dikali mutasi dan ukuran); hasil jual cair langsung, kecuali Demi-God bertanda anomali (72 jam). Demi-God hanya dijual dengan Coins, jangan dengan Robux antar-pemain; Robux hanya untuk kosmetik pasti. Jangan melonggarkan batas untuk transaksi di luar game. Harga antar-tier saling terkait, jadi ubah bersama-sama.
- `Pet.MarketHoldUntil` (opsional, tanpa migrasi) menandai pet yang dibeli di pasar dan belum bisa dijual lagi di sana. Sisa waktunya tampil di kotak stat tab Pets. Belum ada kode yang mengisinya.
- [Belum] Skema `PlotRituals` di ProfileStore sengaja belum dipakai sampai sistem Vitality, Mood, dan pupuk dibuat.
- [Selesai] Ritual dibatasi 1 tanaman aktif per pemain (`SeedCatalog.MaxActiveRituals`), termasuk yang siap tetapi belum dipanen.
- [Selesai] Batas 24 per minggu berlaku untuk **Essence** dari dungeon dan konversi pet digabung (`Constants.WeeklyEssenceCap`). Konversi Mythic (1 Essence) ditolak dengan `WeeklyEssenceLimit` jika jatahnya habis, supaya pet tidak hilang percuma.
- [Selesai] Sumber Coins gratis: tiap lantai dungeon memberi 10 + 2 x nomor lantai (`Constants.CoinsPerFloor`), dan jual pet lewat remote `SellPet` di FuseService (Common 10, Uncommon 25, Rare 60, Mythic 200; `Constants.SellCoins`). Pet di `PartyIds`, 3 pet terakhir, pet `Untradable` (Starter Sprout), Ancient, dan Demi-God tidak bisa dijual.
- [Selesai] Soft cap 6.000 Coins per hari (`Constants.DailyCoinCap`) untuk dungeon dan penjualan digabung, dibayar penuh, reset pukul 00:00 UTC. Setelah habis, hadiah dungeon menjadi 25% (`Constants.DailyCoinOverRate`, dibulatkan ke bawah), lalu berhenti di 9.000 Coins (`Constants.DailyCoinHardCap`). Penjualan ditolak jika sisa jatah kurang dari harga jual. `DailyCoinsEarned` mencatat semua Coins gratis yang diterima. Coins dari Robux tidak dihitung.
- [Selesai] Soft cap 15.000 Shards per hari dari dungeon (`Constants.DailyShardCap`), lalu 25% (`Constants.DailyShardOverRate`), dan berhenti di 25.000 Shards (`Constants.DailyShardHardCap`). Reset bersama Coins (`DailyCoinDay`).
- [Selesai] Syarat trade: pernah mencapai lantai 5 (`HighestFloor`, `Constants.TradeMinFloor`) dan umur akun minimal 7 hari (`Constants.TradeMinAccountAge`). Maksimal 5 Mythic diterima per minggu (`Constants.WeeklyMythicTradeCap`). Jeda 15 detik untuk kedua pemain setelah trade dieksekusi (`TradeCooldownSec`) dan 15 detik sebelum mengajak pemain yang sama lagi (`TradeRequestCooldownSec`). Confirm terkunci 3 detik setiap kali tawaran berubah (`TradeConfirmLockSec`), diperiksa server.
- [Selesai] Maksimal 500 pet per pemain (`Constants.MaxPets`). Gacha, panen, dan trade memeriksanya lewat `ProfileStore.IsInventoryFull` atau `GetReceiveError` sebelum memotong biaya.
- [Selesai] Batas frekuensi remote diatur lewat `Cooldown` di `RemoteGuard.Wrap`, diperiksa sebelum validasi argumen. `RemoteGuard.Allow` sudah dihapus.
- [Selesai] Starter Sprout terkunci setelah Codex berisi 3 spesies (`MaxCodexSpecies` di SeedCatalog), supaya bibit gratis tidak bisa diputar menjadi Coins. Terbuka lagi selama pemain tidak punya pet, paling banyak 3 tanaman sekaligus (`MaxRescuePlants`, jangan melebihi `Constants.MinPetsAfterSell`). Pet hasilnya ditandai `Pet.Untradable` dan ditolak TradeService (`PetUntradable`), supaya tidak bisa dipindahkan ke akun kedua.
- [Selesai] Gacha memakai empat telur di `Constants.GachaEggs`: Common Egg 100 Coins, Uncommon Egg 250 Coins (pool lama), Rare Egg 900 Coins, dan Mythic Egg 6 Essence. Client hanya mengirim Id telur lewat `RollGacha(eggId)`; harga dan peluang dibaca server. Pity hanya untuk Uncommon Egg, karena `Profile.GachaPity` menyimpan satu hitungan; telur lain dengan pity butuh migrasi. Ancient dan Demi-God tidak ada di telur mana pun.
- [Selesai] Harga bibit: Meadow Sprout (`CommonSeed`) 50 Coins, Breeze Clover (`UncommonSeed`) 200 Coins, Azure Bud (`RareSeed`) 900 Coins, Spore Lotus (`MythicSeed`) 4 Essence, Sunrelic Seed (`AncientSeed`, 12 jam) 8 Essence, Astral Crown (`DemiGodRitualSeed`) 12 Essence. Id bibit tersimpan di data pemain, jadi jangan diubah.
- [Selesai] Di ponsel mendatar, kotak stat di tab Pets dan Team pindah ke samping kartu (`layoutSkill` di InventoryPanel).
- [Selesai] `PolicyGuard` (server) memeriksa PolicyService saat pemain masuk dan mengisi atribut Player `GachaRestricted` dan `TradeRestricted` (`Constants.PolicyAttributes`). Gacha ditolak dengan `GachaRestricted`. Trade ditutup seluruhnya bagi pemain yang dibatasi, karena asal pet (Coins gratis atau Robux) tidak dicatat. Selama PolicyService gagal menjawab, Gacha tetap terbuka (tertutup jika `PAID_CURRENCY_SOLD` sudah true), tetapi trade dan pasar (`PolicyGuard.GetTradeError`) tertutup, dan Coins dan Shards belum bisa dibeli (`CurrencyPurchaseAllowed` kosong); pemeriksaan diulang terus.
- [Selesai] Batas pembelian per siklus mingguan (`WeeklyResetAt`, sama dengan Essence): 4 paket Coins (`Constants.WeeklyCoinPackCap`) dan 3 paket Shards (`Constants.WeeklyShardPackCap`). TopupService menolak jendela beli jika batas tercapai (`WeeklyPackLimit`), pemain dibatasi (`PurchaseRestricted`), atau kebijakan belum terbaca (`PolicyUnknown`). Receipt yang sudah dibayar lewat jalan lain tetap diselesaikan (lihat titipan di bawah), karena Roblox tidak mengembalikan Robux-nya. Bibit Coins dan Fuse tetap terbuka bagi pemain yang dibatasi, dengan mata uang dari bermain. Semua `ProductId` masih 0.
- [Selesai] Paket Coins dan Shards dikunci di Tahap 1: `Enabled = false` di `TOPUP_PRODUCTS` (`Constants.luau`). Server menolak jendela belinya dan Shop menyembunyikannya walaupun `ProductId` terisi; receipt yang sudah dibayar tetap diproses. Alasannya: begitu dijual, Gacha, bibit, dan Fuse menjadi paid random item menurut Roblox.
  - Sebelum dibuka: tampilkan peluang semua hasil di Gacha (spesies, tanpa mutasi), bibit (spesies, ukuran, mutasi termasuk bonus cuaca), dan Fuse (spesies), lalu tambahkan pemeriksaan kebijakan untuk bibit dan Fuse. Setelah itu isi `PAID_CURRENCY_SOLD` = true dan jangan pernah dikembalikan ke false.
  - Di Creator Hub, jangan jadikan **Listed** paket Coins, paket Shards, dan pass rumah selama terkunci. Luck tidak dijual dengan Robux.
- [Selesai] Plot Expansion adalah Game Pass (`PassId` di `Constants.PlotExpansions`), bukan Developer Product: `PlotExpansion1` = Plot Expansion Lv1 (2137117058, 149 Robux) dan `PlotExpansion2` = Plot Expansion Lv2 (2136877423, 299 Robux). Keduanya hanya menambah petak tanam, bukan rumah, jadi jangan memakai istilah "House Lv". Pembelian dengan Robux asli belum diuji. Jumlah petak dihitung PlotService dari kepemilikan pass setiap sesi (`ProfileStore.SetUnlockedPlots`); jangan disimpan di profil, karena kepemilikan bisa berakhir (refund, uji coba gratis). Isi 15 petak selalu tersimpan, jadi tanaman di petak yang terkunci tidak hilang. Ekspansi 2 baru bisa dibeli di dalam game setelah ekspansi 1.
- [Selesai] Harga referensi (`Constants.ReferenceRobux`; harga asli diatur di Creator Dashboard dan dibaca Shop dari Roblox): `PlotExpansion1` 149 Robux, `PlotExpansion2` 299, `SwiftGrowPassId` 249 (2137074755), `RoyalKeeperPassId` 199 (2136783534), `CoinPack` (1.000 Coins, maksimal 4 per minggu) 49, `ShardPack` (1.500 Shards, maksimal 3 per minggu) 79. Keempat Game Pass sudah punya ID; `ProductId` kedua paket masih 0.
- [Selesai] Royal Keeper Pass (tanpa efek pada pertarungan, batas harian, atau waktu tumbuh): WalkSpeed +10% (`RoyalKeeperService`), Auto-Replant (`harvestCrop` di PlotService), dan Quick Menu (Hud). Auto-Replant memakai bibit gratis dari quest (`Profile.Seeds`) lebih dulu, lalu membayar harga bibit seperti biasa; Astral Crown tidak ditanam ulang, dan pemilik pass bisa mematikannya di panel Garden. Kepemilikan pass disimpan `PassOwnership` di server dan dikirim ke client lewat `Constants.PassAttributes`, hanya untuk tampilan.
- [Selesai] Title di atas kepala (`TitleService`, MaxDistance 40), satu per pemain menurut prioritas: Astral Tamer (punya Demi-God), Dungeon Sovereign (pernah mencapai lantai 25), Royal Keeper, Grand Gardener (15 plot), Sprout Patron (Swift Grow Pass). Tombol tampil/sembunyi ada di tab Codex dan disimpan lewat remote `SetPreference`.
- [Selesai] Paket yang telanjur dibayar tanpa lewat server: jika batas mingguan penuh atau PolicyService belum terbaca, paket menjadi titipan di `HeldPurchases` dan cair otomatis (TopupService memeriksa tiap 30 detik), dengan memakai jatah minggu baru. Pemain yang dibatasi PolicyService mendapat pet tetap (`Constants.PurchaseSubstitutes`): Golden Fern Fox untuk paket Coins, Crystal Cinder Mantis untuk paket Shards. Pet pengganti harus tetap `Untradable` dan bertier di bawah Mythic, supaya tidak bisa dijual, ditukar, atau di-fuse menjadi hasil acak. `PurchaseId` dicatat dalam transaksi yang sama, jadi hadiah tidak bisa ganda.
- [Selesai] GachaPanel menampilkan peluang undian berikutnya (pity dan luck) dari `src/shared/Modules/GachaOdds.luau`, modul yang sama dengan yang dipakai server untuk mengundi, untuk telur yang dipilih. Jangan menghitung peluang di tempat lain.
- [Selesai] Kedua syarat wajib sebelum `ProductId` diisi sudah dikerjakan dan lolos simulasi di Roblox Studio. Pembelian dengan Robux asli belum diuji. Pembuat pass otomatis dianggap pemilik, jadi ujinya butuh akun kedua.

## Backlog Pasca-Rilis

- Update 1.1: Pet Equip. Belum dirancang; jangan dikerjakan sebelum rilis kecuali diminta.
- Trade: buka kembali di place terpisah berkapasitas 2 pemain (Reserved Server), lalu ubah `TRADE_ENABLED`. Session lock profil harus dilepas server asal sebelum place itu memuat profil.
- Mining sudah dikeluarkan dari scope. Jangan dirancang atau dikerjakan kecuali diminta lagi.

## Roadmap Update Pasca-Rilis (Fase 5+)

Baru rencana. Jangan dirancang atau dikerjakan sebelum rilis kecuali diminta.

### Fase 5.1: Guild (MVP sosial)

- Tag [GUILD] di atas nama pemain (bersama sistem Title), papan peringkat total lantai dan panen, dan misi mingguan bersama.
- Penyimpanan lintas server yang aman (`DataStoreService` / `MemoryStoreService`) dan moderasi nama lewat `TextService:FilterStringAsync`.

### Fase 5.2: Arena 1v1 (tag-team 3 pet, gaya Genshin/WuWa)

- Ditunda ke pasca-rilis, dalam dua tahap: (1) lawan bayangan, yaitu salinan tim pemain lain yang dimainkan AI di server pemain sendiri; (2) duel langsung di place terpisah berkapasitas 2 pemain. Kontrol manual di bawah berlaku untuk tahap 2.
- Pemain membawa 3 pet: 1 aktif di arena, 2 siap ditukar (quick-swap dengan cooldown sekitar 3 detik).
- Kontrol manual ringan yang ramah ponsel (tombol Swap 1/2/3, Skill, dan Dash/Dodge), server-authoritative.
- Hadiah fokus ke prestise (poin rank, Title Arena, kosmetik), tanpa mengganggu Essence atau Astral Crown.

### Fase 5.3: Guild War / Skirmish 5v5 (1 pet per pemain)

- Pertarungan 5 lawan 5 pemain secara real-time; tiap pemain mengendalikan 1 pet andalan.
- Performa ponsel dijaga: maksimal 10 entitas aktif dengan aset low-poly chibi.

### Catatan balancing PvP

- Mode 1v1 dan 5v5 memakai pengali stat dan efek khusus Arena, terutama untuk skill Demi-God seperti Verdant Dragon dan Eclipse Phoenix. Balancing PvE dungeon lantai 1–25 tidak diubah.

## Template Prompt

Teks di bawah ini hanya contoh prompt, bukan aturan kerja. Status terbaru ada di "Status Proyek".

Fokus hanya pada: [nama file / fungsi, misal: src/server/Services/TopupService.server.luau].
Tugas:
1. [aksi spesifik 1]
2. [aksi spesifik 2]

Batasan:
- Jangan baca, cek ulang, atau refactor file/modul lain yang sudah selesai.
- Edit hanya bagian yang diperlukan.
- Saat cek syntax/build, laporkan hanya status lolos atau pesan error.
- Jawab ringkas dalam bentuk poin.

Perbarui CLAUDE.md tanpa mengubah aturan efisiensi yang sudah ada. Tambahkan poin berikut ke daftar status proyek:

- UI Panel 1 & 2 (Gacha + Inventory, Plot, HUD, notifikasi) selesai dan lolos typecheck, rojo build, serta 28 simulasi klik: src/client/Main.client.luau dan src/client/UI/ (Theme, Kit, Catalog, State, Api, Toast, Dialog, Window, Hud, GachaPanel, InventoryPanel, GardenPanel). Jangan di-refactor ulang.
- Gaya UI: Cozy Warm / Soft Fantasy, bahasa utama Inggris.
- Catatan teknis: nilai refund konversi masih tercatat di dua tempat (FuseService dan teks di InventoryPanel). Saat tahap polishing nanti, pindahkan ke satu sumber di src/shared/Configs/Constants.luau.
- Belum dikerjakan: UI Panel 3 (Trade), UI Panel 4 (Dungeon + Topup), dan tombol Clear Floor khusus Studio (RunService:IsStudio()).

Batasan:
- Jangan ubah file kode apa pun, hanya perbarui CLAUDE.md.
- Laporkan hanya daftar baris yang ditambahkan.

[Tulis tugas/fitur yang ingin dikerjakan di sini]

Setelah selesai mengubah kode:
1. Jalankan cek tipe --!strict dan rojo build (pastikan 0 error).
2. Karena kamu sudah terhubung langsung ke Roblox Studio, lakukan pengujian mandiri di Studio:
   - Jalankan Playtest untuk fitur yang baru dibuat dan cek jendela Output (pastikan tidak ada error merah atau warning kuning baru).
   - Lakukan siklus Play -> Stop -> Play (dengan UseDataStoreInStudio aktif) jika perubahan menyentuh data pemain/profil, untuk memastikan persistensi di PlayerSave_v1_Studio tetap utuh.
   - Jika menyentuh UI, cek tampilan di ukuran layar desktop serta ponsel (tegak dan mendatar).
3. Laporkan ringkasan hasil uji di Studio (termasuk log penting jika ada) sebelum melakukan commit di branch main tanpa push.

# Map pulau melayang Roblox

Proyek ini membangun blockout (layout Part polos) map Roblox lewat MCP Roblox Studio.
Gambar acuan: `referensi.png`. Jawab dalam bahasa Indonesia.

## Aturan

- `BuildLayout.luau` adalah satu-satunya sumber layout. Ubah file ini dulu, lalu jalankan seluruh isinya di Studio dengan `execute_luau`. Jangan menggeser Part langsung di Studio.
- Jalankan hanya dalam mode Edit, bukan saat Play. Cek dulu dengan `get_studio_state`.
- Setiap tool Studio butuh `studio_id`; ambil dari `list_roblox_studios`. Jika ada lebih dari satu Studio terbuka, tanya dulu mana yang dipakai.
- Script menghapus dan membuat ulang `Workspace.MapBlockout`. Jangan menghapus atau mengubah objek lain di Workspace tanpa izin.
- Tahap ini hanya Part polos. Jangan memasukkan aset Toolbox, membuat mesh, atau menambah efek kecuali diminta.

## Koordinat

- 1 satuan = 1 stud. Karakter tingginya sekitar 5 stud.
- +X timur, -Z utara (arah arena), Y = 0 permukaan rumput.
- Pusat plaza di (0, 0, 0). Posisi area ada di tabel `POS`, bentuk pulau di `ISLAND`, jalan di `PATHS`.
- Jika sebuah area di `POS` dipindah, sesuaikan juga jalan, pagar, pohon, dan lingkaran pulau di dekatnya.

## Setelah setiap perubahan

1. Jalankan script, lalu baca `get_console_output`. Harus muncul `[BuildLayout] Selesai` tanpa error.
2. Ambil `screen_capture` dan bandingkan dengan `referensi.png`.
3. Periksa: semua objek berada di atas pulau, jalan tersambung ke plaza, pintu dan jembatan tidak terhalang.
4. Laporkan singkat apa yang berubah dan apa yang belum cocok.
