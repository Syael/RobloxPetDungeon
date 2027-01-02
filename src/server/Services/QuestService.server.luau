--!strict
-- QuestService: mengambil quest dan mengklaim hadiahnya di dekat NPC pemberinya, serta hadiah Login 7 Hari di dekat
-- Lumi. Progres dilaporkan PlotService dan ProfileStore.CompleteFloor, jadi client tidak pernah mengirim progres.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Constants = require(ReplicatedStorage.Configs.Constants)
local LoginCatalog = require(ReplicatedStorage.Configs.LoginCatalog)
local ProfileStore = require(ServerScriptService.Modules.ProfileStore)
local Proximity = require(ServerScriptService.Modules.Proximity)
local QuestCatalog = require(ReplicatedStorage.Configs.QuestCatalog)
local RemoteGuard = require(ServerScriptService.Modules.RemoteGuard)
local Remotes = require(ReplicatedStorage.Modules.RemotesBootstrap)

local MAX_TURN_IN = 10 -- pet dalam satu permintaan; jumlah tepatnya diperiksa ProfileStore

local function isString(value: any): boolean
	return type(value) == "string"
end

-- Daftar string berurutan, paling banyak MAX_TURN_IN.
local function isPetIdList(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	local count = 0
	for _, petId in value do
		count += 1
		if count > MAX_TURN_IN or type(petId) ~= "string" then
			return false
		end
	end
	return count > 0 and count == #value
end

local function fail(reason: string): Remotes.Result
	return { Ok = false, Error = reason }
end

-- Alasan gagal, atau nil jika quest ada dan pemain berada di dekat NPC pemberinya.
local function getAccessError(player: Player, questId: string): string?
	local quest = QuestCatalog.Get(questId)
	if not quest then
		return "UnknownQuest"
	end
	return if Proximity.IsNearNpc(player, quest.NpcName, Constants.InteractRange) then nil else "TooFarAway"
end

local function acceptQuest(player: Player, questId: string): Remotes.Result
	local reason = getAccessError(player, questId) or ProfileStore.AcceptQuest(player, questId)
	return if reason then fail(reason) else { Ok = true }
end

local function claimQuest(player: Player, questId: string): Remotes.Result
	local accessError = getAccessError(player, questId)
	if accessError then
		return fail(accessError)
	end
	local reason, coins = ProfileStore.ClaimQuest(player, questId)
	return if reason then fail(reason) else { Ok = true, Data = { QuestId = questId, Coins = coins } }
end

local function turnInPets(player: Player, questId: string, petIds: { string }): Remotes.Result
	local reason = getAccessError(player, questId)
	if reason then
		return fail(reason)
	end
	local profile = ProfileStore.Get(player)
	if profile and profile.InDungeon then
		return fail("InDungeon")
	end
	reason = ProfileStore.TurnInQuestPets(player, questId, petIds)
	return if reason then fail(reason) else { Ok = true, Data = { QuestId = questId } }
end

local function claimLogin(player: Player): Remotes.Result
	if not Proximity.IsNearNpc(player, LoginCatalog.NpcName, Constants.InteractRange) then
		return fail("TooFarAway")
	end
	local reason, day = ProfileStore.ClaimLogin(player)
	return if reason then fail(reason) else { Ok = true, Data = { Day = day } }
end

Remotes.Functions.AcceptQuest.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.3, Args = { isString } }, acceptQuest)
Remotes.Functions.ClaimQuest.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.3, Args = { isString } }, claimQuest)
Remotes.Functions.TurnInPets.OnServerInvoke =
	RemoteGuard.Wrap({ Cooldown = 0.5, Args = { isString, isPetIdList } }, turnInPets)
Remotes.Functions.ClaimLogin.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.3, Args = {} }, claimLogin)
