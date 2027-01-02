--!strict
-- QuestPanel: papan quest Toma dan pemilih pet untuk quest yang meminta pet. Quest harian ada di LumiPanel.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local QuestCatalog = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("QuestCatalog"))
local Remotes = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RemotesBootstrap"))
local Api = require(script.Parent.Api)
local CardList = require(script.Parent.CardList)
local Catalog = require(script.Parent.Catalog)
local Kit = require(script.Parent.Kit)
local PetGrid = require(script.Parent.PetGrid)
local QuestList = require(script.Parent.QuestList)
local State = require(script.Parent.State)
local Theme = require(script.Parent.Theme)
local Toast = require(script.Parent.Toast)
local Window = require(script.Parent.Window)

local HEADER_HEIGHT = 44
local FOOTER_HEIGHT = 56

local QuestPanel = {}

function QuestPanel.Create(parent: Instance): Window.Window
	local refresh: () -> ()
	local turnIn: QuestCatalog.Quest? = nil -- quest yang petnya sedang dipilih; nil = daftar quest
	local selected: { [string]: boolean } = {}
	local selectedCount = 0

	local window = Window.Create(parent, "Quests", function()
		turnIn = nil
		refresh()
	end)
	local list = CardList.Create(window.Body)
	local picker = Kit.Create("Frame", {
		Name = "Picker",
		BackgroundTransparency = 1,
		Parent = window.Body,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
	})

	local function closePicker()
		turnIn = nil
		refresh()
	end

	Kit.Button("Back", Theme.Card, { Parent = picker, Size = UDim2.fromOffset(78, 36) }, closePicker)
	local title = Kit.Label({
		FontFace = Theme.Bold,
		Parent = picker,
		Position = UDim2.fromOffset(90, 0),
		Size = UDim2.new(1, -90, 0, 36),
	})
	local info = Kit.Label({
		AnchorPoint = Vector2.new(0, 1),
		Parent = picker,
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, -140, 0, FOOTER_HEIGHT - 6),
		TextSize = 14,
	})
	local grid = PetGrid.Create(picker, "No pets to hand in. Pets on your dungeon team can't be chosen.", {
		Position = UDim2.fromOffset(0, HEADER_HEIGHT),
		Size = UDim2.new(1, 0, 1, -HEADER_HEIGHT - FOOTER_HEIGHT),
	}, function(petId)
		if selected[petId] then
			selected[petId] = nil
		elseif turnIn and selectedCount < turnIn.Goal then
			selected[petId] = true
		end
		refresh()
	end)
	local handIn = Kit.Button("Hand in", Theme.Sage, {
		AnchorPoint = Vector2.new(1, 1),
		Parent = picker,
		Position = UDim2.new(1, -4, 1, -4),
		Size = UDim2.fromOffset(126, 46),
	}, function()
		local quest = turnIn
		if not quest or selectedCount ~= quest.Goal then
			return
		end
		local petIds: { string } = {}
		for petId in selected do
			table.insert(petIds, petId)
		end
		if Api.Call(Remotes.Functions.TurnInPets, quest.Id, petIds) then
			Toast.Show(`{quest.DisplayName} complete: {QuestList.RewardText(quest.Coins, nil, quest.Seeds)}`)
			closePicker()
		end
	end)

	local refreshList = QuestList.Add(list, QuestCatalog.Npcs.Toma, "Toma", function(quest)
		turnIn = quest
		selected = {}
		refresh()
	end)

	refresh = function()
		local quest, profile = turnIn, State.Get()
		list.Visible = quest == nil
		picker.Visible = quest ~= nil
		if not quest or not profile then
			refreshList()
			return
		end
		selectedCount = 0
		for petId in selected do
			if profile.Pets[petId] then
				selectedCount += 1
			else
				selected[petId] = nil
			end
		end
		title.Text = `Choose {quest.Goal} {Catalog.TierName(quest.TurnInTier or "")} pets`
		info.Text = `{selectedCount}/{quest.Goal} selected. These pets will be gone for good.`
		handIn.SetEnabled(selectedCount == quest.Goal)
		grid.Refresh(profile, function(pet)
			return pet.TierId == quest.TurnInTier and table.find(profile.PartyIds, pet.Id) == nil
		end, selected)
	end
	State.OnChanged(function()
		refresh()
	end)
	return window
end

return table.freeze(QuestPanel)
