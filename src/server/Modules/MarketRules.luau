--!strict
-- MarketRules: aturan pasar Coins di server dan bentuk data DataStore-nya. Kerangka untuk MarketService, yang belum
-- dibuat; belum ada remote yang memakainya. Modul ini tidak menulis DataStore dan tidak yield.
-- Semua pemeriksaan menolak secara default selama pasar tutup atau kebijakan belum terbaca. Alurnya di
-- docs/MARKET_SPEC.md.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local MarketCatalog = require(ReplicatedStorage.Configs.MarketCatalog)
local PolicyGuard = require(ServerScriptService.Modules.PolicyGuard)
local ProfileStore = require(ServerScriptService.Modules.ProfileStore)

-- "RepeatPair": pasangan akun yang sama terlalu sering. "RareReturned": pet langka kembali ke pemilik lama.
-- "AuditUnavailable": riwayatnya gagal dibaca, jadi penjualan diperlakukan seperti yang bertanda.
export type AnomalyFlag = "RepeatPair" | "RareReturned" | "AuditUnavailable"

-- Isi key listing_<id>, satu-satunya penentu hasil penjualan. State hanya berubah sekali dari "Listed", lewat
-- UpdateAsync. Catatan ini juga menjadi log audit, jadi jangan dihapus setelah selesai. Jangan kirim ke client:
-- pakai GetPublicView.
export type Listing = {
	State: "Listed" | "Sold" | "Cancelled",
	SellerId: number,
	BuyerId: number?,
	Pet: ProfileStore.Pet, -- Id pet tidak berubah saat berpindah pemilik
	Group: string, -- MarketCatalog.GetGroup
	Price: number, -- GetPrice saat dipasang; tidak berubah walau harga di config berubah
	ListedAt: number,
	VisibleAt: number,
	ExpiresAt: number,
	ClosedAt: number?,
	PayoutAt: number?, -- paling awal hasil jual boleh dicairkan
	IsFrozen: boolean?, -- diisi pemeriksa; true = pencairan ditahan sampai dihapus
	Flags: { AnomalyFlag }?,
}

-- Yang boleh dilihat pembeli. Sengaja tanpa Id listing, Id pet, waktu, dan identitas penjual.
export type PublicListing = {
	SpeciesId: string,
	TierId: string,
	MutationId: string?,
	SizeId: string?,
	Price: number,
}

-- Pemakaian satu tier pada siklus mingguan ini. SoldCount dan Proceeds sudah termasuk listing yang masih aktif,
-- supaya batasnya tidak bisa dilewati dengan memasang banyak listing sekaligus.
export type TierUsage = { BoughtCount: number, SoldCount: number, Proceeds: number }

local MarketRules = {}

-- Nama key DataStore.
function MarketRules.GetListingKey(listingId: string): string
	return `listing_{listingId}`
end

-- Waktu penjualan antara dua akun, tanpa membedakan siapa penjualnya.
function MarketRules.GetPairKey(userIdA: number, userIdB: number): string
	return `market_pair_{math.min(userIdA, userIdB)}_{math.max(userIdA, userIdB)}`
end

-- Daftar UserId yang pernah memiliki satu pet langka. Disimpan terpisah, karena data pet dikirim ke client.
function MarketRules.GetOwnersKey(petId: string): string
	return `market_owners_{petId}`
end

-- Alasan player tidak boleh memasang atau membeli, atau nil jika boleh.
function MarketRules.GetAccessError(player: Player): string?
	if not MarketCatalog.Enabled then
		return "MarketClosed"
	end
	local policyError = PolicyGuard.GetTradeError(player)
	if policyError then
		return policyError
	end
	local profile = ProfileStore.Get(player)
	if not profile then
		return "ProfileNotLoaded"
	elseif player.AccountAge < MarketCatalog.MinAccountAge then
		return "MarketAccountTooNew"
	elseif profile.HighestFloor < MarketCatalog.MinFloor then
		return "MarketFloorLocked"
	end
	return if profile.InDungeon then "InDungeon" else nil
end

-- Alasan harga ditolak, atau nil jika sah. Harga dihitung server; seenPrice adalah harga yang tampil di layar penjual,
-- hanya untuk memastikan penjual menyetujui angka yang sama. Datang dari client, jadi tipenya belum tentu angka.
function MarketRules.GetPriceError(pet: MarketCatalog.PetTraits, seenPrice: any): string?
	local price = MarketCatalog.GetPrice(pet)
	if not price then
		return "TierNotTradable"
	end
	return if seenPrice ~= price then "PriceChanged" else nil
end

-- Alasan penjualan melewati batas mingguan penjual, atau nil jika boleh. price harus sudah lolos GetPriceError.
function MarketRules.GetSellLimitError(tierId: string, price: number, usage: TierUsage): string?
	local rule = MarketCatalog.Tiers[tierId]
	if not rule or usage.SoldCount >= rule.WeeklySellCap then
		return "WeeklySellLimit"
	elseif usage.Proceeds + MarketCatalog.GetProceeds(price) > rule.WeeklyProceedsCap then
		return "WeeklyProceedsLimit"
	end
	return nil
end

function MarketRules.GetBuyLimitError(tierId: string, usage: TierUsage): string?
	local rule = MarketCatalog.Tiers[tierId]
	return if not rule or usage.BoughtCount >= rule.WeeklyBuyCap then "WeeklyBuyLimit" else nil
end

-- Alasan pet tidak boleh dijual, di luar akses dan batas mingguan, atau nil jika boleh.
function MarketRules.GetPetError(pet: ProfileStore.Pet, partyIds: { string }, now: number): string?
	if pet.Untradable then
		return "PetUntradable"
	elseif MarketCatalog.GetHoldRemaining(pet, now) > 0 then
		return "MarketHold"
	end
	return if table.find(partyIds, pet.Id) then "PetInTeam" else nil
end

-- Semua alasan pet tidak boleh dipasang, atau nil jika boleh.
function MarketRules.GetListingError(player: Player, petId: string, seenPrice: any, usage: TierUsage): string?
	local accessError = MarketRules.GetAccessError(player)
	if accessError then
		return accessError
	end
	local now = os.time()
	local profile = ProfileStore.Get(player)
	local pet = if profile then profile.Pets[petId] else nil
	if not profile or not pet then
		return "PetNotOwned"
	elseif not MarketCatalog.IsTierOpen(pet.TierId, now) then
		return "TierNotTradable"
	end
	return MarketRules.GetPetError(pet, profile.PartyIds, now)
		or MarketRules.GetPriceError(pet, seenPrice)
		or MarketRules.GetSellLimitError(pet.TierId, seenPrice, usage)
end

-- Pet harus sudah lolos GetListingError.
function MarketRules.CreateListing(sellerId: number, pet: ProfileStore.Pet, now: number, random: Random): Listing
	local price = MarketCatalog.GetPrice(pet)
	assert(price, `tier {pet.TierId} tidak punya harga`)
	local delay = if MarketCatalog.IsRare(pet) then MarketCatalog.RareVisibleDelaySec else MarketCatalog.VisibleDelaySec
	local visibleAt = now + random:NextInteger(delay.Min, delay.Max)
	return {
		State = "Listed",
		SellerId = sellerId,
		Pet = table.clone(pet),
		Group = MarketCatalog.GetGroup(pet),
		Price = price,
		ListedAt = now,
		VisibleAt = visibleAt,
		ExpiresAt = visibleAt + MarketCatalog.ListingDurationSec,
	}
end

function MarketRules.IsBuyable(listing: Listing, buyerId: number, now: number): boolean
	return listing.State == "Listed"
		and listing.SellerId ~= buyerId
		and now >= listing.VisibleAt
		and now < listing.ExpiresAt
end

-- Id listing termurah di group, atau nil. Harga hanya bisa berbeda jika config berubah setelah listing dipasang.
-- Harga yang sama dipilih acak, supaya pembeli tidak bisa menebak penjualnya.
-- Pembeli hanya mengirim group dan harga tertinggi yang disetujuinya, tidak pernah Id listing.
function MarketRules.PickListing(
	listings: { [string]: Listing },
	group: string,
	maxPrice: number,
	buyerId: number,
	now: number,
	random: Random
): string?
	local cheapest = math.huge
	local candidates: { string } = {}
	for listingId, listing in listings do
		if listing.Group == group and listing.Price <= maxPrice and MarketRules.IsBuyable(listing, buyerId, now) then
			if listing.Price < cheapest then
				cheapest = listing.Price
				candidates = {}
			end
			if listing.Price == cheapest then
				table.insert(candidates, listingId)
			end
		end
	end
	return if #candidates > 0 then candidates[random:NextInteger(1, #candidates)] else nil
end

-- Tanda anomali untuk log. pairSales: waktu penjualan sebelumnya antara kedua akun. previousOwners: pemilik lama pet
-- langka sebelum penjual. nil = gagal dibaca. Tanda tidak membatalkan penjualan, hanya menunda pencairan di tier
-- FlaggedPayoutDelaySec; pemeriksa memakai IsFrozen untuk menahannya lebih lama.
function MarketRules.GetAnomalyFlags(
	listing: Listing,
	buyerId: number,
	pairSales: { number }?,
	previousOwners: { number }?,
	now: number
): { AnomalyFlag }
	local flags: { AnomalyFlag } = {}
	if not pairSales or not previousOwners then
		table.insert(flags, "AuditUnavailable" :: AnomalyFlag)
	end
	local recent = 1 -- penjualan ini
	for _, soldAt in pairSales or {} do
		if now - soldAt < MarketCatalog.PairFlagDays * 86400 then
			recent += 1
		end
	end
	if recent >= MarketCatalog.PairFlagCount then
		table.insert(flags, "RepeatPair" :: AnomalyFlag)
	end
	if MarketCatalog.IsRare(listing.Pet) and table.find(previousOwners or {}, buyerId) then
		table.insert(flags, "RareReturned" :: AnomalyFlag)
	end
	return flags
end

-- Listing baru berstatus "Sold", atau nil jika sudah tidak bisa dibeli. Aman dipanggil di dalam UpdateAsync.
function MarketRules.Sell(listing: Listing, buyerId: number, flags: { AnomalyFlag }, now: number): Listing?
	if not MarketRules.IsBuyable(listing, buyerId, now) then
		return nil
	end
	local delay = if #flags > 0 then MarketCatalog.FlaggedPayoutDelaySec[listing.Pet.TierId] or 0 else 0
	local sold = table.clone(listing)
	sold.State = "Sold"
	sold.BuyerId = buyerId
	sold.ClosedAt = now
	sold.PayoutAt = now + delay
	sold.Flags = flags
	return sold
end

-- Pet untuk pembeli: Id tetap sama, dan belum bisa dijual lagi selama HoldAfterBuySec.
function MarketRules.GetDeliveredPet(listing: Listing): ProfileStore.Pet
	local pet = table.clone(listing.Pet)
	pet.MarketHoldUntil = (listing.ClosedAt or listing.ListedAt) + MarketCatalog.HoldAfterBuySec
	return pet
end

-- true jika hasil jual boleh dicairkan. Penjual tetap harus menghapus titipannya dalam transaksi yang sama.
function MarketRules.IsPayoutReady(listing: Listing, now: number): boolean
	return listing.State == "Sold" and not listing.IsFrozen and listing.PayoutAt ~= nil and now >= listing.PayoutAt
end

function MarketRules.GetPublicView(listing: Listing): PublicListing
	return {
		SpeciesId = listing.Pet.SpeciesId,
		TierId = listing.Pet.TierId,
		MutationId = listing.Pet.MutationId,
		SizeId = listing.Pet.SizeId,
		Price = listing.Price,
	}
end

return table.freeze(MarketRules)
