--!strict
-- Api: memanggil RemoteFunction dan menampilkan pesan gagal yang mudah dibaca.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("RemotesBootstrap"))
local Toast = require(script.Parent.Toast)

local MESSAGES: { [string]: string } = {
	RateLimited = "Too fast! Try again in a moment.",
	ProfileNotLoaded = "Your data is still loading.",
	InDungeon = "You can't do that inside a dungeon.",
	InsufficientCoins = "Not enough Coins.",
	InsufficientShards = "Not enough Shards.",
	InsufficientMaterials = "Not enough Essence or Shards.",
	PetNotOwned = "That pet is no longer available.",
	PlotOccupied = "Something is already growing there.",
	PlotEmpty = "This plot is empty.",
	NotReady = "Not ready to harvest yet.",
	AlreadyReady = "This plant is already ready.",
	ChronoLimitReached = "No Chrono Dew uses left on this plant.",
	ConnectionFailed = "Couldn't reach the server. Try again.",
}

local Api = {}

-- Yield. Mengembalikan Data jika berhasil. Jika gagal, menampilkan pesan dan mengembalikan nil.
function Api.Call(remote: RemoteFunction, ...: any): any?
	local ok, response = pcall(remote.InvokeServer, remote, ...)
	local result: Remotes.Result = if ok and type(response) == "table"
		then response :: any
		else { Ok = false, Error = "ConnectionFailed" }
	if result.Ok then
		return result.Data
	end
	Toast.Error(MESSAGES[result.Error or ""] or "Something went wrong. Try again.")
	return nil
end

return table.freeze(Api)
