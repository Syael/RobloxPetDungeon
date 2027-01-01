--!strict
-- QuestPanel: papan quest Toma. Status dihitung dari profil dengan aturan yang sama seperti server (QuestCatalog).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local QuestCatalog = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("QuestCatalog"))
local Remotes = require(ReplicatedStorage:WaitForChild("RemotesBootstrap"))
local SeedCatalog = require(ReplicatedStorage:WaitForChild("SeedCatalog"))
local Api = require(script.Parent.Api)
local CardList = require(script.Parent.CardList)
local CurrencyIcon = require(script.Parent.CurrencyIcon)
local SeedIcon = require(script.Parent.SeedIcon)
local State = require(script.Parent.State)
local Theme = require(script.Parent.Theme)
local Toast = require(script.Parent.Toast)
local Window = require(script.Parent.Window)

-- "60 Coins, 1 Meadow Sprout"
local function getRewardText(coins: number, seeds: { [string]: number }): string
	local parts = { `{coins} Coins` }
	for seedId, count in seeds do
		local seed = SeedCatalog.GetSeed(seedId)
		table.insert(parts, `{count} {if seed then seed.DisplayName else seedId}`)
	end
	return table.concat(parts, ", ")
end

local function getStatus(quest: QuestCatalog.Quest, profile: State.Profile): QuestCatalog.QuestStatus
	local today = math.floor(workspace:GetServerTimeNow() / 86400)
	return QuestCatalog.GetStatus(quest, profile.Quests[quest.Id], today)
end

local function createRewardIcons(quest: QuestCatalog.Quest): { ImageLabel }
	local size = UDim2.fromOffset(38, 38)
	if next(quest.Seeds) ~= nil then
		size = UDim2.fromOffset(32, 32) -- Coins dan bibit bersusun di satu kartu
	end
	local icons = { CurrencyIcon.Create("Coins", { LayoutOrder = 1, Size = size }) }
	for seedId in quest.Seeds do
		table.insert(icons, SeedIcon.Create(seedId, { LayoutOrder = 2, Size = size }))
	end
	return icons
end

local QuestPanel = {}

function QuestPanel.Create(parent: Instance): Window.Window
	local window: Window.Window
	local cards: { [string]: CardList.Card } = {}
	local isTicking = false -- pengulangan refresh sedang berjalan
	local lastStatus: { [string]: QuestCatalog.QuestStatus } = {}

	local function refresh()
		local profile = State.Get()
		if not profile or not window.IsOpen() then
			return
		end
		for _, quest in QuestCatalog.Quests do
			local card, status = cards[quest.Id], getStatus(quest, profile)
			local state = profile.Quests[quest.Id]
			local progress = if status == "Available" or not state then 0 else state.Progress
			card.Text.Text = `{quest.Description}\n`
				.. `Progress: {progress}/{quest.Goal}{if quest.IsDaily then " · Daily" else ""}\n`
				.. `Reward: {getRewardText(quest.Coins, quest.Seeds)}`
			card.Button.SetText(
				if status == "Available"
					then "Accept"
					elseif status == "Complete" then "Claim"
					elseif status == "Active" then `{progress}/{quest.Goal}`
					elseif quest.IsDaily then "Tomorrow"
					else "Done"
			)
			card.Button.SetColor(if status == "Complete" then Theme.Sage else Theme.Gold)
			card.Button.SetEnabled(status == "Available" or status == "Complete")
		end
	end

	-- Berkala, supaya quest harian terbuka lagi saat hari UTC berganti.
	window = Window.Create(parent, "Quests", function()
		refresh()
		if isTicking then
			return -- dibuka lagi saat pengulangan sebelumnya masih berjalan
		end
		isTicking = true
		task.spawn(function()
			while window.IsOpen() do
				task.wait(1)
				refresh()
			end
			isTicking = false
		end)
	end)
	local list = CardList.Create(window.Body)
	for _, quest in QuestCatalog.Quests do
		cards[quest.Id] = CardList.Add(list, quest.DisplayName, quest.Order, function()
			local profile = State.Get()
			if not profile then
				return
			end
			if getStatus(quest, profile) == "Complete" then
				local data = Api.Call(Remotes.Functions.ClaimQuest, quest.Id)
				if data then
					-- Coins dari server, karena bisa berkurang oleh batas harian.
					Toast.Show(`{quest.DisplayName} claimed: {getRewardText(data.Coins, quest.Seeds)}`)
				end
			elseif Api.Call(Remotes.Functions.AcceptQuest, quest.Id) then
				Toast.Show(`Quest accepted: {quest.DisplayName}`)
			end
		end, createRewardIcons(quest))
	end

	State.OnChanged(function(profile)
		for _, quest in QuestCatalog.Quests do
			local status = getStatus(quest, profile)
			if status == "Complete" and lastStatus[quest.Id] == "Active" then
				Toast.Show(`{quest.DisplayName} complete! Return to Toma for your reward.`)
			end
			lastStatus[quest.Id] = status
		end
		refresh()
	end)
	return window
end

return table.freeze(QuestPanel)
