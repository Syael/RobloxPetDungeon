--!strict
-- GachaService: mengundi pet baru dari telur pilihan pemain. Client hanya mengirim Id telur; harga, mata uang, dan hasil
-- undian selalu ditentukan server dari Constants.GachaEggs. Atribut Player "Luck" (default 1) dipasang dari server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local GachaOdds = require(ReplicatedStorage.Modules.GachaOdds)
local GachaTable = require(ServerScriptService.Modules.GachaTable)
local PolicyGuard = require(ServerScriptService.Modules.PolicyGuard)
local ProfileStore = require(ServerScriptService.Modules.ProfileStore)
local RemoteGuard = require(ServerScriptService.Modules.RemoteGuard)
local Remotes = require(ReplicatedStorage.Modules.RemotesBootstrap)

local random = Random.new()

local function isString(value: any): boolean
	return type(value) == "string"
end

local function rollGacha(player: Player, eggId: string): Remotes.Result
	local egg = GachaOdds.GetEgg(eggId)
	if not egg then
		return { Ok = false, Error = "UnknownEgg" }
	end
	if PolicyGuard.IsGachaRestricted(player) then
		return { Ok = false, Error = "GachaRestricted" }
	end
	local profile = ProfileStore.Get(player)
	if not profile then
		return { Ok = false, Error = "ProfileNotLoaded" }
	end
	if profile.InDungeon == true then
		return { Ok = false, Error = "InDungeon" }
	end
	if ProfileStore.IsInventoryFull(player) then
		return { Ok = false, Error = "InventoryFull" }
	end
	-- Jangan menambah kode yang yield di antara potong biaya dan AddPet:
	-- pemain bisa keluar di tengahnya dan kehilangan saldo tanpa mendapat pet.
	local isPaid = if egg.Currency == "Essence"
		then ProfileStore.SpendEssence(player, egg.Price)
		else ProfileStore.SpendCoins(player, egg.Price)
	if not isPaid then
		return { Ok = false, Error = `Insufficient{egg.Currency}` }
	end
	local tierId = GachaTable.PickTier(random:NextNumber(), egg, profile.GachaPity, GachaOdds.GetLuck(player))
	local speciesId = GachaTable.PickSpecies(random:NextNumber(), tierId)
	if egg.HasPity then
		ProfileStore.SetGachaPity(player, GachaTable.NextPity(profile.GachaPity, tierId))
	end
	local mutationId = GachaTable.PickMutation(random:NextNumber())
	local sizeId = GachaTable.PickSize(random:NextNumber())
	local pet, isNew = ProfileStore.AddPet(player, speciesId, mutationId, sizeId)
	return { Ok = true, Data = { Pet = pet, IsNew = isNew } }
end

Remotes.Functions.RollGacha.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.5, Args = { isString } }, rollGacha)
