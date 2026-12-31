--!strict
-- ProfileStore: satu-satunya pemilik data profil pemain. Service lain membaca dan mengubah
-- profil lewat fungsi di sini, bukan dengan menyimpan atau mengubah tabelnya sendiri.
-- Kerangka: data hanya ada di memori dan BELUM disimpan ke DataStore.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Constants)

export type Pet = {
	Id: string,
	TierId: string,
}

export type Profile = {
	Coins: number,
	Pets: { [string]: Pet }, -- kunci: Pet.Id
}

type ChangedCallback = (player: Player, snapshot: Profile) -> ()

local profiles: { [Player]: Profile } = {}
local changedCallbacks: { ChangedCallback } = {}

local validTiers: { [string]: boolean } = {}
for _, tier in Constants.PetTiers do
	validTiers[tier.Id] = true
end

local function copyProfile(profile: Profile): Profile
	local pets: { [string]: Pet } = {}
	for petId, pet in profile.Pets do
		pets[petId] = table.clone(pet)
	end
	return { Coins = profile.Coins, Pets = pets }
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

local ProfileStore = {}

function ProfileStore.Load(player: Player)
	if profiles[player] then
		return
	end
	-- TODO: muat dari DataStore dengan session lock.
	profiles[player] = { Coins = 0, Pets = {} }
end

function ProfileStore.Release(player: Player)
	-- TODO: simpan ke DataStore sebelum profil dilepas.
	profiles[player] = nil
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

-- Mengembalikan salinan pet baru, atau nil jika profil belum dimuat.
function ProfileStore.AddPet(player: Player, tierId: string): Pet?
	assert(validTiers[tierId], `Tier pet tidak dikenal: {tierId}`)
	local profile = profiles[player]
	if not profile then
		return nil
	end
	local pet: Pet = { Id = HttpService:GenerateGUID(false), TierId = tierId }
	profile.Pets[pet.Id] = pet
	notifyChanged(player, profile)
	return table.clone(pet)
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

return table.freeze(ProfileStore)
