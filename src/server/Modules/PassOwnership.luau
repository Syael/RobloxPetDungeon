--!strict
-- PassOwnership: menyimpan status kepemilikan Game Pass pemain di memori, supaya service lain
-- bisa membacanya tanpa yield. Sumbernya Roblox, jadi tidak ikut disimpan di profil.
-- Refresh dipanggil TopupService saat pemain masuk dan setelah jendela beli pass ditutup.
-- Client membaca statusnya dari atribut Player (Constants.PassAttributes), hanya untuk tampilan.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Configs.Constants)
local HomeCatalog = require(ReplicatedStorage.Configs.HomeCatalog)

export type PassKey =
	"SwiftGrowPass"
	| "RoyalKeeperPass"
	| "PlotExpansion1"
	| "PlotExpansion2"
	| "HomeTier2Pass"
	| "HomeTier3Pass"
	| "HomeTier4Pass"

local MAX_ATTEMPTS = 3
local RETRY_DELAY = 2
local RETRY_LATER = 30 -- detik sebelum mencoba lagi setelah semua percobaan gagal

-- Kunci: nama pass yang dikirim client ke PromptPurchase.
local PASS_IDS: { [PassKey]: number } = {
	SwiftGrowPass = Constants.SwiftGrowPassId,
	RoyalKeeperPass = Constants.RoyalKeeperPassId,
	PlotExpansion1 = Constants.PlotExpansions[1].PassId,
	PlotExpansion2 = Constants.PlotExpansions[2].PassId,
	HomeTier2Pass = HomeCatalog.Homes[2].PassId,
	HomeTier3Pass = HomeCatalog.Homes[3].PassId,
	HomeTier4Pass = HomeCatalog.Homes[4].PassId,
}

local owners: { [PassKey]: { [Player]: boolean } } = {
	SwiftGrowPass = {},
	RoyalKeeperPass = {},
	PlotExpansion1 = {},
	PlotExpansion2 = {},
	HomeTier2Pass = {},
	HomeTier3Pass = {},
	HomeTier4Pass = {},
}
local changedCallbacks: { (player: Player) -> () } = {}

Players.PlayerRemoving:Connect(function(player)
	for _, players in owners do
		players[player] = nil
	end
end)

local PassOwnership = {}

-- nil jika bukan nama pass; 0 jika pass belum dibuat.
function PassOwnership.GetPassId(key: string): number?
	return PASS_IDS[key :: PassKey]
end

-- Tidak yield. false selama status belum selesai dimuat.
function PassOwnership.Has(player: Player, key: PassKey): boolean
	return owners[key][player] == true
end

-- Callback dipanggil setiap kali kepemilikan pass pemain berubah.
function PassOwnership.OnChanged(callback: (player: Player) -> ())
	table.insert(changedCallbacks, callback)
end

local function refreshPass(player: Player, key: PassKey, passId: number)
	for attempt = 1, MAX_ATTEMPTS do
		local ok, result = pcall(function(): boolean
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
		end)
		if player.Parent == nil then
			return
		end
		if ok then
			if PassOwnership.Has(player, key) ~= result then
				owners[key][player] = if result then true else nil
				player:SetAttribute(Constants.PassAttributes[key], result)
				for _, callback in changedCallbacks do
					task.spawn(callback, player)
				end
			end
			return
		end
		warn(`[PassOwnership] {key} {player.UserId} percobaan {attempt}/{MAX_ATTEMPTS} gagal: {result}`)
		if attempt < MAX_ATTEMPTS then
			task.wait(RETRY_DELAY)
		end
	end
	-- Pemilik pass tidak boleh kehilangan manfaatnya sepanjang sesi hanya karena Roblox sempat gagal menjawab.
	task.delay(RETRY_LATER, function()
		if player.Parent ~= nil then
			refreshPass(player, key, passId)
		end
	end)
end

-- Yield. Status lama dipertahankan jika Roblox tidak bisa dihubungi, lalu dicoba lagi di latar.
function PassOwnership.Refresh(player: Player)
	for key, passId in PASS_IDS do
		if passId ~= 0 then
			refreshPass(player, key, passId)
		end
	end
end

return table.freeze(PassOwnership)
