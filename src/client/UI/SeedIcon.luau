--!strict
-- SeedIcon: gambar bibit. Satu-satunya tempat Asset ID ikon bibit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SeedCatalog = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("SeedCatalog"))
local Catalog = require(script.Parent.Catalog)
local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)

-- Kunci = Id bibit di SeedCatalog. Jika gambarnya diunggah ulang, hitung lagi X, Y, dan Size. Tanpa entri, lingkaran
-- berwarna tier yang tampil.
local IMAGES: { [string]: Kit.IconImage } = {
	StarterSprout = { Id = 104866889764456, X = 196, Y = 210, Size = 630 },
	CommonSeed = { Id = 112437995308796, X = 80, Y = 90, Size = 859 },
	UncommonSeed = { Id = 120501776075861, X = 136, Y = 130, Size = 769 },
	RareSeed = { Id = 118934834414698, X = 144, Y = 167, Size = 735 },
	MythicSeed = { Id = 98326557639596, X = 148, Y = 147, Size = 727 },
	AncientSeed = { Id = 112686282056596, X = 68, Y = 60, Size = 888 },
	DemiGodRitualSeed = { Id = 107996711215286, X = 98, Y = 87, Size = 826 },
}

local function getColor(seedId: string): Color3
	local seed = SeedCatalog.GetSeed(seedId)
	local tier = if seed then Catalog.Tiers[seed.TierTag] else nil
	return if tier then tier.Color else Theme.Track
end

local SeedIcon = {}

function SeedIcon.Create(seedId: string, props: { [string]: any }): ImageLabel
	local icon = Kit.Icon(IMAGES[seedId], getColor(seedId), props)
	icon.Name = "SeedIcon"
	icon:SetAttribute("SeedId", seedId)
	return icon
end

-- Ganti gambar ikon yang sudah ada.
function SeedIcon.Set(icon: ImageLabel, seedId: string)
	if icon:GetAttribute("SeedId") ~= seedId then
		icon:SetAttribute("SeedId", seedId)
		Kit.SetIcon(icon, IMAGES[seedId], getColor(seedId))
	end
end

return table.freeze(SeedIcon)
