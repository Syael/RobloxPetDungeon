--!strict
-- HomeCatalog: tingkat rumah pemain. Hanya kosmetik: tidak ada efek pada pertarungan, Coins, Essence, atau waktu tumbuh.
-- Enabled di sini terpisah dari MarketCatalog.Enabled (pasar Coins). Keduanya tetap false sampai daftar uji masing-masing
-- lolos; untuk rumah, daftarnya di docs/HOME_CHECKLIST.md.
-- Nomor tier tersimpan di data pemain, jadi jangan diubah urutannya.

local RunService = game:GetService("RunService")

export type Home = {
	DisplayName: string,
	Description: string,
	Features: { string }, -- hanya yang benar-benar ada di modelnya
	CostCoins: number, -- 0 = gratis (tier awal)
	PassKey: string?, -- kunci di Constants.PassAttributes; pass tier n juga membuka semua tier di bawahnya
	PassId: number, -- Game Pass; 0 = belum dibuat, pilihan Robux tertutup
	PrefabName: string, -- Model di ServerStorage.MapAssets.Homes; tier 1 memakai Model di Workspace.PlayerPlots
}

-- Indeks = tier. Harga Coins nilai sementara, sekitar 2, 6, dan 15 hari jatah harian penuh (Constants.DailyCoinCap).
local HOMES: { Home } = {
	{
		DisplayName = "Seedkeeper's House",
		Description = "Your cozy first home.",
		Features = {},
		CostCoins = 0,
		PassId = 0,
		PrefabName = "PLT_SeedkeepersHouse",
	},
	{
		DisplayName = "Harvest Cottage",
		Description = "A warm cottage with a russet roof.",
		Features = { "Porch lanterns" },
		CostCoins = 12000,
		PassKey = "HomeTier2Pass",
		PassId = 0,
		PrefabName = "PLT_HarvestCottage",
	},
	{
		DisplayName = "Grove Manor",
		Description = "Two floors tall, with a covered porch.",
		Features = { "Porch lanterns", "Flower boxes", "A bench to sit on" },
		CostCoins = 36000,
		PassKey = "HomeTier3Pass",
		PassId = 0,
		PrefabName = "PLT_GroveManor",
	},
	{
		DisplayName = "Golden Bough Lodge",
		Description = "A grand lodge crowned with a lantern tower.",
		Features = { "Lantern tower", "Flower boxes", "Two benches to sit on" },
		CostCoins = 90000,
		PassKey = "HomeTier4Pass",
		PassId = 0,
		PrefabName = "PLT_GoldenBoughLodge",
	},
}

for tier, home in HOMES do
	assert((tier == 1) == (home.CostCoins == 0), `Harga rumah tier {tier} tidak valid`)
	table.freeze(home.Features)
	table.freeze(home)
end
table.freeze(HOMES)

local HomeCatalog = {
	Enabled = false,
	-- Atribut Workspace untuk menguji alur aktif tanpa mengubah Enabled. Hanya berlaku di Studio.
	PreviewAttribute = "HomePreview",
	Homes = HOMES,
	PromptTag = "HomeUpgrade",
	-- Ruang yang boleh dipakai rumah, diukur dari pivot (tengah alas, depan -Z). Muat di kavling 42 x 32 dan menyisakan
	-- titik teleport Home, 20 stud di depan pivot. MaxHeight 40% dari Yggdrasil (89 stud).
	MaxHalfWidth = 20,
	MaxHalfDepth = 15,
	MaxHeight = 36,
	MaxParts = 120,
}

function HomeCatalog.IsEnabled(): boolean
	return HomeCatalog.Enabled
		or (RunService:IsStudio() and workspace:GetAttribute(HomeCatalog.PreviewAttribute) == true)
end

-- Tier tertinggi yang dimiliki: dari Coins (Profile.HomeTier) atau Game Pass.
function HomeCatalog.GetOwnedTier(savedTier: number, hasPass: (passKey: string) -> boolean): number
	local owned = math.clamp(savedTier, 1, #HOMES)
	for tier = #HOMES, owned + 1, -1 do
		local passKey = HOMES[tier].PassKey
		if passKey and hasPass(passKey) then
			return tier
		end
	end
	return owned
end

-- style = Profile.HomeStyle; 0 = selalu tier tertinggi.
function HomeCatalog.GetShownTier(style: number, ownedTier: number): number
	return if style == 0 then ownedTier else math.clamp(style, 1, ownedTier)
end

return table.freeze(HomeCatalog)
