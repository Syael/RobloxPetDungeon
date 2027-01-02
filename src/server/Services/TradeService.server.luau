--!strict
-- TradeService: pertukaran pet antara dua pemain di server yang sama.
-- Alur: RequestTrade -> RespondTrade -> SetTradeOffer -> ConfirmTrade oleh kedua pemain.
-- Setiap perubahan tawaran membatalkan konfirmasi dan mengganti Version. ConfirmTrade harus menyebut
-- Version yang dilihat client, supaya pemain tidak mengonfirmasi tawaran yang baru saja diubah lawannya.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Constants = require(ReplicatedStorage.Configs.Constants)
local PolicyGuard = require(ServerScriptService.Modules.PolicyGuard)
local ProfileStore = require(ServerScriptService.Modules.ProfileStore)
local RemoteGuard = require(ServerScriptService.Modules.RemoteGuard)
local Remotes = require(ReplicatedStorage.Modules.RemotesBootstrap)

type Request = {
	Target: Player,
	ExpiresAt: number, -- os.clock()
}

type Trade = {
	PlayerA: Player,
	PlayerB: Player,
	Offers: { [Player]: { string } }, -- PetId
	Confirmed: { [Player]: boolean },
	Version: number,
	ConfirmableAt: number, -- os.clock() paling awal ConfirmTrade diterima
	Executing: boolean, -- kedua pemain sudah konfirmasi dan pet sedang ditukar; trade tidak bisa diubah atau dibatalkan
}

local requests: { [Player]: Request } = {} -- kunci: pengirim, satu ajakan per pemain
local trades: { [Player]: Trade } = {} -- trade yang sama tercatat untuk kedua pemain
local lastVersion = 0 -- tidak pernah berulang, juga antar trade
-- Kuncinya UserId, supaya masuk ulang tidak melewati jeda. Dihapus sendiri setelah jedanya habis.
local tradeCooldowns: { [number]: boolean } = {}
local requestCooldowns: { [string]: boolean } = {} -- "<UserId pengirim>:<UserId tujuan>"

local function fail(reason: string): Remotes.Result
	return { Ok = false, Error = reason }
end

local function isInteger(value: any): boolean
	return type(value) == "number" and value % 1 == 0
end

local function isBoolean(value: any): boolean
	return type(value) == "boolean"
end

-- Hanya menerima daftar string berurutan, boleh kosong, paling banyak MAX_TRADE_PETS.
local function isPetIdList(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	local count = 0
	for _, petId in value do
		count += 1
		if count > Constants.MAX_TRADE_PETS or type(petId) ~= "string" then
			return false
		end
	end
	return count == #value
end

local function getPartner(trade: Trade, player: Player): Player
	return if trade.PlayerA == player then trade.PlayerB else trade.PlayerA
end

local function getRequest(sender: Player): Request?
	local request = requests[sender]
	if request and os.clock() >= request.ExpiresAt then
		requests[sender] = nil
		return nil
	end
	return request
end

-- Membatalkan semua konfirmasi dan mengunci Confirm sebentar. Dipanggil setiap kali isi tawaran berubah.
local function renewVersion(trade: Trade)
	lastVersion += 1
	trade.Version = lastVersion
	trade.Confirmed = {}
	trade.ConfirmableAt = os.clock() + Constants.TradeConfirmLockSec
end

local function getOfferedPets(trade: Trade, player: Player): { ProfileStore.Pet }
	local pets: { ProfileStore.Pet } = {}
	local profile = ProfileStore.Get(player)
	if profile then
		for _, petId in trade.Offers[player] do
			local pet = profile.Pets[petId]
			if pet then
				table.insert(pets, pet)
			end
		end
	end
	return pets
end

local function sendTradeState(trade: Trade)
	local petsA, petsB = getOfferedPets(trade, trade.PlayerA), getOfferedPets(trade, trade.PlayerB)
	for _, player in { trade.PlayerA, trade.PlayerB } do
		local partner = getPartner(trade, player)
		local isA = player == trade.PlayerA
		Remotes.Events.TradeStateChanged:FireClient(player, {
			Status = "Active",
			PartnerUserId = partner.UserId,
			Version = trade.Version,
			ConfirmLockSec = math.max(0, trade.ConfirmableAt - os.clock()),
			YourOffer = if isA then petsA else petsB,
			PartnerOffer = if isA then petsB else petsA,
			YouConfirmed = trade.Confirmed[player] == true,
			PartnerConfirmed = trade.Confirmed[partner] == true,
		})
	end
end

-- status: "Completed", "Cancelled", "Failed" (gagal disimpan, pet kembali), atau
-- "Pending" (hasil belum diketahui, pet menyusul lewat ProfileUpdated)
local function endTrade(trade: Trade, status: string)
	trades[trade.PlayerA] = nil
	trades[trade.PlayerB] = nil
	for _, player in { trade.PlayerA, trade.PlayerB } do
		if player.Parent ~= nil then
			Remotes.Events.TradeStateChanged:FireClient(player, {
				Status = status,
				PartnerUserId = getPartner(trade, player).UserId,
			})
		end
	end
end

-- Alasan player belum bisa trade, atau nil jika bisa.
local function getBlockReason(player: Player): string?
	-- Coins bisa berasal dari Robux dan asal pet tidak dicatat, jadi seluruh trade ditutup untuk pemain ini.
	if PolicyGuard.IsTradeRestricted(player) then
		return "TradeRestricted"
	end
	local profile = ProfileStore.Get(player)
	if not profile then
		return "ProfileNotLoaded"
	end
	if player.AccountAge < Constants.TradeMinAccountAge then
		return "TradeAccountTooNew"
	elseif profile.HighestFloor < Constants.TradeMinFloor then
		return "TradeFloorLocked"
	elseif tradeCooldowns[player.UserId] then
		return "TradeCooldown"
	end
	return if profile.InDungeon then "InDungeon" else nil
end

-- Kedua pemain baru bisa trade lagi setelah TradeCooldownSec.
local function startTradeCooldown(trade: Trade)
	for _, player in { trade.PlayerA, trade.PlayerB } do
		local userId = player.UserId
		tradeCooldowns[userId] = true
		task.delay(Constants.TradeCooldownSec, function()
			tradeCooldowns[userId] = nil
		end)
	end
end

local function getPairBlockReason(player: Player, partner: Player): string?
	local reason = getBlockReason(player)
	if reason then
		return reason
	end
	return if getBlockReason(partner) then "PartnerUnavailable" else nil
end

local function requestTrade(player: Player, targetUserId: number): Remotes.Result
	local target = Players:GetPlayerByUserId(targetUserId)
	if not target or target == player then
		return fail("InvalidTarget")
	end
	if trades[player] then
		return fail("InTrade")
	end
	if trades[target] then
		return fail("PartnerUnavailable")
	end
	if getRequest(player) then
		return fail("RequestPending")
	end
	local reason = getPairBlockReason(player, target)
	if reason then
		return fail(reason)
	end
	local pairKey = `{player.UserId}:{target.UserId}`
	if requestCooldowns[pairKey] then
		return fail("RequestCooldown")
	end
	requestCooldowns[pairKey] = true
	task.delay(Constants.TradeRequestCooldownSec, function()
		requestCooldowns[pairKey] = nil
	end)
	requests[player] = { Target = target, ExpiresAt = os.clock() + Constants.TradeRequestTimeoutSec }
	Remotes.Events.TradeStateChanged:FireClient(target, {
		Status = "Requested",
		PartnerUserId = player.UserId,
		TimeoutSec = Constants.TradeRequestTimeoutSec,
	})
	return { Ok = true }
end

local function respondTrade(player: Player, senderUserId: number, accepted: boolean): Remotes.Result
	local sender = Players:GetPlayerByUserId(senderUserId)
	local request = if sender then getRequest(sender) else nil
	if not sender or not request or request.Target ~= player then
		return fail("RequestNotFound")
	end
	if not accepted then
		requests[sender] = nil
		Remotes.Events.TradeStateChanged:FireClient(sender, { Status = "Declined", PartnerUserId = player.UserId })
		return { Ok = true }
	end
	if trades[player] then
		return fail("InTrade")
	end
	if trades[sender] then
		return fail("PartnerUnavailable")
	end
	local reason = getPairBlockReason(player, sender)
	if reason then
		return fail(reason)
	end

	requests[sender] = nil
	requests[player] = nil
	local trade: Trade = {
		PlayerA = sender,
		PlayerB = player,
		Offers = { [sender] = {}, [player] = {} },
		Confirmed = {},
		Version = 0,
		ConfirmableAt = 0,
		Executing = false,
	}
	renewVersion(trade)
	trades[sender] = trade
	trades[player] = trade
	sendTradeState(trade)
	return { Ok = true }
end

-- petIds menggantikan seluruh tawaran sebelumnya.
local function setTradeOffer(player: Player, petIds: { string }): Remotes.Result
	local trade = trades[player]
	if not trade then
		return fail("NotInTrade")
	end
	if trade.Executing then
		return fail("TradeExecuting")
	end
	local profile = ProfileStore.Get(player)
	if not profile then
		return fail("ProfileNotLoaded")
	end
	if profile.InDungeon == true then
		return fail("InDungeon")
	end
	local seen: { [string]: boolean } = {}
	local pets: { ProfileStore.Pet } = {}
	for _, petId in petIds do
		local pet = profile.Pets[petId]
		if seen[petId] then
			return fail("DuplicatePet")
		elseif not pet then
			return fail("PetNotOwned")
		elseif not Constants.TradableTiers[pet.TierId] then
			return fail("TierNotTradable")
		elseif pet.Untradable then
			return fail("PetUntradable")
		end
		seen[petId] = true
		table.insert(pets, pet)
	end
	-- Tempat di inventory diperiksa saat konfirmasi, karena tergantung tawaran kedua pemain.
	if ProfileStore.GetReceiveError(getPartner(trade, player), pets, #pets) == "MythicTradeLimit" then
		return fail("PartnerMythicTradeLimit")
	end
	trade.Offers[player] = table.clone(petIds)
	renewVersion(trade)
	sendTradeState(trade)
	return { Ok = true, Data = { Version = trade.Version } }
end

-- Membuang pet yang sudah tidak dimiliki (misalnya dipakai fuse) dari kedua tawaran.
local function pruneOffers(trade: Trade)
	for _, player in { trade.PlayerA, trade.PlayerB } do
		local petIds: { string } = {}
		for _, pet in getOfferedPets(trade, player) do
			table.insert(petIds, pet.Id)
		end
		trade.Offers[player] = petIds
	end
end

local function confirmTrade(player: Player, version: number): Remotes.Result
	local trade = trades[player]
	if not trade then
		return fail("NotInTrade")
	end
	if trade.Executing then
		return fail("TradeExecuting")
	end
	if version ~= trade.Version then
		return fail("OfferChanged")
	end
	if os.clock() < trade.ConfirmableAt then
		return fail("ConfirmLocked")
	end
	local partner = getPartner(trade, player)
	local reason = getPairBlockReason(player, partner)
	if reason then
		return fail(reason)
	end
	local yourPets, partnerPets = getOfferedPets(trade, player), getOfferedPets(trade, partner)
	local receiveError = ProfileStore.GetReceiveError(player, partnerPets, #yourPets)
	if receiveError then
		return fail(receiveError)
	end
	local partnerError = ProfileStore.GetReceiveError(partner, yourPets, #partnerPets)
	if partnerError then
		return fail(`Partner{partnerError}`)
	end
	local offerA, offerB = trade.Offers[trade.PlayerA], trade.Offers[trade.PlayerB]
	if #offerA + #offerB == 0 then
		return fail("EmptyOffer")
	end
	trade.Confirmed[player] = true
	if not trade.Confirmed[partner] then
		sendTradeState(trade)
		return { Ok = true, Data = { Completed = false } }
	end

	-- Kepemilikan semua pet diperiksa ulang di dalam TradePets sebelum yield pertamanya.
	trade.Executing = true
	local ok, result = pcall(ProfileStore.TradePets, trade.PlayerA, offerA, trade.PlayerB, offerB)
	trade.Executing = false
	if not ok or result ~= "Invalid" then
		startTradeCooldown(trade) -- hanya "Invalid" yang tidak menulis DataStore
	end
	if not ok then
		endTrade(trade, "Pending")
		error(result, 0)
	end
	if result == "Invalid" then
		pruneOffers(trade)
		renewVersion(trade)
		sendTradeState(trade)
		return fail("OfferChanged")
	end
	if result == "Aborted" then
		endTrade(trade, "Failed")
		return fail("SaveFailed")
	elseif result == "Pending" then
		endTrade(trade, "Pending")
		return fail("TradePending")
	end
	endTrade(trade, "Completed")
	return { Ok = true, Data = { Completed = true } }
end

-- Membatalkan trade yang berjalan, atau ajakan yang belum dijawab.
local function cancelTrade(player: Player): Remotes.Result
	local trade = trades[player]
	if trade then
		if trade.Executing then
			return fail("TradeExecuting")
		end
		endTrade(trade, "Cancelled")
		return { Ok = true }
	end
	local request = getRequest(player)
	if not request then
		return fail("NotInTrade")
	end
	requests[player] = nil
	Remotes.Events.TradeStateChanged:FireClient(request.Target, { Status = "Cancelled", PartnerUserId = player.UserId })
	return { Ok = true }
end

local function onPlayerRemoving(player: Player)
	local trade = trades[player]
	-- Trade yang sedang dieksekusi diakhiri oleh confirmTrade.
	if trade and not trade.Executing then
		endTrade(trade, "Cancelled")
	end
	requests[player] = nil
	for sender, request in requests do
		if request.Target == player then
			requests[sender] = nil
		end
	end
end

Remotes.Functions.RequestTrade.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 1, Args = { isInteger } }, requestTrade)
Remotes.Functions.RespondTrade.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.5, Args = { isInteger, isBoolean } }, respondTrade)
Remotes.Functions.SetTradeOffer.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.3, Args = { isPetIdList } }, setTradeOffer)
Remotes.Functions.ConfirmTrade.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.5, Args = { isInteger } }, confirmTrade)
Remotes.Functions.CancelTrade.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.5, Args = {} }, cancelTrade)

Players.PlayerRemoving:Connect(onPlayerRemoving)
