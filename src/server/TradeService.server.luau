--!strict
-- TradeService: mengatur pertukaran pet antar pemain.
-- Kerangka: semua permintaan masih dibalas "NotImplemented".

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.RemotesBootstrap)

Remotes.Functions.RequestTrade.OnServerInvoke = function(_player: Player): Remotes.Result
	-- TODO: validasi kedua pemain dan kepemilikan pet di server.
	return { Ok = false, Error = "NotImplemented" }
end

Remotes.Functions.RespondTrade.OnServerInvoke = function(_player: Player): Remotes.Result
	-- TODO: validasi kedua pemain dan kepemilikan pet di server.
	return { Ok = false, Error = "NotImplemented" }
end
