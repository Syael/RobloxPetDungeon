--!strict
-- RoyalKeeperService: kecepatan jalan dari Royal Keeper Pass dan ramuan Swift Brew (atribut dari AlchemyService). Dungeon hanya berupa panel, jadi karakter
-- selalu berada di hub. Auto-Replant ada di PlotService, dan Quick Menu di Hud client.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local Constants = require(ReplicatedStorage.Configs.Constants)
local PassOwnership = require(ServerScriptService.Modules.PassOwnership)
local PotionCatalog = require(ReplicatedStorage.Configs.PotionCatalog)

local HUMANOID_TIMEOUT = 10

local function applySpeed(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", HUMANOID_TIMEOUT)
	if humanoid and humanoid:IsA("Humanoid") then
		-- Dibaca setelah WaitForChild, supaya selalu nilai terbaru.
		local passBonus = if PassOwnership.Has(player, "RoyalKeeperPass") then Constants.RoyalKeeperSpeedBonus else 0
		local potionBonus = (player:GetAttribute(PotionCatalog.SpeedAttribute) :: number?) or 0
		humanoid.WalkSpeed = StarterPlayer.CharacterWalkSpeed * (1 + passBonus + potionBonus)
	end
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		applySpeed(player, character)
	end)
	player:GetAttributeChangedSignal(PotionCatalog.SpeedAttribute):Connect(function()
		if player.Character then
			applySpeed(player, player.Character)
		end
	end)
	if player.Character then
		applySpeed(player, player.Character)
	end
end

-- Pass yang baru terbaca atau baru dibeli langsung berlaku tanpa respawn.
PassOwnership.OnChanged(function(player)
	if player.Character then
		applySpeed(player, player.Character)
	end
end)

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
