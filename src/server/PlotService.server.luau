--!strict
-- PlotService: membagikan satu nomor plot per pemain (maksimal Constants.MaxPlots).
-- Nomor plot dipasang sebagai atribut "PlotId" di Player, jadi client bisa membacanya.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Constants)

local plotOwners: { [number]: Player } = {}

local function assignPlot(player: Player)
	if player:GetAttribute("PlotId") ~= nil then
		return
	end
	for plotId = 1, Constants.MaxPlots do
		if plotOwners[plotId] == nil then
			plotOwners[plotId] = player
			player:SetAttribute("PlotId", plotId)
			-- TODO: siapkan model plot di Workspace.
			return
		end
	end
	warn(`[PlotService] Tidak ada plot kosong untuk {player.Name}`)
end

local function releasePlot(player: Player)
	for plotId = 1, Constants.MaxPlots do
		if plotOwners[plotId] == player then
			plotOwners[plotId] = nil
			-- TODO: bersihkan isi plot.
		end
	end
end

if Players.MaxPlayers > Constants.MaxPlots then
	warn(`[PlotService] MaxPlayers ({Players.MaxPlayers}) melebihi jumlah plot ({Constants.MaxPlots})`)
end

Players.PlayerAdded:Connect(assignPlot)
Players.PlayerRemoving:Connect(releasePlot)
for _, player in Players:GetPlayers() do
	assignPlot(player)
end
