--!strict
-- Theme: warna dan font UI. Krem hangat dan kayu lembut, sage untuk aksi, emas untuk mata uang.

local Theme = {
	Panel = Color3.fromRGB(250, 241, 224),
	PanelLow = Color3.fromRGB(243, 229, 204), -- ujung bawah gradien panel
	Card = Color3.fromRGB(255, 249, 238),
	Track = Color3.fromRGB(226, 208, 178),
	Wood = Color3.fromRGB(184, 148, 110),
	WoodDark = Color3.fromRGB(128, 94, 66),
	Text = Color3.fromRGB(66, 46, 34),
	TextMuted = Color3.fromRGB(112, 88, 70),
	Sage = Color3.fromRGB(163, 196, 146),
	Gold = Color3.fromRGB(236, 196, 112),
	Clay = Color3.fromRGB(230, 160, 137), -- aksi yang menghapus dan pesan gagal
	Disabled = Color3.fromRGB(226, 214, 194),
	Body = Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.SemiBold),
	Bold = Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.ExtraBold),
	Title = Font.fromEnum(Enum.Font.FredokaOne),
}

return table.freeze(Theme)
