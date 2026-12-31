--!strict
-- Constants: data dasar yang dipakai server dan client (tier dan spesies pet, gacha, fuse, plot).
-- Isi modul ini terkirim ke client. Jangan simpan rahasia atau logika server di sini.

export type PetTier = {
	Id: string,
	Order: number,
	DisplayName: string,
	Color: Color3,
	GachaWeight: number, -- peluang relatif saat gacha; 0 = tidak ada di pool gacha
}

export type PetSpecies = {
	Id: string,
	TierId: string,
	DisplayName: string,
}

-- Jumlah mata uang; field yang kosong berarti 0.
export type Currencies = {
	Coins: number?,
	Shards: number?,
	Essence: number?,
}

export type GachaBanner = {
	Cost: Currencies,
}

export type FuseRecipe = {
	Count: number, -- jumlah bahan, harus tepat
	ResultTierId: string,
	Cost: Currencies,
	-- Peluang berhasil. Lebih dari satu nilai = pity bertahap: nilai ke-n dipakai setelah
	-- n - 1 kegagalan beruntun. Satu nilai = tanpa pity.
	Chances: { number },
	-- Soft-fail: 1 bahan selalu kembali, ditambah mata uang ini.
	FailRefund: Currencies,
}

-- Urut dari tier terendah ke tertinggi. Order harus sama dengan posisi di daftar.
-- Total GachaWeight = 1000, jadi 1 poin = 0,1%.
-- Ancient dan DemiGod hanya bisa didapat dari fuse, jadi GachaWeight-nya harus tetap 0.
local PET_TIERS: { PetTier } = {
	{ Id = "Common", Order = 1, DisplayName = "Common", Color = Color3.fromRGB(190, 190, 190), GachaWeight = 500 },
	{ Id = "Uncommon", Order = 2, DisplayName = "Uncommon", Color = Color3.fromRGB(95, 200, 95), GachaWeight = 250 },
	{ Id = "Rare", Order = 3, DisplayName = "Rare", Color = Color3.fromRGB(70, 140, 255), GachaWeight = 140 },
	{ Id = "Epic", Order = 4, DisplayName = "Epic", Color = Color3.fromRGB(165, 85, 235), GachaWeight = 70 },
	{ Id = "Mythic", Order = 5, DisplayName = "Mythic", Color = Color3.fromRGB(235, 60, 90), GachaWeight = 40 },
	{ Id = "Ancient", Order = 6, DisplayName = "Ancient", Color = Color3.fromRGB(255, 175, 40), GachaWeight = 0 },
	{ Id = "DemiGod", Order = 7, DisplayName = "Demi God", Color = Color3.fromRGB(255, 240, 150), GachaWeight = 0 },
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
	{ Id = "PlaceholderMythic1", TierId = "Mythic", DisplayName = "Mythic 1" },
	{ Id = "PlaceholderMythic2", TierId = "Mythic", DisplayName = "Mythic 2" },
	{ Id = "PlaceholderAncient1", TierId = "Ancient", DisplayName = "Ancient 1" },
	{ Id = "PlaceholderAncient2", TierId = "Ancient", DisplayName = "Ancient 2" },
	{ Id = "SolsticeFox", TierId = "DemiGod", DisplayName = "Solstice Fox" },
	{ Id = "VerdantDragon", TierId = "DemiGod", DisplayName = "Verdant Dragon" },
	{ Id = "EclipsePhoenix", TierId = "DemiGod", DisplayName = "Eclipse Phoenix" },
}

for _, species in PET_SPECIES do
	table.freeze(species)
end
table.freeze(PET_SPECIES)

-- Kunci: Id banner.
local GACHA_BANNERS: { [string]: GachaBanner } = {
	Sprout = { Cost = { Coins = 320 } },
	Dew = { Cost = { Shards = 130 } },
	MythicAltar = { Cost = { Shards = 450, Essence = 2 } },
}

for _, banner in GACHA_BANNERS do
	table.freeze(banner.Cost)
	table.freeze(banner)
end
table.freeze(GACHA_BANNERS)

-- Kunci: tier bahan. Tier yang tidak ada di sini tidak bisa di-fuse.
local FUSE_RECIPES: { [string]: FuseRecipe } = {
	Mythic = {
		Count = 4,
		ResultTierId = "Ancient",
		Cost = { Shards = 600, Essence = 4 },
		Chances = { 0.35, 0.65, 1 },
		FailRefund = { Essence = 1 },
	},
	Ancient = {
		Count = 5,
		ResultTierId = "DemiGod",
		Cost = { Shards = 1000, Essence = 10 },
		Chances = { 0.2 },
		FailRefund = {},
	},
}

for _, recipe in FUSE_RECIPES do
	table.freeze(recipe.Cost)
	table.freeze(recipe.Chances)
	table.freeze(recipe.FailRefund)
	table.freeze(recipe)
end
table.freeze(FUSE_RECIPES)

-- Kunci: tier pet, isi: refund konversi. Tier yang tidak ada di sini terkunci.
local CONVERT_REFUNDS: { [string]: Currencies } = {
	Common = {},
	Uncommon = {},
	Rare = {},
	Epic = {},
	Mythic = { Essence = 1 },
}

for _, refund in CONVERT_REFUNDS do
	table.freeze(refund)
end
table.freeze(CONVERT_REFUNDS)

local Constants = {
	PetTiers = PET_TIERS,
	PetSpecies = PET_SPECIES,
	GachaBanners = GACHA_BANNERS,
	FuseRecipes = FUSE_RECIPES,
	ConvertRefunds = CONVERT_REFUNDS,
	MaxPlots = 15,
	StartingCoins = 500,
	-- Hard pity, dihitung terpisah per banner: gacha ke-GachaPityLimit pasti GachaPityTierId ke atas jika sebelumnya belum dapat.
	GachaPityLimit = 10,
	GachaPityTierId = "Rare",
	-- Soft pity: setelah gagal beruntun sebanyak GachaSoftPityStart, bobot tier pity ke atas
	-- naik GachaSoftPityStep kali lipat per gacha (1,5x, 2x, 2,5x, 3x), lalu hard pity.
	GachaSoftPityStart = 5,
	GachaSoftPityStep = 0.5,
	-- Luck mengalikan bobot GachaLuckTierId ke atas, dari 1x sampai GachaMaxLuck.
	GachaLuckTierId = "Rare",
	GachaMaxLuck = 5,
}

return table.freeze(Constants)
