--!strict
-- RoyalKeeperService: kecepatan jalan pemilik Royal Keeper Pass. Dungeon hanya berupa panel, jadi karakter
-- selalu berada di hub. Auto-Replant ada di PlotService, dan Quick Menu di Hud client.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local Constants = require(ReplicatedStorage.Constants)
local PassOwnership = require(ServerScriptService.Modules.PassOwnership)

local HUMANOID_TIMEOUT = 10

local function applySpeed(player: Player, character: Model)
	if not PassOwnership.Has(player, "RoyalKeeperPass") then
		return
	end
	local humanoid = character:WaitForChild("Humanoid", HUMANOID_TIMEOUT)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.WalkSpeed = StarterPlayer.CharacterWalkSpeed * (1 + Constants.RoyalKeeperSpeedBonus)
	end
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		applySpeed(player, character)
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
