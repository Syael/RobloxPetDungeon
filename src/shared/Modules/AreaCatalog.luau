--!strict
-- AreaCatalog: tujuan teleport. Dipakai AreaTravel (server) dan AreaTransition (client).
-- Cara server memilih tujuan, berurutan:
-- 1. PlaceId terisi dan bukan place ini: pindah place lewat TeleportService.
-- 2. Ada Part dengan tag "AreaSpawn" dan atribut AreaId yang sama: pindah ke atas Part itu, menghadap arah depannya.
-- 3. PlaceholderCenter terisi: pindah ke lantai sementara yang dibuat server.

export type Area = {
	DisplayName: string,
	PlaceId: number, -- 0 = belum dibuat; area ada di place ini
	EntryNpc: string?, -- pemain harus dekat Model ini di Workspace.NPCs
	EntryTag: string?, -- atau dekat Part dengan tag ini
	MinPets: number, -- pet yang harus dimiliki untuk masuk
	PlaceholderCenter: Vector3?,
	Lighting: { [string]: any }?, -- properti Lighting selama di area ini; nil = memakai Lighting Hub
}

local AREAS: { [string]: Area } = {
	Hub = {
		DisplayName = "Hub",
		PlaceId = 0, -- isi saat Arena atau Dungeon sudah memakai place sendiri, supaya pemain bisa kembali
		MinPets = 0,
	},
	Arena = {
		DisplayName = "Arena",
		PlaceId = 0,
		EntryNpc = "NPC_Gladiator_Kael",
		MinPets = 3,
		PlaceholderCenter = Vector3.new(0, 500, -1500),
		Lighting = { Ambient = Color3.fromRGB(86, 80, 92) },
	},
	-- Selama PlaceId masih 0, gerbang tetap membuka panel Dungeon.
	Dungeon = {
		DisplayName = "Dungeon",
		PlaceId = 0,
		EntryTag = "DungeonPortal",
		MinPets = 1,
	},
}

for _, area in AREAS do
	if area.Lighting then
		table.freeze(area.Lighting)
	end
	table.freeze(area)
end
table.freeze(AREAS)

return table.freeze({
	Areas = AREAS,
	HubId = "Hub",
	SpawnTag = "AreaSpawn",
	SpawnAttribute = "AreaId",
	PlayerAttribute = "Area", -- atribut Player yang diisi server: Id area tempat pemain berada
	CooldownSec = 5, -- jeda antara dua teleport yang berhasil, diperiksa server
})
