--!strict
-- ProfileRuntime: menghubungkan ProfileStore dengan pemain yang masuk/keluar dan dengan client.
-- Data profilnya sendiri ada di Modules/ProfileStore.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ProfileStore = require(ServerScriptService.Modules.ProfileStore)
local Remotes = require(ReplicatedStorage.RemotesBootstrap)

Remotes.Functions.GetProfile.OnServerInvoke = function(player: Player): Remotes.Result
	local profile = ProfileStore.Get(player)
	if not profile then
		return { Ok = false, Error = "ProfileNotLoaded" }
	end
	return { Ok = true, Data = profile }
end

ProfileStore.OnChanged(function(player, snapshot)
	Remotes.Events.ProfileUpdated:FireClient(player, snapshot)
end)

Players.PlayerAdded:Connect(ProfileStore.Load)
Players.PlayerRemoving:Connect(ProfileStore.Release)
for _, player in Players:GetPlayers() do
	ProfileStore.Load(player)
end
