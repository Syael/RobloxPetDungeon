--!strict
-- Constants: data dasar yang dipakai server dan client (tier dan spesies pet, gacha, plot).
-- Isi modul ini terkirim ke client. Jangan simpan rahasia atau logika server di sini.

export type PetTier = {
	Id: string,
	Order: number,
	DisplayName: string,
	Color: Color3,
	GachaWeight: number, -- peluang relatif saat gacha
}

export type PetSpecies = {
	Id: string,
	TierId: string,
	DisplayName: string,
}

-- Urut dari tier terendah ke tertinggi. Order harus sama dengan posisi di daftar.
-- Total GachaWeight = 1000, jadi 1 poin = 0,1%.
local PET_TIERS: { PetTier } = {
	{ Id = "Common", Order = 1, DisplayName = "Common", Color = Color3.fromRGB(190, 190, 190), GachaWeight = 500 },
	{ Id = "Uncommon", Order = 2, DisplayName = "Uncommon", Color = Color3.fromRGB(95, 200, 95), GachaWeight = 250 },
	{ Id = "Rare", Order = 3, DisplayName = "Rare", Color = Color3.fromRGB(70, 140, 255), GachaWeight = 140 },
	{ Id = "Epic", Order = 4, DisplayName = "Epic", Color = Color3.fromRGB(165, 85, 235), GachaWeight = 70 },
	{ Id = "Ancient", Order = 5, DisplayName = "Ancient", Color = Color3.fromRGB(255, 175, 40), GachaWeight = 30 },
	{ Id = "Mythic", Order = 6, DisplayName = "Mythic", Color = Color3.fromRGB(235, 60, 90), GachaWeight = 9 },
	{ Id = "DemiGod", Order = 7, DisplayName = "Demi God", Color = Color3.fromRGB(255, 240, 150), GachaWeight = 1 },
}

for _, tier in PET_TIERS do
	table.freeze(tier)
end
table.freeze(PET_TIERS)

-- Spesies "Placeholder..." adalah nama sementara. Ganti sebelum profil disimpan ke DataStore,
-- karena Id-nya ikut tersimpan di data pemain.
local PET_SPECIES: { PetSpecies } = {
	{ Id = "PlaceholderCommon1", TierId = "Common", DisplayName = "Common 1" },
	{ Id = "PlaceholderCommon2", TierId = "Common", DisplayName = "Common 2" },
	{ Id = "PlaceholderUncommon1", TierId = "Uncommon", DisplayName = "Uncommon 1" },
	{ Id = "PlaceholderUncommon2", TierId = "Uncommon", DisplayName = "Uncommon 2" },
	{ Id = "PlaceholderRare1", TierId = "Rare", DisplayName = "Rare 1" },
	{ Id = "PlaceholderRare2", TierId = "Rare", DisplayName = "Rare 2" },
	{ Id = "PlaceholderEpic1", TierId = "Epic", DisplayName = "Epic 1" },
	{ Id = "PlaceholderEpic2", TierId = "Epic", DisplayName = "Epic 2" },
	{ Id = "PlaceholderAncient1", TierId = "Ancient", DisplayName = "Ancient 1" },
	{ Id = "PlaceholderAncient2", TierId = "Ancient", DisplayName = "Ancient 2" },
	{ Id = "PlaceholderMythic1", TierId = "Mythic", DisplayName = "Mythic 1" },
	{ Id = "PlaceholderMythic2", TierId = "Mythic", DisplayName = "Mythic 2" },
	{ Id = "SolsticeFox", TierId = "DemiGod", DisplayName = "Solstice Fox" },
	{ Id = "VerdantDragon", TierId = "DemiGod", DisplayName = "Verdant Dragon" },
	{ Id = "EclipsePhoenix", TierId = "DemiGod", DisplayName = "Eclipse Phoenix" },
}

for _, species in PET_SPECIES do
	table.freeze(species)
end
table.freeze(PET_SPECIES)

local Constants = {
	PetTiers = PET_TIERS,
	PetSpecies = PET_SPECIES,
	MaxPlots = 15,
	StartingCoins = 500,
	GachaCost = 100,
	-- Hard pity: gacha ke-GachaPityLimit pasti GachaPityTierId ke atas jika sebelumnya belum dapat.
	GachaPityLimit = 10,
	GachaPityTierId = "Rare",
	-- Luck mengalikan bobot GachaLuckTierId ke atas, dari 1x sampai GachaMaxLuck.
	GachaLuckTierId = "Rare",
	GachaMaxLuck = 5,
	GachaCooldown = 0.25, -- detik
}

return table.freeze(Constants)
