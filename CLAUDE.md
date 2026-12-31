# Aturan Proyek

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

## Checklist aset

- [ ] Depan menghadap -Z
- [ ] Skala (1, 1, 1)
- [ ] `PrimaryPart` = `RootAnchor`
- [ ] Ada `AuraOrigin`, `HeadSocket`, `BackSocket`, `WeaponSocket`
- [ ] `HitFrame`: `CanCollide = false`, `Massless = true`, tersambung ke `RootAnchor`
- [ ] File sumber ada di `assets/`, bukan `src/`
