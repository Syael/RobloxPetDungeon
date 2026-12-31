--!strict
-- DungeonPanel: status run, Essence mingguan, milestone, serta masuk dan keluar dungeon.
-- Tombol Clear Floor hanya untuk pengujian di Studio, karena sistem pertarungan belum ada.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Constants = require(ReplicatedStorage:WaitForChild("Constants"))
local Remotes = require(ReplicatedStorage:WaitForChild("RemotesBootstrap"))
local Api = require(script.Parent.Api)
local Catalog = require(script.Parent.Catalog)
local Dialog = require(script.Parent.Dialog)
local Kit = require(script.Parent.Kit)
local State = require(script.Parent.State)
local Theme = require(script.Parent.Theme)
local Toast = require(script.Parent.Toast)
local Window = require(script.Parent.Window)

local FETCH_INTERVAL = 1 -- jeda minimal GetDungeonState saat panel dibuka-tutup dengan cepat

local milestoneFloors: { number } = {}
for floor in Constants.MilestoneEssenceBonus do
	table.insert(milestoneFloors, floor)
end
table.sort(milestoneFloors)

local DungeonPanel = {}

function DungeonPanel.Create(parent: Instance): Window.Window
	local window: Window.Window
	local refresh: () -> ()
	local modifier: string? = nil -- hanya diketahui dari balasan server
	local lastFetch = -math.huge

	window = Window.Create(parent, "Dungeon", function()
		refresh()
		-- Sekaligus meminta server memulai minggu baru jika jadwalnya sudah lewat.
		if os.clock() - lastFetch >= FETCH_INTERVAL then
			lastFetch = os.clock()
			local data = Api.Call(Remotes.Functions.GetDungeonState)
			if data then
				modifier = data.ActiveModifier
				refresh()
			end
		end
	end)

	local title = Kit.Label({
		FontFace = Theme.Title,
		Position = UDim2.fromOffset(14, 10),
		Size = UDim2.new(1, -28, 0, 26),
		TextSize = 20,
	})
	local status = Kit.Label({
		Position = UDim2.fromOffset(14, 38),
		Size = UDim2.new(1, -28, 0, 40),
		TextColor3 = Theme.TextMuted,
		TextSize = 15,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	local essenceText = Kit.Label({ Size = UDim2.new(1, 0, 0, 20), TextSize = 15 })
	local essenceBar = Kit.Bar(Theme.Sage, { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 12) })

	local milestones: { [number]: { Row: Frame, Text: TextLabel } } = {}
	local milestoneChildren: { Instance } = {
		Kit.List(6),
		Kit.Label({ FontFace = Theme.Bold, Size = UDim2.new(1, 0, 0, 22), Text = "Weekly milestones" }),
	}
	for index, floor in milestoneFloors do
		local text = Kit.Label({
			FontFace = Theme.Bold,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -12, 0, 0),
			Size = UDim2.new(0.5, 0, 1, 0),
			TextSize = 15,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		local row: Frame = Kit.Create("Frame", {
			BackgroundColor3 = Theme.Card,
			BorderSizePixel = 0,
			LayoutOrder = index,
			Size = UDim2.new(1, 0, 0, 30),
		}, {
			Kit.Corner(8),
			Kit.Label({
				Position = UDim2.fromOffset(12, 0),
				Size = UDim2.new(0.5, -12, 1, 0),
				Text = `Floor {floor}`,
				TextSize = 15,
			}),
			text,
		})
		milestones[floor] = { Row = row, Text = text }
		table.insert(milestoneChildren, row)
	end

	Kit.Scroll({ Parent = window.Body, Size = UDim2.new(1, 0, 1, -58) }, {
		Kit.List(12),
		Kit.Padding(2, 2),
		Kit.Create("Frame", {
			Name = "Status",
			BackgroundColor3 = Theme.Card,
			BorderSizePixel = 0,
			LayoutOrder = 1,
			Size = UDim2.new(1, -10, 0, 84),
		}, { Kit.Corner(12), Kit.Stroke(Theme.Wood, 1.5), title, status }),
		Kit.Create("Frame", {
			Name = "Essence",
			BackgroundTransparency = 1,
			LayoutOrder = 2,
			Size = UDim2.new(1, -10, 0, 38),
		}, { essenceText, essenceBar.Instance }),
		Kit.Create("Frame", {
			Name = "Milestones",
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = 3,
			Size = UDim2.new(1, -10, 0, 0),
		}, milestoneChildren),
	})

	local footer = Kit.Create("Frame", {
		Name = "Footer",
		AnchorPoint = Vector2.new(0, 1),
		BackgroundTransparency = 1,
		Parent = window.Body,
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 48),
	}, { Kit.List(10, { FillDirection = Enum.FillDirection.Horizontal }) })

	local clear: Kit.Button? = nil
	if RunService:IsStudio() then
		clear = Kit.Button("Clear Floor (Studio)", Theme.Gold, {
			LayoutOrder = 2,
			Parent = footer,
			Size = UDim2.new(0.5, -5, 1, 0),
		}, function()
			local data = Api.Call(Remotes.Functions.ClearFloor)
			if not data then
				return
			end
			modifier = data.ActiveModifier
			Toast.Show(
				`Floor {data.Floor} cleared: +{data.Shards} Shards, +{data.Essence} Essence`
					.. (if data.Completed then ". Dungeon complete!" else "")
			)
			refresh()
		end)
	end
	local main = Kit.Button("Enter Dungeon", Theme.Sage, {
		LayoutOrder = 1,
		Parent = footer,
		Size = UDim2.fromScale(1, 1),
		TextSize = 18,
	}, function()
		local profile = State.Get()
		if not profile then
			return
		end
		if not profile.InDungeon then
			local data = Api.Call(Remotes.Functions.EnterDungeon)
			if data then
				modifier = data.ActiveModifier
				refresh()
			end
			return
		end
		local confirmed = Dialog.Ask({
			Title = "Leave the dungeon?",
			Text = "Your run ends here and the next one starts at Floor 1. Rewards you already earned are kept.",
			ConfirmText = "Leave",
			ConfirmColor = Theme.Clay,
			CancelText = "Stay",
		})
		if confirmed and Api.Call(Remotes.Functions.LeaveDungeon) then
			modifier = nil
			refresh()
		end
	end)

	refresh = function()
		local profile = State.Get()
		if not profile or not window.IsOpen() then
			return
		end
		if profile.InDungeon then
			local floor = profile.CurrentFloor
			title.Text = `Floor {floor} of {Constants.MaxFloors}`
			status.Text = `Modifier: {modifier or "..."}\nReward: {Constants.ShardsPerFloor[floor] or 0} Shards, up to {Constants.EssencePerFloor[floor] or 0} Essence`
		else
			title.Text = "Ready to explore?"
			status.Text = "Runs start at Floor 1. Gacha, Garden, Fuse and Trade are locked while you're inside."
		end
		local resetIn = profile.WeeklyResetAt - workspace:GetServerTimeNow()
		essenceText.Text =
			`Weekly Essence {profile.WeeklyEssenceEarned}/{Constants.WeeklyEssenceCap} · resets in {Catalog.LongDuration(resetIn)}`
		essenceBar.Set(profile.WeeklyEssenceEarned / Constants.WeeklyEssenceCap)
		for floor, milestone in milestones do
			local isClaimed = table.find(profile.ClaimedMilestoneFloors, floor) ~= nil
			milestone.Row.BackgroundColor3 = if isClaimed then Theme.Sage else Theme.Card
			milestone.Text.Text = if isClaimed then "Claimed" else `+{Constants.MilestoneEssenceBonus[floor]} Essence`
		end

		main.SetText(if profile.InDungeon then "Leave Dungeon" else "Enter Dungeon")
		main.SetColor(if profile.InDungeon then Theme.Clay else Theme.Sage)
		local showClear = clear ~= nil and profile.InDungeon
		main.Instance.Size = if showClear then UDim2.new(0.5, -5, 1, 0) else UDim2.fromScale(1, 1)
		if clear then
			clear.Instance.Visible = showClear
		end
	end

	State.OnChanged(function()
		refresh()
	end)
	return window
end

return table.freeze(DungeonPanel)
