--!strict
-- QuestService: mengambil quest dan mengklaim hadiahnya di dekat Toma. Progres dilaporkan PlotService dan
-- ProfileStore.CompleteFloor, jadi client tidak pernah mengirim progres.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Constants = require(ReplicatedStorage.Constants)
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

local function isNearQuestMaster(player: Player): boolean
	return Proximity.IsNearNpc(player, QuestCatalog.NpcName, Constants.InteractRange)
end

local function acceptQuest(player: Player, questId: string): Remotes.Result
	if not isNearQuestMaster(player) then
		return fail("TooFarAway")
	end
	local reason = ProfileStore.AcceptQuest(player, questId)
	return if reason then fail(reason) else { Ok = true }
end

local function claimQuest(player: Player, questId: string): Remotes.Result
	if not isNearQuestMaster(player) then
		return fail("TooFarAway")
	end
	local reason, coins = ProfileStore.ClaimQuest(player, questId)
	return if reason then fail(reason) else { Ok = true, Data = { QuestId = questId, Coins = coins } }
end

Remotes.Functions.AcceptQuest.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.3, Args = { isString } }, acceptQuest)
Remotes.Functions.ClaimQuest.OnServerInvoke = RemoteGuard.Wrap({ Cooldown = 0.3, Args = { isString } }, claimQuest)
