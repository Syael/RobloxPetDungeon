--!strict
-- PassOwnership: menyimpan status kepemilikan Game Pass pemain di memori, supaya service lain
-- bisa membacanya tanpa yield. Sumbernya Roblox, jadi tidak ikut disimpan di profil.
-- Refresh dipanggil TopupService saat pemain masuk dan setelah jendela beli pass ditutup.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Constants)

local MAX_ATTEMPTS = 3
local RETRY_DELAY = 2

local swiftGrowOwners: { [Player]: boolean } = {}

Players.PlayerRemoving:Connect(function(player)
	swiftGrowOwners[player] = nil
end)

local PassOwnership = {}

-- Yield. Status lama dipertahankan jika Roblox tidak bisa dihubungi.
function PassOwnership.Refresh(player: Player)
	if Constants.SwiftGrowPassId == 0 then
		return
	end
	for attempt = 1, MAX_ATTEMPTS do
		local ok, result = pcall(function(): boolean
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, Constants.SwiftGrowPassId)
		end)
		if player.Parent == nil then
			return
		end
		if ok then
			swiftGrowOwners[player] = if result then true else nil
			return
		end
		warn(`[PassOwnership] {player.UserId} percobaan {attempt}/{MAX_ATTEMPTS} gagal: {result}`)
		if attempt < MAX_ATTEMPTS then
			task.wait(RETRY_DELAY)
		end
	end
end

-- Tidak yield. false selama status belum selesai dimuat.
function PassOwnership.HasSwiftGrow(player: Player): boolean
	return swiftGrowOwners[player] == true
end

return table.freeze(PassOwnership)
