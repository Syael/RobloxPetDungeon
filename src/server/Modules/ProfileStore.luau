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

local Constants = require(ReplicatedStorage.Configs.Constants)
local HomeCatalog = require(ReplicatedStorage.Configs.HomeCatalog)
local LoginCatalog = require(ReplicatedStorage.Configs.LoginCatalog)
local PetCatalog = require(ReplicatedStorage.Configs.PetCatalog)
local QuestCatalog = require(ReplicatedStorage.Configs.QuestCatalog)
local ProfileDataStore = require(ServerScriptService.Modules.ProfileDataStore)

local STORE_NAME = "PlayerSave_v1" -- profil pemain dan hasil trade
-- Naikkan setiap kali bentuk Profile berubah, dan tambahkan langkahnya di MIGRATIONS jika perlu.
-- Versi 2: PartyIds. Versi 3: DailyCoinsEarned dan DailyCoinDay.
-- Versi 4: WeeklyCoinPacksBought dan WeeklyShardPacksBought, menggantikan CoinPurchaseWeek dan CoinsPurchased.
-- Versi 5: DailyShardsEarned, WeeklyMythicsReceived, dan HighestFloor.
-- Versi 6: ShowTitle dan AutoReplant.
-- Versi 7: HeldPurchases.
-- Versi 8: Seeds, Quests, Buffs, dan HubReturn.
-- Versi 9: Login. Versi 10: WeeklySeedsBought. Versi 11: HomeTier dan HomeStyle.
local SCHEMA_VERSION = 11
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
	MarketHoldUntil: number?, -- os.time() saat pet yang dibeli di pasar boleh dijual lagi; nil = tidak ditahan
}

export type Plot = {
	SeedId: string?, -- nil = plot kosong
	PlantedAt: number?, -- os.time() saat ditanam
	ReadyAt: number?, -- os.time() saat bisa dipanen
	UsedTonic: boolean?,
	RitualSteps: number?,
	ChronoUses: number?, -- jumlah ChronoDew yang sudah dipakai pada tanaman ini
	WateredUntil: number?, -- os.time() saat tanah kering lagi; nil = belum disiram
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

-- Paket yang sudah dibayar tetapi belum boleh diterima. PurchaseId-nya sudah ada di PurchaseIds.
export type HeldPurchase = {
	PurchaseId: string,
	Coins: number?,
	Shards: number?,
}

-- Posisi HumanoidRootPart di Hub sebelum pemain pergi ke area lain.
export type HubReturn = { X: number, Y: number, Z: number, Yaw: number }

export type Profile = {
	SchemaVersion: number,
	Coins: number,
	Essence: number, -- bahan fuse
	Shards: number, -- bahan fuse
	Pets: { [string]: Pet }, -- kunci: Pet.Id
	Seeds: { [string]: number }, -- bibit gratis dari quest dan login per Id SeedCatalog; dipakai sebelum membayar
	Quests: { [string]: QuestCatalog.QuestState }, -- quest yang pernah diambil; kunci: Id di QuestCatalog
	Login: LoginCatalog.LoginState, -- hadiah Login 7 Hari
	Buffs: { [string]: number }, -- os.time() saat ramuan berakhir; kunci: Id di PotionCatalog
	HubReturn: HubReturn?,
	PartyIds: { string }, -- Pet.Id tim dungeon pilihan pemain, urut slot; kosong = dipilih otomatis
	PendingTrades: { [string]: PendingTrade }, -- kunci: TradeId
	Codex: { [string]: number }, -- jumlah pet yang pernah didapat per SpeciesId (trade hanya mencatat spesies baru), tidak berkurang saat pet dihapus
	CodexKeys: { [string]: boolean }, -- kombinasi yang pernah didapat; kunci: PetCatalog.BuildCodexKey
	GachaPity: number, -- jumlah gacha beruntun tanpa tier pity
	UnlockedPlots: number, -- BaseUnlockedPlots sampai MaxUnlockedPlots
	Plots: { Plot }, -- indeks 1 sampai UnlockedPlots
	PlotRituals: { [string]: PlotRitual }, -- kunci: tostring(nomor slot); hanya ritual yang sedang berjalan
	WeeklyEssenceEarned: number, -- Essence dari dungeon dan konversi pet pada siklus mingguan ini
	WeeklyMythicsReceived: number, -- pet Mythic yang diterima lewat trade pada siklus mingguan ini
	WeeklyResetAt: number, -- os.time() saat siklus mingguan berikutnya dimulai
	DailyCoinsEarned: number, -- Coins dari dungeon dan penjualan pet pada DailyCoinDay, paling banyak DailyCoinHardCap
	DailyShardsEarned: number, -- Shards dari dungeon pada DailyCoinDay, paling banyak DailyShardHardCap
	DailyCoinDay: number, -- nomor hari UTC sejak 1970, untuk Coins dan Shards
	ClaimedMilestoneFloors: { number }, -- lantai yang bonus milestone-nya sudah dibayar pada siklus ini
	CurrentFloor: number, -- lantai dungeon yang sedang dijalani; 0 = di luar dungeon
	HighestFloor: number, -- lantai tertinggi yang pernah dicapai; syarat membuka trade
	PurchaseIds: { string }, -- Developer Product yang hadiahnya sudah diberikan, terlama di depan
	HeldPurchases: { HeldPurchase }, -- terlama di depan; diserahkan lewat ReleaseHeldPurchases
	WeeklyCoinPacksBought: number, -- paket Coins dari Robux pada siklus mingguan ini
	WeeklyShardPacksBought: number, -- paket Shards dari Robux pada siklus mingguan ini
	WeeklySeedsBought: { [string]: number }, -- bibit ber-WeeklyLimit yang dibeli pada siklus mingguan ini; kunci: SeedId
	HomeTier: number, -- tier rumah yang dibeli dengan Coins, mulai dari 1; tier dari Game Pass tidak dicatat di sini
	HomeStyle: number, -- tier rumah yang dipilih untuk tampil; 0 = tertinggi yang dimiliki
	ShowTitle: boolean, -- title tampil di atas kepala
	AutoReplant: boolean, -- hanya berpengaruh bagi pemilik Royal Keeper Pass
	InDungeon: boolean, -- lock gacha, fuse, konversi, dan plot; selalu false saat profil dimuat
}

-- Pilihan pemain yang boleh diubah lewat SetPreference.
export type PreferenceKey = "ShowTitle" | "AutoReplant"

export type FloorReward = {
	Floor: number, -- lantai yang baru diselesaikan
	Coins: number, -- setelah batas harian
	Shards: number, -- setelah batas harian
	Essence: number, -- termasuk MilestoneEssence, setelah dibatasi WeeklyEssenceCap
	MilestoneEssence: number,
	CurrentFloor: number, -- 0 jika run selesai
	Completed: boolean,
}

export type PurchaseError =
	"ProfileNotLoaded"
	| "PlotTierLocked" -- tier sebelumnya belum dibeli
	| "PlotTierOwned"
	| "WeeklyPackLimit"

export type PurchaseGrant =
	"ProfileNotLoaded" -- satu-satunya hasil tanpa hadiah
	| "Granted"
	| "AlreadyGranted"
	| "Held" -- disimpan di HeldPurchases
	| "Substituted" -- diganti pet tetap dari Constants.PurchaseSubstitutes

export type ReleasedPurchase = { Status: PurchaseGrant, Coins: number?, Shards: number?, Pet: Pet? }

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
	local heldPurchases: { HeldPurchase } = {}
	for index, held in profile.HeldPurchases do
		heldPurchases[index] = table.clone(held)
	end
	local quests: { [string]: QuestCatalog.QuestState } = {}
	for questId, state in profile.Quests do
		quests[questId] = table.clone(state)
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
		Seeds = table.clone(profile.Seeds),
		Quests = quests,
		Login = table.clone(profile.Login),
		Buffs = table.clone(profile.Buffs),
		HubReturn = if profile.HubReturn then table.clone(profile.HubReturn) else nil,
		PartyIds = table.clone(profile.PartyIds),
		PendingTrades = pendingTrades,
		Codex = table.clone(profile.Codex),
		CodexKeys = table.clone(profile.CodexKeys),
		GachaPity = profile.GachaPity,
		UnlockedPlots = profile.UnlockedPlots,
		Plots = plots,
		PlotRituals = plotRituals,
		WeeklyEssenceEarned = profile.WeeklyEssenceEarned,
		WeeklyMythicsReceived = profile.WeeklyMythicsReceived,
		WeeklyResetAt = profile.WeeklyResetAt,
		DailyCoinsEarned = profile.DailyCoinsEarned,
		DailyShardsEarned = profile.DailyShardsEarned,
		DailyCoinDay = profile.DailyCoinDay,
		ClaimedMilestoneFloors = table.clone(profile.ClaimedMilestoneFloors),
		CurrentFloor = profile.CurrentFloor,
		HighestFloor = profile.HighestFloor,
		PurchaseIds = table.clone(profile.PurchaseIds),
		HeldPurchases = heldPurchases,
		WeeklyCoinPacksBought = profile.WeeklyCoinPacksBought,
		WeeklyShardPacksBought = profile.WeeklyShardPacksBought,
		WeeklySeedsBought = table.clone(profile.WeeklySeedsBought),
		HomeTier = profile.HomeTier,
		HomeStyle = profile.HomeStyle,
		ShowTitle = profile.ShowTitle,
		AutoReplant = profile.AutoReplant,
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
				WateredUntil = if type(plot.WateredUntil) == "number" then plot.WateredUntil else nil,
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

-- Hanya jumlah yang berupa angka positif.
local function createCounts(saved: any): { [string]: number }
	local counts: { [string]: number } = {}
	if type(saved) == "table" then
		for id, count in saved do
			if type(id) == "string" and type(count) == "number" and count > 0 then
				counts[id] = count
			end
		end
	end
	return counts
end

local function createQuests(saved: any): { [string]: QuestCatalog.QuestState }
	local quests: { [string]: QuestCatalog.QuestState } = {}
	if type(saved) == "table" then
		for questId, state in saved do
			if type(questId) == "string" and type(state) == "table" and type(state.Progress) == "number" then
				quests[questId] = {
					Progress = state.Progress,
					ClaimedDay = if type(state.ClaimedDay) == "number" then state.ClaimedDay else nil,
				}
			end
		end
	end
	return quests
end

local function createLogin(saved: any): LoginCatalog.LoginState
	local source = if type(saved) == "table" then saved else {}
	return {
		Step = if type(source.Step) == "number" then math.clamp(math.floor(source.Step), 0, #LoginCatalog.Rewards) else 0,
		LastClaimDay = if type(source.LastClaimDay) == "number" then source.LastClaimDay else 0,
	}
end

local function createHubReturn(saved: any): HubReturn?
	if
		type(saved) == "table"
		and type(saved.X) == "number"
		and type(saved.Y) == "number"
		and type(saved.Z) == "number"
		and type(saved.Yaw) == "number"
	then
		return { X = saved.X, Y = saved.Y, Z = saved.Z, Yaw = saved.Yaw }
	end
	return nil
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
		Seeds = createCounts(source.Seeds),
		Quests = createQuests(source.Quests),
		Login = createLogin(source.Login),
		Buffs = createCounts(source.Buffs),
		HubReturn = createHubReturn(source.HubReturn),
		PartyIds = createPartyIds(source.PartyIds, pets),
		PendingTrades = if type(source.PendingTrades) == "table" then source.PendingTrades else {},
		Codex = if type(source.Codex) == "table" then source.Codex else {},
		CodexKeys = if type(source.CodexKeys) == "table" then source.CodexKeys else {},
		GachaPity = if type(source.GachaPity) == "number" then source.GachaPity else 0,
		UnlockedPlots = unlockedPlots,
		Plots = createPlots(source.Plots, unlockedPlots),
		PlotRituals = createPlotRituals(source.PlotRituals),
		WeeklyEssenceEarned = if type(source.WeeklyEssenceEarned) == "number" then source.WeeklyEssenceEarned else 0,
		WeeklyMythicsReceived = if type(source.WeeklyMythicsReceived) == "number" then source.WeeklyMythicsReceived else 0,
		WeeklyResetAt = if type(source.WeeklyResetAt) == "number" then source.WeeklyResetAt else os.time() + WEEK_SECONDS,
		DailyCoinsEarned = if type(source.DailyCoinsEarned) == "number" then source.DailyCoinsEarned else 0,
		DailyShardsEarned = if type(source.DailyShardsEarned) == "number" then source.DailyShardsEarned else 0,
		DailyCoinDay = if type(source.DailyCoinDay) == "number" then source.DailyCoinDay else 0,
		ClaimedMilestoneFloors = if type(source.ClaimedMilestoneFloors) == "table"
			then source.ClaimedMilestoneFloors
			else {},
		CurrentFloor = 0,
		HighestFloor = if type(source.HighestFloor) == "number" then source.HighestFloor else 0,
		PurchaseIds = if type(source.PurchaseIds) == "table" then source.PurchaseIds else {},
		HeldPurchases = if type(source.HeldPurchases) == "table" then source.HeldPurchases else {},
		WeeklyCoinPacksBought = if type(source.WeeklyCoinPacksBought) == "number" then source.WeeklyCoinPacksBought else 0,
		WeeklyShardPacksBought = if type(source.WeeklyShardPacksBought) == "number"
			then source.WeeklyShardPacksBought
			else 0,
		WeeklySeedsBought = createCounts(source.WeeklySeedsBought),
		HomeTier = if type(source.HomeTier) == "number" then math.clamp(source.HomeTier, 1, #HomeCatalog.Homes) else 1,
		HomeStyle = if type(source.HomeStyle) == "number" then math.clamp(source.HomeStyle, 0, #HomeCatalog.Homes) else 0,
		ShowTitle = source.ShowTitle ~= false,
		AutoReplant = source.AutoReplant ~= false,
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
	profile.WeeklyMythicsReceived = 0
	profile.ClaimedMilestoneFloors = {}
	profile.WeeklyCoinPacksBought = 0
	profile.WeeklyShardPacksBought = 0
	profile.WeeklySeedsBought = {}
	for _, quest in QuestCatalog.Quests do
		if quest.IsWeekly then
			profile.Quests[quest.Id] = nil
		end
	end
	-- Maju dari jadwal lama, melewati minggu yang tidak dimainkan.
	profile.WeeklyResetAt += (math.floor(overdue / WEEK_SECONDS) + 1) * WEEK_SECONDS
	return true
end

-- Hari hanya boleh maju, supaya beda jam antar server tidak membuka jatah dua kali. Tidak memberi tahu perubahan.
local function resetDailyIfDue(profile: Profile)
	local today = os.time() // DAY_SECONDS
	if today > profile.DailyCoinDay then
		profile.DailyCoinDay = today
		profile.DailyCoinsEarned = 0
		profile.DailyShardsEarned = 0
	end
end

-- Menambah progres quest aktif yang menunggu event ini. Tidak memberi tahu perubahan. true jika ada yang berubah.
local function advanceQuests(profile: Profile, event: QuestCatalog.QuestEvent): boolean
	local changed = false
	for questId, state in profile.Quests do
		local quest = QuestCatalog.Get(questId)
		if quest and quest.Event == event and not state.ClaimedDay and state.Progress < quest.Goal then
			state.Progress += 1
			changed = true
		end
	end
	return changed
end

-- Pet yang dimiliki, termasuk tempat untuk trade yang hasilnya belum diketahui.
local function countPets(profile: Profile): number
	local count = 0
	for _ in profile.Pets do
		count += 1
	end
	for _, pending in profile.PendingTrades do
		count += math.max(#pending.Give, #pending.Receive)
	end
	return count
end

local function countMythics(pets: { Pet }): number
	local count = 0
	for _, pet in pets do
		if pet.TierId == "Mythic" then
			count += 1
		end
	end
	return count
end

-- true jika satu paket lagi melewati batas mingguan. coinPacks dan shardPacks adalah jumlah pada siklus ini.
local function isPackLimitReached(reward: Constants.TopupReward, coinPacks: number, shardPacks: number): boolean
	return (reward.Coins ~= nil and coinPacks >= Constants.WeeklyCoinPackCap)
		or (reward.Shards ~= nil and shardPacks >= Constants.WeeklyShardPackCap)
end

-- Aturan untuk membuka jendela beli. Pembelian yang sudah dibayar tidak ditolak dengan aturan ini.
local function getPurchaseError(profile: Profile, reward: Constants.TopupReward): PurchaseError?
	if reward.PlotTier then
		local expansion = Constants.PlotExpansions[reward.PlotTier]
		if profile.UnlockedPlots >= expansion.TotalPlots then
			return "PlotTierOwned"
		elseif profile.UnlockedPlots < expansion.TotalPlots - expansion.AddedPlots then
			return "PlotTierLocked"
		end
	end
	-- Di siklus baru hitungannya mulai dari 0; direset saat hadiah diberikan. Titipan ikut memakai jatah.
	local isNewWeek = os.time() >= profile.WeeklyResetAt
	local coinPacks = if isNewWeek then 0 else profile.WeeklyCoinPacksBought
	local shardPacks = if isNewWeek then 0 else profile.WeeklyShardPacksBought
	for _, held in profile.HeldPurchases do
		if held.Coins then
			coinPacks += 1
		else
			shardPacks += 1
		end
	end
	return if isPackLimitReached(reward, coinPacks, shardPacks) then "WeeklyPackLimit" else nil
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

-- Tidak memberi tahu perubahan. Mengembalikan pet yang tersimpan dan apakah spesiesnya baru di Codex.
local function insertPet(
	profile: Profile,
	speciesId: string,
	mutationId: string?,
	sizeId: string?,
	isUntradable: boolean?
): (Pet, boolean)
	local pet: Pet = {
		Id = HttpService:GenerateGUID(false),
		SpeciesId = speciesId,
		TierId = assert(tierBySpecies[speciesId], `Spesies pet tidak dikenal: {speciesId}`),
		MutationId = mutationId,
		SizeId = sizeId,
		Untradable = if isUntradable then true else nil,
	}
	profile.Pets[pet.Id] = pet
	local obtained = profile.Codex[speciesId] or 0
	profile.Codex[speciesId] = obtained + 1
	recordCodexKey(profile, pet)
	return pet, obtained == 0
end

-- Menyerahkan satu paket Coins atau Shards. currencyError dari PolicyGuard.GetCurrencyError; nil = boleh diterima.
-- Tidak yield dan tidak memberi tahu perubahan. Pemanggil sudah memanggil resetWeeklyIfDue.
local function deliverPack(profile: Profile, reward: Constants.TopupReward, currencyError: string?): (PurchaseGrant, Pet?)
	if currencyError == "PurchaseRestricted" then
		local substitute = if reward.Coins then Constants.PurchaseSubstitutes.Coins else Constants.PurchaseSubstitutes.Shards
		local pet = insertPet(profile, substitute.SpeciesId, substitute.MutationId, nil, true)
		return "Substituted", table.clone(pet)
	end
	if
		currencyError ~= nil
		or isPackLimitReached(reward, profile.WeeklyCoinPacksBought, profile.WeeklyShardPacksBought)
	then
		return "Held", nil
	end
	if reward.Coins then
		profile.Coins += reward.Coins
		profile.WeeklyCoinPacksBought += 1
	elseif reward.Shards then
		profile.Shards += reward.Shards
		profile.WeeklyShardPacksBought += 1
	end
	return "Granted", nil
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
		resetWeeklyIfDue(profile)
		profile.WeeklyMythicsReceived += countMythics(pending.Receive)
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
	if not profile or not profile.Pets[petId] then
		return false
	end
	resetDailyIfDue(profile)
	if profile.DailyCoinsEarned + coins > Constants.DailyCoinCap then
		return false
	end
	profile.Coins += coins
	profile.DailyCoinsEarned += coins
	return ProfileStore.RemovePets(player, { petId })
end

-- Menghapus satu pet dan memberi Essence dari jatah mingguan, sekaligus atau tidak sama sekali. essence boleh 0.
-- false jika profil belum dimuat, pet tidak dimiliki, atau sisa jatah kurang dari essence.
function ProfileStore.ConvertPet(player: Player, petId: string, essence: number): boolean
	assert(essence >= 0 and essence < math.huge and essence % 1 == 0, "Essence harus bilangan bulat nol atau lebih")
	local profile = profiles[player]
	if not profile or not profile.Pets[petId] then
		return false
	end
	resetWeeklyIfDue(profile)
	if essence > 0 and profile.WeeklyEssenceEarned + essence > Constants.WeeklyEssenceCap then
		return false
	end
	profile.Essence += essence
	profile.WeeklyEssenceEarned += essence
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

-- Membayar satu bibit Essence dan mencatatnya ke batas mingguan dalam satu langkah. Tidak yield.
-- false jika profil belum dimuat, saldo kurang, atau limit sudah tercapai. Profil tidak berubah saat gagal.
function ProfileStore.BuyLimitedSeed(player: Player, seedId: string, essence: number, limit: number): boolean
	assertAmount(essence)
	local profile = profiles[player]
	if not profile then
		return false
	end
	resetWeeklyIfDue(profile)
	local bought = profile.WeeklySeedsBought[seedId] or 0
	if bought >= limit or profile.Essence < essence then
		return false
	end
	profile.Essence -= essence
	profile.WeeklySeedsBought[seedId] = bought + 1
	notifyChanged(player, profile)
	return true
end

-- Memakai satu bibit gratis. false jika profil belum dimuat atau bibitnya tidak ada.
function ProfileStore.SpendSeed(player: Player, seedId: string): boolean
	local profile = profiles[player]
	local count = if profile then profile.Seeds[seedId] else nil
	if not profile or not count then
		return false
	end
	profile.Seeds[seedId] = if count > 1 then count - 1 else nil
	notifyChanged(player, profile)
	return true
end

-- Membayar Coins dan memperpanjang satu buff, sekaligus atau tidak sama sekali. Mengembalikan alasan gagal, atau
-- nil dan os.time() saat buff berakhir.
function ProfileStore.BuyBuff(
	player: Player,
	buffId: string,
	costCoins: number,
	duration: number,
	maxStack: number
): (string?, number?)
	assertAmount(costCoins)
	assertAmount(duration)
	local profile = profiles[player]
	if not profile then
		return "ProfileNotLoaded", nil
	elseif profile.InDungeon then
		return "InDungeon", nil
	end
	local now = os.time()
	local endsAt = math.max(profile.Buffs[buffId] or 0, now) + duration
	if endsAt - now > maxStack then
		return "BuffLimit", nil
	elseif profile.Coins < costCoins then
		return "InsufficientCoins", nil
	end
	profile.Coins -= costCoins
	profile.Buffs[buffId] = endsAt
	notifyChanged(player, profile)
	return nil, endsAt
end

-- Mengambil quest. Mengembalikan alasan gagal, atau nil jika berhasil.
function ProfileStore.AcceptQuest(player: Player, questId: string): string?
	local profile = profiles[player]
	local quest = QuestCatalog.Get(questId)
	if not profile then
		return "ProfileNotLoaded"
	elseif not quest then
		return "UnknownQuest"
	elseif
		quest.TurnInTier -- tidak perlu diambil dulu, lihat TurnInQuestPets
		or QuestCatalog.GetStatus(quest, profile.Quests[questId], os.time() // DAY_SECONDS) ~= "Available"
	then
		return "QuestNotAvailable"
	end
	profile.Quests[questId] = { Progress = 0 }
	notifyChanged(player, profile)
	return nil
end

-- Dipanggil service setelah aksinya berhasil. FloorCleared sudah dicatat CompleteFloor.
function ProfileStore.ReportQuestEvent(player: Player, event: QuestCatalog.QuestEvent)
	local profile = profiles[player]
	if profile and advanceQuests(profile, event) then
		notifyChanged(player, profile)
	end
end

-- Memberi hadiah dan menandai quest sudah diklaim dalam satu transaksi tanpa yield. Coins quest harian memakai batas
-- harian yang sama dengan dungeon. Quest sekali klaim dibayar penuh di luar batas itu, karena hadiahnya tidak bisa
-- diulang. Mengembalikan alasan gagal, atau nil dan Coins yang benar-benar diterima.
function ProfileStore.ClaimQuest(player: Player, questId: string): (string?, number?)
	local profile = profiles[player]
	local quest = QuestCatalog.Get(questId)
	if not profile then
		return "ProfileNotLoaded", nil
	elseif not quest then
		return "UnknownQuest", nil
	end
	local today = os.time() // DAY_SECONDS
	if QuestCatalog.GetStatus(quest, profile.Quests[questId], today) ~= "Complete" then
		return "QuestNotComplete", nil
	end
	local coins = quest.Coins
	if quest.IsDaily then
		resetDailyIfDue(profile)
		coins = Constants.GetDungeonCoins(quest.Coins, profile.DailyCoinsEarned, 0)
		profile.DailyCoinsEarned += coins
	end
	profile.Coins += coins
	for seedId, count in quest.Seeds do
		profile.Seeds[seedId] = (profile.Seeds[seedId] or 0) + count
	end
	profile.Quests[questId].ClaimedDay = today
	notifyChanged(player, profile)
	return nil, coins
end

-- Menyerahkan pet untuk quest TurnInTier dan memberi hadiahnya dalam satu transaksi tanpa yield.
-- Mengembalikan alasan gagal, atau nil jika berhasil. Profil tidak berubah saat gagal.
function ProfileStore.TurnInQuestPets(player: Player, questId: string, petIds: { string }): string?
	local profile = profiles[player]
	local quest = QuestCatalog.Get(questId)
	if not profile then
		return "ProfileNotLoaded"
	elseif not quest or not quest.TurnInTier then
		return "UnknownQuest"
	end
	resetWeeklyIfDue(profile)
	local today = os.time() // DAY_SECONDS
	if QuestCatalog.GetStatus(quest, profile.Quests[questId], today) ~= "Available" then
		return "QuestNotAvailable"
	elseif #petIds ~= quest.Goal then
		return "WrongPetCount"
	end
	local seen: { [string]: boolean } = {}
	for _, petId in petIds do
		local pet = profile.Pets[petId]
		if seen[petId] then
			return "DuplicatePet"
		elseif not pet then
			return "PetNotOwned"
		elseif pet.TierId ~= quest.TurnInTier then
			return "WrongPetTier"
		elseif table.find(profile.PartyIds, petId) then
			return "PetInTeam"
		end
		seen[petId] = true
	end
	for _, petId in petIds do
		removePet(profile, petId)
	end
	profile.Coins += quest.Coins
	for seedId, count in quest.Seeds do
		profile.Seeds[seedId] = (profile.Seeds[seedId] or 0) + count
	end
	profile.Quests[questId] = { Progress = quest.Goal, ClaimedDay = today }
	notifyChanged(player, profile)
	return nil
end

-- Memberi hadiah login hari ini dan mencatat klaimnya dalam satu transaksi tanpa yield. Dibayar penuh di luar batas
-- harian. Mengembalikan alasan gagal, atau nil dan nomor hari (indeks LoginCatalog.Rewards) yang diklaim.
function ProfileStore.ClaimLogin(player: Player): (string?, number?)
	local profile = profiles[player]
	if not profile then
		return "ProfileNotLoaded", nil
	end
	local today = os.time() // DAY_SECONDS
	local status = LoginCatalog.GetStatus(profile.Login, today)
	if not status.CanClaim then
		return "LoginAlreadyClaimed", nil
	end
	local reward = LoginCatalog.Rewards[status.NextDay]
	profile.Coins += reward.Coins or 0
	profile.Shards += reward.Shards or 0
	for seedId, count in reward.Seeds do
		profile.Seeds[seedId] = (profile.Seeds[seedId] or 0) + count
	end
	profile.Login = { Step = status.NextDay, LastClaimDay = today }
	notifyChanged(player, profile)
	return nil, status.NextDay
end

-- false jika profil belum dimuat.
function ProfileStore.SetHubReturn(player: Player, hubReturn: HubReturn): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	profile.HubReturn = table.clone(hubReturn)
	notifyChanged(player, profile)
	return true
end

-- Memotong Essence dan Shards sekaligus, atau tidak sama sekali.
-- false jika profil belum dimuat atau salah satunya kurang.
-- refundShards langsung dikembalikan, tetapi saldo tetap harus cukup untuk shards penuh.
function ProfileStore.SpendFuseMaterials(player: Player, essence: number, shards: number, refundShards: number): boolean
	assertAmount(shards)
	assert(essence == 0 or essence > 0 and essence % 1 == 0, "Essence harus bilangan bulat nol atau lebih")
	assert(refundShards >= 0 and refundShards <= shards and refundShards % 1 == 0, "Pengembalian tidak sah")
	local profile = profiles[player]
	if not profile or profile.Essence < essence or profile.Shards < shards then
		return false
	end
	profile.Essence -= essence
	profile.Shards -= shards - refundShards
	notifyChanged(player, profile)
	return true
end

-- true jika tidak ada tempat untuk satu pet lagi. Periksa ini sebelum memotong biaya dan memanggil AddPet.
function ProfileStore.IsInventoryFull(player: Player): boolean
	local profile = profiles[player]
	return profile ~= nil and countPets(profile) >= Constants.MaxPets
end

-- Alasan player tidak boleh menerima pets sambil menyerahkan giveCount pet, atau nil jika boleh. Tidak yield.
function ProfileStore.GetReceiveError(player: Player, pets: { Pet }, giveCount: number): string?
	local profile = profiles[player]
	if not profile then
		return "ProfileNotLoaded"
	end
	local mythics = countMythics(pets)
	local received = if os.time() >= profile.WeeklyResetAt then 0 else profile.WeeklyMythicsReceived
	for _, pending in profile.PendingTrades do
		received += countMythics(pending.Receive)
	end
	if mythics > 0 and received + mythics > Constants.WeeklyMythicTradeCap then
		return "MythicTradeLimit"
	end
	if #pets > giveCount and countPets(profile) - giveCount + #pets > Constants.MaxPets then
		return "InventoryFull"
	end
	return nil
end

-- Menambah pet dan mencatatnya di Codex. Tanpa mutationId dan sizeId, pet memakai stat dasar.
-- Batas MaxPets diperiksa pemanggil lewat IsInventoryFull, supaya biaya tidak terpotong tanpa hasil.
-- Mengembalikan salinan pet baru dan apakah spesiesnya baru di Codex, atau nil jika profil belum dimuat.
function ProfileStore.AddPet(
	player: Player,
	speciesId: string,
	mutationId: string?,
	sizeId: string?,
	isUntradable: boolean?
): (Pet?, boolean)
	local profile = profiles[player]
	if not profile then
		return nil, false
	end
	local pet, isNew = insertPet(profile, speciesId, mutationId, sizeId, isUntradable)
	notifyChanged(player, profile)
	return table.clone(pet), isNew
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

-- Membayar Coins dan mencatat tier rumah, sekaligus atau tidak sama sekali. Tidak yield. Mengembalikan alasan gagal, atau
-- nil. Urutan tier dan kepemilikan Game Pass diperiksa HomeRules. Rumah baru langsung tampil.
function ProfileStore.BuyHomeTier(player: Player, tier: number, costCoins: number): string?
	assertAmount(costCoins)
	local profile = profiles[player]
	if not profile then
		return "ProfileNotLoaded"
	elseif profile.HomeTier >= tier then
		return "AlreadyOwned"
	elseif profile.Coins < costCoins then
		return "InsufficientCoins"
	end
	profile.Coins -= costCoins
	profile.HomeTier = tier
	profile.HomeStyle = 0
	notifyChanged(player, profile)
	return nil
end

-- false jika profil belum dimuat. Kepemilikan tier diperiksa pemanggil.
function ProfileStore.SetHomeStyle(player: Player, tier: number): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	profile.HomeStyle = tier
	notifyChanged(player, profile)
	return true
end

-- false jika profil belum dimuat.
function ProfileStore.SetPreference(player: Player, key: PreferenceKey, value: boolean): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	if key == "ShowTitle" then
		profile.ShowTitle = value
	else
		profile.AutoReplant = value
	end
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
	profile.HighestFloor = math.max(profile.HighestFloor, currentFloor)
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
-- dan Shards (setelah batas harian), dan Essence (lantai + milestone yang belum diklaim, dibatasi WeeklyEssenceCap), lalu naik lantai atau mengakhiri run setelah lantai terakhir.
-- coinBonus dan shardBonus berasal dari skill pet, 0.15 = +15%.
-- nil jika profil belum dimuat, pemain di luar dungeon, atau CurrentFloor tidak valid.
function ProfileStore.CompleteFloor(player: Player, coinBonus: number, shardBonus: number): FloorReward?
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
	resetDailyIfDue(profile)
	local coins = Constants.GetDungeonCoins(Constants.CoinsPerFloor[floor], profile.DailyCoinsEarned, coinBonus)
	shards = Constants.GetDungeonShards(shards, profile.DailyShardsEarned, shardBonus)
	profile.Coins += coins
	profile.DailyCoinsEarned += coins
	profile.Shards += shards
	profile.DailyShardsEarned += shards
	profile.Essence += essence
	profile.WeeklyEssenceEarned += essence

	local completed = floor >= Constants.MaxFloors
	profile.CurrentFloor = if completed then 0 else floor + 1
	profile.HighestFloor = math.max(profile.HighestFloor, profile.CurrentFloor)
	profile.InDungeon = not completed
	advanceQuests(profile, "FloorCleared")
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
	return getPurchaseError(profile, reward)
end

-- Memberi hadiah Developer Product dan mencatat PurchaseId dalam satu transaksi tanpa yield, jadi
-- keduanya selalu tersimpan bersama. PurchaseId yang sudah tercatat tidak memberi hadiah lagi.
-- Robux pemain sudah terpakai, jadi pembelian tidak pernah ditolak di sini: Coins dan Shards yang melewati batas
-- mingguan atau belum lolos kebijakan menjadi titipan, dan pemain yang dibatasi mendapat pet pengganti.
-- currencyError dari PolicyGuard.GetCurrencyError. Pemanggil tetap harus menyimpan profil.
function ProfileStore.GrantPurchase(
	player: Player,
	purchaseId: string,
	reward: Constants.TopupReward,
	currencyError: string?
): (PurchaseGrant, Pet?)
	local profile = profiles[player]
	if not profile then
		return "ProfileNotLoaded", nil
	end
	if table.find(profile.PurchaseIds, purchaseId) then
		return "AlreadyGranted", nil
	end
	table.insert(profile.PurchaseIds, purchaseId)
	if #profile.PurchaseIds > MAX_PURCHASE_IDS then
		table.remove(profile.PurchaseIds, 1)
	end

	resetWeeklyIfDue(profile)
	local pack: Constants.TopupReward = reward
	if reward.PlotTier then
		if profile.UnlockedPlots >= Constants.MaxUnlockedPlots then
			-- Plot sudah maksimal: diganti Shards dengan aturan yang sama seperti paket Shards.
			pack = { Shards = Constants.MaxedPlotShards[reward.PlotTier] } :: Constants.TopupReward
		else
			local addedPlots = Constants.PlotExpansions[reward.PlotTier].AddedPlots
			local totalPlots = math.min(profile.UnlockedPlots + addedPlots, Constants.MaxUnlockedPlots)
			for index = profile.UnlockedPlots + 1, totalPlots do
				profile.Plots[index] = {}
			end
			profile.UnlockedPlots = totalPlots
		end
	end
	local result: PurchaseGrant, pet: Pet? = "Granted", nil
	if pack.Coins or pack.Shards then
		result, pet = deliverPack(profile, pack, currencyError)
		if result == "Held" then
			table.insert(profile.HeldPurchases, { PurchaseId = purchaseId, Coins = pack.Coins, Shards = pack.Shards })
		end
	end
	notifyChanged(player, profile)
	return result, pet
end

-- Menyerahkan titipan yang sekarang sudah boleh diterima, terlama lebih dulu. Titipan dihapus dalam transaksi yang sama
-- dengan hadiahnya, tanpa yield, jadi tidak bisa diterima dua kali. Hasilnya hanya berisi yang diserahkan.
function ProfileStore.ReleaseHeldPurchases(player: Player, currencyError: string?): { ReleasedPurchase }
	local released: { ReleasedPurchase } = {}
	local profile = profiles[player]
	if not profile or #profile.HeldPurchases == 0 then
		return released
	end
	local hasNewWeek = resetWeeklyIfDue(profile)
	local remaining: { HeldPurchase } = {}
	for _, held in profile.HeldPurchases do
		local status, pet = deliverPack(profile, { Coins = held.Coins, Shards = held.Shards }, currencyError)
		if status == "Held" then
			table.insert(remaining, held)
		else
			table.insert(released, { Status = status, Coins = held.Coins, Shards = held.Shards, Pet = pet })
		end
	end
	profile.HeldPurchases = remaining
	if hasNewWeek or #released > 0 then
		notifyChanged(player, profile)
	end
	return released
end

return table.freeze(ProfileStore)
