--!strict
-- Hud: saldo di bar atas, tombol menu dua kolom di sisi kiri, dan cuaca aktif di bawah menu.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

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

local Hud = {}

local function createBalance(parent: Instance, name: string, dotColor: Color3, layoutOrder: number): TextLabel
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
			BackgroundColor3 = dotColor,
			BorderSizePixel = 0,
			Position = UDim2.new(0, 6, 0.5, 0),
			Size = UDim2.fromOffset(12, 12),
		}, { Kit.Corner(6), Kit.Stroke(Theme.WoodDark, 1) }),
		Kit.Label({
			Position = UDim2.fromOffset(22, 2),
			Size = UDim2.new(1, -24, 0, 18),
			Text = name,
			TextColor3 = Theme.TextMuted,
			TextSize = 13,
		}),
		value,
	})
	return value
end

-- Cuaca dan waktu berakhirnya dibaca dari atribut yang diisi WeatherService di server.
local function createWeather(parent: Instance, position: UDim2)
	local label = Kit.Label({
		Name = "Weather",
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = 0,
		FontFace = Theme.Bold,
		Parent = parent,
		Position = position,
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
end

-- topbar: ScreenGui di area kosong bar atas. Mengembalikan tombol menu, dengan urutan yang sama seperti menu.
function Hud.Create(parent: Instance, topbar: Instance, menu: { MenuItem }): { Kit.Button }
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
	local essence = createBalance(balances, "Essence", Theme.Sage, 2)
	local shards = createBalance(balances, "Shards", Color3.fromRGB(150, 180, 210), 3)

	local menuHeight = math.ceil(#menu / 2) * 54 - 8
	local buttons = Kit.Create("Frame", {
		Name = "Menu",
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundTransparency = 1,
		Parent = parent,
		Position = UDim2.new(0, 10, 0.42, 0),
		Size = UDim2.fromOffset(180, menuHeight),
	}, {
		Kit.Create("UIGridLayout", {
			CellPadding = UDim2.fromOffset(8, 8),
			CellSize = UDim2.fromOffset(86, 46),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	createWeather(parent, UDim2.new(0, 10, 0.42, menuHeight / 2 + 8))

	local menuButtons: { Kit.Button } = {}
	for index, item in menu do
		menuButtons[index] =
			Kit.Button(item.Text, item.Color, { LayoutOrder = index, Parent = buttons }, item.OnClick)
	end

	State.OnChanged(function(profile)
		coins.Text = Catalog.Number(profile.Coins)
		essence.Text = Catalog.Number(profile.Essence)
		shards.Text = Catalog.Number(profile.Shards)
	end)
	return menuButtons
end

return table.freeze(Hud)
