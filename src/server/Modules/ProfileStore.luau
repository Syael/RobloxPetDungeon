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
	Codex: { [string]: number }, -- jumlah pet yang pernah didapat per SpeciesId, tidak berkurang saat pet dihapus
	GachaPity: number, -- jumlah gacha beruntun tanpa tier pity
	UnlockedPlots: number, -- BaseUnlockedPlots sampai MaxUnlockedPlots
	Plots: { Plot }, -- indeks 1 sampai UnlockedPlots
	InDungeon: boolean, -- lock gacha dan fuse; selalu false saat profil dimuat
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
		-- Sengaja tidak dibaca dari data tersimpan: sesi dungeon berakhir saat pemain keluar.
		InDungeon = false,
	}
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

-- false jika profil belum dimuat.
function ProfileStore.SetInDungeon(player: Player, inDungeon: boolean): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	profile.InDungeon = inDungeon
	notifyChanged(player, profile)
	return true
end

return table.freeze(ProfileStore)
