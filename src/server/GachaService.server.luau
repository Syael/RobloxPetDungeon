--!strict
-- GachaService: mengundi pet baru. Hasil undian selalu ditentukan server.
-- Kerangka: semua permintaan masih dibalas "NotImplemented".

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.RemotesBootstrap)

Remotes.Functions.RollGacha.OnServerInvoke = function(_player: Player): Remotes.Result
	-- TODO: cek saldo, potong biaya, undi tier, lalu tambahkan pet ke profil.
	return { Ok = false, Error = "NotImplemented" }
end
