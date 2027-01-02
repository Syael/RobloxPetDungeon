--!strict
-- QuestList: kartu quest milik satu NPC. Dipakai QuestPanel (Toma) dan LumiPanel. Status dihitung dari profil dengan
-- aturan yang sama seperti server (QuestCatalog).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local QuestCatalog = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("QuestCatalog"))
local Remotes = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RemotesBootstrap"))
local SeedCatalog = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("SeedCatalog"))
local Api = require(script.Parent.Api)
local CardList = require(script.Parent.CardList)
local CurrencyIcon = require(script.Parent.CurrencyIcon)
local SeedIcon = require(script.Parent.SeedIcon)
local State = require(script.Parent.State)
local Theme = require(script.Parent.Theme)
local Toast = require(script.Parent.Toast)

local QuestList = {}

-- "60 Coins, 1 Meadow Sprout"
function QuestList.RewardText(coins: number?, shards: number?, seeds: { [string]: number }): string
	local parts: { string } = {}
	if coins and coins > 0 then
		table.insert(parts, `{coins} Coins`)
	end
	if shards then
		table.insert(parts, `{shards} Shards`)
	end
	for seedId, count in seeds do
		local seed = SeedCatalog.GetSeed(seedId)
		table.insert(parts, `{count} {if seed then seed.DisplayName else seedId}`)
	end
	return table.concat(parts, ", ")
end

-- Nomor hari UTC dari jam server.
function QuestList.Today(): number
	return math.floor(workspace:GetServerTimeNow() / 86400)
end

local function getStatus(quest: QuestCatalog.Quest, profile: State.Profile): QuestCatalog.QuestStatus
	-- Siklus mingguan yang sudah lewat baru dihapus server saat ada aksi berikutnya.
	local isReset = quest.IsWeekly and workspace:GetServerTimeNow() >= profile.WeeklyResetAt
	return QuestCatalog.GetStatus(quest, if isReset then nil else profile.Quests[quest.Id], QuestList.Today())
end

local function createRewardIcons(quest: QuestCatalog.Quest): { ImageLabel }
	local size = UDim2.fromOffset(38, 38)
	if quest.Coins > 0 and next(quest.Seeds) ~= nil then
		size = UDim2.fromOffset(32, 32) -- Coins dan bibit bersusun di satu kartu
	end
	local icons: { ImageLabel } = {}
	if quest.Coins > 0 then
		table.insert(icons, CurrencyIcon.Create("Coins", { LayoutOrder = 1, Size = size }))
	end
	for seedId in quest.Seeds do
		table.insert(icons, SeedIcon.Create(seedId, { LayoutOrder = 2, Size = size }))
	end
	return icons
end

-- Menambah kartu semua quest milik npcName (nama Model) ke list. displayName dipakai di notifikasi. Mengembalikan fungsi
-- untuk memperbarui kartunya. onTurnIn membuka pemilih pet untuk quest TurnInTier.
function QuestList.Add(
	list: ScrollingFrame,
	npcName: string,
	displayName: string,
	onTurnIn: ((quest: QuestCatalog.Quest) -> ())?
): () -> ()
	local quests: { QuestCatalog.Quest } = {}
	local cards: { [string]: CardList.Card } = {}
	local lastStatus: { [string]: QuestCatalog.QuestStatus } = {}

	for _, quest in QuestCatalog.Quests do
		if quest.NpcName ~= npcName then
			continue
		end
		table.insert(quests, quest)
		cards[quest.Id] = CardList.Add(list, quest.DisplayName, quest.Order, function()
			local profile = State.Get()
			if not profile then
				return
			end
			if quest.TurnInTier then
				if onTurnIn then
					onTurnIn(quest)
				end
			elseif getStatus(quest, profile) == "Complete" then
				local data = Api.Call(Remotes.Functions.ClaimQuest, quest.Id)
				if data then
					-- Coins dari server, karena bisa berkurang oleh batas harian.
					Toast.Show(`{quest.DisplayName} claimed: {QuestList.RewardText(data.Coins, nil, quest.Seeds)}`)
				end
			elseif Api.Call(Remotes.Functions.AcceptQuest, quest.Id) then
				Toast.Show(`Quest accepted: {quest.DisplayName}`)
			end
		end, createRewardIcons(quest))
	end

	State.OnChanged(function(profile)
		for _, quest in quests do
			local status = getStatus(quest, profile)
			if status == "Complete" and lastStatus[quest.Id] == "Active" then
				Toast.Show(`{quest.DisplayName} complete! Return to {displayName} for your reward.`)
			end
			lastStatus[quest.Id] = status
		end
	end)

	return function()
		local profile = State.Get()
		if not profile then
			return
		end
		for _, quest in quests do
			local card, status = cards[quest.Id], getStatus(quest, profile)
			if quest.TurnInTier then
				local owned = 0
				for _, pet in profile.Pets do
					if pet.TierId == quest.TurnInTier then
						owned += 1
					end
				end
				card.Text.Text = `{quest.Description}\n`
					.. `You have: {owned}/{quest.Goal}{if quest.IsWeekly then " · Once a week" else ""}\n`
					.. `Reward: {QuestList.RewardText(quest.Coins, nil, quest.Seeds)}`
				card.Button.SetText(if status == "Available" then "Hand in" else "Done")
				card.Button.SetEnabled(status == "Available" and owned >= quest.Goal)
				continue
			end
			local state = profile.Quests[quest.Id]
			local progress = if status == "Available" or not state then 0 else state.Progress
			card.Text.Text = `{quest.Description}\n`
				.. `Progress: {progress}/{quest.Goal}{if quest.IsDaily then " · Daily" else ""}\n`
				.. `Reward: {QuestList.RewardText(quest.Coins, nil, quest.Seeds)}`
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
end

return table.freeze(QuestList)
