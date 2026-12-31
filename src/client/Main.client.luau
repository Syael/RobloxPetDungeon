--!strict
-- Main: titik masuk client. Mengambil profil awal dan mendengarkan pembaruan dari server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("RemotesBootstrap"))

Remotes.Events.ProfileUpdated.OnClientEvent:Connect(function(_profile)
	-- TODO: perbarui UI.
end)

local result = Remotes.Functions.GetProfile:InvokeServer() :: Remotes.Result
if result.Ok then
	print("[RobloxPetDungeon] Client siap, profil diterima")
else
	warn(`[RobloxPetDungeon] Gagal mengambil profil: {result.Error}`)
end
