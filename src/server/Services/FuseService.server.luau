--!strict
-- FuseService: menggabungkan pet sesuai Constants.FuseRecipes: 4 Mythic dengan Essence atau 6 Mythic tanpa Essence
-- -> 1 Ancient (pasti), dan 5 Ancient -> 1 DemiGod (peluang tetap, tanpa pity).
-- Juga mengonversi satu pet Common sampai Mythic menjadi refund Essence, atau menjualnya menjadi Coins.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Constants = require(ReplicatedStorage.Configs.Constants)
local GachaTable = require(ServerScriptService.Modules.GachaTable)
local ProfileStore = require(ServerScriptService.Modules.ProfileStore)
local RemoteGuard = require(ServerScriptService.Modules.RemoteGuard)
local Remotes = require(ReplicatedStorage.Modules.RemotesBootstrap)

-- Refund Essence per tier. Tier yang tidak ada di sini (Ancient, DemiGod) terkunci.
local CONVERT_ESSENCE: { [string]: number } = {
	Common = 0,
	Uncommon = 0,
	Rare = 0,
	Mythic = 1,
}
table.freeze(CONVERT_ESSENCE)

local random = Random.new()

local maxCount = 0
for _, recipe in Constants.FuseRecipes do
	maxCount = math.max(maxCount, recipe.Count, if recipe.Alternate then recipe.Alternate.Count else 0)
end

-- Mutasi yang dimiliki semua pet, atau nil jika berbeda atau tanpa mutasi.
local function getSharedMutation(pets: { [string]: ProfileStore.Pet }, petIds: { string }): string?
	local shared = pets[petIds[1]].MutationId
	for _, petId in petIds do
		if pets[petId].MutationId ~= shared then
			return nil
		end
	end
	return if shared ~= "None" then shared else nil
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

local function isString(value: any): boolean
	return type(value) == "string"
end

local function fail(reason: string): Remotes.Result
	return { Ok = false, Error = reason }
end

local function fusePets(player: Player, petIds: { string }): Remotes.Result
	local profile = ProfileStore.Get(player)
	if not profile then
		return fail("ProfileNotLoaded")
	end
	if profile.InDungeon == true then
		return fail("InDungeon")
	end

	-- Yang wajib berbeda adalah PetId (instance), bukan spesiesnya.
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
	local alternate = recipe.Alternate
	local cost: Constants.FuseCost? = if #petIds == recipe.Count
		then recipe
		elseif alternate and #petIds == alternate.Count then alternate
		else nil
	if not cost then
		return fail("WrongPetCount")
	end

	-- Mulai dari sini jangan ada kode yang yield: transaksi harus selesai utuh.
	local isFailed = recipe.ResultTierId == "DemiGod" and random:NextNumber() >= Constants.DemiGodFuseChance
	local refundShards = if isFailed then recipe.FailRefundShards or 0 else 0
	if not ProfileStore.SpendFuseMaterials(player, cost.EssenceCost, cost.ShardCost, refundShards) then
		return fail("InsufficientMaterials")
	end

	if isFailed then
		-- Gagal: satu Ancient acak tetap milik pemain sebagai kompensasi, sisanya hangus.
		local consumed = table.clone(petIds)
		local returnedId = table.remove(consumed, random:NextInteger(1, #consumed)) :: string
		assert(ProfileStore.RemovePets(player, consumed), "Bahan fuse gagal dihapus")
		return {
			Ok = true,
			Data = { Success = false, Pet = profile.Pets[returnedId], IsNew = false, RefundShards = refundShards },
		}
	end

	assert(ProfileStore.RemovePets(player, petIds), "Bahan fuse gagal dihapus")
	local speciesId = GachaTable.PickSpecies(random:NextNumber(), recipe.ResultTierId)
	local mutationId = if recipe.InheritsMutation then getSharedMutation(profile.Pets, petIds) else nil
	local pet, isNew = ProfileStore.AddPet(player, speciesId, mutationId)
	return { Ok = true, Data = { Success = true, Pet = pet, IsNew = isNew } }
end

local function convertPet(player: Player, petId: string): Remotes.Result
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
	local essence = CONVERT_ESSENCE[pet.TierId]
	if not essence then
		return fail("TierNotConvertible")
	end

	-- Ditolak jika jatah mingguan habis, supaya pet tidak hilang tanpa Essence.
	if not ProfileStore.ConvertPet(player, petId, essence) then
		return fail("WeeklyEssenceLimit")
	end
	return { Ok = true, Data = { PetId = petId, Essence = essence } }
end

local function sellPet(player: Player, petId: string): Remotes.Result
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
	local coins = Constants.SellCoins[pet.TierId]
	if not coins then
		return fail("TierNotSellable")
	end
	if pet.Untradable then
		return fail("PetNotSellable")
	end
	if table.find(profile.PartyIds, petId) then
		return fail("PetInTeam")
	end
	local petCount = 0
	for _ in profile.Pets do
		petCount += 1
	end
	if petCount <= Constants.MinPetsAfterSell then
		return fail("LastPets")
	end
	-- Ditolak jika sisa jatah kurang dari harga jual, supaya pet tidak hilang dengan harga lebih murah.
	if not ProfileStore.SellPet(player, petId, coins) then
		return fail("DailyCoinLimit")
	end
	return { Ok = true, Data = { PetId = petId, Coins = coins } }
end

Remotes.Functions.FusePets.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.8, Args = { isPetIdList } }, fusePets)
Remotes.Functions.ConvertPet.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.5, Args = { isString } }, convertPet)
Remotes.Functions.SellPet.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.5, Args = { isString } }, sellPet)
