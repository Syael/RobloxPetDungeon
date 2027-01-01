--!strict
-- SeedIcon: gambar bibit. Satu-satunya tempat Asset ID ikon bibit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SeedCatalog = require(ReplicatedStorage:WaitForChild("SeedCatalog"))
local Catalog = require(script.Parent.Catalog)
local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)

-- Kunci = Id bibit di SeedCatalog. Isi dengan angka Asset ID (jenis Image) setelah assets/icons/UI_Seed_<Id>.png
-- diunggah. Selama masih 0, lingkaran berwarna tier yang tampil.
local IMAGE_IDS: { [string]: number } = {
	StarterSprout = 0,
	CommonSeed = 0,
	UncommonSeed = 0,
	RareSeed = 0,
	MythicSeed = 0,
	AncientSeed = 0,
	DemiGodRitualSeed = 0,
}

local function getColor(seedId: string): Color3
	local seed = SeedCatalog.GetSeed(seedId)
	local tier = if seed then Catalog.Tiers[seed.TierTag] else nil
	return if tier then tier.Color else Theme.Track
end

local SeedIcon = {}

function SeedIcon.Create(seedId: string, props: { [string]: any }): ImageLabel
	local icon = Kit.Icon(IMAGE_IDS[seedId] or 0, getColor(seedId), props)
	icon.Name = "SeedIcon"
	icon:SetAttribute("SeedId", seedId)
	return icon
end

-- Ganti gambar ikon yang sudah ada.
function SeedIcon.Set(icon: ImageLabel, seedId: string)
	if icon:GetAttribute("SeedId") ~= seedId then
		icon:SetAttribute("SeedId", seedId)
		Kit.SetIcon(icon, IMAGE_IDS[seedId] or 0, getColor(seedId))
	end
end

return table.freeze(SeedIcon)
