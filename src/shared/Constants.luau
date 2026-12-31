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

export type FuseRecipe = {
	Count: number, -- jumlah bahan, harus tepat
	ResultTierId: string,
	EssenceCost: number, -- hangus walaupun gagal
	ShardCost: number, -- hangus walaupun gagal
}

export type PlotExpansion = {
	Tier: number,
	AddedPlots: number,
	TotalPlots: number,
	MinRobux: number, -- harga referensi
	MaxRobux: number, -- harga referensi
}

-- Hadiah satu Developer Product. Isi tepat satu field hadiah.
export type TopupReward = {
	PlotTier: number?, -- indeks di PlotExpansions
	Coins: number?,
	Shards: number?,
}

export type TopupProduct = {
	ProductId: number, -- 0 = belum dibuat di Creator Dashboard, produk nonaktif
	Reward: TopupReward,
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

-- Kunci: tier bahan. Tier yang tidak ada di sini tidak bisa di-fuse.
local FUSE_RECIPES: { [string]: FuseRecipe } = {
	Mythic = { Count = 4, ResultTierId = "Ancient", EssenceCost = 4, ShardCost = 600 },
	Ancient = { Count = 5, ResultTierId = "DemiGod", EssenceCost = 10, ShardCost = 1000 },
}

for _, recipe in FUSE_RECIPES do
	table.freeze(recipe)
end
table.freeze(FUSE_RECIPES)

-- Hanya data batas dan harga referensi. Pembeliannya diproses TopupService.
local PLOT_EXPANSIONS: { PlotExpansion } = {
	{ Tier = 1, AddedPlots = 3, TotalPlots = 12, MinRobux = 149, MaxRobux = 199 },
	{ Tier = 2, AddedPlots = 3, TotalPlots = 15, MinRobux = 349, MaxRobux = 499 },
}

for _, expansion in PLOT_EXPANSIONS do
	table.freeze(expansion)
end
table.freeze(PLOT_EXPANSIONS)

-- Hadiah dungeon per clear. Indeks = nomor lantai, satu baris = 5 lantai (F1-F5, F6-F10, dan seterusnya).
-- stylua: ignore
local ESSENCE_PER_FLOOR: { number } = {
	0, 0, 0, 0, 0,
	1, 1, 1, 1, 1,
	1, 1, 1, 1, 1,
	2, 2, 2, 2, 2,
	4, 4, 4, 4, 4,
}
-- Kunci: nomor lantai. Bonus Essence sekali per siklus mingguan, ikut dihitung dalam WeeklyEssenceCap.
local MILESTONE_ESSENCE_BONUS: { [number]: number } = {
	[10] = 1,
	[15] = 1,
	[20] = 2,
	[25] = 2,
}
-- stylua: ignore
local SHARDS_PER_FLOOR: { number } = {
	10, 20, 30, 40, 50,
	60, 70, 80, 90, 100,
	110, 120, 130, 140, 150,
	160, 170, 180, 190, 200,
	210, 220, 230, 240, 250,
}
table.freeze(ESSENCE_PER_FLOOR)
table.freeze(SHARDS_PER_FLOOR)
table.freeze(MILESTONE_ESSENCE_BONUS)

-- Modifier lantai dipilih berurutan dari daftar ini sesuai nomor lantai.
local MODIFIER_POOL: { string } = { "Frenzy", "Fortified", "Haste", "Thorns", "Regeneration" }
table.freeze(MODIFIER_POOL)

-- Kunci: tier pet yang boleh ditukar. Tier yang tidak ada di sini (Ancient, DemiGod) terkunci.
local TRADABLE_TIERS: { [string]: boolean } = {
	Common = true,
	Uncommon = true,
	Rare = true,
	Epic = true,
	Mythic = true,
}
table.freeze(TRADABLE_TIERS)

-- Kunci: nama produk yang dikirim client. Harga Robux diatur di Creator Dashboard, bukan di sini.
-- Jumlah Coins dan Shards adalah nilai sementara.
local TOPUP_PRODUCTS: { [string]: TopupProduct } = {
	PlotExpansion1 = { ProductId = 0, Reward = { PlotTier = 1 } },
	PlotExpansion2 = { ProductId = 0, Reward = { PlotTier = 2 } },
	CoinPack = { ProductId = 0, Reward = { Coins = 1000 } },
	ShardPack = { ProductId = 0, Reward = { Shards = 500 } },
}

for _, product in TOPUP_PRODUCTS do
	table.freeze(product.Reward)
	table.freeze(product)
end
table.freeze(TOPUP_PRODUCTS)

-- Pengganti ekspansi plot yang dibeli saat plot sudah maksimal. Indeks = tier yang dibeli. Nilai sementara.
local MAXED_PLOT_SHARDS: { number } = { 500, 1000 }
table.freeze(MAXED_PLOT_SHARDS)

local Constants = {
	PetTiers = PET_TIERS,
	PetSpecies = PET_SPECIES,
	FuseRecipes = FUSE_RECIPES,
	DemiGodFuseChance = 0.13, -- 13% tanpa pity, soft-fail 1 Ancient
	MaxPlots = 15,
	-- Map Single Island dan area plot inti, dalam stud.
	IslandSize = Vector2.new(220, 220),
	PlotCoreSize = Vector2.new(48, 48),
	PlotCoreColumns = 3,
	PlotCoreRows = 3,
	-- Plot tanam per pemain. UnlockedPlots di profil selalu di antara kedua batas ini.
	BaseUnlockedPlots = 9,
	MaxUnlockedPlots = 15,
	PlotExpansions = PLOT_EXPANSIONS,
	-- Dungeon. Essence dari dungeon dibatasi WeeklyEssenceCap per siklus mingguan.
	MaxFloors = 25,
	WeeklyEssenceCap = 24,
	EssencePerFloor = ESSENCE_PER_FLOOR,
	MilestoneEssenceBonus = MILESTONE_ESSENCE_BONUS,
	ShardsPerFloor = SHARDS_PER_FLOOR,
	MinFloorClearSeconds = 20, -- clear yang lebih cepat dari ini ditolak
	ReentryCooldownSec = 30, -- jeda masuk lagi setelah keluar sebelum run selesai
	ModifierPool = MODIFIER_POOL,
	-- Trade
	MAX_TRADE_PETS = 5, -- per pemain dalam satu trade
	TradableTiers = TRADABLE_TIERS,
	TradeRequestTimeoutSec = 30,
	-- Topup
	TopupProducts = TOPUP_PRODUCTS,
	MaxedPlotShards = MAXED_PLOT_SHARDS,
	SwiftGrowPassId = 0, -- Game Pass; 0 = belum dibuat, nonaktif
	WeeklyCoinPurchaseCap = 5000, -- nilai sementara; jendela beli ditolak jika total Coins dari Robux pada minggu ISO (UTC) ini akan melewatinya
	StartingCoins = 500,
	GachaCost = 100,
	-- Hard pity: gacha ke-GachaPityLimit pasti GachaPityTierId ke atas jika sebelumnya belum dapat.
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
