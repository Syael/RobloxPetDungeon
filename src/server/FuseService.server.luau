--!strict
-- FuseService: menggabungkan beberapa pet menjadi pet bertier lebih tinggi.
-- Kerangka: semua permintaan masih dibalas "NotImplemented".

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.RemotesBootstrap)

Remotes.Functions.FusePets.OnServerInvoke = function(_player: Player): Remotes.Result
	-- TODO: validasi kepemilikan pet, hapus bahan, lalu tambahkan hasil fuse.
	return { Ok = false, Error = "NotImplemented" }
end
