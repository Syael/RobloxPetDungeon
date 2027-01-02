--!strict
-- HomeService: membeli tier rumah dengan Coins, memilih rumah yang tampil, dan memasangnya di kavling.
-- Pembelian Robux memakai Game Pass lewat PromptPurchase di TopupService. Kepemilikannya disimpan Roblox, jadi tidak ada
-- receipt yang bisa hilang atau diproses dua kali.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Constants = require(ReplicatedStorage.Configs.Constants)
local HomeCatalog = require(ReplicatedStorage.Configs.HomeCatalog)
local HomeModels = require(ServerScriptService.Modules.HomeModels)
local HomeRules = require(ServerScriptService.Modules.HomeRules)
local PassOwnership = require(ServerScriptService.Modules.PassOwnership)
local ProfileStore = require(ServerScriptService.Modules.ProfileStore)
local Proximity = require(ServerScriptService.Modules.Proximity)
local RemoteGuard = require(ServerScriptService.Modules.RemoteGuard)
local Remotes = require(ReplicatedStorage.Modules.RemotesBootstrap)

-- Di timur tangga, di luar ruang rumah dan jalur titik teleport Home.
local PROMPT_OFFSET = CFrame.new(10, 3.5, -17.5)
local PROMPT_DISTANCE = 10
local OCCUPIED_RETRY = 0.5

local function isTier(value: any): boolean
	return type(value) == "number" and value % 1 == 0 and value >= 1 and value <= #HomeCatalog.Homes
end

local function fail(reason: string): Remotes.Result
	return { Ok = false, Error = reason }
end

local function isNearHome(player: Player): boolean
	return Proximity.IsNearTagged(player, HomeCatalog.PromptTag, Constants.InteractRange)
end

-- Ketukan ganda aman: setelah pembelian pertama, tier itu sudah dimiliki dan panggilan kedua ditolak tanpa memotong Coins.
local function buyHomeTier(player: Player, tier: number): Remotes.Result
	local reason = HomeRules.GetCoinError(player, tier)
	if reason then
		return fail(reason)
	elseif not isNearHome(player) then
		return fail("TooFarAway")
	end
	-- Tidak ada yield antara pemeriksaan di atas dan baris ini.
	reason = ProfileStore.BuyHomeTier(player, tier, HomeCatalog.Homes[tier].CostCoins)
	if reason then
		return fail(reason)
	end
	-- Coins dan tier tersimpan dalam satu tulisan, jadi keduanya selamat atau batal bersama. Jika simpan gagal, autosave
	-- mencobanya lagi; jangan mengembalikan Coins di sini.
	task.spawn(function()
		local status = ProfileStore.Save(player)
		if status ~= "Ok" then
			warn(`[HomeService] Rumah tier {tier} milik {player.UserId} belum tersimpan: {status}`)
		end
	end)
	return { Ok = true, Data = { Tier = tier } }
end

local function setHomeStyle(player: Player, tier: number): Remotes.Result
	local profile = ProfileStore.Get(player)
	if not HomeCatalog.IsEnabled() then
		return fail("HomeClosed")
	elseif not profile then
		return fail("ProfileNotLoaded")
	elseif tier > HomeRules.GetOwnedTier(player, profile) then
		return fail("HomeTierLocked")
	elseif not HomeModels.IsAvailable(tier) then
		return fail("HomeUnavailable")
	elseif not isNearHome(player) then
		return fail("TooFarAway")
	end
	ProfileStore.SetHomeStyle(player, tier)
	return { Ok = true }
end

Remotes.Functions.BuyHomeTier.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 1, Args = { isTier } }, buyHomeTier)
Remotes.Functions.SetHomeStyle.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 1, Args = { isTier } }, setHomeStyle)

if not HomeCatalog.IsEnabled() then
	return -- rumah tier 1 tetap berdiri, tanpa prompt
end
assert(Constants.MaxPlots == 1, "HomeService hanya mendukung satu pemain per server")

-- Yield selama ada pemain di dalam rumah. Permintaan yang lebih baru membatalkan yang masih menunggu.
local latest = 0
local function refreshHome(player: Player)
	latest += 1
	local request = latest
	local profile = ProfileStore.Get(player)
	if not profile then
		return
	end
	local tier = HomeRules.GetShownTier(player, profile)
	while tier ~= HomeModels.GetShownTier() and HomeModels.IsOccupied() do
		task.wait(OCCUPIED_RETRY)
		if request ~= latest or not player.Parent then
			return
		end
	end
	HomeModels.Show(tier)
end

local sign = Instance.new("Part")
sign.Name = "HomeUpgradePrompt"
sign.Anchored = true
sign.CanCollide = false
sign.CanQuery = false
sign.CanTouch = false
sign.Transparency = 1
sign.Size = Vector3.one
sign.CFrame = HomeModels.ToWorld(PROMPT_OFFSET)
local prompt = Instance.new("ProximityPrompt")
prompt.ActionText = "Upgrade Home"
prompt.ObjectText = "Your Home"
prompt.MaxActivationDistance = PROMPT_DISTANCE
prompt.RequiresLineOfSight = false
prompt.Parent = sign
CollectionService:AddTag(sign, HomeCatalog.PromptTag)
sign.Parent = workspace

ProfileStore.OnChanged(refreshHome)
PassOwnership.OnChanged(refreshHome)
-- Profil yang selesai dimuat sebelum skrip ini berjalan.
for _, player in Players:GetPlayers() do
	task.spawn(refreshHome, player)
end
