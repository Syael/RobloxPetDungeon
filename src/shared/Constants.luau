--!strict
-- Constants: data dasar yang dipakai server dan client (tier pet dan batas plot).
-- Isi modul ini terkirim ke client. Jangan simpan rahasia atau logika server di sini.

export type PetTier = {
	Id: string,
	Order: number,
	DisplayName: string,
	Color: Color3,
}

-- Urut dari tier terendah ke tertinggi. Order harus sama dengan posisi di daftar.
local PET_TIERS: { PetTier } = {
	{ Id = "Common", Order = 1, DisplayName = "Common", Color = Color3.fromRGB(190, 190, 190) },
	{ Id = "Uncommon", Order = 2, DisplayName = "Uncommon", Color = Color3.fromRGB(95, 200, 95) },
	{ Id = "Rare", Order = 3, DisplayName = "Rare", Color = Color3.fromRGB(70, 140, 255) },
	{ Id = "Epic", Order = 4, DisplayName = "Epic", Color = Color3.fromRGB(165, 85, 235) },
	{ Id = "Legendary", Order = 5, DisplayName = "Legendary", Color = Color3.fromRGB(255, 175, 40) },
	{ Id = "Mythic", Order = 6, DisplayName = "Mythic", Color = Color3.fromRGB(235, 60, 90) },
	{ Id = "DemiGod", Order = 7, DisplayName = "Demi God", Color = Color3.fromRGB(255, 240, 150) },
}

for _, tier in PET_TIERS do
	table.freeze(tier)
end
table.freeze(PET_TIERS)

local Constants = {
	PetTiers = PET_TIERS,
	MaxPlots = 15,
}

return table.freeze(Constants)
