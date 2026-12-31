--!strict
-- InventoryPanel: daftar pet dan konversi, Fuse, serta Codex dalam tiga tab.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage:WaitForChild("Constants"))
local Remotes = require(ReplicatedStorage:WaitForChild("RemotesBootstrap"))
local Api = require(script.Parent.Api)
local Catalog = require(script.Parent.Catalog)
local Dialog = require(script.Parent.Dialog)
local Kit = require(script.Parent.Kit)
local State = require(script.Parent.State)
local Theme = require(script.Parent.Theme)
local Toast = require(script.Parent.Toast)
local Window = require(script.Parent.Window)

-- Hanya untuk teks. Harus sama dengan CONVERT_ESSENCE di FuseService, yang menentukan refund sebenarnya.
local CONVERT_ESSENCE: { [string]: number } = { Common = 0, Uncommon = 0, Rare = 0, Epic = 0, Mythic = 1 }

local TAB_HEIGHT = 38
local FOOTER_HEIGHT = 56

type Tab = {
	Page: Frame,
	Button: Kit.Button,
	Refresh: (profile: State.Profile) -> (),
}

type PetGrid = {
	Scroll: ScrollingFrame,
	Refresh: (profile: State.Profile, accepts: (pet: State.Pet) -> boolean, selected: { [string]: boolean }) -> number,
}

-- Kartu dipakai ulang antar pembaruan, supaya inventory besar tidak dibangun ulang setiap kali profil berubah.
local function createPetGrid(parent: Instance, emptyText: string, props: { [string]: any }, onClick: (petId: string) -> ()): PetGrid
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
				local orderA, orderB = Catalog.Tiers[a.TierId].Order, Catalog.Tiers[b.TierId].Order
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
					card = Kit.PetCard(Catalog.SpeciesName(pet.SpeciesId), pet.TierId, nil, function()
						onClick(pet.Id)
					end)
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

local function createPage(parent: Instance, name: string): Frame
	return Kit.Create("Frame", {
		Name = name,
		BackgroundTransparency = 1,
		Parent = parent,
		Position = UDim2.fromOffset(0, TAB_HEIGHT + 8),
		Size = UDim2.new(1, 0, 1, -TAB_HEIGHT - 8),
		Visible = false,
	})
end

local function createFooterText(parent: Instance): TextLabel
	return Kit.Label({
		AnchorPoint = Vector2.new(0, 1),
		Parent = parent,
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, -140, 0, FOOTER_HEIGHT - 6),
		TextSize = 14,
	})
end

local function footerButtonProps(parent: Instance): { [string]: any }
	return {
		AnchorPoint = Vector2.new(1, 1),
		Parent = parent,
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.fromOffset(130, FOOTER_HEIGHT - 10),
	}
end

local function createPetsPage(page: Frame, requestRefresh: () -> ()): (profile: State.Profile) -> ()
	local selectedId: string? = nil
	local info = createFooterText(page)
	local grid = createPetGrid(page, "No pets yet. Try the Gacha or harvest your Garden!", {
		Size = UDim2.new(1, 0, 1, -FOOTER_HEIGHT),
	}, function(petId)
		selectedId = if selectedId == petId then nil else petId
		requestRefresh()
	end)

	local convert = Kit.Button("Convert", Theme.Clay, footerButtonProps(page), function()
		local profile = State.Get()
		local pet = if profile and selectedId then profile.Pets[selectedId] else nil
		if not pet then
			return
		end
		local essence = CONVERT_ESSENCE[pet.TierId] or 0
		local name = Catalog.SpeciesName(pet.SpeciesId)
		local confirmed = Dialog.Ask({
			Title = `Convert {name}?`,
			Text = if essence > 0
				then `This pet will be gone forever. You get {essence} Essence.`
				else `This pet will be gone forever. {Catalog.TierName(pet.TierId)} pets give no Essence.`,
			ConfirmText = "Convert",
			ConfirmColor = Theme.Clay,
			CancelText = "Keep",
			SpeciesId = pet.SpeciesId,
		})
		if not confirmed then
			return
		end
		local data = Api.Call(Remotes.Functions.ConvertPet, pet.Id)
		if data then
			Toast.Show(if data.Essence > 0 then `{name} converted: +{data.Essence} Essence` else `{name} converted`)
		end
	end)

	return function(profile)
		local pet = if selectedId then profile.Pets[selectedId] else nil
		if not pet then
			selectedId = nil
		end
		local count = grid.Refresh(profile, function()
			return true
		end, if selectedId then { [selectedId] = true } else {})
		if not pet then
			info.Text = `{Catalog.Number(count)} pets. Tap one to select it.`
		elseif CONVERT_ESSENCE[pet.TierId] == nil then
			info.Text = `{Catalog.TierName(pet.TierId)} pets can't be converted.`
		else
			info.Text = `{Catalog.SpeciesName(pet.SpeciesId)} selected. Converts into {CONVERT_ESSENCE[pet.TierId]} Essence.`
		end
		convert.SetEnabled(pet ~= nil and CONVERT_ESSENCE[pet.TierId] ~= nil)
	end
end

local function createFusePage(page: Frame, requestRefresh: () -> ()): (profile: State.Profile) -> ()
	local materialTier = "Mythic"
	local selected: { [string]: boolean } = {}
	local selectedCount = 0
	local recipeButtons: { [string]: Kit.Button } = {}

	local recipeRow = Kit.Create("Frame", {
		BackgroundTransparency = 1,
		Parent = page,
		Size = UDim2.new(1, 0, 0, 36),
	}, { Kit.List(8, { FillDirection = Enum.FillDirection.Horizontal }) })
	for _, tier in Constants.PetTiers do
		local recipe = Constants.FuseRecipes[tier.Id]
		if recipe then
			recipeButtons[tier.Id] = Kit.Button(
				`{recipe.Count} {tier.DisplayName} > {Catalog.TierName(recipe.ResultTierId)}`,
				Theme.Card,
				{ LayoutOrder = tier.Order, Parent = recipeRow, Size = UDim2.new(0.5, -4, 1, 0), TextSize = 15 },
				function()
					materialTier = tier.Id
					selected = {}
					requestRefresh()
				end
			)
		end
	end

	local rule = Kit.Label({
		Parent = page,
		Position = UDim2.fromOffset(0, 40),
		Size = UDim2.new(1, 0, 0, 20),
		TextColor3 = Theme.TextMuted,
		TextSize = 13,
	})
	local info = createFooterText(page)
	local grid = createPetGrid(page, "You have no pets of this tier.", {
		Position = UDim2.fromOffset(0, 62),
		Size = UDim2.new(1, 0, 1, -62 - FOOTER_HEIGHT),
	}, function(petId)
		if selected[petId] then
			selected[petId] = nil
		elseif selectedCount < Constants.FuseRecipes[materialTier].Count then
			selected[petId] = true
		end
		requestRefresh()
	end)

	local fuse = Kit.Button("Fuse", Theme.Sage, footerButtonProps(page), function()
		local recipe = Constants.FuseRecipes[materialTier]
		local petIds: { string } = {}
		for petId in selected do
			table.insert(petIds, petId)
		end
		if #petIds ~= recipe.Count then
			return
		end
		local material, target = Catalog.TierName(materialTier), Catalog.TierName(recipe.ResultTierId)
		local cost = `{recipe.EssenceCost} Essence and {Catalog.Number(recipe.ShardCost)} Shards`
		local isRisky = recipe.ResultTierId == "DemiGod"
		local confirmed = Dialog.Ask({
			Title = `Fuse {recipe.Count} {material} pets?`,
			Text = if isRisky
				then string.format(
					"%.4g%% chance for a %s. If it fails, you keep 1 random %s and lose the rest. Uses %s either way.",
					Constants.DemiGodFuseChance * 100,
					target,
					material,
					cost
				)
				else `The {recipe.Count} pets become 1 {target}. Uses {cost}.`,
			ConfirmText = "Fuse",
			CancelText = "Not yet",
		})
		if not confirmed then
			return
		end
		local data = Api.Call(Remotes.Functions.FusePets, petIds)
		if not data then
			return
		end
		selected = {}
		requestRefresh()
		if data.Pet then
			local name = Catalog.SpeciesName(data.Pet.SpeciesId)
			Dialog.Ask({
				Title = if data.Success then "Fusion success!" else "The fusion failed",
				Text = if data.Success then `{name} joined your pets.` else `{name} was returned to you.`,
				ConfirmText = "Okay",
				SpeciesId = data.Pet.SpeciesId,
			})
		end
	end)

	return function(profile)
		selectedCount = 0
		for petId in selected do
			if profile.Pets[petId] then
				selectedCount += 1
			else
				selected[petId] = nil
			end
		end
		local recipe = Constants.FuseRecipes[materialTier]
		for tierId, button in recipeButtons do
			button.SetColor(if tierId == materialTier then Theme.Gold else Theme.Card)
		end
		rule.Text = if recipe.ResultTierId == "DemiGod"
			then string.format(
				"%.4g%% chance. If it fails, you keep 1 random %s.",
				Constants.DemiGodFuseChance * 100,
				Catalog.TierName(materialTier)
			)
			else "Always succeeds."
		info.Text = `{selectedCount}/{recipe.Count} selected · Essence {profile.Essence}/{recipe.EssenceCost}\nShards {Catalog.Number(
			profile.Shards
		)}/{Catalog.Number(recipe.ShardCost)}`
		fuse.SetEnabled(
			selectedCount == recipe.Count and profile.Essence >= recipe.EssenceCost and profile.Shards >= recipe.ShardCost
		)
		grid.Refresh(profile, function(pet)
			return pet.TierId == materialTier
		end, selected)
	end
end

local function createCodexPage(page: Frame): (profile: State.Profile) -> ()
	local progress = Kit.Label({ FontFace = Theme.Bold, Parent = page, Size = UDim2.new(1, 0, 0, 22) })
	local scroll = Kit.Scroll({
		Parent = page,
		Position = UDim2.fromOffset(0, 28),
		Size = UDim2.new(1, 0, 1, -28),
	}, { Kit.Grid(Kit.PetCardSize), Kit.Padding(4, 4) })
	local shown: { [string]: number } = {}
	local cards: { [string]: Kit.PetCard } = {}

	return function(profile)
		local found = 0
		for index, species in Constants.PetSpecies do
			local count = profile.Codex[species.Id] or 0
			if count > 0 then
				found += 1
			end
			if shown[species.Id] ~= count then
				shown[species.Id] = count
				if cards[species.Id] then
					cards[species.Id].Instance:Destroy()
				end
				local tierName = Catalog.TierName(species.TierId)
				local card = if count > 0
					then Kit.PetCard(species.DisplayName, species.TierId, `{tierName} x{count}`)
					else Kit.PetCard("???", nil)
				card.Instance.LayoutOrder = index
				card.Instance.Parent = scroll
				cards[species.Id] = card
			end
		end
		progress.Text = `{found} / {#Constants.PetSpecies} discovered`
	end
end

local InventoryPanel = {}

function InventoryPanel.Create(parent: Instance): Window.Window
	local window: Window.Window
	local tabs: { [string]: Tab } = {}
	local activeTab = "Pets"

	local function refresh()
		local profile = State.Get()
		if not window.IsOpen() then
			return
		end
		for name, tab in tabs do
			tab.Page.Visible = name == activeTab
			tab.Button.SetColor(if name == activeTab then Theme.Gold else Theme.Card)
		end
		if profile then
			tabs[activeTab].Refresh(profile)
		end
	end

	window = Window.Create(parent, "My Pets", refresh)
	local tabRow = Kit.Create("Frame", {
		Name = "Tabs",
		BackgroundTransparency = 1,
		Parent = window.Body,
		Size = UDim2.new(1, 0, 0, TAB_HEIGHT),
	}, { Kit.List(8, { FillDirection = Enum.FillDirection.Horizontal }) })

	local function addTab(name: string, layoutOrder: number, createContent: (page: Frame) -> (profile: State.Profile) -> ())
		local page = createPage(window.Body, name)
		tabs[name] = {
			Page = page,
			Button = Kit.Button(name, Theme.Card, {
				LayoutOrder = layoutOrder,
				Parent = tabRow,
				Size = UDim2.new(1 / 3, -6, 1, 0),
			}, function()
				activeTab = name
				refresh()
			end),
			Refresh = createContent(page),
		}
	end
	addTab("Pets", 1, function(page)
		return createPetsPage(page, refresh)
	end)
	addTab("Fuse", 2, function(page)
		return createFusePage(page, refresh)
	end)
	addTab("Codex", 3, createCodexPage)

	State.OnChanged(refresh)
	return window
end

return table.freeze(InventoryPanel)
