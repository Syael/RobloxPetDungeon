# Naming Sheet: Pet Dungeon Farm: Repeat

Acuan nama resmi area, bangunan, NPC, dan file aset 3D. Teks yang dilihat pemain memakai bahasa Inggris.

- Koordinat dalam stud: +X timur, -Z utara, Y = 0 permukaan rumput.
- Sumber koordinat map: tabel `POS` di `BuildLayout.luau`. Posisi NPC dan gerbang hanya tersimpan di place Studio.
- Jika koordinat di sumbernya berubah, perbarui juga file ini.
- **Nama resmi** dipakai di teks game dan dokumen. **Nama Model** dipakai kode dan skrip, jadi jangan diganti sendiri-sendiri.

## 1. Area Hub

| Nama resmi | Koordinat pusat (X, Y, Z) | Nama Model | Keterangan |
|---|---|---|---|
| Town Plaza | (0, 0, 0) | `MapBlockout.Plaza` | Air mancur dan titik spawn |
| Magic Circle | (0, 0, 116) | Bagian dari `MapBlockout.AlchemyShop` | Tengah perempatan. **Terkunci, jangan dipindah** |
| Dungeon Gate | (0, 0, 176) | `Hub["Dungeon Portal"]` | Ujung selatan, segaris dengan air mancur |
| Arena | (0, 0, -230) | `MapBlockout.Arena` | Ujung utara, lewat jembatan |
| Garden | (-130, 0, 20) | `MapBlockout.Farm` | 15 petak, `PlotIndex` 1–15 |
| Seed Stall | (-125, 0, -43) | Bagian dari `MapBlockout.Farm` | Kios Marrow |
| Expansion Plot | (-112, 0, -107) | `MapBlockout.ExpansionPlot` | Kavling cadangan, kini berisi taman sementara `ExpansionPlotGarden` |

## 2. Bangunan

| Nama resmi | Koordinat pusat (X, Y, Z) | Nama Model | Titik teleport (X, Z) | NPC |
|---|---|---|---|---|
| Alchemy Shop | (62, 0, 116) | `MapBlockout.AlchemyShop` | (52, 116) | Vespera |
| Seedkeeper's House | (-92, 0, 116) | `MapBlockout.PlayerHome` | (-92, 96) | - |
| Adventurer Board | (-30, 0, 116) | `MapBlockout.AdventurerBoard` | (-16, 116) | Toma |
| Egg Shop | (115, 0, -50) | `MapBlockout.EggShop` | (113, -30) | Pipo |

- Seedkeeper's House adalah rumah pemain. Saat ini baru berupa kavling 28 x 28 stud.
- "Adventurer Board" ditulis dengan spasi di teks game, dan `AdventurerBoard` tanpa spasi di kode.

## 3. NPC

Semua NPC ada di `Workspace.NPCs`, setinggi 5,6 stud. Koordinat adalah posisi pivot di telapak kaki.

| Nama resmi | Label di game | Nama Model | Koordinat (X, Y, Z) | Menghadap | Prompt | Lokasi |
|---|---|---|---|---|---|---|
| Toma | Toma [Quest Master] | `NPC_QuestMaster_Toma` | (-24, 0.5, 116) | +X | View Quests | Depan Adventurer Board |
| Vespera | Vespera [Alchemist] | `Vespera` | (62, 1, 116) | -X | Mix Potion | Dalam Alchemy Shop |
| Kael | Kael [Gladiator] | `Kael` | (0, 1.3, -225.5) | +Z | Open Arena | Panggung Arena |
| Pipo | Pipo [Pets] | `Pipo` | (115, 0, -38) | +Z | Open Pets | Depan Egg Shop |
| Marrow | Marrow [Seeds] | `Marrow` | (-125, 0, -34) | +Z | Buy Seeds | Depan Seed Stall |
| Lumi | Lumi [Guide] | `Lumi` | (0, 0.6, 34) | +Z | Talk | Town Plaza |

Nama Model NPC dipakai `npcActions` di `src/client/Main.client.luau`. Jika diganti di satu tempat saja, prompt NPC berhenti bekerja.

## 4. File aset 3D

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
| `BLD` | Bangunan | `prop` | `BLD_AlchemyShop.fbx` |
| `PROP` | Benda dan dekorasi | `prop` | `PROP_HayBale.fbx` |

Khusus NPC, polanya `NPC_<Peran>_<Nama>`:

| NPC | Nama file |
|---|---|
| Toma | `NPC_QuestMaster_Toma` |
| Vespera | `NPC_Alchemist_Vespera` |
| Kael | `NPC_Gladiator_Kael` |
| Pipo | `NPC_Pets_Pipo` |
| Marrow | `NPC_Seeds_Marrow` |
| Lumi | `NPC_Guide_Lumi` |

Nama file tidak mengubah nama Model di Studio. Setelah impor, Model tetap memakai nama di bagian 3.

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

## 5. Nama di game yang belum seragam

Kode game belum diubah. Nama berikut masih berbeda dari nama resmi di atas.

| Tempat | Sekarang | Nama resmi |
|---|---|---|
| World Map | TownPlaza & HubSpawn | Town Plaza |
| World Map | Kebun & Marrow [Seeds] | Garden |
| World Map | Home | Seedkeeper's House |
| World Map | Pipo [Pets] | Egg Shop |
| World Map | Gerbang Dungeon | Dungeon Gate |
| World Map | Arena Dungeon | Arena |
| Label map | Kebun | Garden |
| Label map | Rumah | Seedkeeper's House |
| Label map | Toko Telur | Egg Shop |
| Label map | Papan Petualang | Adventurer Board |
| Label map | Portal | Dungeon Gate |
| Label map | Kavling Cadangan | Expansion Plot |
