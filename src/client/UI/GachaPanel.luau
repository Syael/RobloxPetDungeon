--!strict
-- GachaPanel: pilih telur, undi pet, lalu tampilkan hasil terakhir, pity, dan peluang telur terpilih per tier.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Constants = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("Constants"))
local GachaOdds = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GachaOdds"))
local Remotes = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RemotesBootstrap"))
local Api = require(script.Parent.Api)
local Catalog = require(script.Parent.Catalog)
local CurrencyIcon = require(script.Parent.CurrencyIcon)
local Kit = require(script.Parent.Kit)
local State = require(script.Parent.State)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

local ROLL_COOLDOWN = 0.5 -- sama dengan batas di GachaService
local POP = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local GACHA_RESTRICTED = Constants.PolicyAttributes.GachaRestricted
local DEFAULT_EGG = "UncommonEgg"
local EGG_CELL_HEIGHT = 96
local EGG_GAP = 8
local WIDE_WIDTH = 480 -- piksel; di bawah ini kartu telur menjadi 2 x 2

type EggCard = { Egg: Constants.GachaEgg, Instance: TextButton, Stroke: UIStroke }

local localPlayer = Players.LocalPlayer

local GachaPanel = {}

function GachaPanel.Create(parent: Instance): Window.Window
	local window: Window.Window
	local refresh: () -> ()
	local scroll: ScrollingFrame
	local selected = GachaOdds.GetEgg(DEFAULT_EGG) :: Constants.GachaEgg

	-- Pilihan telur
	local eggGrid: UIGridLayout = Kit.Grid(Vector2.new(100, EGG_CELL_HEIGHT))
	eggGrid.CellPadding = UDim2.fromOffset(EGG_GAP, EGG_GAP)
	local eggArea: Frame = Kit.Create("Frame", {
		Name = "Eggs",
		BackgroundTransparency = 1,
		LayoutOrder = 0,
		Size = UDim2.new(1, -10, 0, EGG_CELL_HEIGHT),
	}, { eggGrid })
	local eggCards: { EggCard } = {}
	for index, egg in Constants.GachaEggs do
		local stroke = Kit.Stroke(Theme.Wood, 1.5)
		local price, priceText = CurrencyIcon.Amount(egg.Currency, 1)
		price.AnchorPoint = Vector2.new(0.5, 1)
		price.Position = UDim2.new(0.5, 0, 1, -6)
		priceText.Text = `{Catalog.Number(egg.Price)} {egg.Currency}`
		local card: TextButton = Kit.Create("TextButton", {
			Name = egg.Id,
			BackgroundColor3 = Theme.Card,
			BorderSizePixel = 0,
			LayoutOrder = index,
			Parent = eggArea,
			Text = "",
		}, {
			Kit.Corner(12),
			stroke,
			-- Bulat telur berwarna tier, pengganti gambar telur
			Kit.Create("Frame", {
				AnchorPoint = Vector2.new(0.5, 0),
				BackgroundColor3 = Catalog.Tiers[egg.TierTag].Color,
				BorderSizePixel = 0,
				Position = UDim2.new(0.5, 0, 0, 8),
				Size = UDim2.fromOffset(28, 36),
			}, { Kit.Create("UICorner", { CornerRadius = UDim.new(0.5, 0) }), Kit.Stroke(Theme.WoodDark, 1.5), Kit.Shade() }),
			Kit.Label({
				FontFace = Theme.Bold,
				Position = UDim2.fromOffset(4, 48),
				Size = UDim2.new(1, -8, 0, 18),
				Text = egg.DisplayName,
				TextSize = 14,
				TextWrapped = false,
				TextXAlignment = Enum.TextXAlignment.Center,
			}),
			price,
		})
		card.Activated:Connect(function()
			selected = egg
			refresh()
		end)
		eggCards[index] = { Egg = egg, Instance = card, Stroke = stroke }
	end
	local function layoutEggs()
		local width = eggArea.AbsoluteSize.X
		local columns = if width >= WIDE_WIDTH then #eggCards else 2
		local rows = math.ceil(#eggCards / columns)
		eggGrid.CellSize = UDim2.fromOffset(math.max(1, (width - EGG_GAP * (columns - 1)) // columns), EGG_CELL_HEIGHT)
		eggArea.Size = UDim2.new(1, -10, 0, rows * EGG_CELL_HEIGHT + (rows - 1) * EGG_GAP)
	end
	eggArea:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutEggs)

	local result: Frame = Kit.Create("Frame", {
		Name = "Result",
		BackgroundColor3 = Theme.Card,
		BorderSizePixel = 0,
		LayoutOrder = 1,
		Size = UDim2.new(1, -10, 0, 112),
	}, { Kit.Corner(12), Kit.Stroke(Theme.Wood, 1.5) })
	local content: Frame? = nil

	local pityText = Kit.Label({ Size = UDim2.new(1, 0, 0, 20), TextSize = 15 })
	local pityBar = Kit.Bar(Theme.Gold, { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 12) })

	local odds: { Instance } = { Kit.List(4) }
	local oddsRows: { [number]: { Row: Frame, Label: TextLabel } } = {} -- kunci: indeks di PetTiers
	for index, tier in Constants.PetTiers do
		local label = Kit.Label({
			FontFace = Theme.Bold,
			Position = UDim2.fromOffset(122, 0),
			Size = UDim2.new(1, -122, 0, 22),
		})
		local row: Frame = Kit.Create("Frame", {
			BackgroundTransparency = 1,
			LayoutOrder = tier.Order,
			Size = UDim2.new(1, 0, 0, 24),
		}, {
			Kit.TierChip(tier.Id, { Size = UDim2.fromOffset(110, 22) }),
			label,
		})
		oddsRows[index] = { Row = row, Label = label }
		table.insert(odds, row)
	end

	-- pet nil = belum ada hasil.
	local function showResult(pet: State.Pet?, isNew: boolean)
		if content then
			content:Destroy()
		end
		local scale: UIScale = Kit.Create("UIScale", { Scale = if pet then 0.6 else 1 })
		local children: { Instance } = { scale }
		if pet then
			local name = Catalog.PetName(pet)
			table.insert(
				children,
				Kit.PetOrb(Catalog.SpeciesName(pet.SpeciesId), pet.TierId, {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 16, 0.5, 0),
					Size = UDim2.fromOffset(76, 76),
					TextSize = 36,
				})
			)
			table.insert(
				children,
				Kit.Label({
					FontFace = Theme.Title,
					Position = UDim2.fromOffset(108, 14),
					Size = UDim2.new(1, -116, 0, 26),
					Text = name,
					TextSize = 20,
				})
			)
			table.insert(
				children,
				Kit.TierChip(pet.TierId, { Position = UDim2.fromOffset(108, 44), Size = UDim2.fromOffset(110, 22) })
			)
			table.insert(
				children,
				Kit.Label({
					Position = UDim2.fromOffset(108, 72),
					Size = UDim2.new(1, -116, 0, 24),
					Text = if isNew then "New Codex entry!" else "Added to your pets",
					TextColor3 = Theme.TextMuted,
				})
			)
		else
			table.insert(
				children,
				Kit.Label({
					Size = UDim2.fromScale(1, 1),
					Text = "Roll to meet a new pet",
					TextColor3 = Theme.TextMuted,
					TextSize = 18,
					TextXAlignment = Enum.TextXAlignment.Center,
				})
			)
		end
		content = Kit.Create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Parent = result,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
		}, children)
		if pet then
			TweenService:Create(scale, POP, { Scale = 1 }):Play()
		end
	end

	local roll = Kit.Button("Roll", Theme.Gold, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 48),
		TextSize = 18,
	}, function()
		local data = Api.Call(Remotes.Functions.RollGacha, selected.Id)
		if data and data.Pet then
			showResult(data.Pet, data.IsNew == true)
			-- Di layar pendek, kartu hasil bisa berada di luar area gulir
			local bottom = result.AbsolutePosition.Y + result.AbsoluteSize.Y - scroll.AbsolutePosition.Y + 4
			local top = result.AbsolutePosition.Y - scroll.AbsolutePosition.Y
			local shift = if top < 0 then top else math.max(0, bottom - scroll.AbsoluteSize.Y)
			scroll.CanvasPosition += Vector2.new(0, shift)
		end
		task.wait(ROLL_COOLDOWN)
	end)

	local pityFrame: Frame = Kit.Create("Frame", {
		Name = "Pity",
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Size = UDim2.new(1, -10, 0, 38),
	}, { pityText, pityBar.Instance })
	local oddsText = Kit.Label({
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 3,
		Size = UDim2.new(1, -10, 0, 0),
		TextColor3 = Theme.TextMuted,
		TextSize = 14,
	})
	local extraOdds = Kit.Label({
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 5,
		Size = UDim2.new(1, -10, 0, 0),
		Text = `Mutations: {Catalog.WeightedOdds(Constants.MutationWeights, "None")}\nSizes: {Catalog.WeightedOdds(Constants.SizeWeights, "")}`,
		TextColor3 = Theme.TextMuted,
		TextSize = 14,
	})

	refresh = function()
		local profile = State.Get()
		if not profile or not window.IsOpen() then
			return
		end
		for _, card in eggCards do
			local isSelected = card.Egg == selected
			card.Instance.BackgroundColor3 = if isSelected then Theme.PanelLow else Theme.Card
			card.Stroke.Color = if isSelected then Theme.WoodDark else Theme.Wood
			card.Stroke.Thickness = if isSelected then 3 else 1.5
		end
		pityFrame.Visible = selected.HasPity
		local left = math.max(1, Constants.GachaPityLimit - profile.GachaPity)
		local pityTier = Catalog.TierName(Constants.GachaPityTierId)
		pityText.Text = if left == 1
			then `Next roll is {pityTier} or better!`
			else `{pityTier} or better guaranteed within {left} rolls`
		pityBar.Set(profile.GachaPity / (Constants.GachaPityLimit - 1))
		oddsText.Text = if selected.HasPity
			then `{selected.DisplayName} odds for your next roll. {pityTier} and better become more likely after {Constants.GachaSoftPityStart} misses in a row.`
			else `{selected.DisplayName} odds for your next roll.`
		local weights, total = GachaOdds.GetWeights(selected, profile.GachaPity, GachaOdds.GetLuck(localPlayer))
		local baseWeights, baseTotal = GachaOdds.GetWeights(selected, 0, 1)
		for index, row in oddsRows do
			row.Row.Visible = baseWeights[index] > 0
			local now = string.format("%.4g%%", weights[index] / total * 100)
			local base = string.format("%.4g%%", baseWeights[index] / baseTotal * 100)
			row.Label.Text = if now == base then now else `{now} (base {base})`
		end
		local isRestricted = localPlayer:GetAttribute(GACHA_RESTRICTED) == true
		local balance = if selected.Currency == "Essence" then profile.Essence else profile.Coins
		local missing = selected.Price - balance
		roll.SetText(
			if isRestricted
				then "Not available in your region"
				elseif missing > 0 then `Need {Catalog.Number(missing)} more {selected.Currency}`
				else `Roll {selected.DisplayName} · {Catalog.Number(selected.Price)} {selected.Currency}`
		)
		roll.SetEnabled(not isRestricted and missing <= 0)
	end

	window = Window.Create(parent, "Pet Gacha", refresh)
	scroll = Kit.Scroll({ Parent = window.Body, Size = UDim2.new(1, 0, 1, -58) }, {
		Kit.List(12),
		Kit.Padding(2, 2),
		eggArea,
		result,
		pityFrame,
		oddsText,
		extraOdds,
		Kit.Create("Frame", {
			Name = "Odds",
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = 4,
			Size = UDim2.new(1, -10, 0, 0),
		}, odds),
	})
	roll.Instance.Parent = window.Body
	layoutEggs()
	showResult(nil, false)
	State.OnChanged(refresh)
	localPlayer:GetAttributeChangedSignal(GACHA_RESTRICTED):Connect(refresh)
	localPlayer:GetAttributeChangedSignal("Luck"):Connect(refresh)
	return window
end

return table.freeze(GachaPanel)
