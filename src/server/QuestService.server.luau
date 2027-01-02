--!strict
-- QuestService: mengambil quest dan mengklaim hadiahnya di dekat NPC pemberinya, serta hadiah Login 7 Hari di dekat
-- Lumi. Progres dilaporkan PlotService dan ProfileStore.CompleteFloor, jadi client tidak pernah mengirim progres.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Constants = require(ReplicatedStorage.Constants)
local LoginCatalog = require(ReplicatedStorage.Modules.LoginCatalog)
local ProfileStore = require(ServerScriptService.Modules.ProfileStore)
local Proximity = require(ServerScriptService.Modules.Proximity)
local QuestCatalog = require(ReplicatedStorage.Modules.QuestCatalog)
local RemoteGuard = require(ServerScriptService.Modules.RemoteGuard)
local Remotes = require(ReplicatedStorage.RemotesBootstrap)

local function isString(value: any): boolean
	return type(value) == "string"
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

local function claimLogin(player: Player): Remotes.Result
	if not Proximity.IsNearNpc(player, LoginCatalog.NpcName, Constants.InteractRange) then
		return fail("TooFarAway")
	end
	local reason, day = ProfileStore.ClaimLogin(player)
	return if reason then fail(reason) else { Ok = true, Data = { Day = day } }
end

Remotes.Functions.AcceptQuest.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.3, Args = { isString } }, acceptQuest)
Remotes.Functions.ClaimQuest.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.3, Args = { isString } }, claimQuest)
Remotes.Functions.ClaimLogin.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.3, Args = {} }, claimLogin)
