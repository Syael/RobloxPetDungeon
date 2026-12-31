--!strict
-- Hud: saldo di atas layar dan tombol menu dua kolom di sisi kiri.

local Catalog = require(script.Parent.Catalog)
local Kit = require(script.Parent.Kit)
local State = require(script.Parent.State)
local Theme = require(script.Parent.Theme)

export type MenuItem = { Text: string, Color: Color3, OnClick: () -> () }

local Hud = {}

local function createBalance(parent: Instance, name: string, dotColor: Color3, layoutOrder: number): TextLabel
	local value = Kit.Label({
		FontFace = Theme.Bold,
		Position = UDim2.fromOffset(26, 20),
		Size = UDim2.new(1, -30, 0, 20),
		Text = "...",
		TextWrapped = false,
	})
	Kit.Create("Frame", {
		Name = name,
		BackgroundColor3 = Theme.Panel,
		BorderSizePixel = 0,
		LayoutOrder = layoutOrder,
		Parent = parent,
		Size = UDim2.new(1 / 3, -6, 1, 0),
	}, {
		Kit.Corner(12),
		Kit.Stroke(Theme.WoodDark, 1.5),
		Kit.Create("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = dotColor,
			BorderSizePixel = 0,
			Position = UDim2.new(0, 9, 0.5, 0),
			Size = UDim2.fromOffset(12, 12),
		}, { Kit.Corner(6), Kit.Stroke(Theme.WoodDark, 1) }),
		Kit.Label({
			Position = UDim2.fromOffset(26, 2),
			Size = UDim2.new(1, -30, 0, 18),
			Text = name,
			TextColor3 = Theme.TextMuted,
			TextSize = 13,
		}),
		value,
	})
	return value
end

-- Mengembalikan tombol menu, dengan urutan yang sama seperti menu.
function Hud.Create(parent: Instance, menu: { MenuItem }): { Kit.Button }
	local balances = Kit.Create("Frame", {
		Name = "Balances",
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Parent = parent,
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.new(0.94, 0, 0, 42),
	}, {
		Kit.Create("UISizeConstraint", { MaxSize = Vector2.new(400, 42) }),
		Kit.List(9, { FillDirection = Enum.FillDirection.Horizontal }),
	})
	local coins = createBalance(balances, "Coins", Theme.Gold, 1)
	local essence = createBalance(balances, "Essence", Theme.Sage, 2)
	local shards = createBalance(balances, "Shards", Color3.fromRGB(150, 180, 210), 3)

	local buttons = Kit.Create("Frame", {
		Name = "Menu",
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundTransparency = 1,
		Parent = parent,
		Position = UDim2.new(0, 10, 0.42, 0),
		Size = UDim2.fromOffset(180, math.ceil(#menu / 2) * 54 - 8),
	}, {
		Kit.Create("UIGridLayout", {
			CellPadding = UDim2.fromOffset(8, 8),
			CellSize = UDim2.fromOffset(86, 46),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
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
