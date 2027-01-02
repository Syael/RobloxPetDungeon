--!strict
-- LumiPanel: hadiah Login 7 Hari dan quest harian. Status login dihitung dengan aturan yang sama seperti server
-- (LoginCatalog).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LoginCatalog = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("LoginCatalog"))
local QuestCatalog = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("QuestCatalog"))
local Remotes = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RemotesBootstrap"))
local Api = require(script.Parent.Api)
local CardList = require(script.Parent.CardList)
local CurrencyIcon = require(script.Parent.CurrencyIcon)
local Kit = require(script.Parent.Kit)
local QuestList = require(script.Parent.QuestList)
local SeedIcon = require(script.Parent.SeedIcon)
local State = require(script.Parent.State)
local Theme = require(script.Parent.Theme)
local Toast = require(script.Parent.Toast)
local Window = require(script.Parent.Window)

type Cell = { Frame: Frame, Title: TextLabel }

local GAP = 6
local CELL_HEIGHT = 74
local MIN_WIDE_CELL = 64 -- jika 7 kotak sebaris lebih sempit dari ini, kotaknya disusun 4 + 3
local GRID_TOP = 32
local BUTTON_HEIGHT = 44
local PADDING = 10

-- Satu kolom berisi ikon dan jumlahnya. columns = jumlah kolom di kotak yang sama.
local function createReward(icon: ImageLabel, text: string, layoutOrder: number, columns: number): Frame
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.fromScale(0.5, 0)
	icon.Size = UDim2.new(1, -2, 0, 30)
	return Kit.Create("Frame", {
		BackgroundTransparency = 1,
		LayoutOrder = layoutOrder,
		Size = UDim2.fromScale(1 / columns, 1),
	}, {
		icon,
		Kit.Label({
			FontFace = Theme.Bold,
			Position = UDim2.fromOffset(0, 31),
			Size = UDim2.new(1, 0, 0, 16),
			Text = text,
			TextSize = 13,
			TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Center,
		}),
	})
end

local function createCell(parent: Instance, day: number, reward: LoginCatalog.Reward): Cell
	local entries: { { Icon: ImageLabel, Text: string } } = {}
	if reward.Coins then
		table.insert(entries, { Icon = CurrencyIcon.Create("Coins", {}), Text = tostring(reward.Coins) })
	end
	if reward.Shards then
		table.insert(entries, { Icon = CurrencyIcon.Create("Shards", {}), Text = tostring(reward.Shards) })
	end
	for seedId, count in reward.Seeds do
		table.insert(entries, { Icon = SeedIcon.Create(seedId, {}), Text = `x{count}` })
	end
	local rewards: { Instance } = { Kit.List(0, { FillDirection = Enum.FillDirection.Horizontal }) }
	for index, entry in entries do
		table.insert(rewards, createReward(entry.Icon, entry.Text, index, #entries))
	end
	local title = Kit.Label({
		FontFace = Theme.Bold,
		Position = UDim2.fromOffset(0, 4),
		Size = UDim2.new(1, 0, 0, 16),
		TextSize = 13,
		TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local frame: Frame = Kit.Create("Frame", {
		Name = `Day{day}`,
		BorderSizePixel = 0,
		LayoutOrder = day,
		Parent = parent,
	}, {
		Kit.Corner(10),
		Kit.Stroke(Theme.Wood, 1.5),
		title,
		Kit.Create("Frame", {
			Name = "Rewards",
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(2, 22),
			Size = UDim2.new(1, -4, 1, -24),
		}, rewards),
	})
	return { Frame = frame, Title = title }
end

-- Mengembalikan fungsi untuk memperbarui kotak dan tombolnya.
local function createLoginSection(list: ScrollingFrame): () -> ()
	local layout: UIGridLayout = Kit.Create("UIGridLayout", {
		CellPadding = UDim2.fromOffset(GAP, GAP),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	local grid: Frame = Kit.Create("Frame", {
		Name = "Days",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(PADDING, GRID_TOP),
		Size = UDim2.new(1, -2 * PADDING, 0, CELL_HEIGHT),
	}, { layout })
	local button = Kit.Button("", Theme.Sage, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, PADDING, 1, -PADDING),
		Size = UDim2.new(1, -2 * PADDING, 0, BUTTON_HEIGHT),
		TextSize = 15,
	}, function()
		local data = Api.Call(Remotes.Functions.ClaimLogin)
		if data then
			local reward = LoginCatalog.Rewards[data.Day]
			Toast.Show(`Day {data.Day} gift claimed: {QuestList.RewardText(reward.Coins, reward.Shards, reward.Seeds)}`)
		end
	end)
	local section: Frame = Kit.Create("Frame", {
		Name = "Login",
		BackgroundColor3 = Theme.Card,
		BorderSizePixel = 0,
		LayoutOrder = 0, -- di atas kartu quest, yang Order-nya mulai dari 1
		Parent = list,
	}, {
		Kit.Corner(12),
		Kit.Stroke(Theme.Wood, 1.5),
		Kit.Label({
			FontFace = Theme.Bold,
			Position = UDim2.fromOffset(PADDING + 2, 8),
			Size = UDim2.new(1, -2 * PADDING, 0, 20),
			Text = "7-Day Login Gifts",
		}),
		grid,
		button.Instance,
	})
	local cells: { Cell } = {}
	for day, reward in LoginCatalog.Rewards do
		cells[day] = createCell(grid, day, reward)
	end

	local function arrange()
		local width = math.floor(grid.AbsoluteSize.X)
		local count = #cells
		local columns = if width >= count * MIN_WIDE_CELL + (count - 1) * GAP then count else 4
		local rows = math.ceil(count / columns)
		local gridHeight = rows * CELL_HEIGHT + (rows - 1) * GAP
		layout.FillDirectionMaxCells = columns
		layout.CellSize = UDim2.fromOffset(math.max(1, (width - (columns - 1) * GAP) // columns), CELL_HEIGHT)
		grid.Size = UDim2.new(1, -2 * PADDING, 0, gridHeight)
		section.Size = UDim2.new(1, -10, 0, GRID_TOP + gridHeight + 8 + BUTTON_HEIGHT + PADDING)
	end
	grid:GetPropertyChangedSignal("AbsoluteSize"):Connect(arrange)
	arrange()

	return function()
		local profile = State.Get()
		if not profile then
			return
		end
		local status = LoginCatalog.GetStatus(profile.Login, QuestList.Today())
		for day, cell in cells do
			local isClaimed = day <= status.ClaimedDays
			local isReady = status.CanClaim and day == status.NextDay
			cell.Title.Text = if isClaimed then "Done" else `Day {day}`
			cell.Frame.BackgroundColor3 = if isClaimed then Theme.Sage elseif isReady then Theme.Gold else Theme.PanelLow
		end
		button.SetText(
			if status.CanClaim then `Claim Day {status.NextDay}` else `Day {status.NextDay} gift unlocks tomorrow`
		)
		button.SetEnabled(status.CanClaim)
	end
end

local LumiPanel = {}

function LumiPanel.Create(parent: Instance): Window.Window
	local window: Window.Window
	local refreshLogin: () -> ()
	local refreshQuests: () -> ()
	local notifiedDay = 0

	local function refresh()
		local profile = State.Get()
		if not profile then
			return
		elseif window.IsOpen() then
			refreshLogin()
			refreshQuests()
		elseif notifiedDay ~= QuestList.Today() then
			notifiedDay = QuestList.Today()
			if LoginCatalog.GetStatus(profile.Login, notifiedDay).CanClaim then
				Toast.Show("Your daily gift is ready! Visit Lumi.", Theme.Gold)
			end
		end
	end

	window = Window.Create(parent, "Lumi", refresh)
	local list = CardList.Create(window.Body)
	refreshLogin = createLoginSection(list)
	refreshQuests = QuestList.Add(list, QuestCatalog.Npcs.Lumi, "Lumi")
	State.OnChanged(refresh)
	-- Berkala, supaya hadiah dan quest harian terbuka lagi saat hari UTC berganti.
	task.spawn(function()
		while true do
			task.wait(1)
			refresh()
		end
	end)
	return window
end

return table.freeze(LumiPanel)
