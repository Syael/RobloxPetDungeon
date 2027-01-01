--!strict
-- Hud: saldo di bar atas, tombol menu dua kolom di sisi kiri, cuaca aktif di bawah menu, dan
-- Quick Menu di bawah cuaca untuk pemilik Royal Keeper Pass. Di layar sempit (ponsel tegak) semuanya pindah ke atas.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage:WaitForChild("Constants"))
local Catalog = require(script.Parent.Catalog)
local Kit = require(script.Parent.Kit)
local State = require(script.Parent.State)
local Theme = require(script.Parent.Theme)

export type MenuItem = { Text: string, Color: Color3, OnClick: () -> () }

local WEATHER_NAMES: { [string]: string } = {
	Clear = "Clear",
	Rain = "Rain",
	Sunburst = "Sunburst",
	SporeNight = "Spore Night",
}

local SHORT_SCREEN_HEIGHT = 480 -- piksel
-- Di bawah lebar ini menu di sisi kiri akan menutupi prompt NPC (lebar sekitar 230 piksel) di tengah layar.
local NARROW_SCREEN_WIDTH = 610 -- piksel
local NARROW_MENU_TOP = 52 -- di bawah tombol Map
local NARROW_SECOND_ROW = NARROW_MENU_TOP + 54

local Hud = {}

-- Mulai 100.000 disingkat ke bawah ("123K", "1.2M"), karena kotak saldo sempit di ponsel tegak.
local function formatBalance(value: number): string
	if value >= 1e6 then
		return `{math.floor(value / 1e5) / 10}M`
	elseif value >= 1e5 then
		return `{value // 1000}K`
	end
	return Catalog.Number(value)
end

local function createBalance(parent: Instance, name: string, color: Color3, layoutOrder: number): TextLabel
	local value = Kit.Label({
		FontFace = Theme.Bold,
		Position = UDim2.fromOffset(22, 20),
		Size = UDim2.new(1, -26, 0, 18),
		Text = "...",
		TextScaled = true, -- di ponsel tegak kotaknya sempit
	}, { Kit.Create("UITextSizeConstraint", { MaxTextSize = 16, MinTextSize = 9 }) })
	Kit.Create("Frame", {
		Name = name,
		BackgroundColor3 = Theme.Panel,
		BorderSizePixel = 0,
		LayoutOrder = layoutOrder,
		Parent = parent,
		Size = UDim2.new(1 / 3, -4, 1, 0),
	}, {
		Kit.Corner(12),
		Kit.Stroke(Theme.WoodDark, 1.5),
		Kit.Create("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(6, 29),
			Size = UDim2.fromOffset(12, 12),
		}, { Kit.Corner(6), Kit.Stroke(Theme.WoodDark, 1) }),
		Kit.Label({
			Position = UDim2.fromOffset(6, 3),
			Size = UDim2.new(1, -10, 0, 16),
			Text = name,
			TextColor3 = Theme.TextMuted,
			TextScaled = true,
		}, { Kit.Create("UITextSizeConstraint", { MaxTextSize = 13, MinTextSize = 8 }) }),
		value,
	})
	return value
end

-- Cuaca dan waktu berakhirnya dibaca dari atribut yang diisi WeatherService di server.
local function createWeather(parent: Instance): TextLabel
	local label: TextLabel = Kit.Label({
		Name = "Weather",
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = 0,
		FontFace = Theme.Bold,
		Parent = parent,
		Size = UDim2.fromOffset(180, 30),
		TextSize = 14,
		TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
	}, { Kit.Corner(12), Kit.Stroke(Theme.WoodDark, 1.5) })

	local function refresh()
		local weather = ReplicatedStorage:GetAttribute("ActiveWeather")
		local endsAt = ReplicatedStorage:GetAttribute("WeatherEndsAt")
		if type(weather) ~= "string" or type(endsAt) ~= "number" then
			label.Visible = false
			return
		end
		label.Text = `{WEATHER_NAMES[weather] or weather} · {Catalog.Duration(endsAt - workspace:GetServerTimeNow())}`
		label.Visible = true
	end

	ReplicatedStorage:GetAttributeChangedSignal("ActiveWeather"):Connect(refresh)
	ReplicatedStorage:GetAttributeChangedSignal("WeatherEndsAt"):Connect(refresh)
	refresh()
	task.spawn(function()
		while true do
			task.wait(1)
			refresh()
		end
	end)
	return label
end

-- Sebaris di bawah cuaca. Di layar pendek (ponsel mendatar) menjadi kolom di samping menu, supaya tidak menutupi thumbstick.
-- Di layar sempit menjadi baris kedua di kanan, karena sisi kirinya dipakai tombol Dungeon selama run.
local function createQuickMenu(parent: ScreenGui, menuHeight: number, items: { MenuItem })
	local frame: Frame = Kit.Create("Frame", {
		Name = "QuickMenu",
		BackgroundTransparency = 1,
		Parent = parent,
		Visible = false,
	}, {
		Kit.Create("UIGridLayout", {
			CellPadding = UDim2.fromOffset(6, 6),
			CellSize = UDim2.fromOffset(56, 34),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local function layout()
		if parent.AbsoluteSize.X < NARROW_SCREEN_WIDTH then
			frame.Position = UDim2.new(1, -190, 0, NARROW_SECOND_ROW)
			frame.Size = UDim2.fromOffset(180, 34)
			return
		end
		local isShort = parent.AbsoluteSize.Y < SHORT_SCREEN_HEIGHT
		frame.Position = if isShort
			then UDim2.new(0, 198, 0.42, -menuHeight / 2)
			else UDim2.new(0, 10, 0.42, menuHeight / 2 + 46)
		frame.Size = if isShort then UDim2.fromOffset(56, #items * 40) else UDim2.fromOffset(180, 34)
	end
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()
	for index, item in items do
		Kit.Button(item.Text, item.Color, {
			LayoutOrder = index,
			Parent = frame,
			TextSize = 14,
		}, item.OnClick)
	end
	local player = Players.LocalPlayer
	local attribute = Constants.PassAttributes.RoyalKeeperPass
	local function refresh()
		frame.Visible = player:GetAttribute(attribute) == true
	end
	player:GetAttributeChangedSignal(attribute):Connect(refresh)
	refresh()
end

-- topbar: ScreenGui di area kosong bar atas. Mengembalikan tombol menu, dengan urutan yang sama seperti menu.
function Hud.Create(parent: ScreenGui, topbar: Instance, menu: { MenuItem }, quickMenu: { MenuItem }): { Kit.Button }
	local balances = Kit.Create("Frame", {
		Name = "Balances",
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		Parent = topbar,
		Position = UDim2.new(0.5, 0, 1, -4),
		Size = UDim2.new(1, -12, 0, 42),
	}, {
		Kit.Create("UISizeConstraint", { MaxSize = Vector2.new(400, 42) }),
		Kit.List(6, { FillDirection = Enum.FillDirection.Horizontal }),
	})
	local coins = createBalance(balances, "Coins", Theme.Gold, 1)
	local essence = createBalance(balances, "Essence", Color3.fromRGB(96, 178, 96), 2)
	local shards = createBalance(balances, "Shards", Color3.fromRGB(88, 148, 232), 3)

	local menuHeight = math.ceil(#menu / 2) * 54 - 8
	local grid: UIGridLayout = Kit.Create("UIGridLayout", {
		CellPadding = UDim2.fromOffset(8, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	local buttons: Frame = Kit.Create("Frame", {
		Name = "Menu",
		BackgroundTransparency = 1,
		Parent = parent,
	}, { grid })
	local weather = createWeather(parent)
	local function layout()
		if parent.AbsoluteSize.X < NARROW_SCREEN_WIDTH then
			-- Empat tombol sebaris; tombol kelima (Dungeon, hanya selama run) turun ke baris kedua
			buttons.AnchorPoint = Vector2.zero
			buttons.Position = UDim2.fromOffset(10, NARROW_MENU_TOP)
			buttons.Size = UDim2.new(1, -20, 0, 100)
			grid.CellSize = UDim2.new(0.25, -6, 0, 46)
			weather.Position = UDim2.fromOffset(10, 11) -- di kiri tombol Map
		else
			buttons.AnchorPoint = Vector2.new(0, 0.5)
			buttons.Position = UDim2.new(0, 10, 0.42, 0)
			buttons.Size = UDim2.fromOffset(180, menuHeight)
			grid.CellSize = UDim2.fromOffset(86, 46)
			weather.Position = UDim2.new(0, 10, 0.42, menuHeight / 2 + 8)
		end
	end
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()
	createQuickMenu(parent, menuHeight, quickMenu)

	local menuButtons: { Kit.Button } = {}
	for index, item in menu do
		menuButtons[index] =
			Kit.Button(item.Text, item.Color, { LayoutOrder = index, Parent = buttons }, item.OnClick)
	end

	State.OnChanged(function(profile)
		coins.Text = formatBalance(profile.Coins)
		essence.Text = formatBalance(profile.Essence)
		shards.Text = formatBalance(profile.Shards)
	end)
	return menuButtons
end

return table.freeze(Hud)
