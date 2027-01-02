--!strict
-- TopupService: membuka jendela beli Robux dari server dan memproses pembeliannya.
-- ProcessReceipt hanya boleh dipasang di satu skrip, yaitu di sini.
-- Urutan ekspansi plot, kuota mingguan, dan PolicyService dijaga di PromptPurchase. Pembelian yang sudah dibayar lewat jalan lain
-- (client curang, tab Store) tetap diselesaikan, karena Roblox tidak mengembalikan Robux-nya: paket yang melewati batas
-- menjadi titipan untuk minggu berikutnya, dan pemain yang dibatasi PolicyService mendapat pet tetap tanpa undian.

local AnalyticsService = game:GetService("AnalyticsService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Constants = require(ReplicatedStorage.Configs.Constants)
local HomeRules = require(ServerScriptService.Modules.HomeRules)
local PassOwnership = require(ServerScriptService.Modules.PassOwnership)
local PolicyGuard = require(ServerScriptService.Modules.PolicyGuard)
local ProfileStore = require(ServerScriptService.Modules.ProfileStore)
local RemoteGuard = require(ServerScriptService.Modules.RemoteGuard)
local Remotes = require(ReplicatedStorage.Modules.RemotesBootstrap)

local PROFILE_TIMEOUT = 30
local RELEASE_INTERVAL = 30 -- detik antar pemeriksaan titipan
local PROMPT_LOCK_TIMEOUT = 120 -- detik; pengaman jika event penutupan jendela atau receipt tidak datang

type ReceiptInfo = {
	PlayerId: number,
	ProductId: number,
	PurchaseId: string,
}

type PromptLock = {
	Id: number, -- ProductId atau Game Pass ID yang sedang ditawarkan
	ExpiresAt: number, -- os.clock()
}

local rewardsByProductId: { [number]: Constants.TopupReward } = {}
for key, product in Constants.TopupProducts do
	if product.ProductId ~= 0 then
		assert(not rewardsByProductId[product.ProductId], `ProductId ganda: {key}`)
		rewardsByProductId[product.ProductId] = product.Reward
	end
end

-- Satu jendela beli per pemain. Dilepas saat dibatalkan, saat hadiahnya tersimpan, atau kedaluwarsa.
local promptLocks: { [Player]: PromptLock } = {}

local function releaseLock(player: Player, id: number)
	local lock = promptLocks[player]
	if lock and lock.Id == id then
		promptLocks[player] = nil
	end
end

local function isString(value: any): boolean
	return type(value) == "string"
end

local function fail(reason: string): Remotes.Result
	return { Ok = false, Error = reason }
end

-- true jika passKey adalah ekspansi plot dan ekspansi sebelumnya belum dimiliki.
local function isPlotExpansionLocked(player: Player, passKey: string): boolean
	for index, expansion in Constants.PlotExpansions do
		if expansion.PassKey == passKey and index > 1 then
			local previous = Constants.PlotExpansions[index - 1].PassKey
			return not PassOwnership.Has(player, previous :: PassOwnership.PassKey)
		end
	end
	return false
end

local function promptPurchase(player: Player, productKey: string): Remotes.Result
	local passId = PassOwnership.GetPassId(productKey)
	local product = Constants.TopupProducts[productKey]
	if not passId and not product then
		return fail("UnknownProduct")
	end
	local id = passId or product.ProductId
	if id == 0 or (product and not product.Enabled) then
		return fail("ProductUnavailable")
	end
	local lock = promptLocks[player]
	if lock and os.clock() < lock.ExpiresAt then
		return fail("PurchaseInProgress")
	end
	if passId then
		if PassOwnership.Has(player, productKey :: PassOwnership.PassKey) then
			return fail("AlreadyOwned")
		elseif isPlotExpansionLocked(player, productKey) then
			return fail("PlotTierLocked")
		end
		local reason = HomeRules.GetPassError(player, productKey)
		if reason then
			return fail(reason)
		end
	else
		local reason: string? = PolicyGuard.GetCurrencyError(player) or ProfileStore.GetPurchaseError(player, product.Reward)
		if reason then
			return fail(reason)
		end
	end

	-- Tidak ada yield antara pemeriksaan lock di atas dan baris ini.
	promptLocks[player] = { Id = id, ExpiresAt = os.clock() + PROMPT_LOCK_TIMEOUT }
	local ok, err = pcall(function()
		if passId then
			MarketplaceService:PromptGamePassPurchase(player, id)
		else
			MarketplaceService:PromptProductPurchase(player, id)
		end
	end)
	if not ok then
		releaseLock(player, id)
		warn(`[TopupService] Jendela beli {productKey} gagal dibuka: {err}`)
		return fail("PromptFailed")
	end
	return { Ok = true }
end

-- Kejadian yang dicatat ke telemetri. Kunci: hasil GrantPurchase.
local TELEMETRY_EVENTS: { [string]: string } = {
	Held = "TopupHeld",
	Substituted = "TopupSubstituted",
}

local function logTelemetry(player: Player, receipt: ReceiptInfo, eventName: string)
	warn(`[TopupService] {eventName}: pembelian {receipt.PurchaseId}, produk {receipt.ProductId}, pemain {receipt.PlayerId}`)
	local ok, err = pcall(function()
		AnalyticsService:LogCustomEvent(player, eventName)
	end)
	if not ok then
		warn(`[TopupService] Telemetri {eventName} gagal: {err}`)
	end
end

-- PurchaseGranted hanya dibalas setelah hadiah dan PurchaseId tersimpan di DataStore.
-- NotProcessedYet hanya untuk gangguan (profil belum dimuat, gagal simpan, ProductId belum terdaftar); Roblox
-- mengirim receipt-nya lagi saat pemain membeli produk lain atau masuk lagi.
local function processReceipt(player: Player, receipt: ReceiptInfo): Enum.ProductPurchaseDecision
	local reward = rewardsByProductId[receipt.ProductId]
	if not reward then
		warn(`[TopupService] Produk {receipt.ProductId} tidak dikenal`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if not ProfileStore.WaitFor(player, PROFILE_TIMEOUT) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local grant, pet =
		ProfileStore.GrantPurchase(player, receipt.PurchaseId, reward, PolicyGuard.GetCurrencyError(player))
	if grant == "ProfileNotLoaded" then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local eventName = TELEMETRY_EVENTS[grant]
	if eventName then
		Remotes.Events.PurchaseNotice:FireClient(player, { Status = grant, Pet = pet })
		logTelemetry(player, receipt, eventName)
	end
	local status = ProfileStore.Save(player)
	if status ~= "Ok" then
		warn(`[TopupService] Pembelian {receipt.PurchaseId} milik {receipt.PlayerId} belum tersimpan: {status}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

MarketplaceService.ProcessReceipt = function(receipt: ReceiptInfo): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local ok, result = pcall(processReceipt, player, receipt)
	if not ok then
		warn(`[TopupService] Pembelian {receipt.PurchaseId} error: {result}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	-- Receipt lama yang belum selesai bisa dikirim ulang saat jendela beli muncul, jadi tidak boleh melepas lock.
	if result == Enum.ProductPurchaseDecision.PurchaseGranted then
		releaseLock(player, receipt.ProductId)
	end
	return result
end

-- Hanya untuk melepas lock. Jika dibeli, lock ditahan sampai receipt-nya diproses, supaya kuota sudah terhitung.
MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, productId, isPurchased)
	local player = Players:GetPlayerByUserId(userId)
	if player and not isPurchased then
		releaseLock(player, productId)
	end
end)

-- Kepemilikan ditanyakan ulang ke Roblox, tidak dipercaya dari argumen event.
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, wasPurchased)
	if wasPurchased then
		PassOwnership.Refresh(player)
	end
	releaseLock(player, passId)
end)

Remotes.Functions.PromptPurchase.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 1, Args = { isString } }, promptPurchase)

Players.PlayerAdded:Connect(PassOwnership.Refresh)
Players.PlayerRemoving:Connect(function(player)
	promptLocks[player] = nil
end)
for _, player in Players:GetPlayers() do
	task.spawn(PassOwnership.Refresh, player)
end

-- Titipan diserahkan setelah minggu berganti atau setelah PolicyService menjawab. Profil disimpan autosave; jika server
-- mati sebelum itu, titipannya masih utuh.
while true do
	task.wait(RELEASE_INTERVAL)
	for _, player in Players:GetPlayers() do
		for _, released in ProfileStore.ReleaseHeldPurchases(player, PolicyGuard.GetCurrencyError(player)) do
			Remotes.Events.PurchaseNotice:FireClient(player, released)
		end
	end
end
