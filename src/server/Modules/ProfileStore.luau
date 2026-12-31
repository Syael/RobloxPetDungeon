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

export type Profile = {
	Coins: number,
	Pets: { [string]: Pet }, -- kunci: Pet.Id
	Codex: { [string]: number }, -- jumlah pet yang pernah didapat per SpeciesId, tidak berkurang saat pet dihapus
	GachaPity: number, -- jumlah gacha beruntun tanpa tier pity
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
	return {
		Coins = profile.Coins,
		Pets = pets,
		Codex = table.clone(profile.Codex),
		GachaPity = profile.GachaPity,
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

-- Mengisi nilai default untuk field yang belum ada di data tersimpan.
local function createProfile(saved: any): Profile
	local source = if type(saved) == "table" then saved else {}
	return {
		Coins = if type(source.Coins) == "number" then source.Coins else Constants.StartingCoins,
		Pets = if type(source.Pets) == "table" then source.Pets else {},
		Codex = if type(source.Codex) == "table" then source.Codex else {},
		GachaPity = if type(source.GachaPity) == "number" then source.GachaPity else 0,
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
	assert(pity >= 0 and pity < math.huge and pity % 1 == 0, "Pity harus bilangan bulat nol atau lebih")
	local profile = profiles[player]
	if not profile then
		return false
	end
	profile.GachaPity = pity
	notifyChanged(player, profile)
	return true
end

return table.freeze(ProfileStore)
