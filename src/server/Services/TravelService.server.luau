--!strict
-- TravelService: pintu remote untuk teleport antar area. Semua aturan dan perpindahannya ada di Modules/AreaTravel.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local AreaTravel = require(ServerScriptService.Modules.AreaTravel)
local RemoteGuard = require(ServerScriptService.Modules.RemoteGuard)
local Remotes = require(ReplicatedStorage.Modules.RemotesBootstrap)

local function isString(value: any): boolean
	return type(value) == "string"
end

Remotes.Functions.TravelToArea.OnServerInvoke = RemoteGuard.Wrap(
	{ Cooldown = 1, Args = { isString } },
	function(player: Player, areaId: string): Remotes.Result
		local reason, isLeaving = AreaTravel.Travel(player, areaId)
		if reason then
			return { Ok = false, Error = reason }
		end
		return { Ok = true, Data = { AreaId = areaId, IsLeaving = isLeaving } }
	end
)

AreaTravel.Start()
