--!strict
-- Hud: saldo di bar atas, tombol menu dua kolom di sisi kiri, cuaca aktif di bawah menu, dan
-- Quick Menu di bawah cuaca untuk pemilik Royal Keeper Pass. Di layar sempit (ponsel tegak) semuanya pindah ke atas.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("Constants"))
local Catalog = require(script.Parent.Catalog)
local CurrencyIcon = require(script.Parent.CurrencyIcon)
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

local WIDE_BALANCE = 84 -- piksel; kotak saldo yang lebih sempit (ponsel tegak) memakai ikon kecil di samping angka
local SHORT_SCREEN_HEIGHT = 480 -- piksel
-- Di bawah lebar ini menu di sisi kiri akan menutupi prompt NPC (lebar sekitar 230 piksel) di tengah layar.
local NARROW_SCREEN_WIDTH = 610 -- piksel
local NARROW_MENU_TOP = 52 -- di bawah tombol Map
local NARROW_SECOND_ROW = NARROW_MENU_TOP + 54

local Hud = {}

-- Mulai 100.000 disingkat ke bawah ("123K", "1.2M"). Di kotak sempit (ponsel tegak) sudah mulai 10.000 ("12.3K").
local function formatBalance(value: number, isWide: boolean): string
	if value >= 1e6 then
		return `{math.floor(value / 1e5) / 10}M`
	elseif value >= 1e5 then
		return `{value // 1000}K`
	elseif value >= 1e4 and not isWide then
		return `{value // 100 / 10}K`
	end
	return Catalog.Number(value)
end

-- Mengembalikan fungsi untuk mengisi saldo.
local function createBalance(parent: Instance, name: CurrencyIcon.Currency, layoutOrder: number): (number) -> ()
	local amount: number? = nil
	local value = Kit.Label({
		FontFace = Theme.Bold,
		Name = "Value",
		Text = "...",
		TextScaled = true, -- di ponsel tegak kotaknya sempit
	}, { Kit.Create("UITextSizeConstraint", { MaxTextSize = 16, MinTextSize = 9 }) })
	local title = Kit.Label({
		Name = "Title",
		Text = name,
		TextColor3 = Theme.TextMuted,
		TextScaled = true,
	}, { Kit.Create("UITextSizeConstraint", { MaxTextSize = 13, MinTextSize = 8 }) })
	local icon = CurrencyIcon.Create(name, { AnchorPoint = Vector2.new(0, 0.5) })
	local box: Frame = Kit.Create("Frame", {
		Name = name,
		BackgroundColor3 = Theme.Panel,
		BorderSizePixel = 0,
		LayoutOrder = layoutOrder,
		Parent = parent,
		Size = UDim2.new(1 / 3, -4, 1, 0),
	}, {
		Kit.Corner(12),
		Kit.Stroke(Theme.WoodDark, 1.5),
		icon,
		title,
		value,
	})
	local function layout()
		local isWide = box.AbsoluteSize.X >= WIDE_BALANCE
		if amount then
			value.Text = formatBalance(amount, isWide)
		end
		local left = if isWide then 40 else 6
		icon.Position = if isWide then UDim2.new(0, 6, 0.5, 0) else UDim2.fromOffset(2, 29)
		icon.Size = if isWide then UDim2.fromOffset(30, 30) else UDim2.fromOffset(14, 14)
		title.Position = UDim2.fromOffset(left, 3)
		title.Size = UDim2.new(1, -left - 4, 0, 16)
		local valueLeft = if isWide then left else 17
		value.Position = UDim2.fromOffset(valueLeft, 20)
		value.Size = UDim2.new(1, -valueLeft - (if isWide then 4 else 1), 0, 18)
	end
	box:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()
	return function(new: number)
		amount = new
		layout()
	end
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

-- Sebaris di bawah cuaca. Di layar pendek (ponsel mendatar) pindah ke atas menu, supaya tidak menutupi thumbstick dan
-- prompt NPC.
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
			then UDim2.new(0, 10, 0.42, -menuHeight / 2 - 40)
			else UDim2.new(0, 10, 0.42, menuHeight / 2 + 46)
		frame.Size = UDim2.fromOffset(180, 34)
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
	local setCoins = createBalance(balances, "Coins", 1)
	local setEssence = createBalance(balances, "Essence", 2)
	local setShards = createBalance(balances, "Shards", 3)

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
			weather.AnchorPoint = Vector2.zero
			weather.Position = UDim2.fromOffset(10, 11) -- di kiri tombol Map
		else
			buttons.AnchorPoint = Vector2.new(0, 0.5)
			buttons.Position = UDim2.new(0, 10, 0.42, 0)
			buttons.Size = UDim2.fromOffset(180, menuHeight)
			grid.CellSize = UDim2.fromOffset(86, 46)
			if parent.AbsoluteSize.Y < SHORT_SCREEN_HEIGHT then
				-- Ponsel mendatar: di kiri tombol Map, karena di bawah menu ada joystick
				weather.AnchorPoint = Vector2.new(1, 0)
				weather.Position = UDim2.new(1, -114, 0, 11)
			else
				weather.AnchorPoint = Vector2.zero
				weather.Position = UDim2.new(0, 10, 0.42, menuHeight / 2 + 8)
			end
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
		setCoins(profile.Coins)
		setEssence(profile.Essence)
		setShards(profile.Shards)
	end)
	return menuButtons
end

return table.freeze(Hud)
