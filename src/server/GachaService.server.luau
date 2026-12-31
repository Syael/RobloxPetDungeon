--!strict
-- GachaService: mengundi pet baru. Biaya dan hasil undian selalu ditentukan server.
-- Pool gacha hanya Common sampai Mythic. Atribut Player "Luck" (default 1) dipasang dari server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Constants = require(ReplicatedStorage.Constants)
local GachaTable = require(ServerScriptService.Modules.GachaTable)
local PolicyGuard = require(ServerScriptService.Modules.PolicyGuard)
local ProfileStore = require(ServerScriptService.Modules.ProfileStore)
local RemoteGuard = require(ServerScriptService.Modules.RemoteGuard)
local Remotes = require(ReplicatedStorage.RemotesBootstrap)

local random = Random.new()

local function getLuck(player: Player): number
	local luck = player:GetAttribute("Luck")
	return if type(luck) == "number" and luck == luck then luck else 1
end

local function rollGacha(player: Player): Remotes.Result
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
	-- Jangan menambah kode yang yield di antara potong koin dan AddPet:
	-- pemain bisa keluar di tengahnya dan kehilangan koin tanpa mendapat pet.
	if not ProfileStore.SpendCoins(player, Constants.GachaCost) then
		return { Ok = false, Error = "InsufficientCoins" }
	end
	local tierId = GachaTable.PickTier(random:NextNumber(), profile.GachaPity, getLuck(player))
	local speciesId = GachaTable.PickSpecies(random:NextNumber(), tierId)
	local pity = GachaTable.NextPity(profile.GachaPity, tierId)
	ProfileStore.SetGachaPity(player, pity)
	local mutationId = GachaTable.PickMutation(random:NextNumber())
	local sizeId = GachaTable.PickSize(random:NextNumber())
	local pet, isNew = ProfileStore.AddPet(player, speciesId, mutationId, sizeId)
	return { Ok = true, Data = { Pet = pet, IsNew = isNew, Pity = pity } }
end

Remotes.Functions.RollGacha.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.5, Args = {} }, rollGacha)
