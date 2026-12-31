--!strict
-- GachaService: mengundi pet baru. Biaya dan hasil undian selalu ditentukan server.
-- Pool gacha hanya Common sampai Mythic, dengan biaya dan pity terpisah per banner.
-- Atribut Player "Luck" (default 1) dipasang dari server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Constants = require(ReplicatedStorage.Constants)
local GachaTable = require(ServerScriptService.Modules.GachaTable)
local ProfileStore = require(ServerScriptService.Modules.ProfileStore)
local RemoteGuard = require(ServerScriptService.Modules.RemoteGuard)
local Remotes = require(ReplicatedStorage.RemotesBootstrap)

local random = Random.new()

local function getLuck(player: Player): number
	local luck = player:GetAttribute("Luck")
	return if type(luck) == "number" and luck == luck then luck else 1
end

local function isBannerId(value: any): boolean
	return type(value) == "string" and Constants.GachaBanners[value] ~= nil
end

local function rollGacha(player: Player, bannerId: string): Remotes.Result
	if not RemoteGuard.Allow(player, "RollGacha", 0.5) then
		return { Ok = false, Error = "RateLimited" }
	end
	local profile = ProfileStore.Get(player)
	if not profile then
		return { Ok = false, Error = "ProfileNotLoaded" }
	end
	if profile.InDungeon == true then
		return { Ok = false, Error = "InDungeon" }
	end
	-- Jangan menambah kode yang yield mulai dari sini: undian dan transaksi harus memakai profil yang sama.
	local tierId = GachaTable.PickTier(random:NextNumber(), profile.GachaPity[bannerId], getLuck(player))
	local pity = GachaTable.NextPity(profile.GachaPity[bannerId], tierId)
	local err, pet, isNew = ProfileStore.Transact(player, {
		Cost = Constants.GachaBanners[bannerId].Cost,
		AddSpeciesId = GachaTable.PickSpecies(random:NextNumber(), tierId),
		GachaPity = { BannerId = bannerId, Value = pity },
	})
	if err then
		return { Ok = false, Error = err }
	end
	return { Ok = true, Data = { Pet = pet, IsNew = isNew, Pity = pity } }
end

Remotes.Functions.RollGacha.OnServerInvoke = RemoteGuard.Wrap({ Args = { isBannerId } }, rollGacha)
