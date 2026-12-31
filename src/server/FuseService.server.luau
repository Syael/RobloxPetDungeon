--!strict
-- FuseService: fuse dan konversi pet.
-- Fuse hanya dua jalur, sesuai Constants.FuseRecipes: 4 Mythic -> 1 Ancient (pity bertahap)
-- dan 5 Ancient -> 1 DemiGod (tanpa pity). Konversi sesuai Constants.ConvertRefunds.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Constants = require(ReplicatedStorage.Constants)
local GachaTable = require(ServerScriptService.Modules.GachaTable)
local ProfileStore = require(ServerScriptService.Modules.ProfileStore)
local RemoteGuard = require(ServerScriptService.Modules.RemoteGuard)
local Remotes = require(ReplicatedStorage.RemotesBootstrap)

local FUSE_COOLDOWN = 0.8 -- detik

local random = Random.new()

local maxCount = 0
for _, recipe in Constants.FuseRecipes do
	maxCount = math.max(maxCount, recipe.Count)
end

-- Hanya menerima daftar string berurutan yang tidak kosong, paling banyak maxCount.
local function isPetIdList(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	local count = 0
	for _, petId in value do
		count += 1
		if count > maxCount or type(petId) ~= "string" then
			return false
		end
	end
	return count > 0 and count == #value
end

local function fail(reason: string): Remotes.Result
	return { Ok = false, Error = reason }
end

local function fusePets(player: Player, petIds: { string }): Remotes.Result
	if not RemoteGuard.Allow(player, "FusePets", FUSE_COOLDOWN) then
		return fail("RateLimited")
	end
	local profile = ProfileStore.Get(player)
	if not profile then
		return fail("ProfileNotLoaded")
	end
	if profile.InDungeon == true then
		return fail("InDungeon")
	end

	-- Yang wajib berbeda adalah Id pet, bukan spesiesnya.
	local seen: { [string]: boolean } = {}
	local tierId: string? = nil
	for _, petId in petIds do
		local pet = profile.Pets[petId]
		if seen[petId] then
			return fail("DuplicatePet")
		elseif not pet then
			return fail("PetNotOwned")
		elseif tierId and pet.TierId ~= tierId then
			return fail("MixedTiers")
		end
		seen[petId] = true
		tierId = pet.TierId
	end
	local recipe = if tierId then Constants.FuseRecipes[tierId] else nil
	if not recipe then
		return fail("TierNotFusable")
	end
	if #petIds ~= recipe.Count then
		return fail("WrongPetCount")
	end

	-- Jangan menambah kode yang yield mulai dari sini: undian dan transaksi harus memakai profil yang sama.
	local usesPity = #recipe.Chances > 1
	local pity = if usesPity then profile.FuseMythicPity else 0
	local chance = recipe.Chances[math.min(pity + 1, #recipe.Chances)]
	local success = random:NextNumber() < chance
	local newPity = if usesPity then (if success then 0 else pity + 1) else nil

	local consumed = table.clone(petIds)
	local returnedPet: ProfileStore.Pet? = nil
	if not success then
		-- Soft-fail: satu bahan acak tetap milik pemain, sisanya hangus.
		local returnedId = table.remove(consumed, random:NextInteger(1, #consumed)) :: string
		returnedPet = profile.Pets[returnedId]
	end
	local err, newPet, isNew = ProfileStore.Transact(player, {
		Cost = recipe.Cost,
		RemovePetIds = consumed,
		Grant = if success then nil else recipe.FailRefund,
		AddSpeciesId = if success then GachaTable.PickSpecies(random:NextNumber(), recipe.ResultTierId) else nil,
		FuseMythicPity = newPity,
	})
	if err then
		return fail(err)
	end
	return { Ok = true, Data = { Success = success, Pet = newPet or returnedPet, IsNew = isNew, Pity = newPity } }
end

local function convertPet(player: Player, petId: string): Remotes.Result
	if not RemoteGuard.Allow(player, "ConvertPet", FUSE_COOLDOWN) then
		return fail("RateLimited")
	end
	local profile = ProfileStore.Get(player)
	if not profile then
		return fail("ProfileNotLoaded")
	end
	if profile.InDungeon == true then
		return fail("InDungeon")
	end
	local pet = profile.Pets[petId]
	if not pet then
		return fail("PetNotOwned")
	end
	local refund = Constants.ConvertRefunds[pet.TierId]
	if not refund then
		return fail("TierNotConvertible")
	end
	local err = ProfileStore.Transact(player, { RemovePetIds = { petId }, Grant = refund })
	if err then
		return fail(err)
	end
	return { Ok = true, Data = { Refund = refund } }
end

Remotes.Functions.FusePets.OnServerInvoke = RemoteGuard.Wrap({ Args = { isPetIdList } }, fusePets)

Remotes.Functions.ConvertPet.OnServerInvoke = RemoteGuard.Wrap({
	Args = {
		function(value: any): boolean
			return type(value) == "string"
		end,
	},
}, convertPet)
