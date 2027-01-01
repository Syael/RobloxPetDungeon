--!strict
-- CurrencyIcon: gambar Coins, Essence, dan Shards. Satu-satunya tempat Asset ID ikon mata uang.

local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)

export type Currency = "Coins" | "Essence" | "Shards"

-- Isi dengan angka Asset ID (jenis Image) setelah assets/icons/UI_Currency_*.png diunggah.
-- Selama masih 0, lingkaran berwarna yang tampil.
local IMAGE_IDS: { [Currency]: number } = {
	Coins = 0,
	Essence = 0,
	Shards = 0,
}

local DOT_COLORS: { [Currency]: Color3 } = {
	Coins = Theme.Gold,
	Essence = Color3.fromRGB(64, 196, 190),
	Shards = Color3.fromRGB(140, 92, 214),
}

local CurrencyIcon = {}

function CurrencyIcon.Create(currency: Currency, props: { [string]: any }): ImageLabel
	local icon = Kit.Icon(IMAGE_IDS[currency], DOT_COLORS[currency], props)
	icon.Name = `{currency}Icon`
	return icon
end

-- Ikon dengan teks jumlah di kanannya, misalnya "60 Coins". Lebarnya mengikuti teks.
function CurrencyIcon.Amount(currency: Currency, layoutOrder: number): (Frame, TextLabel)
	local text = Kit.Label({
		AutomaticSize = Enum.AutomaticSize.X,
		FontFace = Theme.Bold,
		LayoutOrder = 2,
		Size = UDim2.fromOffset(0, 20),
		TextSize = 14,
		TextWrapped = false,
	})
	local frame: Frame = Kit.Create("Frame", {
		Name = currency,
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		LayoutOrder = layoutOrder,
		Size = UDim2.fromOffset(0, 20),
	}, {
		Kit.List(4, { FillDirection = Enum.FillDirection.Horizontal }),
		CurrencyIcon.Create(currency, { LayoutOrder = 1, Size = UDim2.fromOffset(20, 20) }),
		text,
	})
	return frame, text
end

return table.freeze(CurrencyIcon)
