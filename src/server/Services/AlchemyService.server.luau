--!strict
-- AlchemyService: membeli ramuan di dekat Vespera. Growth Tonic dibaca PlotService saat menanam; Swift Brew
-- diteruskan lewat atribut Player ke RoyalKeeperService, yang mengatur WalkSpeed.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Constants = require(ReplicatedStorage.Configs.Constants)
local PotionCatalog = require(ReplicatedStorage.Configs.PotionCatalog)
local ProfileStore = require(ServerScriptService.Modules.ProfileStore)
local Proximity = require(ServerScriptService.Modules.Proximity)
local RemoteGuard = require(ServerScriptService.Modules.RemoteGuard)
local Remotes = require(ReplicatedStorage.Modules.RemotesBootstrap)

local SWIFT_ID = "SwiftBrew"

local swiftEndsAt: { [Player]: number } = {} -- os.time() yang sudah dijadwalkan

local function isString(value: any): boolean
	return type(value) == "string"
end

local function buyPotion(player: Player, potionId: string): Remotes.Result
	local potion = PotionCatalog.Get(potionId)
	if not potion then
		return { Ok = false, Error = "UnknownItem" }
	end
	if not Proximity.IsNearNpc(player, PotionCatalog.NpcName, Constants.InteractRange) then
		return { Ok = false, Error = "TooFarAway" }
	end
	local reason, endsAt = ProfileStore.BuyBuff(player, potionId, potion.CostCoins, potion.DurationSec, potion.MaxStackSec)
	if reason then
		return { Ok = false, Error = reason }
	end
	return { Ok = true, Data = { PotionId = potionId, EndsAt = endsAt } }
end

-- Dipanggil setiap kali profil berubah, termasuk saat baru dimuat; hanya bekerja jika waktu berakhirnya berubah.
local function syncSwift(player: Player, profile: ProfileStore.Profile)
	local endsAt = profile.Buffs[SWIFT_ID] or 0
	if swiftEndsAt[player] == endsAt or not player.Parent then
		return
	end
	swiftEndsAt[player] = endsAt
	local remaining = endsAt - os.time()
	player:SetAttribute(PotionCatalog.SpeedAttribute, if remaining > 0 then PotionCatalog.SwiftSpeedBonus else nil)
	if remaining > 0 then
		task.delay(remaining, function()
			if swiftEndsAt[player] == endsAt then
				player:SetAttribute(PotionCatalog.SpeedAttribute, nil)
			end
		end)
	end
end

Remotes.Functions.BuyPotion.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.3, Args = { isString } }, buyPotion)

ProfileStore.OnChanged(syncSwift)
Players.PlayerRemoving:Connect(function(player)
	swiftEndsAt[player] = nil
end)
-- Profil yang selesai dimuat sebelum skrip ini berjalan.
for _, player in Players:GetPlayers() do
	local profile = ProfileStore.Get(player)
	if profile then
		syncSwift(player, profile)
	end
end
