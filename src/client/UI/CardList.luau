--!strict
-- CardList: daftar kartu berisi judul, keterangan, dan satu tombol. Dipakai QuestPanel dan AlchemyPanel.

local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)

export type Card = {
	Text: TextLabel,
	Button: Kit.Button,
}

local CardList = {}

function CardList.Create(parent: Instance): ScrollingFrame
	return Kit.Scroll({ Parent = parent, Size = UDim2.fromScale(1, 1) }, { Kit.List(8), Kit.Padding(2, 2) })
end

-- icons: ikon hadiahnya, bersusun di sisi kiri kartu.
function CardList.Add(
	list: ScrollingFrame,
	name: string,
	layoutOrder: number,
	onClick: () -> (),
	icons: { ImageLabel }?
): Card
	local left = if icons then 56 else 12
	local button = Kit.Button("", Theme.Gold, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(104, 44),
		TextSize = 15,
	}, onClick)
	local text = Kit.Label({
		AutomaticSize = Enum.AutomaticSize.Y, -- kartu ikut meninggi jika keterangannya panjang
		Position = UDim2.fromOffset(left, 29),
		Size = UDim2.new(1, -left - 124, 0, 45),
		TextColor3 = Theme.TextMuted,
		TextSize = 14,
		TextYAlignment = Enum.TextYAlignment.Top,
	}, { Kit.Create("UIPadding", { PaddingBottom = UDim.new(0, 8) }) })
	local card = Kit.Create("Frame", {
		Name = name,
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.Card,
		BorderSizePixel = 0,
		LayoutOrder = layoutOrder,
		Parent = list,
		Size = UDim2.new(1, -10, 0, 74),
	}, {
		Kit.Corner(12),
		Kit.Stroke(Theme.Wood, 1.5),
		Kit.Label({
			FontFace = Theme.Bold,
			Position = UDim2.fromOffset(left, 8),
			Size = UDim2.new(1, -left - 124, 0, 20),
			Text = name,
		}),
		text,
		button.Instance,
	})
	if icons then
		Kit.Create("Frame", {
			Name = "Icons",
			BackgroundTransparency = 1,
			Parent = card,
			Position = UDim2.fromOffset(10, 0),
			Size = UDim2.new(0, 38, 1, 0),
		}, {
			Kit.List(4, {
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
			}),
			table.unpack(icons :: { any }),
		})
	end
	return { Text = text, Button = button }
end

return table.freeze(CardList)
