--!strict
-- InventoryPanel: daftar pet dan konversi, tim dungeon, Fuse, serta Codex dalam empat tab.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage:WaitForChild("Constants"))
local PetCatalog = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("PetCatalog"))
local Remotes = require(ReplicatedStorage:WaitForChild("RemotesBootstrap"))
local Api = require(script.Parent.Api)
local Catalog = require(script.Parent.Catalog)
local Dialog = require(script.Parent.Dialog)
local Kit = require(script.Parent.Kit)
local PetGrid = require(script.Parent.PetGrid)
local State = require(script.Parent.State)
local Theme = require(script.Parent.Theme)
local Toast = require(script.Parent.Toast)
local Window = require(script.Parent.Window)

-- Hanya untuk teks. Harus sama dengan CONVERT_ESSENCE di FuseService, yang menentukan refund sebenarnya.
local CONVERT_ESSENCE: { [string]: number } = { Common = 0, Uncommon = 0, Rare = 0, Mythic = 1 }

local TAB_HEIGHT = 38
local FOOTER_HEIGHT = 56
local SKILL_HEIGHT = 56 -- hanya dipakai saat pet yang dipilih punya stat pertarungan
local TWO_SKILLS_HEIGHT = 100 -- pengganti SKILL_HEIGHT untuk pet dengan dua skill
local PETS_BUTTON_WIDTH = 92 -- Sell dan Convert di tab Pets
local SHORT_PAGE = 260 -- di bawah tinggi ini (ponsel mendatar) stat pindah ke samping kartu

type Tab = {
	Page: Frame,
	Button: Kit.Button,
	Refresh: (profile: State.Profile) -> (),
}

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

-- Keterangan stat dan skill satu pet. Letaknya diatur layoutSkill.
local function createSkillLabel(page: Frame): TextLabel
	local skill = Kit.Label({
		BackgroundColor3 = Theme.Card,
		BackgroundTransparency = 0,
		Parent = page,
		TextSize = 13,
		Visible = false,
	})
	Kit.Corner(8).Parent = skill
	Kit.Padding(2, 10).Parent = skill
	return skill
end

-- Stat ada di atas footer, atau di samping kartu jika halamannya pendek.
local function layoutSkill(skill: TextLabel, scroll: ScrollingFrame)
	local page = skill.Parent :: Frame
	local height = if skill:GetAttribute("HasTwoSkills") then TWO_SKILLS_HEIGHT else SKILL_HEIGHT
	if page.AbsoluteSize.Y < SHORT_PAGE then
		skill.AnchorPoint = Vector2.new(1, 0)
		skill.Position = UDim2.fromScale(1, 0)
		skill.Size = UDim2.new(0.38, 0, 1, -FOOTER_HEIGHT - 4)
		scroll.Size = UDim2.new(if skill.Visible then 0.62 else 1, if skill.Visible then -8 else 0, 1, -FOOTER_HEIGHT)
	else
		skill.AnchorPoint = Vector2.new(0, 1)
		skill.Position = UDim2.new(0, 0, 1, -FOOTER_HEIGHT)
		skill.Size = UDim2.new(1, 0, 0, height - 4)
		scroll.Size = UDim2.new(1, 0, 1, -FOOTER_HEIGHT - (if skill.Visible then height else 0))
	end
end

-- Menyembunyikan skill dan memperbesar scroll jika pet nil atau tidak punya stat.
local function showSkill(skill: TextLabel, scroll: ScrollingFrame, pet: State.Pet?)
	local stats = if pet then PetCatalog.GetCombatStats(pet.SpeciesId, pet.MutationId, pet.SizeId) else nil
	skill.Visible = stats ~= nil
	if pet and stats then
		local untradable = if pet.Untradable then " · Untradable" else ""
		local tank = if stats.TankReduction > 0 then ` · takes {math.round(stats.TankReduction * 100)}% less DMG` else ""
		local lines =
			{ `{stats.Archetype} · HP {Catalog.Number(stats.HP)} · ATK {Catalog.Number(stats.ATK)}{tank}{untradable}` }
		for _, petSkill in stats.Skills do
			table.insert(lines, Catalog.SkillText(petSkill))
		end
		skill:SetAttribute("HasTwoSkills", #stats.Skills > 1)
		skill.Text = table.concat(lines, "\n")
	end
	layoutSkill(skill, scroll)
end

local function createPetsPage(page: Frame, requestRefresh: () -> ()): (profile: State.Profile) -> ()
	local selectedId: string? = nil
	local info = createFooterText(page)
	info.Size = UDim2.new(1, -(PETS_BUTTON_WIDTH + 8) * 2, 0, FOOTER_HEIGHT - 6)
	local skill = createSkillLabel(page)
	local grid = PetGrid.Create(page, "No pets yet. Try the Gacha or harvest your Garden!", {
		Size = UDim2.new(1, 0, 1, -FOOTER_HEIGHT),
	}, function(petId)
		selectedId = if selectedId == petId then nil else petId
		requestRefresh()
	end)

	page:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		layoutSkill(skill, grid.Scroll)
	end)

	local sellProps = footerButtonProps(page)
	sellProps.Position = UDim2.new(1, -PETS_BUTTON_WIDTH - 8, 1, 0)
	sellProps.Size = UDim2.fromOffset(PETS_BUTTON_WIDTH, FOOTER_HEIGHT - 10)
	local sell = Kit.Button("Sell", Theme.Gold, sellProps, function()
		local profile = State.Get()
		local pet = if profile and selectedId then profile.Pets[selectedId] else nil
		if not pet then
			return
		end
		local name = Catalog.PetName(pet)
		local confirmed = Dialog.Ask({
			Title = `Sell {name}?`,
			Text = `This pet will be gone forever. You get {Constants.SellCoins[pet.TierId]} Coins.`,
			ConfirmText = "Sell",
			ConfirmColor = Theme.Gold,
			CancelText = "Keep",
			SpeciesId = pet.SpeciesId,
		})
		if not confirmed then
			return
		end
		local data = Api.Call(Remotes.Functions.SellPet, pet.Id)
		if data then
			Toast.Show(`{name} sold: +{data.Coins} Coins`)
		end
	end)
	local convertProps = footerButtonProps(page)
	convertProps.Size = UDim2.fromOffset(PETS_BUTTON_WIDTH, FOOTER_HEIGHT - 10)
	local convert = Kit.Button("Convert", Theme.Clay, convertProps, function()
		local profile = State.Get()
		local pet = if profile and selectedId then profile.Pets[selectedId] else nil
		if not pet then
			return
		end
		local essence = CONVERT_ESSENCE[pet.TierId] or 0
		local name = Catalog.PetName(pet)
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
		local canSell, canConvert = false, false
		if not pet then
			info.Text = `{Catalog.Number(count)}/{Constants.MaxPets} pets. Tap one to select it.`
		else
			local coins = Constants.SellCoins[pet.TierId]
			local essence = CONVERT_ESSENCE[pet.TierId]
			local earned = Catalog.DailyEarned(profile)
			if not coins or not essence then
				info.Text = `{Catalog.TierName(pet.TierId)} pets can't be sold or converted.`
			else
				local weeklyEssence = if workspace:GetServerTimeNow() >= profile.WeeklyResetAt
					then 0
					else profile.WeeklyEssenceEarned
				canConvert = essence == 0 or weeklyEssence + essence <= Constants.WeeklyEssenceCap
				local sellText = `Sells for {coins} Coins.`
				if pet.Untradable then
					sellText = "Untradable pets can't be sold."
				elseif table.find(profile.PartyIds, pet.Id) then
					sellText = "Can't sell: in your team."
				elseif count <= Constants.MinPetsAfterSell then
					sellText = `Can't sell your last {Constants.MinPetsAfterSell} pets.`
				elseif earned + coins > Constants.DailyCoinCap then
					sellText = "Can't sell until the daily Coin reset."
				else
					canSell = true
				end
				info.Text = sellText
					.. (
						if canConvert
							then ` Converts into {essence} Essence.`
							else " Can't convert until the weekly Essence reset."
					)
			end
		end
		showSkill(skill, grid.Scroll, pet)
		sell.SetEnabled(canSell)
		convert.SetEnabled(canConvert)
	end
end

local function createTeamPage(page: Frame, requestRefresh: () -> ()): (profile: State.Profile) -> ()
	local teamSize = Constants.DungeonTeamSize
	local draft: { string }? = nil -- pilihan yang belum disimpan; nil = sama dengan server
	local lastTapped: string? = nil
	local isSaving = false
	local info = createFooterText(page)
	local skill = createSkillLabel(page)
	local grid = PetGrid.Create(page, "No pets yet. Try the Gacha or harvest your Garden!", {
		Size = UDim2.new(1, 0, 1, -FOOTER_HEIGHT),
	}, function(petId)
		local profile = State.Get()
		if not profile then
			return
		end
		lastTapped = petId
		if not profile.InDungeon and not isSaving then
			local team = table.clone(draft or profile.PartyIds)
			local slot = table.find(team, petId)
			if slot then
				table.remove(team, slot)
				draft = team
			elseif #team < teamSize then
				table.insert(team, petId)
				draft = team
			end
		end
		requestRefresh()
	end)

	page:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		layoutSkill(skill, grid.Scroll)
	end)

	local save = Kit.Button("Save Team", Theme.Sage, footerButtonProps(page), function()
		if not draft or isSaving then
			return
		end
		isSaving = true
		requestRefresh()
		local data = Api.Call(Remotes.Functions.SetParty, draft)
		isSaving = false
		if data then
			draft = nil
			Toast.Show(if #data.PartyIds > 0 then "Team saved" else "Team cleared. Your strongest attackers will go.")
		end
		requestRefresh()
	end)

	return function(profile)
		-- Pet yang sudah tidak dimiliki (misalnya dipakai fuse) keluar dari pilihan.
		if draft then
			local owned: { string } = {}
			for _, petId in draft do
				if profile.Pets[petId] then
					table.insert(owned, petId)
				end
			end
			draft = if table.concat(owned, ",") ~= table.concat(profile.PartyIds, ",") then owned else nil
		end
		local team = draft or profile.PartyIds
		local selected: { [string]: boolean } = {}
		for _, petId in team do
			selected[petId] = true
		end
		grid.Refresh(profile, function(pet)
			return PetCatalog.GetCombatStats(pet.SpeciesId, pet.MutationId, pet.SizeId) ~= nil
		end, selected)
		showSkill(skill, grid.Scroll, if lastTapped then profile.Pets[lastTapped] else nil)
		info.Text = if profile.InDungeon
			then "You can't change your team inside a dungeon."
			elseif #team == 0 then `No team chosen. Your {teamSize} strongest attackers will go.`
			elseif #team == teamSize then `{#team}/{teamSize} chosen. Tap a chosen pet to remove it.`
			else `{#team}/{teamSize} chosen. Living tanks get attacked first.`
		save.SetEnabled(draft ~= nil and not isSaving and not profile.InDungeon)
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
	local grid = PetGrid.Create(page, "You have no pets of this tier.", {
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
			local name = Catalog.PetName(data.Pet)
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
	local progress = Kit.Label({ FontFace = Theme.Bold, Parent = page, Size = UDim2.new(1, -140, 0, 32) })
	-- Hanya tampil jika pemain punya title.
	local titleToggle = Kit.Button("Title", Theme.Card, {
		AnchorPoint = Vector2.new(1, 0),
		Parent = page,
		Position = UDim2.new(1, -4, 0, 0),
		Size = UDim2.fromOffset(126, 32),
		TextSize = 14,
		Visible = false,
	}, function()
		local profile = State.Get()
		if profile then
			Api.Call(Remotes.Functions.SetPreference, "ShowTitle", not profile.ShowTitle)
		end
	end)
	local scroll = Kit.Scroll({
		Parent = page,
		Position = UDim2.fromOffset(0, 38),
		Size = UDim2.new(1, 0, 1, -38),
	}, { Kit.Grid(Kit.PetCardSize), Kit.Padding(4, 4) })
	local shown: { [string]: number } = {}
	local cards: { [string]: Kit.PetCard } = {}

	return function(profile)
		titleToggle.Instance.Visible = Players.LocalPlayer:GetAttribute(Constants.TitleAttribute) ~= nil
		titleToggle.SetText(if profile.ShowTitle then "Title: Shown" else "Title: Hidden")
		titleToggle.SetColor(if profile.ShowTitle then Theme.Sage else Theme.Card)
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

-- Fungsi kedua membuka panel langsung di tab yang disebut ("Pets", "Team", "Fuse", atau "Codex").
function InventoryPanel.Create(parent: Instance): (Window.Window, (tabName: string) -> ())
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
				Size = UDim2.new(1 / 4, -6, 1, 0),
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
	addTab("Team", 2, function(page)
		return createTeamPage(page, refresh)
	end)
	addTab("Fuse", 3, function(page)
		return createFusePage(page, refresh)
	end)
	addTab("Codex", 4, createCodexPage)

	State.OnChanged(refresh)
	Players.LocalPlayer:GetAttributeChangedSignal(Constants.TitleAttribute):Connect(refresh)
	return window, function(tabName: string)
		activeTab = tabName
		window.Open()
	end
end

return table.freeze(InventoryPanel)
