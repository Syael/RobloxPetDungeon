--!strict
-- HomeRules: aturan pembelian rumah di server. Dipakai HomeService (Coins) dan TopupService (Game Pass).
-- Semua fungsi di sini tidak yield, jadi hasilnya masih berlaku saat pemanggil langsung mengubah profil.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local HomeCatalog = require(ReplicatedStorage.Configs.HomeCatalog)
local HomeModels = require(ServerScriptService.Modules.HomeModels)
local PassOwnership = require(ServerScriptService.Modules.PassOwnership)
local ProfileStore = require(ServerScriptService.Modules.ProfileStore)

local HomeRules = {}

function HomeRules.GetOwnedTier(player: Player, profile: ProfileStore.Profile): number
	return HomeCatalog.GetOwnedTier(profile.HomeTier, function(passKey)
		return PassOwnership.Has(player, passKey :: PassOwnership.PassKey)
	end)
end

-- Tier yang harus berdiri di kavling. Turun ke tier di bawahnya jika prefab-nya tidak ada.
function HomeRules.GetShownTier(player: Player, profile: ProfileStore.Profile): number
	local tier = HomeCatalog.GetShownTier(profile.HomeStyle, HomeRules.GetOwnedTier(player, profile))
	while not HomeModels.IsAvailable(tier) do
		tier -= 1
	end
	return tier
end

local function getBuyError(player: Player, tier: number): (string?, number)
	local profile = ProfileStore.Get(player)
	if not HomeCatalog.IsEnabled() then
		return "HomeClosed", 1
	elseif not profile then
		return "ProfileNotLoaded", 1
	end
	local owned = HomeRules.GetOwnedTier(player, profile)
	if owned >= tier then
		return "AlreadyOwned", owned
	elseif not HomeModels.IsAvailable(tier) then
		return "HomeUnavailable", owned
	end
	return nil, owned
end

-- Dengan Coins, tier harus dibeli berurutan.
function HomeRules.GetCoinError(player: Player, tier: number): string?
	local reason, owned = getBuyError(player, tier)
	return reason or (if tier > owned + 1 then "HomeTierLocked" else nil)
end

-- nil jika passKey bukan pass rumah. Pass boleh langsung ke tier mana pun, karena sudah mencakup tier di bawahnya.
function HomeRules.GetPassError(player: Player, passKey: string): string?
	for tier, home in HomeCatalog.Homes do
		if home.PassKey == passKey then
			return (getBuyError(player, tier))
		end
	end
	return nil
end

return table.freeze(HomeRules)
