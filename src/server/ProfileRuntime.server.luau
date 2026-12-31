--!strict
-- ProfileRuntime: menjalankan siklus profil (muat saat masuk, autosave, simpan saat keluar atau
-- server tutup) dan mengirim profil ke client. Datanya sendiri ada di Modules/ProfileStore.
-- Autosave hanya menulis profil yang berubah; untuk yang lain cukup memperpanjang session lock.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ProfileStore = require(ServerScriptService.Modules.ProfileStore)
local RemoteGuard = require(ServerScriptService.Modules.RemoteGuard)
local Remotes = require(ReplicatedStorage.RemotesBootstrap)

local AUTOSAVE_INTERVAL = 60
local GET_PROFILE_COOLDOWN = 0.5
local GET_PROFILE_TIMEOUT = 30

local function isPreferenceKey(value: any): boolean
	return value == "ShowTitle" or value == "AutoReplant"
end

local function isBoolean(value: any): boolean
	return type(value) == "boolean"
end

local function onPlayerAdded(player: Player)
	local ok, reason = ProfileStore.Load(player)
	if not ok and reason ~= "Cancelled" and reason ~= "AlreadyLoading" then
		warn(`[ProfileRuntime] Profil {player.UserId} gagal dimuat: {reason}`)
		player:Kick("Data kamu belum bisa dimuat. Coba masuk lagi beberapa menit lagi.")
	end
end

local function autosave(player: Player)
	if ProfileStore.Autosave(player) == "LockLost" then
		player:Kick("Data kamu sedang dipakai di server lain. Silakan masuk lagi.")
	end
end

Remotes.Functions.GetProfile.OnServerInvoke = RemoteGuard.Wrap(
	{ Cooldown = GET_PROFILE_COOLDOWN, Args = {} },
	function(player: Player): Remotes.Result
		local profile = ProfileStore.WaitFor(player, GET_PROFILE_TIMEOUT)
		if not profile then
			return { Ok = false, Error = "ProfileNotLoaded" }
		end
		return { Ok = true, Data = profile }
	end
)

Remotes.Functions.SetPreference.OnServerInvoke = RemoteGuard.Wrap(
	{ Cooldown = 0.3, Args = { isPreferenceKey, isBoolean } },
	function(player: Player, key: ProfileStore.PreferenceKey, value: boolean): Remotes.Result
		if not ProfileStore.SetPreference(player, key, value) then
			return { Ok = false, Error = "ProfileNotLoaded" }
		end
		return { Ok = true }
	end
)

ProfileStore.OnChanged(function(player, snapshot)
	Remotes.Events.ProfileUpdated:FireClient(player, snapshot)
end)

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(ProfileStore.Release)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

game:BindToClose(ProfileStore.ReleaseAll)

while true do
	task.wait(AUTOSAVE_INTERVAL)
	for _, player in Players:GetPlayers() do
		task.spawn(autosave, player)
	end
end
