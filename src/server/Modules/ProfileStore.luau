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
local ProfileDataStore = require(ServerScriptService.Modules.ProfileDataStore)

local LOCK_WAIT = 60 -- detik menunggu server lain melepas profil
local LOCK_RETRY = 3
local WEEK_SECONDS = 7 * 24 * 60 * 60

export type Pet = {
	Id: string,
	SpeciesId: string,
	TierId: string,
}

export type Plot = {
	SeedId: string?, -- nil = plot kosong
	PlantedAt: number?, -- os.time() saat ditanam
	ReadyAt: number?, -- os.time() saat bisa dipanen
	UsedTonic: boolean?,
	RitualSteps: number?,
	ChronoUses: number?, -- jumlah ChronoDew yang sudah dipakai pada tanaman ini
}

export type Profile = {
	Coins: number,
	Essence: number, -- bahan fuse
	Shards: number, -- bahan fuse
	Pets: { [string]: Pet }, -- kunci: Pet.Id
	Codex: { [string]: number }, -- jumlah pet yang pernah didapat per SpeciesId (trade hanya mencatat spesies baru), tidak berkurang saat pet dihapus
	GachaPity: number, -- jumlah gacha beruntun tanpa tier pity
	UnlockedPlots: number, -- BaseUnlockedPlots sampai MaxUnlockedPlots
	Plots: { Plot }, -- indeks 1 sampai UnlockedPlots
	WeeklyEssenceEarned: number, -- Essence dari dungeon pada siklus mingguan ini
	WeeklyResetAt: number, -- os.time() saat siklus mingguan berikutnya dimulai
	ClaimedMilestoneFloors: { number }, -- lantai yang bonus milestone-nya sudah dibayar pada siklus ini
	CurrentFloor: number, -- lantai dungeon yang sedang dijalani; 0 = di luar dungeon
	InDungeon: boolean, -- lock gacha, fuse, konversi, dan plot; selalu false saat profil dimuat
}

export type FloorReward = {
	Floor: number, -- lantai yang baru diselesaikan
	Shards: number,
	Essence: number, -- termasuk MilestoneEssence, setelah dibatasi WeeklyEssenceCap
	MilestoneEssence: number,
	CurrentFloor: number, -- 0 jika run selesai
	Completed: boolean,
}

type ChangedCallback = (player: Player, snapshot: Profile) -> ()

local profiles: { [Player]: Profile } = {}
local tokens: { [Player]: string } = {} -- pemegang session lock, satu token per Load
local loading: { [Player]: { Cancelled: boolean } } = {}
local pendingWrites = 0
local changedCallbacks: { ChangedCallback } = {}

local tierBySpecies: { [string]: string } = {}
for _, species in Constants.PetSpecies do
	tierBySpecies[species.Id] = species.TierId
end

local function copyProfile(profile: Profile): Profile
	local pets: { [string]: Pet } = {}
	for petId, pet in profile.Pets do
		pets[petId] = table.clone(pet)
	end
	local plots: { Plot } = {}
	for index, plot in profile.Plots do
		plots[index] = table.clone(plot)
	end
	return {
		Coins = profile.Coins,
		Essence = profile.Essence,
		Shards = profile.Shards,
		Pets = pets,
		Codex = table.clone(profile.Codex),
		GachaPity = profile.GachaPity,
		UnlockedPlots = profile.UnlockedPlots,
		Plots = plots,
		WeeklyEssenceEarned = profile.WeeklyEssenceEarned,
		WeeklyResetAt = profile.WeeklyResetAt,
		ClaimedMilestoneFloors = table.clone(profile.ClaimedMilestoneFloors),
		CurrentFloor = profile.CurrentFloor,
		InDungeon = profile.InDungeon,
	}
end

local function notifyChanged(player: Player, profile: Profile)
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
		return DataStoreService:GetDataStore("PlayerProfiles_Studio") :: any
	end
	return DataStoreService:GetDataStore("PlayerProfiles") :: any
end

local store = createStore()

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

-- Mengisi nilai default untuk field yang belum ada di data tersimpan.
local function createProfile(saved: any): Profile
	local source = if type(saved) == "table" then saved else {}
	local unlockedPlots = math.clamp(
		if type(source.UnlockedPlots) == "number" then math.floor(source.UnlockedPlots) else Constants.BaseUnlockedPlots,
		Constants.BaseUnlockedPlots,
		Constants.MaxUnlockedPlots
	)
	return {
		Coins = if type(source.Coins) == "number" then source.Coins else Constants.StartingCoins,
		Essence = if type(source.Essence) == "number" then source.Essence else 0,
		Shards = if type(source.Shards) == "number" then source.Shards else 0,
		Pets = if type(source.Pets) == "table" then source.Pets else {},
		Codex = if type(source.Codex) == "table" then source.Codex else {},
		GachaPity = if type(source.GachaPity) == "number" then source.GachaPity else 0,
		UnlockedPlots = unlockedPlots,
		Plots = createPlots(source.Plots, unlockedPlots),
		WeeklyEssenceEarned = if type(source.WeeklyEssenceEarned) == "number" then source.WeeklyEssenceEarned else 0,
		WeeklyResetAt = if type(source.WeeklyResetAt) == "number" then source.WeeklyResetAt else os.time() + WEEK_SECONDS,
		ClaimedMilestoneFloors = if type(source.ClaimedMilestoneFloors) == "table"
			then source.ClaimedMilestoneFloors
			else {},
		CurrentFloor = 0,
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
	local status, saved = ProfileDataStore.Acquire(store, player.UserId, token)
	while status == "Locked" and not state.Cancelled and os.clock() < deadline do
		task.wait(LOCK_RETRY)
		status, saved = ProfileDataStore.Acquire(store, player.UserId, token)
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

	local profile = createProfile(saved)
	profiles[player] = profile
	tokens[player] = token
	notifyChanged(player, profile)
	return true, nil
end

-- Yield. Menyimpan tanpa melepas profil, sekaligus memperpanjang lock.
-- "LockLost" berarti server lain sudah mengambil profil ini: keluarkan pemain dari server.
function ProfileStore.Save(player: Player): ProfileDataStore.WriteStatus | "NotLoaded"
	local profile = profiles[player]
	if not profile then
		return "NotLoaded"
	end
	local status = ProfileDataStore.Write(store, player.UserId, tokens[player], copyProfile(profile), false)
	return if profiles[player] then status else "NotLoaded"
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

-- Menambah pet dan mencatatnya di Codex.
-- Mengembalikan salinan pet baru dan apakah spesiesnya baru di Codex, atau nil jika profil belum dimuat.
function ProfileStore.AddPet(player: Player, speciesId: string): (Pet?, boolean)
	local tierId = assert(tierBySpecies[speciesId], `Spesies pet tidak dikenal: {speciesId}`)
	local profile = profiles[player]
	if not profile then
		return nil, false
	end
	local pet: Pet = { Id = HttpService:GenerateGUID(false), SpeciesId = speciesId, TierId = tierId }
	profile.Pets[pet.Id] = pet
	local obtained = profile.Codex[speciesId] or 0
	profile.Codex[speciesId] = obtained + 1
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
		profile.Pets[petId] = nil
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

local function movePets(from: Profile, to: Profile, petIds: { string })
	for _, petId in petIds do
		local pet = from.Pets[petId]
		from.Pets[petId] = nil
		to.Pets[petId] = pet
		-- Hanya menandai spesies baru; hitungan yang sudah ada tidak dinaikkan oleh trade.
		if not to.Codex[pet.SpeciesId] then
			to.Codex[pet.SpeciesId] = 1
		end
	end
end

-- Menukar pet dua pemain sekaligus, atau tidak sama sekali. Tidak yield. Pet.Id tidak berubah,
-- dan spesies yang belum pernah didapat penerima dicatat di Codex-nya.
-- false jika salah satu profil belum dimuat, ada Id ganda, atau ada pet yang tidak dimiliki.
function ProfileStore.TradePets(playerA: Player, petIdsA: { string }, playerB: Player, petIdsB: { string }): boolean
	assert(playerA ~= playerB, "Trade butuh dua pemain berbeda")
	local profileA, profileB = profiles[playerA], profiles[playerB]
	if not profileA or not profileB then
		return false
	end
	if not ownsAll(profileA, petIdsA) or not ownsAll(profileB, petIdsB) then
		return false
	end
	movePets(profileA, profileB, petIdsA)
	movePets(profileB, profileA, petIdsB)
	notifyChanged(playerA, profileA)
	notifyChanged(playerB, profileB)
	return true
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

-- Menyelesaikan CurrentFloor dalam satu transaksi tanpa yield: reset mingguan jika perlu, beri Shards dan
-- Essence (lantai + milestone yang belum diklaim, dibatasi WeeklyEssenceCap), lalu naik lantai atau mengakhiri run setelah lantai terakhir.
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
	profile.Shards += shards
	profile.Essence += essence
	profile.WeeklyEssenceEarned += essence

	local completed = floor >= Constants.MaxFloors
	profile.CurrentFloor = if completed then 0 else floor + 1
	profile.InDungeon = not completed
	notifyChanged(player, profile)
	return {
		Floor = floor,
		Shards = shards,
		Essence = essence,
		MilestoneEssence = milestoneEssence,
		CurrentFloor = profile.CurrentFloor,
		Completed = completed,
	}
end

return table.freeze(ProfileStore)
