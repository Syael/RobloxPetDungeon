# Naming Sheet: Pet Dungeon Farm: Repeat

Acuan nama resmi area, bangunan, NPC, bibit, mata uang, dan file aset. Teks yang dilihat pemain memakai bahasa Inggris.

- Koordinat dalam stud: +X timur, -Z utara, Y = 0 permukaan rumput.
- Sumber koordinat map: tabel `POS` di `BuildLayout.luau`. Posisi NPC, gerbang, dan Model bangunan (`Workspace.Hub`) hanya tersimpan di place Studio.
- Jika koordinat di sumbernya berubah, perbarui juga file ini.
- **Nama resmi** dipakai di teks game dan dokumen. **Nama Model** dipakai kode dan skrip, jadi jangan diganti sendiri-sendiri.

## 1. Area Hub

| Nama resmi | Koordinat pusat (X, Y, Z) | Nama Model | Keterangan |
|---|---|---|---|
| Town Plaza | (0, 0, 0) | `MapBlockout.Plaza` | Yggdrasil (`MapBlockout.YggdrasilSlot`) dan titik spawn |
| Magic Circle | (0, 0, 116) | Bagian dari `MapBlockout.AlchemyShop` | Tengah perempatan. **Terkunci, jangan dipindah** |
| Dungeon Gate | (0, 0, 176) | `Hub["Dungeon Portal"]` | Ujung selatan, segaris dengan Yggdrasil |
| Arena | (0, 0, -230) | `MapBlockout.Arena` | Ujung utara, lewat jembatan |
| Garden | (-130, 0, 20) | `MapBlockout.Farm` | 15 petak, `PlotIndex` 1–15 |
| Seed Store | (-125, 0, -35.7) | `Hub.BLD_SeedStore` | Kios Marrow, lihat bagian 2 |
| Expansion Plot | (-112, 0, -107) | `MapBlockout.ExpansionPlot` | Kavling cadangan, kini berisi taman `ExpansionPlotGarden` dengan air mancur `PROP_Fountain` di tengahnya |

## 2. Bangunan

| Nama resmi | Koordinat kavling (X, Y, Z) | Kavling di `MapBlockout` | Model di `Workspace.Hub` | Ukuran (L x T x D) | Pintu | Titik teleport (X, Z) | NPC |
|---|---|---|---|---|---|---|---|
| Alchemy Shop | (62, 0, 116) | `AlchemyShop` (56 x 48) | `BLD_AlchemyShop` (62, 0.4, 116) | 51,1 x 84 x 42,5 | -X | (52, 116) | Vespera |
| Seedkeeper's House | (-92, 0, 116) | `PlayerHome` (42 x 32) | `BLD_SeedkeepersHouse` (-94.7, 0.4, 116) | 38 x 22,3 x 27,5 | -Z | (-92, 96) | - |
| Egg Shop | (115, 0, -50) | `EggShop` (48 x 36) | `BLD_EggShop` (115, 0.4, -50) | 44,2 x 30 x 32,7 | +Z | (115, -38.6) | Pipo |
| Seed Store | (-125, 0, -35.7) | `Farm.SeedStoreLot` (24 x 20) | `BLD_SeedStore` (-125, 0, -35.7) | 19,1 x 22,5 x 16,6 | Meja +Z | (-125, -21.5) | Marrow |
| Adventurer Board | (-30, 0, 116) | `AdventurerBoard` | `MapBlockout.BLD_AdventurerBoard` | - | +X | (-16, 116) | Toma |

- Seedkeeper's House adalah rumah pemain.
- "Adventurer Board" ditulis dengan spasi di teks game, dan `AdventurerBoard` tanpa spasi di kode.

## 3. NPC

Semua NPC ada di `Workspace.NPCs`, setinggi 5,6 stud. Koordinat adalah posisi pivot di telapak kaki.

| Nama resmi | Label di game | Nama Model | Koordinat (X, Y, Z) | Menghadap | Prompt | Lokasi |
|---|---|---|---|---|---|---|
| Toma | Toma [Quest Master] | `NPC_QuestMaster_Toma` | (-24, 0.5, 116) | +X | View Quests | Depan Adventurer Board |
| Vespera | Vespera [Alchemy Shop] | `NPC_Alchemist_Vespera` | (65, 3.58, 116) | -X | Mix Potion | Dalam Alchemy Shop |
| Kael | Kael [Arena Guide] | `NPC_Gladiator_Kael` | (0, 1.3, -225.5) | +Z | Open Arena | Panggung Arena |
| Pipo | Pipo [Egg & Gacha Keeper] | `NPC_Pets_Pipo` | (115, 2.95, -43) | +Z | Open Pets | Teras Egg Shop |
| Marrow | Marrow [Seed Store] | `NPC_Seeds_Marrow` | (-125, 1.8, -34) | +Z | Buy Seeds | Di dalam Seed Store, di atas pijakan di belakang meja |
| Lumi | Lumi [Game Guide] | `NPC_Guide_Lumi` | (0, 0.6, 34) | +Z | Talk | Town Plaza |

- Label di game sama untuk teks di atas kepala (`NameTag`, dua baris: nama lalu peran) dan `ObjectText` prompt (satu baris).
- Nama Model dipakai `npcActions` di `src/client/Main.client.luau`, `NpcName` di `PotionCatalog` dan `LoginCatalog`, `Npcs` di `QuestCatalog`, serta `EntryNpc` di `AreaCatalog`. Jika diganti di satu tempat saja, prompt NPC berhenti bekerja.

## 4. File aset

### Pola nama

`<Jenis>_<Nama>[_<Varian>].<ekstensi>`

- Hanya huruf A–Z, angka, dan garis bawah. Tanpa spasi, tanda kutip, atau tanda kurung.
- `<Nama>` dan `<Varian>` memakai PascalCase berbahasa Inggris.
- Jangan pakai akhiran seperti `final`, `new`, atau `v2`; riwayat versi disimpan Git.

| Jenis | Untuk | Preset skrip | Contoh |
|---|---|---|---|
| `NPC` | Karakter NPC | `npc` | `NPC_QuestMaster_Toma.fbx` |
| `PET` | Pet, memakai Id di `PetCatalog` | `pet` | `PET_JadeTurtle.fbx` |
| `MON` | Monster dan boss dungeon | `monster` | `MON_GloomSlime.fbx` |
| `BLD` | Bangunan | `building` | `BLD_EggShop.glb` |
| `PROP` | Benda dan dekorasi | `prop` | `PROP_HayBale.fbx`, `PROP_Yggdrasil.glb` |
| `UI` | Ikon UI, dengan pola `UI_<Kelompok>_<Id>` | - | `UI_Seed_CommonSeed.png` |

Khusus NPC, polanya `NPC_<Peran>_<Nama>`:

| NPC | Nama file |
|---|---|
| Toma | `NPC_QuestMaster_Toma` |
| Vespera | `NPC_Alchemist_Vespera` |
| Kael | `NPC_Gladiator_Kael` |
| Pipo | `NPC_Pets_Pipo` |
| Marrow | `NPC_Seeds_Marrow` |
| Lumi | `NPC_Guide_Lumi` |

Nama file, nama Model di Studio, dan nama di kode sama untuk semua NPC dan bangunan.

| Folder | Isi |
|---|---|
| `assets/glb` | Mesh dan tekstur bangunan dalam `.glb`; pertahankan formatnya |
| `assets/fbx` | Hasil ekspor skrip pembersih |
| `assets/rbxm` | Cadangan Model lengkap dari Studio (collision, socket, dan `HitFrame`) |
| `assets/icons` | Ikon UI, PNG 512 x 512 transparan |

### Tekstur

Dibuat otomatis oleh skrip di folder `<nama file>_textures/`.

| Akhiran | Isi | Slot SurfaceAppearance |
|---|---|---|
| `_color.png` | Warna | `ColorMap` |
| `_normal.png` | Detail permukaan | `NormalMap` |
| `_roughness.png` | Kekasaran | `RoughnessMap` |
| `_metalness.png` | Logam | `MetalnessMap` |

### Alur file

1. Ganti nama file mentah dari Tripo AI sesuai pola di atas, misalnya `NPC_Gladiator_Kael.glb`. Nama hasil mengikuti nama file ini.
2. Jalankan `tools/blender/cleanup_tripo_for_roblox.py` dengan `--output assets/fbx`.
3. Impor FBX ke Studio, lalu lengkapi sesuai "Standar aset" di `CLAUDE.md` (`RootAnchor`, 4 socket, `HitFrame`).

## 5. Nama di World Map

Daftar tujuan di `src/client/WorldMapUI.client.luau`. Beberapa memakai nama NPC atau nama singkat; ini disengaja.

| Teks di World Map | Nama resmi |
|---|---|
| Town Plaza | Town Plaza |
| Garden & Marrow [Seed Store] | Garden dan Seed Store |
| Home | Seedkeeper's House |
| Pipo [Egg & Gacha Keeper] | Egg Shop |
| Alchemy Shop | Alchemy Shop |
| Adventurer Board | Adventurer Board |
| Dungeon Gate | Dungeon Gate |
| Arena | Arena |

## 6. Bibit

Sumber: `src/shared/SeedCatalog.luau`. Id tersimpan di data pemain, jadi jangan diubah.

| Id | Nama resmi | Tier | Ikon |
|---|---|---|---|
| `StarterSprout` | Starter Sprout | Common | `UI_Seed_StarterSprout.png` |
| `CommonSeed` | Meadow Sprout | Common | `UI_Seed_CommonSeed.png` |
| `UncommonSeed` | Breeze Clover | Uncommon | `UI_Seed_UncommonSeed.png` |
| `RareSeed` | Azure Bud | Rare | `UI_Seed_RareSeed.png` |
| `MythicSeed` | Spore Lotus | Mythic | `UI_Seed_MythicSeed.png` |
| `AncientSeed` | Sunrelic Seed | Ancient | `UI_Seed_AncientSeed.png` |
| `DemiGodRitualSeed` | Astral Crown | Demi-God | `UI_Seed_DemiGodRitualSeed.png` |

## 7. Mata uang

| Nama resmi | Warna | Ikon |
|---|---|---|
| Coins | Emas | `UI_Currency_Coins.png` |
| Essence | Hijau toska | `UI_Currency_Essence.png` |
| Shards | Ungu | `UI_Currency_Shards.png` |

Asset ID ikon hanya ditulis di `src/client/UI/SeedIcon.luau` dan `src/client/UI/CurrencyIcon.luau`.
