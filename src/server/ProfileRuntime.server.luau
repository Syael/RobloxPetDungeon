--!strict
-- ProfileRuntime: mengelola profil pemain selama berada di server (muat, baca, lepas).
-- Kerangka: profil hanya ada di memori dan BELUM disimpan ke DataStore.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.RemotesBootstrap)

type Pet = {
	Id: string,
	TierId: string,
}

type Profile = {
	Coins: number,
	Pets: { Pet },
}

local profiles: { [Player]: Profile } = {}

local function loadProfile(player: Player)
	if profiles[player] then
		return
	end
	-- TODO: muat dari DataStore dengan session lock.
	profiles[player] = { Coins = 0, Pets = {} }
end

local function releaseProfile(player: Player)
	-- TODO: simpan ke DataStore sebelum profil dilepas.
	profiles[player] = nil
end

Remotes.Functions.GetProfile.OnServerInvoke = function(player: Player): Remotes.Result
	local profile = profiles[player]
	if not profile then
		return { Ok = false, Error = "ProfileNotLoaded" }
	end
	return { Ok = true, Data = profile }
end

Players.PlayerAdded:Connect(loadProfile)
Players.PlayerRemoving:Connect(releaseProfile)
for _, player in Players:GetPlayers() do
	loadProfile(player)
end
