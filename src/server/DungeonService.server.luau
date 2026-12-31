--!strict
-- DungeonService: mengatur masuk dungeon, jalannya sesi, dan hadiah.
-- Kerangka: semua permintaan masih dibalas "NotImplemented".

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.RemotesBootstrap)

Remotes.Functions.EnterDungeon.OnServerInvoke = function(_player: Player): Remotes.Result
	-- TODO: validasi syarat masuk, lalu buat sesi dungeon.
	-- Panggil ProfileStore.SetInDungeon(player, true) saat sesi mulai dan false saat selesai (lock gacha dan fuse).
	return { Ok = false, Error = "NotImplemented" }
end
