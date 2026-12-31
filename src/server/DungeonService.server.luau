--!strict
-- DungeonService: mengatur masuk dungeon, jalannya sesi, dan hadiah.
-- Kerangka: semua permintaan masih dibalas "NotImplemented".

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.RemotesBootstrap)

Remotes.Functions.EnterDungeon.OnServerInvoke = function(_player: Player): Remotes.Result
	-- TODO: validasi syarat masuk, lalu buat sesi dungeon.
	-- Pasang atribut Player "InDungeon" = true saat sesi mulai dan nil saat selesai (lock gacha).
	return { Ok = false, Error = "NotImplemented" }
end
