--!strict
-- QuestPanel: papan quest Toma. Quest harian ada di LumiPanel.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local QuestCatalog = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("QuestCatalog"))
local CardList = require(script.Parent.CardList)
local QuestList = require(script.Parent.QuestList)
local State = require(script.Parent.State)
local Window = require(script.Parent.Window)

local QuestPanel = {}

function QuestPanel.Create(parent: Instance): Window.Window
	local refresh: () -> ()
	local window = Window.Create(parent, "Quests", function()
		refresh()
	end)
	refresh = QuestList.Add(CardList.Create(window.Body), QuestCatalog.Npcs.Toma, "Toma")
	State.OnChanged(function()
		refresh()
	end)
	return window
end

return table.freeze(QuestPanel)
