--!strict
-- PolicyGuard: memeriksa PolicyService sekali per pemain saat masuk, tanpa menahan proses masuk.
-- Hasilnya disimpan sebagai atribut Player (lihat Constants.PolicyAttributes): client bisa membacanya untuk UI,
-- tetapi perubahan dari client tidak sampai ke server. Atribut kosong = belum terbaca.
-- Selama jawabannya belum ada, Gacha tetap terbuka, tetapi trade, pasar, dan pembelian Coins dan Shards tertutup.
-- Pemeriksaan diulang terus sampai berhasil.

local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Configs.Constants)

local RETRY_DELAYS = { 2, 5, 15, 30, 60 } -- detik; nilai terakhir dipakai terus

local Attributes = Constants.PolicyAttributes

-- Yield.
local function refresh(player: Player)
	local attempt = 0
	while player.Parent ~= nil do
		local ok, result = pcall(function(): any
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if player.Parent == nil then
			return
		end
		if ok and type(result) == "table" then
			local isRestricted = result.ArePaidRandomItemsRestricted
			player:SetAttribute(Attributes.GachaRestricted, if isRestricted == true then true else nil)
			player:SetAttribute(Attributes.CurrencyAllowed, if isRestricted == false then true else nil)
			player:SetAttribute(Attributes.TradeRestricted, result.IsPaidItemTradingAllowed ~= true)
			return
		end
		attempt += 1
		if attempt == 1 then
			warn(`[PolicyGuard] {player.UserId} belum bisa diperiksa, akan diulang: {result}`)
		end
		task.wait(RETRY_DELAYS[math.min(attempt, #RETRY_DELAYS)])
	end
end

local PolicyGuard = {}

-- Tidak yield. Setelah Coins pernah dijual, true juga selama kebijakannya belum terbaca.
function PolicyGuard.IsGachaRestricted(player: Player): boolean
	return player:GetAttribute(Attributes.GachaRestricted) == true
		or (Constants.PaidCurrencySold and player:GetAttribute(Attributes.CurrencyAllowed) ~= true)
end

-- Tidak yield. Alasan pemain tidak boleh menukar atau menjual pet, atau nil jika boleh.
function PolicyGuard.GetTradeError(player: Player): string?
	local isRestricted = player:GetAttribute(Attributes.TradeRestricted)
	if isRestricted == false then
		return nil
	end
	return if isRestricted == true then "TradeRestricted" else "PolicyUnknown"
end

-- Tidak yield. true juga selama kebijakannya belum terbaca.
function PolicyGuard.IsTradeRestricted(player: Player): boolean
	return PolicyGuard.GetTradeError(player) ~= nil
end

-- Tidak yield. Alasan Coins dan Shards tidak boleh dibeli dengan Robux, atau nil jika boleh. Bibit dan Fuse memakai
-- mata uang ini untuk hasil acak, jadi pemain yang dibatasi hanya boleh memakai yang didapat dari bermain.
function PolicyGuard.GetCurrencyError(player: Player): string?
	if player:GetAttribute(Attributes.CurrencyAllowed) == true then
		return nil
	end
	return if player:GetAttribute(Attributes.GachaRestricted) == true then "PurchaseRestricted" else "PolicyUnknown"
end

Players.PlayerAdded:Connect(refresh)
for _, player in Players:GetPlayers() do
	task.spawn(refresh, player)
end

return table.freeze(PolicyGuard)
