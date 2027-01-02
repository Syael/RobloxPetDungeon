--!strict
-- Constants: data dasar yang dipakai server dan client (tier dan spesies pet, gacha, fuse, plot).
-- Isi modul ini terkirim ke client. Jangan simpan rahasia atau logika server di sini.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PetCatalog = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("PetCatalog"))

export type PetTier = {
	Id: string,
	Order: number,
	DisplayName: string,
	Color: Color3,
}

export type GachaEgg = {
	Id: string, -- dikirim client ke RollGacha; harga dan bobotnya selalu dibaca server dari sini
	DisplayName: string,
	TierTag: string, -- warna kartu di UI; tidak memengaruhi hasil
	Currency: "Coins" | "Essence",
	Price: number,
	HasPity: boolean,
	Weights: { [string]: number }, -- kunci: Id tier; tier yang tidak ditulis tidak bisa keluar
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
	ShardCost: number, -- hangus walaupun gagal, kecuali FailRefundShards
	FailRefundShards: number?, -- Shards yang kembali jika gagal, selain satu pet bahan
	InheritsMutation: boolean?, -- hasil mewarisi mutasi jika semua bahan bermutasi sama
	Alternate: FuseCost?, -- pilihan bahan lain untuk hasil yang sama; Count-nya harus berbeda
}

export type FuseCost = { Count: number, EssenceCost: number, ShardCost: number }

export type PlotExpansion = {
	PassKey: string, -- kunci di PassAttributes, dikirim client ke PromptPurchase
	DisplayName: string, -- sama dengan nama Game Pass di Creator Hub
	PassId: number, -- Game Pass; 0 = belum dibuat, nonaktif
	AddedPlots: number,
}

-- Efek satu modifier lantai untuk musuh. Field kosong = tanpa efek itu. 0.10 = 10%.
-- Teksnya di UI dibuat dari angka yang sama (Catalog.ModifierText).
export type FloorModifier = {
	EnemyDamageBonus: number?,
	EnemyDamageReduction: number?,
	EnemySpeedBonus: number?,
	ReflectPercent: number?, -- bagian damage serangan pet yang kembali ke penyerangnya
	RegenPercent: number?, -- bagian HP maksimal musuh yang pulih setiap RegenInterval detik
	RegenInterval: number?,
}

export type WeightedId = { Id: string, Weight: number }

-- Hadiah satu Developer Product. Isi tepat satu field hadiah.
export type TopupReward = {
	Coins: number?,
	Shards: number?,
}

-- Pet tetap (tanpa undian) untuk pemain yang tidak boleh menerima Coins atau Shards berbayar.
export type PurchaseSubstitute = { SpeciesId: string, MutationId: string }

export type TopupProduct = {
	ProductId: number, -- 0 = belum dibuat di Creator Dashboard, produk nonaktif
	Enabled: boolean, -- false = jendela beli ditolak server dan produk tidak tampil di Shop, walaupun ProductId terisi
	Reward: TopupReward,
}

-- Urut dari tier terendah ke tertinggi. Order harus sama dengan posisi di daftar.
local PET_TIERS: { PetTier } = {
	{ Id = "Common", Order = 1, DisplayName = "Common", Color = Color3.fromRGB(190, 190, 190) },
	{ Id = "Uncommon", Order = 2, DisplayName = "Uncommon", Color = Color3.fromRGB(95, 200, 95) },
	{ Id = "Rare", Order = 3, DisplayName = "Rare", Color = Color3.fromRGB(70, 140, 255) },
	{ Id = "Mythic", Order = 4, DisplayName = "Mythic", Color = Color3.fromRGB(235, 60, 90) },
	{ Id = "Ancient", Order = 5, DisplayName = "Ancient", Color = Color3.fromRGB(255, 175, 40) },
	{ Id = "DemiGod", Order = 6, DisplayName = "Demi-God", Color = Color3.fromRGB(255, 240, 150) },
}

for _, tier in PET_TIERS do
	table.freeze(tier)
end
table.freeze(PET_TIERS)

-- Telur Gacha, urut dari yang termurah. Total bobot tiap telur = 1000, jadi 1 poin = 0,1%.
-- Ancient dan DemiGod hanya dari bibit dan Fuse, jadi jangan dimasukkan ke sini. Harga saling terkait: satu Mythic butuh
-- sekitar 5.650 Coins di Uncommon Egg dan 6.000 Coins di Rare Egg, lebih mahal dari bibit karena tanpa menunggu.
-- Hanya satu telur yang boleh memakai pity, karena profil menyimpan satu hitungan (GachaPity).
local GACHA_EGGS: { GachaEgg } = {
	{
		Id = "CommonEgg",
		DisplayName = "Common Egg",
		TierTag = "Common",
		Currency = "Coins",
		Price = 100,
		HasPity = false,
		Weights = { Common = 800, Uncommon = 180, Rare = 20 },
	},
	{
		Id = "UncommonEgg",
		DisplayName = "Uncommon Egg",
		TierTag = "Uncommon",
		Currency = "Coins",
		Price = 250,
		HasPity = true,
		Weights = { Common = 500, Uncommon = 250, Rare = 210, Mythic = 40 },
	},
	{
		Id = "RareEgg",
		DisplayName = "Rare Egg",
		TierTag = "Rare",
		Currency = "Coins",
		Price = 900,
		HasPity = false,
		Weights = { Rare = 850, Mythic = 150 },
	},
	{
		Id = "MythicEgg",
		DisplayName = "Mythic Egg",
		TierTag = "Mythic",
		Currency = "Essence",
		Price = 6,
		HasPity = false,
		Weights = { Mythic = 1000 },
	},
}
for _, egg in GACHA_EGGS do
	table.freeze(egg.Weights)
	table.freeze(egg)
end
table.freeze(GACHA_EGGS)

-- Dibangun dari PetCatalog, jadi daftar spesies hanya ada di satu tempat. Urut tier, lalu BasePower.
-- Id spesies tersimpan di data pemain, jadi jangan diubah.
local PET_SPECIES: { PetSpecies } = {}
for _, tier in PET_TIERS do
	for _, pet in PetCatalog.GetSpeciesByTier(tier.Id :: PetCatalog.PetTier) do
		table.insert(PET_SPECIES, { Id = pet.Id, TierId = tier.Id, DisplayName = pet.DisplayName })
	end
end

for _, species in PET_SPECIES do
	table.freeze(species)
end
table.freeze(PET_SPECIES)

-- Kunci: tier bahan. Tier yang tidak ada di sini tidak bisa di-fuse.
local FUSE_RECIPES: { [string]: FuseRecipe } = {
	Mythic = {
		Count = 4,
		ResultTierId = "Ancient",
		EssenceCost = 4,
		ShardCost = 600,
		InheritsMutation = true,
		Alternate = { Count = 6, EssenceCost = 0, ShardCost = 1500 },
	},
	-- Mutasi sengaja tidak diwariskan ke Demi-God.
	Ancient = { Count = 5, ResultTierId = "DemiGod", EssenceCost = 10, ShardCost = 1000, FailRefundShards = 300 },
}

for _, recipe in FUSE_RECIPES do
	if recipe.Alternate then
		table.freeze(recipe.Alternate)
	end
	table.freeze(recipe)
end
table.freeze(FUSE_RECIPES)

-- Game Pass yang menambah petak, urut pembelian. Petaknya dihitung dari kepemilikan pass (PlotService), tidak disimpan di
-- profil. Harga referensinya di REFERENCE_ROBUX.
local PLOT_EXPANSIONS: { PlotExpansion } = {
	{ PassKey = "PlotExpansion1", DisplayName = "Plot Expansion Lv1", PassId = 2137117058, AddedPlots = 3 },
	{ PassKey = "PlotExpansion2", DisplayName = "Plot Expansion Lv2", PassId = 2136877423, AddedPlots = 3 },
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
-- Coins per lantai selesai: 10 + 2 x nomor lantai. Ikut dihitung dalam DailyCoinCap.
local COINS_PER_FLOOR: { number } = {}
for floor = 1, #ESSENCE_PER_FLOOR do
	COINS_PER_FLOOR[floor] = 10 + 2 * floor
end
table.freeze(COINS_PER_FLOOR)

-- Kunci: tier pet yang boleh dijual, nilainya Coins. Tier yang tidak ada di sini (Ancient, DemiGod) terkunci.
local SELL_COINS: { [string]: number } = {
	Common = 10,
	Uncommon = 25,
	Rare = 60,
	Mythic = 200,
}
table.freeze(SELL_COINS)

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

-- Peluang mutasi dan ukuran pet dari gacha dan panen. Nilai sementara; Id-nya harus ada di PetCatalog.
-- Total masing-masing 1000, jadi 1 poin = 0,1%.
local MUTATION_WEIGHTS: { WeightedId } = {
	{ Id = "None", Weight = 850 },
	{ Id = "Dewlit", Weight = 40 },
	{ Id = "Sunburst", Weight = 40 },
	{ Id = "Spore", Weight = 40 },
	{ Id = "Golden", Weight = 20 },
	{ Id = "Crystal", Weight = 10 },
}
local SIZE_WEIGHTS: { WeightedId } = {
	{ Id = "Tiny", Weight = 100 },
	{ Id = "Normal", Weight = 750 },
	{ Id = "Giant", Weight = 120 },
	{ Id = "Colossal", Weight = 30 },
}
table.freeze(MUTATION_WEIGHTS)
table.freeze(SIZE_WEIGHTS)

-- Bagian HP lantai untuk setiap wave, berurutan. Satu wave berisi satu musuh.
local WAVE_HP_SHARES: { number } = { 0.25, 0.3, 0.45 }
table.freeze(WAVE_HP_SHARES)

-- Modifier lantai dipilih berurutan dari daftar ini sesuai nomor lantai.
local MODIFIER_POOL: { string } = { "Frenzy", "Fortified", "Haste", "Thorns", "Regeneration" }
table.freeze(MODIFIER_POOL)

local FLOOR_MODIFIERS: { [string]: FloorModifier } = {
	Frenzy = { EnemyDamageBonus = 0.12 },
	Fortified = { EnemyDamageReduction = 0.15 },
	Haste = { EnemySpeedBonus = 0.15 },
	Thorns = { ReflectPercent = 0.05 },
	Regeneration = { RegenPercent = 0.02, RegenInterval = 5 },
}
for _, modifierId in MODIFIER_POOL do
	table.freeze(assert(FLOOR_MODIFIERS[modifierId], `Modifier tanpa efek: {modifierId}`))
end
table.freeze(FLOOR_MODIFIERS)

-- Kunci: tier pet yang boleh ditukar. Tier yang tidak ada di sini (Ancient, DemiGod) terkunci.
local TRADABLE_TIERS: { [string]: boolean } = {
	Common = true,
	Uncommon = true,
	Rare = true,
	Mythic = true,
}
table.freeze(TRADABLE_TIERS)

-- Isi true sebelum paket Coins atau Shards pertama kali dijual, dan jangan pernah dikembalikan ke false: mata uang yang
-- sudah terjual membuat Gacha, bibit, dan Fuse menjadi paid random item, dan saldonya tetap ada walaupun paketnya ditutup.
local PAID_CURRENCY_SOLD: boolean = false

-- Kunci: nama produk yang dikirim client. Harga Robux diatur di Creator Dashboard, bukan di sini.
local TOPUP_PRODUCTS: { [string]: TopupProduct } = {
	CoinPack = { ProductId = 0, Enabled = false, Reward = { Coins = 1000 } },
	ShardPack = { ProductId = 0, Enabled = false, Reward = { Shards = 1500 } },
}

for key, product in TOPUP_PRODUCTS do
	assert(not product.Enabled or PAID_CURRENCY_SOLD, `{key} butuh PAID_CURRENCY_SOLD`)
	table.freeze(product.Reward)
	table.freeze(product)
end
table.freeze(TOPUP_PRODUCTS)

-- Pengganti satu paket Coins atau Shards. Pet-nya Untradable dan bertier Rare, jadi tidak bisa dijual, ditukar, atau
-- di-fuse menjadi hasil acak.
local PURCHASE_SUBSTITUTES: { Coins: PurchaseSubstitute, Shards: PurchaseSubstitute } = {
	Coins = { SpeciesId = "FernFox", MutationId = "Golden" },
	Shards = { SpeciesId = "CinderMantis", MutationId = "Crystal" },
}
table.freeze(PURCHASE_SUBSTITUTES)

-- Harga Robux yang harus dipasang di Creator Dashboard. Hanya catatan; UI membaca harga asli dari Roblox.
local REFERENCE_ROBUX: { [string]: number } = {
	PlotExpansion1 = 149,
	PlotExpansion2 = 299,
	SwiftGrowPass = 249,
	RoyalKeeperPass = 199,
	HomeTier2Pass = 99,
	HomeTier3Pass = 249,
	HomeTier4Pass = 449,
	CoinPack = 49,
	ShardPack = 79,
}
table.freeze(REFERENCE_ROBUX)

local Constants = {
	PetTiers = PET_TIERS,
	PetSpecies = PET_SPECIES,
	FuseRecipes = FUSE_RECIPES,
	DemiGodFuseChance = 0.13, -- 13% tanpa pity, soft-fail 1 Ancient
	-- Pemain per server; harus sama dengan Max Players di Creator Dashboard. Jumlah petak tanam ada di MaxUnlockedPlots.
	MaxPlots = 1,
	-- Atribut Player yang diisi PolicyGuard di server. Kosong = kebijakan belum terbaca. Selama itu Gacha terbuka,
	-- tetapi trade, pasar (TradeRestricted harus false), dan pembelian Coins dan Shards (CurrencyAllowed harus true) tertutup.
	PolicyAttributes = table.freeze({
		GachaRestricted = "GachaRestricted",
		TradeRestricted = "TradeRestricted",
		CurrencyAllowed = "CurrencyPurchaseAllowed",
	}),
	-- Map Single Island dan area plot inti, dalam stud.
	IslandSize = Vector2.new(220, 220),
	PlotCoreSize = Vector2.new(48, 48),
	PlotCoreColumns = 3,
	PlotCoreRows = 3,
	-- Plot tanam per pemain. MaxUnlockedPlots = BaseUnlockedPlots ditambah semua AddedPlots di PlotExpansions.
	BaseUnlockedPlots = 9,
	MaxUnlockedPlots = 15,
	PlotExpansions = PLOT_EXPANSIONS,
	-- Tampilan petak di map, diisi BuildLayout.luau: "Standard" (petak dasar) atau "Premium" (petak dari ekspansi).
	PlotTierAttribute = "PlotTier",
	PlotTag = "GardenPlot", -- tag petak kebun di map; nomornya di atribut PlotIndex
	SelectedSeedAttribute = "SelectedSeed", -- atribut Player di client: Id bibit yang dipilih untuk ditanam
	GardenFxAttribute = "GardenFx", -- atribut Player di client; false = efek kebun dimatikan pemain
	-- Jarak maksimal pemain saat meminta aksi, dalam stud, diperiksa server. PlotRange diukur dari tepi petak yang dipakai,
	-- jadi tanam, siram, panen, dan speedup hanya bisa di petak itu sendiri.
	PlotRange = 14,
	InteractRange = 20,
	-- Dungeon. Essence dari dungeon dibatasi WeeklyEssenceCap per siklus mingguan.
	MaxFloors = 25,
	WeeklyEssenceCap = 24,
	EssencePerFloor = ESSENCE_PER_FLOOR,
	MilestoneEssenceBonus = MILESTONE_ESSENCE_BONUS,
	ShardsPerFloor = SHARDS_PER_FLOOR,
	CoinsPerFloor = COINS_PER_FLOOR,
	-- Jatah Coins penuh per hari (UTC) dari dungeon dan penjualan pet digabung. Setelah habis, dungeon tetap
	-- memberi DailyCoinOverRate dari hadiahnya sampai DailyCoinHardCap, dan penjualan ditolak.
	DailyCoinCap = 6000,
	DailyCoinOverRate = 0.25,
	DailyCoinHardCap = 9000,
	-- Jatah Shards penuh per hari (UTC) dari dungeon. Setelah habis, hadiahnya menjadi DailyShardOverRate
	-- sampai DailyShardHardCap.
	DailyShardCap = 15000,
	DailyShardOverRate = 0.25,
	DailyShardHardCap = 25000,
	MaxPets = 500, -- pet per pemain; gacha, panen, dan trade ditolak jika melebihi ini
	SellCoins = SELL_COINS,
	MinPetsAfterSell = 3, -- pet yang harus tersisa setelah menjual
	MinFloorClearSeconds = 20, -- clear yang lebih cepat dari ini ditolak
	ReentryCooldownSec = 30, -- jeda masuk lagi setelah keluar sebelum run selesai
	ModifierPool = MODIFIER_POOL,
	FloorModifiers = FLOOR_MODIFIERS,
	-- Pertarungan dungeon. Semua angka di bagian ini nilai sementara.
	DungeonTeamSize = 3, -- jumlah slot tim; pemain yang belum memilih memakai pet terkuatnya
	SkillEveryHits = 5, -- serangan ke-5, ke-10, dan seterusnya memakai StrikeMultiplier
	EnemyBaseHP = 1000, -- total HP lantai 1
	EnemyHPGrowth = 1.24, -- pengali HP per lantai
	WaveHPShares = WAVE_HP_SHARES,
	BossFloorInterval = 5, -- wave terakhir di setiap lantai kelipatan ini adalah boss
	BossHPMultiplier = 1.5,
	EnemyBaseATK = 12, -- kerusakan satu serangan musuh di lantai 1
	EnemyATKGrowth = 1.1, -- pengali kerusakan per lantai
	BossATKMultiplier = 1.5,
	EnemyAttackInterval = 2, -- detik antar serangan musuh
	-- Trade
	MAX_TRADE_PETS = 5, -- per pemain dalam satu trade
	TradableTiers = TRADABLE_TIERS,
	TradeRequestTimeoutSec = 30,
	TradeRequestCooldownSec = 15, -- jeda mengajak pemain yang sama lagi
	TradeCooldownSec = 15, -- jeda kedua pemain setelah trade dieksekusi, karena tiap trade menulis DataStore 3 kali
	TradeConfirmLockSec = 3, -- Confirm terkunci selama ini setiap kali tawaran berubah
	TradeMinFloor = 5, -- lantai dungeon yang harus pernah dicapai
	TradeMinAccountAge = 7, -- hari
	WeeklyMythicTradeCap = 5, -- pet Mythic yang boleh diterima per siklus mingguan
	-- Topup
	TopupProducts = TOPUP_PRODUCTS,
	PaidCurrencySold = PAID_CURRENCY_SOLD,
	PurchaseSubstitutes = PURCHASE_SUBSTITUTES,
	ReferenceRobux = REFERENCE_ROBUX,
	SwiftGrowPassId = 2137074755, -- Game Pass
	RoyalKeeperPassId = 2136783534, -- Game Pass
	-- Atribut Player yang diisi PassOwnership di server; true = memiliki pass.
	PassAttributes = table.freeze({
		SwiftGrowPass = "OwnsSwiftGrowPass",
		RoyalKeeperPass = "OwnsRoyalKeeperPass",
		PlotExpansion1 = "OwnsPlotExpansion1",
		PlotExpansion2 = "OwnsPlotExpansion2",
		HomeTier2Pass = "OwnsHomeTier2Pass", -- Game Pass ID-nya di HomeCatalog
		HomeTier3Pass = "OwnsHomeTier3Pass",
		HomeTier4Pass = "OwnsHomeTier4Pass",
	} :: { [string]: string }),
	RoyalKeeperSpeedBonus = 0.1, -- 10% dari StarterPlayer.CharacterWalkSpeed
	TitleAttribute = "Title", -- atribut Player yang diisi TitleService; kosong = belum punya title
	-- Paket dari Robux per siklus mingguan (WeeklyResetAt). Jendela beli ditolak setelah batasnya tercapai.
	WeeklyCoinPackCap = 4,
	WeeklyShardPackCap = 3,
	StartingCoins = 500,
	GachaEggs = GACHA_EGGS,
	MutationWeights = MUTATION_WEIGHTS,
	SizeWeights = SIZE_WEIGHTS,
	-- Pity hanya untuk telur dengan HasPity. Hard pity: gacha ke-GachaPityLimit pasti GachaPityTierId ke atas jika sebelumnya belum dapat.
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

-- Bagian amount di dalam softCap dibayar penuh, sisanya dikali overRate, dan totalnya berhenti di hardCap.
local function applyDailyCap(amount: number, earned: number, softCap: number, overRate: number, hardCap: number): number
	local full = math.clamp(softCap - earned, 0, amount)
	local reward = full + math.floor((amount - full) * overRate)
	return math.min(reward, math.max(0, hardCap - earned))
end

-- Coins yang diterima dari hadiah dungeon jika hari ini sudah mendapat earned. bonus dari skill pet, 0.15 = +15%.
function Constants.GetDungeonCoins(amount: number, earned: number, bonus: number): number
	return applyDailyCap(
		math.round(amount * (1 + bonus)),
		earned,
		Constants.DailyCoinCap,
		Constants.DailyCoinOverRate,
		Constants.DailyCoinHardCap
	)
end

-- Shards yang diterima dari hadiah dungeon jika hari ini sudah mendapat earned. bonus dari skill pet.
function Constants.GetDungeonShards(amount: number, earned: number, bonus: number): number
	return applyDailyCap(
		math.round(amount * (1 + bonus)),
		earned,
		Constants.DailyShardCap,
		Constants.DailyShardOverRate,
		Constants.DailyShardHardCap
	)
end

return table.freeze(Constants)
