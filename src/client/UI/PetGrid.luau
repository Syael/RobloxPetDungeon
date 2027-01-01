--!strict
-- PetGrid: daftar kartu pet yang bisa digulir dan dipilih. Dipakai panel Inventory dan Trade.

local Catalog = require(script.Parent.Catalog)
local Kit = require(script.Parent.Kit)
local State = require(script.Parent.State)
local Theme = require(script.Parent.Theme)

export type PetGrid = {
	Scroll: ScrollingFrame,
	Refresh: (profile: State.Profile, accepts: (pet: State.Pet) -> boolean, selected: { [string]: boolean }) -> number,
}

local PetGrid = {}

-- Kartu dipakai ulang antar pembaruan, supaya inventory besar tidak dibangun ulang setiap kali profil berubah.
function PetGrid.Create(
	parent: Instance,
	emptyText: string,
	props: { [string]: any },
	onClick: (petId: string) -> ()
): PetGrid
	local cards: { [string]: Kit.PetCard } = {}
	local scroll = Kit.Scroll(props, { Kit.Grid(Kit.PetCardSize), Kit.Padding(4, 4) })
	scroll.Parent = parent
	local empty = Kit.Label({
		Parent = parent,
		Position = props.Position,
		Size = props.Size,
		Text = emptyText,
		TextColor3 = Theme.TextMuted,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	return {
		Scroll = scroll,
		Refresh = function(profile, accepts, selected)
			for petId, card in cards do
				local pet = profile.Pets[petId]
				if not pet or not accepts(pet) then
					card.Instance:Destroy()
					cards[petId] = nil
				end
			end
			local pets: { State.Pet } = {}
			for _, pet in profile.Pets do
				if accepts(pet) then
					table.insert(pets, pet)
				end
			end
			table.sort(pets, function(a: State.Pet, b: State.Pet): boolean
				-- Pet dari data lama bisa punya tier yang sudah dihapus; tampilkan paling akhir.
				local tierA, tierB = Catalog.Tiers[a.TierId], Catalog.Tiers[b.TierId]
				local orderA, orderB = if tierA then tierA.Order else 0, if tierB then tierB.Order else 0
				if orderA ~= orderB then
					return orderA > orderB
				elseif a.SpeciesId ~= b.SpeciesId then
					return a.SpeciesId < b.SpeciesId
				end
				return a.Id < b.Id
			end)
			for index, pet in pets do
				local card = cards[pet.Id]
				if not card then
					card = Kit.PetCard(Catalog.PetName(pet), pet.TierId, nil, function()
						onClick(pet.Id)
					end, Catalog.SpeciesName(pet.SpeciesId))
					cards[pet.Id] = card
					card.Instance.Parent = scroll
				end
				card.Instance.LayoutOrder = index
				card.SetSelected(selected[pet.Id] == true)
			end
			empty.Visible = #pets == 0
			return #pets
		end,
	}
end

return table.freeze(PetGrid)
