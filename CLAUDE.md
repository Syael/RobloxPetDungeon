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
- **Palet hub dan kebun:** hijau rumput cerah, kayu hangat, krem, langit pastel.
- **Palet dungeon:** batu abu-abu hangat dan biru-ungu lembut, dengan cahaya kristal hangat atau emas.
- **Performa:** low sampai mid poly, animasi idle sederhana, hitbox NPC tidak solid.
- **Gaya UI:** Cozy Warm / Soft Fantasy, teks bahasa Inggris.

### Daftar aset NPC

| NPC | Peran | Wujud | Status |
|---|---|---|---|
| Lumi (`NPC_Guide_Lumi`) | Daily Quests dan Login 7 Hari | Roh Tunas Bercahaya hijau zamrud, membawa lentera kecil dari kayu dan emas serta tas selempang berisi gulungan misi | Terpasang sebagai "Lumi [Game Guide]" dengan prompt "Talk"; membuka LumiPanel (Login 7 Hari dan quest harian) |
| Marrow (`NPC_Seeds_Marrow`) | Bibit, di kios kebun | Petani bertopi jerami dengan celemek hijau | Terpasang sebagai "Marrow [Seed Store]" dengan prompt "Buy Seeds", yang membuka pemilih bibit di panel Garden |
| Pipo (`NPC_Pets_Pipo`) | Pet, di teras Egg Shop | Bertopi badut merah muda dengan rompi biru | Terpasang sebagai "Pipo [Egg & Gacha Keeper]" dengan prompt "Open Pets", yang menawarkan Gacha atau tab Pets. Tekstur wajah rusak (area mata pecah), perlu diekspor ulang dari Tripo AI |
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
- Ritual Demi-God aktif di PlotService: `DemiGodRitualSeed` (Astral Crown) siap dipanen setelah 24 jam penuh dan melewati Rain, Sunburst, dan SporeNight selama pemiliknya ada di server. Waktunya tidak bisa dipercepat (cuaca, pass, Dew Drop, Chrono Dew). Hasil panen murni 35% Demi-God / 65% Ancient, tanpa pity. Progres disimpan di `Plot.RitualSteps` (gabungan bit di `SeedCatalog.RitualCheckpoints`).
- Penyimpanan: satu DataStore `PlayerSave_v1` (`player_<UserId>` dan `trade_<id>`), `SchemaVersion` 9 (versi 3: `DailyCoinsEarned` dan `DailyCoinDay`; versi 4: `WeeklyCoinPacksBought` dan `WeeklyShardPacksBought`; versi 5: `DailyShardsEarned`, `WeeklyMythicsReceived`, dan `HighestFloor`; versi 6: `ShowTitle` dan `AutoReplant`; versi 7: `HeldPurchases`; versi 8: `Seeds`, `Quests`, `Buffs`, dan `HubReturn`; versi 9: `Login`).
- Ritual Demi-God (harga, batas 1 aktif, progres cuaca, panen, tampilan desktop dan ponsel) sudah diuji di Roblox Studio.
- [Selesai] Persistensi Play -> Stop -> Play di `PlayerSave_v1_Studio` sudah diuji di place yang di-publish (privat): seluruh profil termasuk `RitualSteps` utuh, dan lantai dungeon kembali ke 0.
- Dungeon (3 wave, boss lantai 5, keluar, dan kalah) serta panel Team dan Dungeon di desktop dan ponsel sudah diuji di Roblox Studio. Gacha, Fuse, Trade, dan Shop baru diuji lewat simulasi.
- Saldo (Coins, Essence, Shards) ada di bar atas Roblox (`ScreenInsets.TopbarSafeInsets`), supaya tidak tertutup daftar pemain bawaan. Nama mata uang selalu tampil utuh.
- Ikon mata uang: sumbernya `assets/icons/UI_Currency_Coins.png`, `UI_Currency_Essence.png`, dan `UI_Currency_Shards.png` (512 x 512, transparan), dengan warna tetap: Coins emas, Essence hijau toska, Shards ungu. Semua ikon dibuat lewat `src/client/UI/CurrencyIcon.luau` (HUD, Shop, Quest, Alchemy Shop, dan hadiah Dungeon), jadi jangan menulis Asset ID di tempat lain.
  - [Selesai] Ketiga gambar dan ketujuh ikon bibit sudah diunggah; ID-nya ada di `IMAGES` (`CurrencyIcon.luau` dan `SeedIcon.luau`). Yang diunggah adalah gambar asli 1024 x 1024 bermargin, bukan PNG di `assets/icons/`, jadi `X`, `Y`, dan `Size` memotong marginnya. Hitung ulang ketiganya jika gambar diunggah ulang.
- Teleport dari peta memindahkan kamera lewat `moveCamera` di `src/client/WorldMapUI.client.luau` (CameraType menjadi Scriptable selama dua frame). Jangan dihapus: tanpa itu, kamera ponsel berputar sampai sekitar 60 derajat setelah teleport jauh.
- Ikon bibit: `assets/icons/UI_Seed_<Id bibit>.png` (512 x 512, transparan), satu untuk tiap bibit di `SeedCatalog`. Semua dibuat lewat `src/client/UI/SeedIcon.luau` (pemilih bibit Marrow, daftar plot, detail tanaman, dan hadiah quest).
  - Isi gambar mengikuti nama bibit di game: `StarterSprout` Starter Sprout, `CommonSeed` Meadow Sprout, `UncommonSeed` Breeze Clover, `RareSeed` Azure Bud, `MythicSeed` Spore Lotus, `AncientSeed` Sunrelic Seed, `DemiGodRitualSeed` Astral Crown.
- Ekonomi bibit (harga Essence, nama botani, waktu tumbuh 12/24 jam, dan peluang 35%/65%) sudah diuji di Roblox Studio, di desktop dan ponsel.
- Ekonomi Coins (harga, hadiah lantai, jual pet, batas harian, dan migrasi data versi 2 ke 3) sudah diuji di Roblox Studio, termasuk Play -> Stop -> Play.
- Trade 2 pemain (tukar, batal, konfirmasi bersamaan, keluar di tengah trade) dan pembatasan PolicyService sudah diuji di Roblox Studio dengan 2 client lokal. Trade dengan DataStore asli belum diuji. Client lokal Studio selalu berumur akun 0 hari, jadi untuk menguji trade turunkan `TradeMinAccountAge` sementara.
- **Keputusan arsitektur kebun:** pulau pribadi solo, 1 server = 1 pemain (Max Players = 1). Tidak ada 15 area kebun terpisah atau kebun bersama yang dirender di client. Area kebun di pulau berisi 15 petak (5 x 3, atribut `PlotIndex` 1–15, sama dengan `Constants.MaxUnlockedPlots`), dan ke depannya pemain bisa menjelajah, membangun, dan mendekorasi kebunnya sendiri.
- [Selesai] Penerapan keputusan itu: Max Players place ini di Roblox dan `Constants.MaxPlots` (jumlah pemain per server) sama-sama 1. Keduanya harus selalu sama. Jumlah petak tanam diatur terpisah lewat `Constants.MaxUnlockedPlots` (15).
- Petak kebun di map menampilkan data plot pemain (`src/client/GardenPlots.luau`, tag `GardenPlot`): terkunci, kosong, 3 tahap tumbuh, dan siap panen. Bentuknya masih Part polos, dibuat di client.
- Masuk dungeon hanya lewat gerbang (`src/client/DungeonPortal.luau`, tag `DungeonPortal`): prompt "Enter Dungeon" atau berjalan menembus cahayanya. Gerbangnya di (0, 0, 176), di ujung selatan pulau pada sumbu plaza (X = 0), menghadap lurus ke air mancur (0, 0, 0) lewat satu jalan batu (`PortalRoad`). Jalan itu diapit Alchemy Shop milik Vespera (`MapBlockout.AlchemyShop`, 62, 0, 116) di timur dan `AdventurerBoard` (-30, 0, 116) di barat. Lingkaran sihir di (0, 0, 116), tepat di tengah perempatan, sudah final: jangan dipindah. Gambar `Bundaran perempatan.jpeg` menjadi acuan letak lingkaran, tetapi tidak lagi untuk Vespera dan gazebo. Modelnya (`Workspace.Hub["Dungeon Portal"]`) hanya ada di Studio, jadi pindahkan terpisah jika `POS.Portal` di `BuildLayout.luau` berubah. Tombol Dungeon di menu hanya tampil selama run berjalan.
- `MapBlockout.AdventurerBoard` (-30, 0, 116), pengganti gazebo, adalah pos quest sekali klaim, serta Weekly Quest dan Event nanti: papan kayu selebar 15,9 stud yang menghadap lingkaran sihir. Toma [Quest Master] (`Workspace.NPCs.NPC_QuestMaster_Toma`, tinggi 5,6 stud, skala mesh 5,6) berdiri di `QuestNpcSpot` (-24, 0.5, 116) menghadap lingkaran sihir, dan teleport "Adventurer Board" mendarat di (-16, 116) menghadap Toma. Fitur quest dasarnya sudah ada (lihat Fase 3). Quest harian ada di Lumi.
- Rumah pemain, Seedkeeper's House (`Workspace.Hub.BLD_SeedkeepersHouse`), sudah terpasang dan lolos uji di Roblox Studio (jalan masuk dan keluar, collision, kamera, teleport "Home"). Ukurannya 38 x 22,27 x 27,53 stud (7.996 tris, skala 1) di (-94.7, 0.4, 116), rotasi 0, pintu menghadap -Z ke jalan dan kebun. Kavlingnya 42 x 32 (`MapBlockout.PlayerHome`), dengan tangga segaris jalan di X = -92.
  - Model beserta `RootAnchor`, 4 socket, `HitFrame`, dan collision-nya hanya ada di Studio, jadi pindahkan terpisah jika `POS.Home` di `BuildLayout.luau` berubah. File sumber di `assets/fbx/` hanya berisi mesh dan tekstur.
  - Mesh-nya `CanCollide = false`; collision memakai Part `Collision*`. Jangan pakai collision otomatis dari mesh, karena lantainya menjadi miring dan pintunya tertutup sebagian. Lima Part `CollisionWall*` sengaja buram dan tersembunyi di dalam tebal dinding, supaya kamera tidak menembus rumah. Atap tanpa collision.
  - [Belum] Fungsi rumah: bagian dalamnya masih kosong dan belum ada interaksi.
- Alchemy Shop (`Workspace.Hub.BLD_AlchemyShop`, Alchemist Tower) sudah terpasang dan lolos uji di Roblox Studio (jalan masuk dan keluar, collision, kamera, prompt, titik teleport), termasuk tampilan ponsel di simulator. Ukurannya 51,1 x 42,5 x 84 stud di (62, 0.4, 116), pintu menghadap lingkaran sihir (-X). Kavlingnya 56 x 48 (`ShopLot` di `MapBlockout.AlchemyShop`), dan lantai dalamnya di Y = 3,58.
  - Model beserta `RootAnchor`, 4 socket, `HitFrame`, dan collision-nya hanya ada di Studio, jadi pindahkan terpisah jika `POS.AlchemyShop` di `BuildLayout.luau` berubah. Mesh-nya `CanCollide = false`; collision memakai Part `Collision*`. Lima `CollisionWall*`, `CollisionCorner*`, `CollisionDoorLintel`, dan `CollisionCeiling` sengaja buram dan tersembunyi di dalam tebal dinding, supaya kamera tidak menembus menara. Atap tanpa collision.
  - Vespera (65, 3.58, 116) berdiri di ruang dalam dan menghadap pintu. Prompt-nya ada di Attachment `PromptPoint` 4 stud di depannya (jarak 12), jadi terjangkau mulai dari teras. Teleport "Alchemy Shop" mendarat di (52, 116), di teras depan pintu.
  - Penerangannya 2 lampu botol ramuan di pilar kiri dan kanan pintu (ungu dan biru toska, SpotLight ke teras), dibuat di `BuildLayout.luau`. Jangan pakai lentera hangat di sini.
  - [Belum] Tekstur dan mesh `Workspace.Hub.BLD_AlchemyShop` (51,1 x 42,5 x 84 stud) masih versi sementara: impor mentah dari Tripo AI, 19.999 tris (batas 8.000), dengan tekstur sumber 1024 px (sekitar 7 piksel per stud), jadi buram dari dekat. UV tidak melar. Re-bake saja tidak menambah detail; perlu ekspor ulang dari Tripo dengan tekstur minimal 2K, lalu dibersihkan dan diekspor sebagai `.glb` setinggi 84 stud. Jangan impor `assets/glb/BLD_AlchemyShop.glb` yang sekarang, karena tingginya masih 56 stud.
- Egg Shop (`Workspace.Hub.BLD_EggShop`) sudah terpasang dan lolos uji di Roblox Studio (jalan masuk dan keluar, collision, kamera, prompt, titik teleport, serta tampilan ponsel di simulator). Ukurannya 44,2 x 30 x 32,7 stud (8.000 tris, skala 1, tekstur 2048 px) di (115, 0.4, -50), pintu menghadap jalan (+Z). Kavlingnya 48 x 36 (`ShopLot` di `MapBlockout.EggShop`), dan terasnya di Y = 2,97.
  - Model beserta `RootAnchor`, 4 socket, `HitFrame`, dan collision-nya hanya ada di Studio, jadi pindahkan terpisah jika `POS.EggShop` di `BuildLayout.luau` berubah. File sumber di `assets/glb/BLD_EggShop.glb` hanya berisi mesh dan tekstur.
  - Mesh-nya `CanCollide = false`; collision memakai Part `Collision*`. `CollisionWall*`, `CollisionRoom*`, `CollisionDoorLintel`, dan `CollisionCeiling` sengaja buram dan tersembunyi di dalam tebal dinding, supaya kamera tidak menembus bangunan. Atap tanpa collision.
  - Pipo (122.5, 2.95, -39.2) berdiri di teras, di samping pintu. Teleport "Pipo [Egg & Gacha Keeper]" mendarat di (115, -38.6) menghadap Pipo.
  - [Belum] Ruang dalamnya masih kosong dan gelap.
- Kavling cadangan (-112, 0, -107) di belakang kios Marrow diisi taman sementara, satu Model `MapBlockout.ExpansionPlotGarden`. Untuk membangun di sana, hapus bagian "TAMAN SEMENTARA" di `BuildLayout.luau`.
- **Trade ditunda ke pasca-rilis**, karena butuh 2 pemain di server yang sama. Tombol dan panelnya dimatikan lewat `TRADE_ENABLED` di `src/client/Main.client.luau`; kode UI dan TradeService tetap ada. Nanti memakai place terpisah berkapasitas 2 pemain.
- **Fase 3** sudah diuji di Roblox Studio (desktop, ponsel, dan Play -> Stop -> Play). Angka hadiah, harga, dan durasi masih nilai sementara.
  - Bibit gratis (`Profile.Seeds`) hanya didapat dari quest dan Login 7 Hari, dan dipakai sebelum membayar. Membeli bibit tetap langsung saat menanam.
  - Jarak diperiksa server lewat `Modules/Proximity.luau`: tanam, panen, dan speedup dalam `Constants.GardenRange` dari petak terdekat; quest, ramuan, teleport, dan memulai run dungeon (dari Part bertag `DungeonPortal`) dalam `Constants.InteractRange`.
  - Quest: daftar di `QuestCatalog`, remote `AcceptQuest` dan `ClaimQuest`. Progres hanya dicatat server (`ProfileStore.ReportQuestEvent` dan `CompleteFloor`). Coins quest harian ikut batas harian; quest sekali klaim dibayar penuh di luar batas itu. NPC pemberi tiap quest ada di field `NpcName`: Lumi untuk harian, Toma untuk sekali klaim.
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
- [Selesai] Harga Gacha 250 Coins. Harga bibit: Meadow Sprout (`CommonSeed`) 50 Coins, Breeze Clover (`UncommonSeed`) 200 Coins, Azure Bud (`RareSeed`) 900 Coins, Spore Lotus (`MythicSeed`) 4 Essence, Sunrelic Seed (`AncientSeed`, 12 jam) 8 Essence, Astral Crown (`DemiGodRitualSeed`) 12 Essence. Id bibit tersimpan di data pemain, jadi jangan diubah.
- [Selesai] Di ponsel mendatar, kotak stat di tab Pets dan Team pindah ke samping kartu (`layoutSkill` di InventoryPanel).
- [Selesai] `PolicyGuard` (server) memeriksa PolicyService saat pemain masuk dan mengisi atribut Player `GachaRestricted` dan `TradeRestricted` (`Constants.PolicyAttributes`). Gacha ditolak dengan `GachaRestricted`. Trade ditutup seluruhnya bagi pemain yang dibatasi, karena asal pet (Coins gratis atau Robux) tidak dicatat. Selama PolicyService gagal menjawab, Gacha dan Trade tetap terbuka, tetapi Coins dan Shards belum bisa dibeli (`CurrencyPurchaseAllowed` kosong); pemeriksaan diulang terus.
- [Selesai] Batas pembelian per siklus mingguan (`WeeklyResetAt`, sama dengan Essence): 4 paket Coins (`Constants.WeeklyCoinPackCap`) dan 3 paket Shards (`Constants.WeeklyShardPackCap`). TopupService menolak jendela beli jika batas tercapai (`WeeklyPackLimit`), pemain dibatasi (`PurchaseRestricted`), atau kebijakan belum terbaca (`PolicyUnknown`). Receipt yang sudah dibayar lewat jalan lain tetap diselesaikan (lihat titipan di bawah), karena Roblox tidak mengembalikan Robux-nya. Bibit Coins dan Fuse tetap terbuka bagi pemain yang dibatasi, dengan mata uang dari bermain. Semua `ProductId` masih 0.
- [Selesai] Harga referensi (`Constants.ReferenceRobux`; harga asli diatur di Creator Dashboard dan dibaca Shop dari Roblox): `PlotExpansion1` 149 Robux, `PlotExpansion2` 299, `SwiftGrowPassId` 249, `RoyalKeeperPassId` 199, `CoinPack` (1.000 Coins, maksimal 4 per minggu) 49, `ShardPack` (1.500 Shards, maksimal 3 per minggu) 79. Semua ID masih 0.
- [Selesai] Royal Keeper Pass (tanpa efek pada pertarungan, batas harian, atau waktu tumbuh): WalkSpeed +10% (`RoyalKeeperService`), Auto-Replant (`harvestCrop` di PlotService), dan Quick Menu (Hud). Auto-Replant memakai bibit gratis dari quest (`Profile.Seeds`) lebih dulu, lalu membayar harga bibit seperti biasa; Astral Crown tidak ditanam ulang, dan pemilik pass bisa mematikannya di panel Garden. Kepemilikan pass disimpan `PassOwnership` di server dan dikirim ke client lewat `Constants.PassAttributes`, hanya untuk tampilan.
- [Selesai] Title di atas kepala (`TitleService`, MaxDistance 40), satu per pemain menurut prioritas: Astral Tamer (punya Demi-God), Dungeon Sovereign (pernah mencapai lantai 25), Royal Keeper, Grand Gardener (15 plot), Sprout Patron (Swift Grow Pass). Tombol tampil/sembunyi ada di tab Codex dan disimpan lewat remote `SetPreference`.
- [Selesai] Paket yang telanjur dibayar tanpa lewat server: jika batas mingguan penuh atau PolicyService belum terbaca, paket menjadi titipan di `HeldPurchases` dan cair otomatis (TopupService memeriksa tiap 30 detik), dengan memakai jatah minggu baru. Pemain yang dibatasi PolicyService mendapat pet tetap (`Constants.PurchaseSubstitutes`): Golden Fern Fox untuk paket Coins, Crystal Cinder Mantis untuk paket Shards. Pet pengganti harus tetap `Untradable` dan bertier di bawah Mythic, supaya tidak bisa dijual, ditukar, atau di-fuse menjadi hasil acak. `PurchaseId` dicatat dalam transaksi yang sama, jadi hadiah tidak bisa ganda. Ekspansi plot yang dibeli saat plot sudah maksimal diganti Shards (`Constants.MaxedPlotShards`: 3.000 untuk `PlotExpansion1`, 6.000 untuk `PlotExpansion2`) dengan aturan yang sama.
- [Selesai] GachaPanel menampilkan peluang undian berikutnya (pity dan luck) dari `src/shared/Modules/GachaOdds.luau`, modul yang sama dengan yang dipakai server untuk mengundi. Jangan menghitung peluang di tempat lain.
- [Selesai] Kedua syarat wajib sebelum `ProductId` diisi sudah dikerjakan dan lolos simulasi di Roblox Studio. Pembelian dengan Robux asli belum diuji, karena semua ID masih 0.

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

Fokus hanya pada: [nama file / fungsi, misal: src/server/TopupService.server.luau].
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
- Catatan teknis: nilai refund konversi masih tercatat di dua tempat (FuseService dan teks di InventoryPanel). Saat tahap polishing nanti, pindahkan ke satu sumber di src/shared/Constants.luau.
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
