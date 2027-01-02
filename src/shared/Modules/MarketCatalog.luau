--!strict
-- MarketCatalog: aturan dan harga pasar Coins lintas server. Pasarnya BELUM dibuat: Enabled harus tetap false sampai
-- MarketService selesai dan seluruh daftar uji di docs/MARKET_SPEC.md lolos.
-- Demi-God hanya boleh dijual dengan Coins. Jangan membuat penjualan pet antar-pemain dengan Robux, dan jangan
-- melonggarkan batas mingguan untuk transaksi di luar game.

export type TierRule = {
	Price: number, -- Coins, harga pasti untuk pet tanpa mutasi berukuran normal
	OpenAfterDays: number?, -- hari setelah OpenedAt; nil = tidak dijual, Price hanya referensi
	WeeklyBuyCap: number, -- per pemain per siklus mingguan
	WeeklySellCap: number,
	WeeklyProceedsCap: number, -- Coins bersih dari tier ini per siklus mingguan; 0 = tidak boleh dijual
}

export type PetTraits = { SpeciesId: string, TierId: string, MutationId: string?, SizeId: string? }

-- Mythic paling tinggi 1.320: di atas itu, menanam Azure Bud lalu menjual hasilnya selalu untung, karena mutasi
-- menaikkan harga rata-rata sampai 9%. 6 Mythic harus tetap = 0,9 x 1 Ancient, jadi ubah bersama-sama.
-- Demi-God = 1 / (2 ritual x 15%) minggu x 42.000 Coins.
local TIERS: { [string]: TierRule } = {
	Common = { Price = 20, WeeklyBuyCap = 0, WeeklySellCap = 0, WeeklyProceedsCap = 0 },
	Uncommon = { Price = 80, WeeklyBuyCap = 0, WeeklySellCap = 0, WeeklyProceedsCap = 0 },
	Rare = { Price = 250, WeeklyBuyCap = 0, WeeklySellCap = 0, WeeklyProceedsCap = 0 },
	Mythic = { Price = 1200, OpenAfterDays = 0, WeeklyBuyCap = 5, WeeklySellCap = 10, WeeklyProceedsCap = 30000 },
	Ancient = { Price = 8000, OpenAfterDays = 28, WeeklyBuyCap = 3, WeeklySellCap = 3, WeeklyProceedsCap = 90000 },
	DemiGod = { Price = 140000, OpenAfterDays = 28, WeeklyBuyCap = 1, WeeklySellCap = 1, WeeklyProceedsCap = 300000 },
}
for _, rule in TIERS do
	table.freeze(rule)
end
table.freeze(TIERS)

-- Pengali harga dalam persen bulat, supaya hasilnya tidak terpengaruh pembulatan desimal.
-- Mutasi dan ukuran yang tidak ada di sini dihargai seperti pet biasa.
local MUTATION_PERCENT: { [string]: number } = { Dewlit = 110, Sunburst = 115, Spore = 115, Golden = 130, Crystal = 150 }
local SIZE_PERCENT: { [string]: number } = { Giant = 115, Colossal = 150 }

-- Pet yang listing-nya muncul dengan jeda acak dan riwayat pemiliknya dicatat. Semua Demi-God juga termasuk.
local RARE_TRAITS: { [string]: boolean } = { Golden = true, Crystal = true, Colossal = true }

local MarketCatalog = {
	Enabled = false,
	OpenedAt = 0, -- os.time() saat pasar dibuka; 0 = belum dibuka
	Tiers = TIERS,
	PriceStep = 10, -- harga dibulatkan ke atas ke kelipatan ini
	TaxPercent = 10, -- hangus dari hasil penjual
	MinFloor = 10, -- lantai dungeon yang harus pernah dicapai
	MinAccountAge = 7, -- hari
	MaxActiveListings = 5,
	ListingDurationSec = 48 * 60 * 60, -- dihitung sejak listing terlihat
	RelistCooldownSec = 30 * 60,
	-- Anti-sniping: listing baru tersembunyi selama waktu acak di antara kedua batas.
	VisibleDelaySec = { Min = 60, Max = 300 },
	RareVisibleDelaySec = { Min = 10 * 60, Max = 60 * 60 },
	-- Penahanan dan audit.
	HoldAfterBuySec = 7 * 24 * 60 * 60, -- pet yang dibeli belum bisa dijual lagi (Pet.MarketHoldUntil)
	-- Hasil jual dibayar langsung. Hanya penjualan yang mendapat tanda anomali di tier ini yang ditahan dulu.
	FlaggedPayoutDelaySec = { DemiGod = 72 * 60 * 60 } :: { [string]: number },
	PairFlagCount = 3, -- pasangan akun yang sama ditandai mulai penjualan ke-n dalam PairFlagDays
	PairFlagDays = 30,
}

-- Coins yang diterima penjual setelah pajak. Pajak dibulatkan ke atas.
function MarketCatalog.GetProceeds(price: number): number
	return price - math.ceil(price * MarketCatalog.TaxPercent / 100)
end

-- Harga tertinggi yang hasil bersihnya masih muat di batas mingguan tier, atau nil jika tier tidak dijual.
function MarketCatalog.GetHardCap(tierId: string): number?
	local rule = TIERS[tierId]
	if not rule or rule.WeeklyProceedsCap <= 0 then
		return nil
	end
	local step = MarketCatalog.PriceStep
	return math.floor(rule.WeeklyProceedsCap * 100 / ((100 - MarketCatalog.TaxPercent) * step)) * step
end

-- Harga pasti satu pet, atau nil jika tiernya tidak dikenal. Penjual dan pembeli tidak bisa mengubahnya.
-- Untuk Common, Uncommon, dan Rare angkanya hanya referensi.
function MarketCatalog.GetPrice(pet: PetTraits): number?
	local rule = TIERS[pet.TierId]
	if not rule then
		return nil
	end
	local percent = (MUTATION_PERCENT[pet.MutationId or ""] or 100) * (SIZE_PERCENT[pet.SizeId or ""] or 100)
	local step = MarketCatalog.PriceStep
	local price = math.ceil(rule.Price * percent / (10000 * step)) * step
	return math.min(price, MarketCatalog.GetHardCap(pet.TierId) or price)
end

-- Kelompok yang dipilih pembeli. Semua pet di satu kelompok setara, jadi server bebas memilih listing-nya.
function MarketCatalog.GetGroup(pet: PetTraits): string
	return `{pet.SpeciesId}:{pet.MutationId or "None"}:{pet.SizeId or "Normal"}`
end

function MarketCatalog.IsRare(pet: PetTraits): boolean
	return pet.TierId == "DemiGod"
		or RARE_TRAITS[pet.MutationId or ""] == true
		or RARE_TRAITS[pet.SizeId or ""] == true
end

-- Detik sampai pet boleh dijual lagi di pasar, atau 0. now = waktu server.
function MarketCatalog.GetHoldRemaining(pet: { MarketHoldUntil: number? }, now: number): number
	return math.max(0, (pet.MarketHoldUntil or 0) - now)
end

-- now = waktu server.
function MarketCatalog.IsTierOpen(tierId: string, now: number): boolean
	local rule = TIERS[tierId]
	if not MarketCatalog.Enabled or MarketCatalog.OpenedAt <= 0 or not rule or not rule.OpenAfterDays then
		return false
	end
	return now >= MarketCatalog.OpenedAt + rule.OpenAfterDays * 86400
end

return table.freeze(MarketCatalog)
