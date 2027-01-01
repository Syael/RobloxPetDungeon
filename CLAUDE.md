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
