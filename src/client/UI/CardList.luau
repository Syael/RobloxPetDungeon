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

function CardList.Add(list: ScrollingFrame, name: string, layoutOrder: number, onClick: () -> ()): Card
	local button = Kit.Button("", Theme.Gold, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(104, 44),
		TextSize = 15,
	}, onClick)
	local text = Kit.Label({
		AutomaticSize = Enum.AutomaticSize.Y, -- kartu ikut meninggi jika keterangannya panjang
		Position = UDim2.fromOffset(12, 29),
		Size = UDim2.new(1, -136, 0, 45),
		TextColor3 = Theme.TextMuted,
		TextSize = 14,
		TextYAlignment = Enum.TextYAlignment.Top,
	}, { Kit.Create("UIPadding", { PaddingBottom = UDim.new(0, 8) }) })
	Kit.Create("Frame", {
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
			Position = UDim2.fromOffset(12, 8),
			Size = UDim2.new(1, -136, 0, 20),
			Text = name,
		}),
		text,
		button.Instance,
	})
	return { Text = text, Button = button }
end

return table.freeze(CardList)
