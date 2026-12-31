--!strict
-- ProfileStore: satu-satunya pemilik data profil pemain. Service lain membaca dan mengubah
-- profil lewat fungsi di sini, bukan dengan menyimpan atau mengubah tabelnya sendiri.
-- Di Studio data hanya ada di memori, kecuali ServerScriptService punya atribut
-- "UseDataStoreInStudio" = true. Studio memakai DataStore terpisah dari game asli.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Constants = require(ReplicatedStorage.Constants)
local PetCatalog = require(ReplicatedStorage.Modules.PetCatalog)
local ProfileDataStore = require(ServerScriptService.Modules.ProfileDataStore)

local STORE_NAME = "PlayerSave_v1" -- profil pemain dan hasil trade
-- Naikkan setiap kali bentuk Profile berubah, dan tambahkan langkahnya di MIGRATIONS jika perlu.
-- Versi 2: PartyIds. Versi 3: DailyCoinsEarned dan DailyCoinDay.
local SCHEMA_VERSION = 3
local LOCK_RENEW_INTERVAL = 110 -- detik; sedikit di bawah dua kali jeda autosave, jadi lock diperpanjang tiap 2 menit
local LOCK_WAIT = 60 -- detik menunggu server lain melepas profil
local LOCK_RETRY = 3
local TRADE_RETRY = 30 -- detik sebelum menanyakan lagi hasil trade yang belum diketahui
local DAY_SECONDS = 24 * 60 * 60
local WEEK_SECONDS = 7 * DAY_SECONDS
local MAX_PURCHASE_IDS = 100 -- PurchaseId terbaru yang diingat per profil

export type Pet = {
	Id: string,
	SpeciesId: string,
	TierId: string,
	MutationId: string?, -- kunci di PetCatalog.MutationMultipliers; nil = tanpa mutasi
	SizeId: string?, -- kunci di PetCatalog.SizeMultipliers; nil = ukuran normal
	Untradable: boolean?, -- true = tidak bisa ditukar; nil = bisa
}

export type Plot = {
	SeedId: string?, -- nil = plot kosong
	PlantedAt: number?, -- os.time() saat ditanam
	ReadyAt: number?, -- os.time() saat bisa dipanen
	UsedTonic: boolean?,
	RitualSteps: number?,
	ChronoUses: number?, -- jumlah ChronoDew yang sudah dipakai pada tanaman ini
}

-- Cuaca yang sudah dilalui satu ritual Demi-God.
export type RitualCheckpoints = {
	Rain: boolean,
	Sunburst: boolean,
	SporeNight: boolean,
}

-- Satu ritual Demi-God yang sedang berjalan. Fiturnya belum ada; ini baru bentuk datanya.
export type PlotRitual = {
	SeedId: string, -- "DemiGodRitualSeed"
	SpeciesId: string?, -- Demi-God yang dituju
	Stage: number, -- 0 sampai 3
	Vitality: number, -- 0 sampai 100
	Mood: number, -- 0 sampai 100
	FertilizerId: string?,
	RitualCheckpoints: RitualCheckpoints,
	BloomReady: boolean, -- siap dipanen
	UpdatedAt: number, -- os.time()
}

-- Pet milik sendiri yang sedang ditukar dikeluarkan dari Profile.Pets dan ditahan di sini,
-- jadi tidak bisa dipakai fuse, konversi, atau trade lain sampai hasil trade diketahui.
export type PendingTrade = {
	Give: { Pet }, -- kembali ke Pets jika trade batal
	Receive: { Pet }, -- masuk ke Pets jika trade berhasil
}

export type Profile = {
	SchemaVersion: number,
	Coins: number,
	Essence: number, -- bahan fuse
	Shards: number, -- bahan fuse
	Pets: { [string]: Pet }, -- kunci: Pet.Id
	PartyIds: { string }, -- Pet.Id tim dungeon pilihan pemain, urut slot; kosong = dipilih otomatis
	PendingTrades: { [string]: PendingTrade }, -- kunci: TradeId
	Codex: { [string]: number }, -- jumlah pet yang pernah didapat per SpeciesId (trade hanya mencatat spesies baru), tidak berkurang saat pet dihapus
	CodexKeys: { [string]: boolean }, -- kombinasi yang pernah didapat; kunci: PetCatalog.BuildCodexKey
	GachaPity: number, -- jumlah gacha beruntun tanpa tier pity
	UnlockedPlots: number, -- BaseUnlockedPlots sampai MaxUnlockedPlots
	Plots: { Plot }, -- indeks 1 sampai UnlockedPlots
	PlotRituals: { [string]: PlotRitual }, -- kunci: tostring(nomor slot); hanya ritual yang sedang berjalan
	WeeklyEssenceEarned: number, -- Essence dari dungeon pada siklus mingguan ini
	WeeklyResetAt: number, -- os.time() saat siklus mingguan berikutnya dimulai
	DailyCoinsEarned: number, -- Coins penuh dari dungeon dan penjualan pet pada DailyCoinDay, paling banyak DailyCoinCap
	DailyCoinDay: number, -- nomor hari UTC sejak 1970
	ClaimedMilestoneFloors: { number }, -- lantai yang bonus milestone-nya sudah dibayar pada siklus ini
	CurrentFloor: number, -- lantai dungeon yang sedang dijalani; 0 = di luar dungeon
	PurchaseIds: { string }, -- Developer Product yang hadiahnya sudah diberikan, terlama di depan
	CoinPurchaseWeek: string, -- minggu ISO (UTC) dari CoinsPurchased, misalnya "2026-W53"
	CoinsPurchased: number, -- Coins dari Robux pada CoinPurchaseWeek
	InDungeon: boolean, -- lock gacha, fuse, konversi, dan plot; selalu false saat profil dimuat
}

export type FloorReward = {
	Floor: number, -- lantai yang baru diselesaikan
	Coins: number, -- setelah dikurangi DailyCoinOverRate jika jatah harian habis
	Shards: number,
	Essence: number, -- termasuk MilestoneEssence, setelah dibatasi WeeklyEssenceCap
	MilestoneEssence: number,
	CurrentFloor: number, -- 0 jika run selesai
	Completed: boolean,
}

export type PurchaseError =
	"ProfileNotLoaded"
	| "PlotTierLocked" -- tier sebelumnya belum dibeli
	| "PlotTierOwned"
	| "WeeklyCoinLimit"

export type PurchaseGrant =
	"ProfileNotLoaded" -- satu-satunya hasil tanpa hadiah
	| "Granted"
	| "AlreadyGranted"
	| "GrantedOverCoinLimit" -- Coins diberikan walaupun melewati WeeklyCoinPurchaseCap
	| "PlotsConverted" -- plot sudah maksimal, diganti Shards

export type TradeResult =
	"Invalid" -- tidak ada yang berubah
	| "Committed"
	| "Aborted" -- gagal disimpan, pet kembali ke pemilik asal
	| "Pending" -- hasil belum diketahui, diselesaikan otomatis nanti

type ChangedCallback = (player: Player, snapshot: Profile) -> ()

local profiles: { [Player]: Profile } = {}
local tokens: { [Player]: string } = {} -- pemegang session lock, satu token per Load
local loading: { [Player]: { Cancelled: boolean } } = {}
local saving: { [Player]: boolean } = {} -- Save yang sedang menulis, satu per pemain
local dirty: { [Player]: boolean } = {} -- ada perubahan yang belum tersimpan
local lockedAt: { [Player]: number } = {} -- os.clock() saat lock terakhir diperpanjang
local pendingWrites = 0
local changedCallbacks: { ChangedCallback } = {}

local tierBySpecies: { [string]: string } = {}
for _, species in Constants.PetSpecies do
	tierBySpecies[species.Id] = species.TierId
end

local function copyPets(pets: { Pet }): { Pet }
	local copies: { Pet } = {}
	for index, pet in pets do
		copies[index] = table.clone(pet)
	end
	return copies
end

local function copyPlotRitual(ritual: PlotRitual): PlotRitual
	local copy = table.clone(ritual)
	copy.RitualCheckpoints = table.clone(ritual.RitualCheckpoints)
	return copy
end

local function copyProfile(profile: Profile): Profile
	local pets: { [string]: Pet } = {}
	for petId, pet in profile.Pets do
		pets[petId] = table.clone(pet)
	end
	local pendingTrades: { [string]: PendingTrade } = {}
	for tradeId, pending in profile.PendingTrades do
		pendingTrades[tradeId] = { Give = copyPets(pending.Give), Receive = copyPets(pending.Receive) }
	end
	local plots: { Plot } = {}
	for index, plot in profile.Plots do
		plots[index] = table.clone(plot)
	end
	local plotRituals: { [string]: PlotRitual } = {}
	for slot, ritual in profile.PlotRituals do
		plotRituals[slot] = copyPlotRitual(ritual)
	end
	return {
		SchemaVersion = profile.SchemaVersion,
		Coins = profile.Coins,
		Essence = profile.Essence,
		Shards = profile.Shards,
		Pets = pets,
		PartyIds = table.clone(profile.PartyIds),
		PendingTrades = pendingTrades,
		Codex = table.clone(profile.Codex),
		CodexKeys = table.clone(profile.CodexKeys),
		GachaPity = profile.GachaPity,
		UnlockedPlots = profile.UnlockedPlots,
		Plots = plots,
		PlotRituals = plotRituals,
		WeeklyEssenceEarned = profile.WeeklyEssenceEarned,
		WeeklyResetAt = profile.WeeklyResetAt,
		DailyCoinsEarned = profile.DailyCoinsEarned,
		DailyCoinDay = profile.DailyCoinDay,
		ClaimedMilestoneFloors = table.clone(profile.ClaimedMilestoneFloors),
		CurrentFloor = profile.CurrentFloor,
		PurchaseIds = table.clone(profile.PurchaseIds),
		CoinPurchaseWeek = profile.CoinPurchaseWeek,
		CoinsPurchased = profile.CoinsPurchased,
		InDungeon = profile.InDungeon,
	}
end

local function markDirty(player: Player)
	dirty[player] = true
end

-- Wajib dipanggil setelah setiap perubahan profil: menandai profil untuk disimpan dan memberi tahu client.
local function notifyChanged(player: Player, profile: Profile)
	markDirty(player)
	for _, callback in changedCallbacks do
		task.spawn(callback, player, copyProfile(profile))
	end
end

-- Menolak nol, negatif, pecahan, NaN, dan tak hingga.
local function assertAmount(amount: number)
	assert(amount > 0 and amount < math.huge and amount % 1 == 0, "Jumlah harus bilangan bulat positif")
end

local function createStore(): ProfileDataStore.Store
	if RunService:IsStudio() then
		if ServerScriptService:GetAttribute("UseDataStoreInStudio") ~= true then
			return ProfileDataStore.CreateMemoryStore()
		end
		return DataStoreService:GetDataStore(`{STORE_NAME}_Studio`) :: any
	end
	return DataStoreService:GetDataStore(STORE_NAME) :: any
end

local store = createStore()

-- MIGRATIONS[n] mengubah data tersimpan dari versi n ke n + 1, langsung di tabelnya. Langkah yang tidak ada
-- berarti cukup diisi nilai default oleh createProfile.
local MIGRATIONS: { [number]: (data: any) -> () } = {}

-- Data yang lebih baru dari SCHEMA_VERSION sudah ditolak ProfileDataStore.Acquire sebelum sampai ke sini.
-- true jika data perlu disimpan ulang.
local function migrate(data: any): boolean
	if type(data) ~= "table" then
		return true
	end
	local version = if type(data.SchemaVersion) == "number" then data.SchemaVersion else 0
	assert(version <= SCHEMA_VERSION, "SchemaVersion lebih baru dari server ini")
	for step = version, SCHEMA_VERSION - 1 do
		local apply = MIGRATIONS[step]
		if apply then
			apply(data)
		end
	end
	data.SchemaVersion = SCHEMA_VERSION
	return version < SCHEMA_VERSION
end

-- Plot yang belum ada atau datanya tidak lengkap menjadi plot kosong.
local function createPlots(saved: any, unlockedPlots: number): { Plot }
	local source = if type(saved) == "table" then saved else {}
	local plots: { Plot } = {}
	for index = 1, unlockedPlots do
		local plot = source[index]
		if
			type(plot) == "table"
			and type(plot.SeedId) == "string"
			and type(plot.PlantedAt) == "number"
			and type(plot.ReadyAt) == "number"
		then
			plots[index] = {
				SeedId = plot.SeedId,
				PlantedAt = plot.PlantedAt,
				ReadyAt = plot.ReadyAt,
				UsedTonic = plot.UsedTonic == true,
				RitualSteps = if type(plot.RitualSteps) == "number" then plot.RitualSteps else 0,
				ChronoUses = if type(plot.ChronoUses) == "number" then plot.ChronoUses else 0,
			}
		else
			plots[index] = {}
		end
	end
	return plots
end

-- Hanya Id yang petnya dimiliki, tanpa ganda, paling banyak DungeonTeamSize.
local function createPartyIds(saved: any, pets: { [string]: Pet }): { string }
	local partyIds: { string } = {}
	if type(saved) == "table" then
		for _, petId in saved do
			if
				type(petId) == "string"
				and pets[petId]
				and not table.find(partyIds, petId)
				and #partyIds < Constants.DungeonTeamSize
			then
				table.insert(partyIds, petId)
			end
		end
	end
	return partyIds
end

local function createPlotRituals(saved: any): { [string]: PlotRitual }
	local rituals: { [string]: PlotRitual } = {}
	if type(saved) ~= "table" then
		return rituals
	end
	for slot, ritual in saved do
		if type(ritual) == "table" and type(ritual.SeedId) == "string" then
			local checkpoints = if type(ritual.RitualCheckpoints) == "table" then ritual.RitualCheckpoints else {}
			rituals[slot] = {
				SeedId = ritual.SeedId,
				SpeciesId = if type(ritual.SpeciesId) == "string" then ritual.SpeciesId else nil,
				Stage = if type(ritual.Stage) == "number" then math.clamp(ritual.Stage, 0, 3) else 0,
				Vitality = if type(ritual.Vitality) == "number" then math.clamp(ritual.Vitality, 0, 100) else 100,
				Mood = if type(ritual.Mood) == "number" then math.clamp(ritual.Mood, 0, 100) else 50,
				FertilizerId = if type(ritual.FertilizerId) == "string" then ritual.FertilizerId else nil,
				RitualCheckpoints = {
					Rain = checkpoints.Rain == true,
					Sunburst = checkpoints.Sunburst == true,
					SporeNight = checkpoints.SporeNight == true,
				},
				BloomReady = ritual.BloomReady == true,
				UpdatedAt = if type(ritual.UpdatedAt) == "number" then ritual.UpdatedAt else 0,
			}
		end
	end
	return rituals
end

-- Mengisi nilai default untuk field yang belum ada di data tersimpan.
local function createProfile(saved: any): Profile
	local source = if type(saved) == "table" then saved else {}
	local unlockedPlots = math.clamp(
		if type(source.UnlockedPlots) == "number" then math.floor(source.UnlockedPlots) else Constants.BaseUnlockedPlots,
		Constants.BaseUnlockedPlots,
		Constants.MaxUnlockedPlots
	)
	local pets: { [string]: Pet } = if type(source.Pets) == "table" then source.Pets else {}
	return {
		SchemaVersion = SCHEMA_VERSION,
		Coins = if type(source.Coins) == "number" then source.Coins else Constants.StartingCoins,
		Essence = if type(source.Essence) == "number" then source.Essence else 0,
		Shards = if type(source.Shards) == "number" then source.Shards else 0,
		Pets = pets,
		PartyIds = createPartyIds(source.PartyIds, pets),
		PendingTrades = if type(source.PendingTrades) == "table" then source.PendingTrades else {},
		Codex = if type(source.Codex) == "table" then source.Codex else {},
		CodexKeys = if type(source.CodexKeys) == "table" then source.CodexKeys else {},
		GachaPity = if type(source.GachaPity) == "number" then source.GachaPity else 0,
		UnlockedPlots = unlockedPlots,
		Plots = createPlots(source.Plots, unlockedPlots),
		PlotRituals = createPlotRituals(source.PlotRituals),
		WeeklyEssenceEarned = if type(source.WeeklyEssenceEarned) == "number" then source.WeeklyEssenceEarned else 0,
		WeeklyResetAt = if type(source.WeeklyResetAt) == "number" then source.WeeklyResetAt else os.time() + WEEK_SECONDS,
		DailyCoinsEarned = if type(source.DailyCoinsEarned) == "number" then source.DailyCoinsEarned else 0,
		DailyCoinDay = if type(source.DailyCoinDay) == "number" then source.DailyCoinDay else 0,
		ClaimedMilestoneFloors = if type(source.ClaimedMilestoneFloors) == "table"
			then source.ClaimedMilestoneFloors
			else {},
		CurrentFloor = 0,
		PurchaseIds = if type(source.PurchaseIds) == "table" then source.PurchaseIds else {},
		CoinPurchaseWeek = if type(source.CoinPurchaseWeek) == "string" then source.CoinPurchaseWeek else "",
		CoinsPurchased = if type(source.CoinsPurchased) == "number" then source.CoinsPurchased else 0,
		-- Sengaja tidak dibaca dari data tersimpan: sesi dungeon berakhir saat pemain keluar.
		InDungeon = false,
	}
end

-- Tidak yield dan tidak memberi tahu perubahan. true jika siklus mingguan baru dimulai.
local function resetWeeklyIfDue(profile: Profile): boolean
	local overdue = os.time() - profile.WeeklyResetAt
	if overdue < 0 then
		return false
	end
	profile.WeeklyEssenceEarned = 0
	profile.ClaimedMilestoneFloors = {}
	-- Maju dari jadwal lama, melewati minggu yang tidak dimainkan.
	profile.WeeklyResetAt += (math.floor(overdue / WEEK_SECONDS) + 1) * WEEK_SECONDS
	return true
end

-- Sisa jatah Coins penuh hari ini. Hari hanya boleh maju, supaya beda jam antar server tidak membuka jatah dua kali.
local function getDailyCoinsLeft(profile: Profile): number
	local today = os.time() // DAY_SECONDS
	if today > profile.DailyCoinDay then
		return Constants.DailyCoinCap
	end
	return math.max(0, Constants.DailyCoinCap - profile.DailyCoinsEarned)
end

-- Menambah Coins gratis dan mengembalikan jumlah yang masuk: penuh sampai jatah harian habis, sisanya
-- memakai DailyCoinOverRate. Tidak memberi tahu perubahan.
local function addDailyCoins(profile: Profile, amount: number): number
	local left = getDailyCoinsLeft(profile)
	local granted = Constants.GetDungeonCoins(amount, left)
	local today = os.time() // DAY_SECONDS
	if today > profile.DailyCoinDay then
		profile.DailyCoinDay = today
		profile.DailyCoinsEarned = 0
	end
	profile.Coins += granted
	profile.DailyCoinsEarned += math.min(amount, left)
	return granted
end

-- Minggu ISO 8601 menurut jam server (UTC), berganti setiap Senin 00:00 UTC. Dihitung sendiri karena
-- os.date di Luau menolak "%V". Tahun dan nomor minggu mengikuti hari Kamis pada minggu itu.
local function getIsoWeek(now: number): string
	local day = math.floor(now / DAY_SECONDS)
	local thursday = (day - (day + 3) % 7 + 3) * DAY_SECONDS -- hari 0 (1 Januari 1970) adalah Kamis
	local dayOfYear = assert(tonumber(os.date("!%j", thursday)))
	return string.format("%s-W%02d", os.date("!%Y", thursday), (dayOfYear - 1) // 7 + 1)
end

local function getCoinsPurchased(profile: Profile, week: string): number
	return if profile.CoinPurchaseWeek == week then profile.CoinsPurchased else 0
end

-- Aturan untuk membuka jendela beli. Pembelian yang sudah dibayar tidak ditolak dengan aturan ini.
local function getPurchaseError(profile: Profile, reward: Constants.TopupReward, week: string): PurchaseError?
	if reward.PlotTier then
		local expansion = Constants.PlotExpansions[reward.PlotTier]
		if profile.UnlockedPlots >= expansion.TotalPlots then
			return "PlotTierOwned"
		elseif profile.UnlockedPlots < expansion.TotalPlots - expansion.AddedPlots then
			return "PlotTierLocked"
		end
	end
	if reward.Coins and getCoinsPurchased(profile, week) + reward.Coins > Constants.WeeklyCoinPurchaseCap then
		return "WeeklyCoinLimit"
	end
	return nil
end

local function writeAndUnlock(player: Player, token: string, data: any)
	pendingWrites += 1
	local status = ProfileDataStore.Write(store, player.UserId, token, data, true)
	pendingWrites -= 1
	if status ~= "Ok" then
		warn(`[ProfileStore] Simpan terakhir {player.UserId} gagal: {status}`)
	end
end

local function assertPity(pity: number)
	assert(pity >= 0 and pity < math.huge and pity % 1 == 0, "Pity harus bilangan bulat nol atau lebih")
end

-- Mengeluarkan satu pet dari profil, juga dari tim.
local function removePet(profile: Profile, petId: string)
	profile.Pets[petId] = nil
	local slot = table.find(profile.PartyIds, petId)
	if slot then
		table.remove(profile.PartyIds, slot)
	end
end

local function recordCodexKey(profile: Profile, pet: Pet)
	profile.CodexKeys[PetCatalog.BuildCodexKey(pet.SpeciesId, pet.MutationId or "None", pet.SizeId or "Normal")] = true
end

-- Tidak yield. Tidak berbuat apa-apa jika profil sudah dilepas: catatannya tersimpan dan diselesaikan saat dimuat lagi.
local function finishTrade(player: Player, tradeId: string, outcome: ProfileDataStore.TradeOutcome)
	local profile = profiles[player]
	local pending = if profile then profile.PendingTrades[tradeId] else nil
	if not profile or not pending then
		return
	end
	profile.PendingTrades[tradeId] = nil
	if outcome == "Committed" then
		for _, pet in pending.Receive do
			profile.Pets[pet.Id] = pet
			-- Hanya menandai spesies baru; hitungan yang sudah ada tidak dinaikkan oleh trade.
			if not profile.Codex[pet.SpeciesId] then
				profile.Codex[pet.SpeciesId] = 1
			end
			recordCodexKey(profile, pet)
		end
	else
		for _, pet in pending.Give do
			profile.Pets[pet.Id] = pet
		end
	end
	notifyChanged(player, profile)
end

-- Yield sampai hasil trade diketahui, atau sampai tidak ada lagi profil di server ini yang menunggunya.
local function settleTrade(tradeId: string, proposed: ProfileDataStore.TradeOutcome, players: { Player })
	while true do
		local waiting = false
		for _, player in players do
			local profile = profiles[player]
			if profile and profile.PendingTrades[tradeId] then
				waiting = true
			end
		end
		if not waiting then
			return
		end
		local outcome = ProfileDataStore.DecideTrade(store, tradeId, proposed)
		if outcome ~= "Error" then
			for _, player in players do
				finishTrade(player, tradeId, outcome)
			end
			return
		end
		task.wait(TRADE_RETRY)
	end
end

local ProfileStore = {}

-- Yield. Mengembalikan false dan alasannya jika profil tidak bisa dimuat.
-- Saat gagal, pemain tidak boleh dibiarkan bermain dengan profil kosong.
function ProfileStore.Load(player: Player): (boolean, string?)
	if profiles[player] then
		return true, nil
	end
	if loading[player] then
		return false, "AlreadyLoading"
	end
	local state = { Cancelled = false }
	loading[player] = state
	local token = HttpService:GenerateGUID(false)
	local deadline = os.clock() + LOCK_WAIT
	local status, saved = ProfileDataStore.Acquire(store, player.UserId, token, SCHEMA_VERSION)
	while status == "Locked" and not state.Cancelled and os.clock() < deadline do
		task.wait(LOCK_RETRY)
		status, saved = ProfileDataStore.Acquire(store, player.UserId, token, SCHEMA_VERSION)
	end
	if status == "Ok" and state.Cancelled then
		-- Pemain keluar saat memuat: kembalikan data apa adanya dan lepas lock.
		writeAndUnlock(player, token, saved)
	end
	loading[player] = nil
	if state.Cancelled then
		return false, "Cancelled"
	elseif status ~= "Ok" then
		return false, status
	end

	local needsSave = migrate(saved)
	local profile = createProfile(saved)
	profiles[player] = profile
	tokens[player] = token
	lockedAt[player] = os.clock()
	notifyChanged(player, profile)
	dirty[player] = needsSave
	-- Trade yang terputus: ikuti hasilnya jika sudah ditetapkan, atau batalkan untuk kedua sisi jika belum.
	for tradeId in profile.PendingTrades do
		task.defer(settleTrade, tradeId, "Aborted", { player })
	end
	return true, nil
end

-- Isi profil diambil saat DataStore menulis, bukan saat Save dipanggil, jadi percobaan ulang
-- tidak pernah menimpa data dengan isi yang lebih lama. Tanda dirty dilepas pada saat yang sama, jadi
-- perubahan selama tulisan berjalan menandainya lagi.
local function createLiveStore(player: Player, profile: Profile): ProfileDataStore.Store
	return {
		UpdateAsync = function(_self: any, key: string, transform: (old: any) -> (any, { number }?)): any
			return store:UpdateAsync(key, function(old: any): (any, { number }?)
				local new, userIds = transform(old)
				if new ~= nil then
					new.Data = copyProfile(profile)
					if profiles[player] == profile then
						dirty[player] = false
					end
				end
				return new, userIds
			end)
		end,
	}
end

-- Mencatat hasil tulisan yang memakai saving[player].
local function finishWrite(
	player: Player,
	status: ProfileDataStore.WriteStatus
): ProfileDataStore.WriteStatus | "NotLoaded"
	saving[player] = nil
	if not profiles[player] then
		return "NotLoaded"
	end
	if status == "Ok" then
		lockedAt[player] = os.clock()
	end
	return status
end

-- Yield. Menyimpan tanpa melepas profil, sekaligus memperpanjang lock.
-- Panggilan untuk pemain yang sama berjalan bergiliran.
-- "LockLost" berarti server lain sudah mengambil profil ini: keluarkan pemain dari server.
function ProfileStore.Save(player: Player): ProfileDataStore.WriteStatus | "NotLoaded"
	while saving[player] do
		task.wait()
	end
	local profile = profiles[player]
	if not profile then
		return "NotLoaded"
	end
	saving[player] = true
	local status = ProfileDataStore.Write(createLiveStore(player, profile), player.UserId, tokens[player], profile, false)
	if status ~= "Ok" and profiles[player] then
		markDirty(player)
	end
	return finishWrite(player, status)
end

-- Yield. Seperti Save, tetapi profil yang tidak berubah tidak ditulis ulang: hanya lock-nya yang
-- diperpanjang setiap LOCK_RENEW_INTERVAL, supaya server lain tidak mengambil profil ini.
function ProfileStore.Autosave(player: Player): ProfileDataStore.WriteStatus | "NotLoaded"
	while saving[player] do
		task.wait()
	end
	if not profiles[player] then
		return "NotLoaded"
	elseif dirty[player] then
		return ProfileStore.Save(player)
	elseif os.clock() - lockedAt[player] < LOCK_RENEW_INTERVAL then
		return "Ok"
	end
	saving[player] = true
	return finishWrite(player, ProfileDataStore.RenewLock(store, player.UserId, tokens[player]))
end

-- Yield. Profil langsung tidak bisa diubah lagi, lalu disimpan dan lock dilepas.
function ProfileStore.Release(player: Player)
	local state = loading[player]
	if state then
		state.Cancelled = true
	end
	local profile, token = profiles[player], tokens[player]
	if not profile then
		return
	end
	-- Keluar dari game mengakhiri run dungeon.
	profile.InDungeon = false
	profile.CurrentFloor = 0
	profiles[player] = nil
	tokens[player] = nil
	dirty[player] = nil
	lockedAt[player] = nil
	writeAndUnlock(player, token, profile)
end

-- Yield sampai semua profil tersimpan. Dipakai saat server tutup.
function ProfileStore.ReleaseAll()
	for _, state in loading do
		state.Cancelled = true
	end
	local players = {}
	for player in profiles do
		table.insert(players, player)
	end
	for _, player in players do
		task.spawn(ProfileStore.Release, player)
	end
	while pendingWrites > 0 or next(loading) ~= nil do
		task.wait()
	end
end

-- Yield sampai profil dimuat. nil jika pemain keluar atau waktu habis.
function ProfileStore.WaitFor(player: Player, timeout: number): Profile?
	local deadline = os.clock() + timeout
	while not profiles[player] and player.Parent ~= nil and os.clock() < deadline do
		task.wait()
	end
	return ProfileStore.Get(player)
end

-- Mengembalikan salinan, jadi mengubah hasilnya tidak mengubah profil asli.
function ProfileStore.Get(player: Player): Profile?
	local profile = profiles[player]
	return if profile then copyProfile(profile) else nil
end

-- Callback dipanggil setiap kali profil berubah, dengan salinan profil terbaru.
function ProfileStore.OnChanged(callback: ChangedCallback)
	table.insert(changedCallbacks, callback)
end

-- false jika profil belum dimuat.
function ProfileStore.AddCoins(player: Player, amount: number): boolean
	assertAmount(amount)
	local profile = profiles[player]
	if not profile then
		return false
	end
	profile.Coins += amount
	notifyChanged(player, profile)
	return true
end

-- Menghapus satu pet dan memberi Coins dari jatah harian, sekaligus atau tidak sama sekali.
-- false jika profil belum dimuat, pet tidak dimiliki, atau sisa jatah kurang dari coins.
function ProfileStore.SellPet(player: Player, petId: string, coins: number): boolean
	assertAmount(coins)
	local profile = profiles[player]
	if not profile or not profile.Pets[petId] or getDailyCoinsLeft(profile) < coins then
		return false
	end
	addDailyCoins(profile, coins) -- jatahnya cukup, jadi selalu dibayar penuh
	return ProfileStore.RemovePets(player, { petId })
end

-- false jika profil belum dimuat atau saldo kurang. Saldo tidak berubah saat gagal.
function ProfileStore.SpendCoins(player: Player, amount: number): boolean
	assertAmount(amount)
	local profile = profiles[player]
	if not profile or profile.Coins < amount then
		return false
	end
	profile.Coins -= amount
	notifyChanged(player, profile)
	return true
end

-- false jika profil belum dimuat atau saldo kurang. Saldo tidak berubah saat gagal.
function ProfileStore.SpendShards(player: Player, amount: number): boolean
	assertAmount(amount)
	local profile = profiles[player]
	if not profile or profile.Shards < amount then
		return false
	end
	profile.Shards -= amount
	notifyChanged(player, profile)
	return true
end

-- false jika profil belum dimuat.
function ProfileStore.AddEssence(player: Player, amount: number): boolean
	assertAmount(amount)
	local profile = profiles[player]
	if not profile then
		return false
	end
	profile.Essence += amount
	notifyChanged(player, profile)
	return true
end

-- false jika profil belum dimuat atau saldo kurang. Saldo tidak berubah saat gagal.
function ProfileStore.SpendEssence(player: Player, amount: number): boolean
	assertAmount(amount)
	local profile = profiles[player]
	if not profile or profile.Essence < amount then
		return false
	end
	profile.Essence -= amount
	notifyChanged(player, profile)
	return true
end

-- Memotong Essence dan Shards sekaligus, atau tidak sama sekali.
-- false jika profil belum dimuat atau salah satunya kurang.
function ProfileStore.SpendFuseMaterials(player: Player, essence: number, shards: number): boolean
	assertAmount(essence)
	assertAmount(shards)
	local profile = profiles[player]
	if not profile or profile.Essence < essence or profile.Shards < shards then
		return false
	end
	profile.Essence -= essence
	profile.Shards -= shards
	notifyChanged(player, profile)
	return true
end

-- Menambah pet dan mencatatnya di Codex. Tanpa mutationId dan sizeId, pet memakai stat dasar.
-- Mengembalikan salinan pet baru dan apakah spesiesnya baru di Codex, atau nil jika profil belum dimuat.
function ProfileStore.AddPet(
	player: Player,
	speciesId: string,
	mutationId: string?,
	sizeId: string?,
	isUntradable: boolean?
): (Pet?, boolean)
	local tierId = assert(tierBySpecies[speciesId], `Spesies pet tidak dikenal: {speciesId}`)
	local profile = profiles[player]
	if not profile then
		return nil, false
	end
	local pet: Pet = {
		Id = HttpService:GenerateGUID(false),
		SpeciesId = speciesId,
		TierId = tierId,
		MutationId = mutationId,
		SizeId = sizeId,
		Untradable = if isUntradable then true else nil,
	}
	profile.Pets[pet.Id] = pet
	local obtained = profile.Codex[speciesId] or 0
	profile.Codex[speciesId] = obtained + 1
	recordCodexKey(profile, pet)
	notifyChanged(player, profile)
	return table.clone(pet), obtained == 0
end

-- Menghapus semua pet sekaligus, atau tidak sama sekali.
-- false jika profil belum dimuat, daftar kosong, ada Id ganda, atau ada pet yang tidak dimiliki.
function ProfileStore.RemovePets(player: Player, petIds: { string }): boolean
	local profile = profiles[player]
	if not profile or #petIds == 0 then
		return false
	end
	local seen: { [string]: boolean } = {}
	for _, petId in petIds do
		if seen[petId] or not profile.Pets[petId] then
			return false
		end
		seen[petId] = true
	end
	for _, petId in petIds do
		removePet(profile, petId)
	end
	notifyChanged(player, profile)
	return true
end

local function ownsAll(profile: Profile, petIds: { string }): boolean
	local seen: { [string]: boolean } = {}
	for _, petId in petIds do
		if seen[petId] or not profile.Pets[petId] then
			return false
		end
		seen[petId] = true
	end
	return true
end

-- Mengganti seluruh tim dungeon. Daftar kosong = tim dipilih otomatis. Tidak yield.
-- false jika profil belum dimuat, terlalu banyak pet, ada Id ganda, atau ada pet yang tidak dimiliki.
function ProfileStore.SetParty(player: Player, petIds: { string }): boolean
	local profile = profiles[player]
	if not profile or #petIds > Constants.DungeonTeamSize or not ownsAll(profile, petIds) then
		return false
	end
	profile.PartyIds = table.clone(petIds)
	notifyChanged(player, profile)
	return true
end

-- Mengeluarkan pet dari profil. Semua petId harus sudah dipastikan dimiliki.
local function takePets(profile: Profile, petIds: { string }): { Pet }
	local pets: { Pet } = {}
	for _, petId in petIds do
		table.insert(pets, profile.Pets[petId])
		removePet(profile, petId)
	end
	return pets
end

-- Yield. Menukar pet dua pemain: berhasil untuk keduanya atau tidak sama sekali, juga jika server mati di tengah.
-- 1. Pet kedua sisi ditahan di PendingTrades, lalu kedua profil disimpan.
-- 2. Hasil "Committed" ditulis sekali di key trade_<id>. Hanya tulisan ini yang menentukan trade berhasil.
-- 3. Pet dibagikan. Profil yang keburu dilepas menyelesaikannya sendiri saat dimuat lagi.
-- "Invalid" dikembalikan tanpa yield jika salah satu profil belum dimuat, ada Id ganda, atau ada pet yang tidak dimiliki.
function ProfileStore.TradePets(
	playerA: Player,
	petIdsA: { string },
	playerB: Player,
	petIdsB: { string }
): TradeResult
	assert(playerA ~= playerB, "Trade butuh dua pemain berbeda")
	local profileA, profileB = profiles[playerA], profiles[playerB]
	if not profileA or not profileB then
		return "Invalid"
	end
	if not ownsAll(profileA, petIdsA) or not ownsAll(profileB, petIdsB) then
		return "Invalid"
	end
	local tradeId = HttpService:GenerateGUID(false)
	local petsA, petsB = takePets(profileA, petIdsA), takePets(profileB, petIdsB)
	profileA.PendingTrades[tradeId] = { Give = petsA, Receive = copyPets(petsB) }
	profileB.PendingTrades[tradeId] = { Give = petsB, Receive = copyPets(petsA) }
	notifyChanged(playerA, profileA)
	notifyChanged(playerB, profileB)

	local statusB: string? = nil
	task.spawn(function()
		statusB = ProfileStore.Save(playerB)
	end)
	local statusA = ProfileStore.Save(playerA)
	while statusB == nil do
		task.wait()
	end
	-- Jangan pernah menulis "Committed" sebelum catatan kedua sisi pasti tersimpan.
	local outcome: ProfileDataStore.TradeOutcome | "Error" = "Aborted"
	if statusA == "Ok" and statusB == "Ok" then
		outcome = ProfileDataStore.DecideTrade(store, tradeId, "Committed")
	end
	if outcome == "Error" then
		-- Tulisannya mungkin sudah masuk, jadi pet tetap ditahan sampai hasilnya terbaca.
		task.delay(TRADE_RETRY, settleTrade, tradeId, "Committed", { playerA, playerB })
		return "Pending"
	end
	finishTrade(playerA, tradeId, outcome)
	finishTrade(playerB, tradeId, outcome)
	return outcome
end

-- false jika profil belum dimuat.
function ProfileStore.SetGachaPity(player: Player, pity: number): boolean
	assertPity(pity)
	local profile = profiles[player]
	if not profile then
		return false
	end
	profile.GachaPity = pity
	notifyChanged(player, profile)
	return true
end

-- Mengganti isi plot dengan salinan plot, atau mengosongkannya jika plot nil. Tidak yield.
-- false jika profil belum dimuat atau plot tidak ada.
function ProfileStore.SetPlot(player: Player, plotIndex: number, plot: Plot?): boolean
	local profile = profiles[player]
	if not profile or not profile.Plots[plotIndex] then
		return false
	end
	profile.Plots[plotIndex] = if plot then table.clone(plot) else {}
	notifyChanged(player, profile)
	return true
end

-- Mengubah InDungeon dan CurrentFloor sekaligus. currentFloor wajib 0 jika inDungeon false.
-- false jika profil belum dimuat.
function ProfileStore.SetInDungeon(player: Player, inDungeon: boolean, currentFloor: number): boolean
	assert(
		if inDungeon
			then currentFloor % 1 == 0 and currentFloor >= 1 and currentFloor <= Constants.MaxFloors
			else currentFloor == 0,
		"CurrentFloor tidak sesuai dengan InDungeon"
	)
	local profile = profiles[player]
	if not profile then
		return false
	end
	profile.InDungeon = inDungeon
	profile.CurrentFloor = currentFloor
	notifyChanged(player, profile)
	return true
end

-- Memulai siklus mingguan baru jika WeeklyResetAt sudah lewat. false jika profil belum dimuat.
function ProfileStore.RefreshWeeklyEssence(player: Player): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	if resetWeeklyIfDue(profile) then
		notifyChanged(player, profile)
	end
	return true
end

-- Menyelesaikan CurrentFloor dalam satu transaksi tanpa yield: reset mingguan jika perlu, beri Coins
-- (lihat addDailyCoins), Shards, dan Essence (lantai + milestone yang belum diklaim, dibatasi WeeklyEssenceCap), lalu naik lantai atau mengakhiri run setelah lantai terakhir.
-- nil jika profil belum dimuat, pemain di luar dungeon, atau CurrentFloor tidak valid.
function ProfileStore.CompleteFloor(player: Player): FloorReward?
	local profile = profiles[player]
	if not profile or not profile.InDungeon then
		return nil
	end
	local floor = profile.CurrentFloor
	local shards, baseEssence = Constants.ShardsPerFloor[floor], Constants.EssencePerFloor[floor]
	if not shards or not baseEssence then
		return nil
	end

	resetWeeklyIfDue(profile)
	local remainingCap = math.max(0, Constants.WeeklyEssenceCap - profile.WeeklyEssenceEarned)
	local floorEssence = math.min(baseEssence, remainingCap)
	local milestoneEssence = 0
	if not table.find(profile.ClaimedMilestoneFloors, floor) then
		milestoneEssence = math.min(Constants.MilestoneEssenceBonus[floor] or 0, remainingCap - floorEssence)
	end
	if milestoneEssence > 0 then
		table.insert(profile.ClaimedMilestoneFloors, floor)
	end
	local essence = floorEssence + milestoneEssence
	local coins = addDailyCoins(profile, Constants.CoinsPerFloor[floor])
	profile.Shards += shards
	profile.Essence += essence
	profile.WeeklyEssenceEarned += essence

	local completed = floor >= Constants.MaxFloors
	profile.CurrentFloor = if completed then 0 else floor + 1
	profile.InDungeon = not completed
	notifyChanged(player, profile)
	return {
		Floor = floor,
		Coins = coins,
		Shards = shards,
		Essence = essence,
		MilestoneEssence = milestoneEssence,
		CurrentFloor = profile.CurrentFloor,
		Completed = completed,
	}
end

-- Memeriksa apakah produk boleh ditawarkan ke pemain sekarang, tanpa mengubah profil. nil = boleh.
function ProfileStore.GetPurchaseError(player: Player, reward: Constants.TopupReward): PurchaseError?
	local profile = profiles[player]
	if not profile then
		return "ProfileNotLoaded"
	end
	return getPurchaseError(profile, reward, getIsoWeek(os.time()))
end

-- Memberi hadiah Developer Product dan mencatat PurchaseId dalam satu transaksi tanpa yield, jadi
-- keduanya selalu tersimpan bersama. PurchaseId yang sudah tercatat tidak memberi hadiah lagi.
-- Robux pemain sudah terpakai, jadi urutan tier dan kuota mingguan tidak menolak hadiah di sini.
-- Pemanggil tetap harus menyimpan profil.
function ProfileStore.GrantPurchase(player: Player, purchaseId: string, reward: Constants.TopupReward): PurchaseGrant
	local profile = profiles[player]
	if not profile then
		return "ProfileNotLoaded"
	end
	if table.find(profile.PurchaseIds, purchaseId) then
		return "AlreadyGranted"
	end
	table.insert(profile.PurchaseIds, purchaseId)
	if #profile.PurchaseIds > MAX_PURCHASE_IDS then
		table.remove(profile.PurchaseIds, 1)
	end

	local result: PurchaseGrant = "Granted"
	if reward.PlotTier then
		if profile.UnlockedPlots >= Constants.MaxUnlockedPlots then
			profile.Shards += Constants.MaxedPlotShards[reward.PlotTier]
			result = "PlotsConverted"
		else
			local addedPlots = Constants.PlotExpansions[reward.PlotTier].AddedPlots
			local totalPlots = math.min(profile.UnlockedPlots + addedPlots, Constants.MaxUnlockedPlots)
			for index = profile.UnlockedPlots + 1, totalPlots do
				profile.Plots[index] = {}
			end
			profile.UnlockedPlots = totalPlots
		end
	end
	if reward.Coins then
		local week = getIsoWeek(os.time())
		profile.CoinsPurchased = getCoinsPurchased(profile, week) + reward.Coins
		profile.CoinPurchaseWeek = week
		profile.Coins += reward.Coins
		if profile.CoinsPurchased > Constants.WeeklyCoinPurchaseCap then
			result = "GrantedOverCoinLimit"
		end
	end
	if reward.Shards then
		profile.Shards += reward.Shards
	end
	notifyChanged(player, profile)
	return result
end

return table.freeze(ProfileStore)
