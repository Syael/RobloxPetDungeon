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
	Shards: number,
	Essence: number,
	Pets: { [string]: Pet }, -- kunci: Pet.Id
	Codex: { [string]: number }, -- jumlah pet yang pernah didapat per SpeciesId, tidak berkurang saat pet dihapus
	GachaPity: { [string]: number }, -- jumlah gacha beruntun tanpa tier pity, per Id banner
	FuseMythicPity: number, -- jumlah fuse Mythic -> Ancient yang gagal beruntun
	InDungeon: boolean, -- lock gacha dan fuse; selalu false saat profil dimuat
}

-- Semua field opsional. Seluruh isi transaksi diterapkan sekaligus, atau tidak sama sekali.
export type Transaction = {
	Cost: Constants.Currencies?,
	RemovePetIds: { string }?,
	Grant: Constants.Currencies?, -- refund
	AddSpeciesId: string?, -- pet baru
	GachaPity: { BannerId: string, Value: number }?,
	FuseMythicPity: number?,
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
		Shards = profile.Shards,
		Essence = profile.Essence,
		Pets = pets,
		Codex = table.clone(profile.Codex),
		GachaPity = table.clone(profile.GachaPity),
		FuseMythicPity = profile.FuseMythicPity,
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

-- Mengisi nilai default untuk field yang belum ada di data tersimpan.
local function createProfile(saved: any): Profile
	local source = if type(saved) == "table" then saved else {}
	local savedPity = if type(source.GachaPity) == "table" then source.GachaPity else {}
	local gachaPity: { [string]: number } = {}
	for bannerId in Constants.GachaBanners do
		gachaPity[bannerId] = if type(savedPity[bannerId]) == "number" then savedPity[bannerId] else 0
	end
	return {
		Coins = if type(source.Coins) == "number" then source.Coins else Constants.StartingCoins,
		Shards = if type(source.Shards) == "number" then source.Shards else 0,
		Essence = if type(source.Essence) == "number" then source.Essence else 0,
		Pets = if type(source.Pets) == "table" then source.Pets else {},
		Codex = if type(source.Codex) == "table" then source.Codex else {},
		GachaPity = gachaPity,
		FuseMythicPity = if type(source.FuseMythicPity) == "number" then source.FuseMythicPity else 0,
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

local function assertCurrencies(currencies: Constants.Currencies)
	for _, amount in { currencies.Coins or 0, currencies.Shards or 0, currencies.Essence or 0 } do
		assert(amount >= 0 and amount < math.huge and amount % 1 == 0, "Jumlah harus bilangan bulat nol atau lebih")
	end
end

-- false jika ada Id ganda atau pet yang tidak dimiliki.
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

-- Satu-satunya tempat pet dibuat, supaya Codex selalu ikut diperbarui.
-- Mengembalikan pet baru dan apakah spesiesnya baru di Codex.
local function insertPet(profile: Profile, speciesId: string, tierId: string): (Pet, boolean)
	local pet: Pet = { Id = HttpService:GenerateGUID(false), SpeciesId = speciesId, TierId = tierId }
	profile.Pets[pet.Id] = pet
	local obtained = profile.Codex[speciesId] or 0
	profile.Codex[speciesId] = obtained + 1
	return pet, obtained == 0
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
	local pet, isNew = insertPet(profile, speciesId, tierId)
	notifyChanged(player, profile)
	return table.clone(pet), isNew
end

-- Menghapus semua pet sekaligus, atau tidak sama sekali.
-- false jika profil belum dimuat, daftar kosong, ada Id ganda, atau ada pet yang tidak dimiliki.
function ProfileStore.RemovePets(player: Player, petIds: { string }): boolean
	local profile = profiles[player]
	if not profile or #petIds == 0 or not ownsAll(profile, petIds) then
		return false
	end
	for _, petId in petIds do
		profile.Pets[petId] = nil
	end
	notifyChanged(player, profile)
	return true
end

-- Menjalankan seluruh transaksi tanpa yield: potong biaya, hapus bahan, beri refund dan pet, simpan pity.
-- Semua syarat dicek sebelum perubahan pertama, jadi profil tidak berubah saat gagal.
-- Error: "ProfileNotLoaded", "InsufficientCoins", "InsufficientShards", "InsufficientEssence", "PetNotOwned".
-- Saat berhasil Error = nil, disusul salinan pet baru (jika ada) dan apakah spesiesnya baru di Codex.
function ProfileStore.Transact(player: Player, transaction: Transaction): (string?, Pet?, boolean)
	local cost: Constants.Currencies = transaction.Cost or {}
	local grant: Constants.Currencies = transaction.Grant or {}
	local removePetIds: { string } = transaction.RemovePetIds or {}
	local speciesId = transaction.AddSpeciesId
	local gachaPity = transaction.GachaPity
	local fuseMythicPity = transaction.FuseMythicPity
	assertCurrencies(cost)
	assertCurrencies(grant)
	local tierId = if speciesId then tierBySpecies[speciesId] else nil
	assert(not speciesId or tierId, `Spesies pet tidak dikenal: {speciesId}`)
	if gachaPity then
		assert(Constants.GachaBanners[gachaPity.BannerId], `Banner tidak dikenal: {gachaPity.BannerId}`)
		assertPity(gachaPity.Value)
	end
	if fuseMythicPity then
		assertPity(fuseMythicPity)
	end

	local profile = profiles[player]
	if not profile then
		return "ProfileNotLoaded", nil, false
	elseif profile.Coins < (cost.Coins or 0) then
		return "InsufficientCoins", nil, false
	elseif profile.Shards < (cost.Shards or 0) then
		return "InsufficientShards", nil, false
	elseif profile.Essence < (cost.Essence or 0) then
		return "InsufficientEssence", nil, false
	elseif not ownsAll(profile, removePetIds) then
		return "PetNotOwned", nil, false
	end

	-- Mulai dari sini tidak boleh ada yield atau error.
	profile.Coins += (grant.Coins or 0) - (cost.Coins or 0)
	profile.Shards += (grant.Shards or 0) - (cost.Shards or 0)
	profile.Essence += (grant.Essence or 0) - (cost.Essence or 0)
	for _, petId in removePetIds do
		profile.Pets[petId] = nil
	end
	if gachaPity then
		profile.GachaPity[gachaPity.BannerId] = gachaPity.Value
	end
	if fuseMythicPity then
		profile.FuseMythicPity = fuseMythicPity
	end
	local newPet: Pet?, isNew = nil, false
	if speciesId and tierId then
		local pet, isNewSpecies = insertPet(profile, speciesId, tierId)
		newPet, isNew = table.clone(pet), isNewSpecies
	end
	notifyChanged(player, profile)
	return nil, newPet, isNew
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
